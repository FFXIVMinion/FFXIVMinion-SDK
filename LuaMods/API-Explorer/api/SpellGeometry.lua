-- SpellGeometry: casts, omens, tethers, danger areas, the addon drawing layer,
-- scripted areas and the cast and tether events.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "SpellGeometry", icon = Icons.Warning or Icons.Info,
    source = "FFXIVMinion.d.lua / SpellGeometry, Event.SpellGeometry",
    summary = "Enemy casts and the danger areas inferred from them.",
    tabs = {
        { id = "observe", label = "Observe" },
        { id = "areas", label = "Scripted areas" },
        { id = "options", label = "Drawing" },
        { id = "events", label = "Events" },
    },
    members = {},
}
local function add(member)
    group.members[#group.members + 1] = member
    return member
end

-- Lists are iterators over reused position handles of this update's frame copy.
local function iterator(name, typeName, summary, liveKey, action, sideEffect)
    add({ tab = "observe", id = "SpellGeometry." .. name, name = name, kind = "function", liveKey = liveKey,
        action = action, sideEffect = sideEffect,
        signature = "for index, item in SpellGeometry." .. name .. "() do ... end", summary = summary,
        returns = { row("index", "integer", "Position in this update's list."), row("item", typeName, "Reused handle of that position.") },
        returnsLabel = "Yields" })
end
iterator("IterateCasts", "Api.SpellGeometry.Cast", "Current casts of all characters.", "sg.casts",
    "casts", "Lists every cast of this update.")
iterator("IterateOmens", "Api.SpellGeometry.Omen", "Ground marker VFX of current casts.", "sg.omens",
    "omens", "Lists every omen of this update.")
iterator("IterateDangerAreas", "Api.SpellGeometry.DangerArea", "Observed, predicted, ground hazard and scripted areas. area:ContainsXZ(x, z) is native.", "sg.areas",
    "areas", "Lists every danger area of this update.")
iterator("IterateTethers", "Api.SpellGeometry.Tether", "Current tethers with a target.", "sg.tethers",
    "tethers", "Lists every tether of this update.")
add({ tab = "observe", id = "SpellGeometry.GetActionGeometry", name = "GetActionGeometry", kind = "function", action = "actionGeometry",
    signature = "SpellGeometry.GetActionGeometry(actionId): table?", summary = "Geometry data of an Action row ID.",
    parameters = { row("actionId", "integer", "Action row ID.") },
    returns = { row("action", "table?", "actionId, castType, effectRange, width, omenId, alternateOmenId, isTargetArea; nil for an unknown action.") } })
add({ tab = "observe", id = "SpellGeometry.GetOmenGeometry", name = "GetOmenGeometry", kind = "function", action = "omenGeometry",
    signature = "SpellGeometry.GetOmenGeometry(omenId): table?", summary = "Type, VFX path and flags of an Omen row.",
    parameters = { row("omenId", "integer", "Omen row ID.") },
    returns = { row("omen", "table?", "omenId, castType, path, flags; nil for an unknown omen.") } })
add({ tab = "observe", id = "SpellGeometry.ContainsXZ", name = "ContainsXZ", kind = "function", liveKey = "sg.inDanger",
    signature = "SpellGeometry.ContainsXZ(area, x, z, padding?): boolean", summary = "Whether a point lies inside an area. Shown: whether you stand in a current area.",
    parameters = { row("area", "Api.SpellGeometry.AreaInput|DangerArea", "An area table such as { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 5 }, or a danger area."),
        row("x", "number", "World X of the point."), row("z", "number", "World Z of the point."),
        row("padding", "number?", "Yalms added around the area; default 0.") },
    returns = { row("inside", "boolean", "The point is inside.") } })
add({ tab = "observe", id = "SpellGeometry.GetDangerIn", name = "GetDangerIn", kind = "function", action = "dangerIn",
    example = [[
local x, _, z = Entities.GetPlayer():GetPosition()
local seconds = SpellGeometry.GetDangerIn(x, z, x + 5, z)
log(seconds and string.format("Danger on the way in %.1f s", seconds) or "The way is clear")]],
    signature = "SpellGeometry.GetDangerIn(x, z, toX?, toZ?, ignoredActions?): number?",
    summary = "Seconds until the soonest danger area hurts a point, or the straight line to a second one, with the dodge's padding.",
    parameters = { row("x", "number", "World X of the point."), row("z", "number", "World Z of the point."),
        row("toX, toZ", "number?", "The line's end; without it only the point."),
        row("ignoredActions", "integer[]?", "Action IDs whose areas do not count.") },
    returns = { row("seconds", "number?", "0 while one hurts now; nil without any.") }, sideEffect = "Asks for your position." })
add({ tab = "observe", id = "SpellGeometry.HasReactions", name = "HasReactions", kind = "function", liveKey = "sg.marked",
    signature = "SpellGeometry.HasReactions(): boolean",
    summary = "Whether the dodge has something to do besides leaving areas: a spread, stack or tankbuster marker, or an open tower.",
    returns = { row("reacts", "boolean", "A Tracked danger grid keeps away, gathers or takes a tower now.") } })
add({ tab = "observe", id = "SpellGeometry.GetLastingAreas", name = "GetLastingAreas", kind = "function", action = "lastingAreas",
    example = [[
-- Routes go round the puddles that stand now, 1 yalm wider.
Navigation.SetAvoidedAreas(SpellGeometry.GetLastingAreas(1))]],
    signature = "SpellGeometry.GetLastingAreas(margin?): Api.SpellGeometry.AreaInput[]",
    summary = "The counting areas that hurt now and stay (ground objects, or 1 s and more), for Navigation.SetAvoidedAreas.",
    parameters = { row("margin", "number?", "Yalms every area is grown by, 0 to 5; default 0.") },
    returns = { row("areas", "Api.SpellGeometry.AreaInput[]", "A new list.") }, sideEffect = "Lists them without a margin." })
add({ tab = "observe", id = "SpellGeometry.Shape", name = "Shape", kind = "read-only table", staticData = true,
    signature = "SpellGeometry.Shape", summary = "Unknown 0, Circle 1, Donut 2, Cone 3, Rectangle 4." })

add({ tab = "areas", id = "SpellGeometry.SetScriptedArea", name = "SetScriptedArea", kind = "function", action = "scriptedArea", command = true,
    example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
SpellGeometry.SetScriptedArea("soak", {
    Shape = SpellGeometry.Shape.Circle,
    X = x, Y = y, Z = z, Radius = 5,
}, 2, 4)]],
    signature = "SpellGeometry.SetScriptedArea(id, area, delay, duration): boolean",
    summary = "Adds or replaces a scripted danger area. IDs are scoped to the calling addon.",
    parameters = {
        row("id", "string", "Scoped to the calling addon."),
        row("area", "Api.SpellGeometry.AreaInput", "Shape, X, Y, Z and size fields, as on a DangerArea."),
        row("delay", "number", "Seconds until active, 0 to 300."),
        row("duration", "number", "Seconds active, up to 300."),
    }, returns = { row("added", "boolean", "False for an invalid area, a full budget or no character.") }, sideEffect = "Adds a 5 yalm soak area at your position, active after 2 s for 4 s; drawn when scripted areas are shown." })
add({ tab = "areas", id = "SpellGeometry.RemoveScriptedArea", name = "RemoveScriptedArea", kind = "function", action = "removeArea", command = true,
    signature = "SpellGeometry.RemoveScriptedArea(id): boolean", summary = "Removes one scripted area of this addon.",
    parameters = { row("id", "string", "The ID given to SetScriptedArea.") }, returns = { row("removed", "boolean", "False for an unknown ID.") } })
add({ tab = "areas", id = "SpellGeometry.ClearScriptedAreas", name = "ClearScriptedAreas", kind = "function", action = "clearAreas", command = true,
    signature = "SpellGeometry.ClearScriptedAreas()", summary = "Removes every scripted area of this addon." })
add({ tab = "areas", id = "SpellGeometry.SetDangerGrid", name = "SetDangerGrid", kind = "function", action = "dangerGrid", command = true,
    example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
-- Send it again at least once a second while it should show.
SpellGeometry.SetDangerGrid({
    X = x, Y = y, Z = z, Radius = 12,
    Areas = { { Shape = SpellGeometry.Shape.Circle, X = x + 4, Z = z, Radius = 3, ActivatesIn = 5, ExpiresIn = 6 } },
    SafeZones = { { Shape = SpellGeometry.Shape.Circle, X = x - 4, Z = z, Radius = 2 } },
})]],
    signature = "SpellGeometry.SetDangerGrid(grid): boolean",
    summary = "Colors the floor in 0.5 yalm cells by the time until each is hit: green, then yellow and orange, red at the hit; safe zones blue.",
    parameters = {
        row("grid", "Api.SpellGeometry.DangerGrid", "X, Y, Z, Radius, FromX, FromY, FromZ (where a walk starts), an optional arena, Areas and SafeZones (handles or AreaInput tables with ActivatesIn, ExpiresIn, Weight and, for safe zones, Group); the first 32 of each count. Tracked takes the areas from the DLL's own tracker. Knockbacks ({ X, Z, Distance, ActivatesIn, Heading? }) (at most 8) and Holds ({ From, To, Moving? }, at most 4) are planned for."),
    }, returns = { row("set", "boolean", "False without a centre or for an invalid area.") },
    sideEffect = "Shows a 12 yalm grid around you for 1 s: a circle that turns red within 5 s and a blue safe zone. Needs telegraph drawing and its Danger grid option." })
add({ tab = "areas", id = "SpellGeometry.GetDangerGridPlan", name = "GetDangerGridPlan", kind = "function", action = "gridPlan", command = true,
    example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
SpellGeometry.SetDangerGrid({
    X = x, Y = y, Z = z, Radius = 12, FromX = x, FromY = y, FromZ = z, Plan = true, Speed = 6, Padding = 1,
    Areas = { { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 4, ActivatesIn = 4, ExpiresIn = 5 } },
})
local valid, safe, moveIn, toX, toY, toZ, arriveIn, holdFor, sprint = SpellGeometry.GetDangerGridPlan()
if valid and toX then
    log(string.format("Leave in %.1f s for %.1f, %.1f; safe %s", moveIn, toX, toZ, tostring(safe)))
end]],
    signature = "SpellGeometry.GetDangerGridPlan(): boolean, boolean?, number?, number?, number?, number?, number?, number?, boolean?, number?, number?",
    summary = "The way out the grid searched: when to leave, where to stand, whether it stays unhit and needs Sprint.",
    returns = { row("valid", "boolean", "False without a grid of this addon or a way."), row("safe", "boolean?", "The way is never hit."),
        row("moveIn", "number?", "Seconds until the first step."), row("x, y, z", "number?", "The first place to stand at."),
        row("arriveIn", "number?", "Seconds until it is reached."), row("holdFor", "number?", "Seconds it is held."),
        row("sprint", "boolean?", "Needs the sprint speed."), row("hitSeconds", "number?", "Seconds in danger."), row("elapsedMs", "number?", "Cost of the search.") },
    sideEffect = "Shows a grid with a circle over you for 1 s and searches the way out of it. The search runs on a worker thread: the first press may show no way yet." })
add({ tab = "areas", id = "SpellGeometry.GetDangerDodge", name = "GetDangerDodge", kind = "function", action = "gridDodge",
    example = [[
local state, castBudget, x, y, z, safe, hitSeconds, hitWeight, blocked, why, urgent = SpellGeometry.GetDangerDodge()
if state ~= "walking" and castBudget and castBudget >= 2.5 then
    log("A 2.5 s cast fits before the walk goes on")
elseif urgent then
    log(string.format("Instants only; running to %.1f, %.1f", x, z))
end]],
    signature = "SpellGeometry.GetDangerDodge(): string, number?, number?, number?, number?, boolean, number, number, boolean, string?, boolean",
    summary = "The walk the DLL makes on this addon's grid when SetDangerGrid asks for it with Plan and Move. It walks early, in the gaps of the player's casts (SetDangerGrid CastSeconds).",
    returns = { row("state", "string", "idle, waiting, walking or holding."), row("castBudget", "number?", "Seconds a cast started now may take; 0 while urgent, nil while idle."),
        row("x, y, z", "number?", "The place the walk ends at."), row("safe", "boolean", "The way is never hit."), row("hitSeconds", "number", "Seconds in danger."),
        row("hitWeight", "number", "Summed weight of what still hits the way."), row("blocked", "boolean", "The character does not move although the walk is ordered."),
        row("why", "string?", "While idle, why: noGrid, noSearch, noWalk, searching, offGrid, offFloor or nothingToAvoid."),
        row("urgent", "boolean", "Only instant actions now.") } })
add({ tab = "areas", id = "SpellGeometry.SetIgnoredActions", name = "SetIgnoredActions", kind = "function", action = "ignoreNone", command = true,
    example = [[
-- A fight plan's casts the dodge shall not flee from:
SpellGeometry.SetIgnoredActions({ 6616 })
-- Later, or at unload:
SpellGeometry.SetIgnoredActions(nil)]],
    signature = "SpellGeometry.SetIgnoredActions(actionIds?): boolean",
    summary = "Actions whose danger areas the DLL's dodge leaves out; their areas read Counts false.",
    parameters = { row("actionIds", "integer[]?", "At most 1024; nil or empty clears this addon's list.") },
    returns = { row("set", "boolean", "True when the list was taken.") },
    sideEffect = "Clears the Explorer's own (empty) list." })
add({ tab = "areas", id = "SpellGeometry.GetAuditActions", name = "GetAuditActions", kind = "function", action = "auditList",
    example = [[
for _, actionId in ipairs(SpellGeometry.GetAuditActions()) do
    local audit = SpellGeometry.GetAudit(actionId)
    if audit.Verdict ~= "ok" and audit.Verdict ~= "unseen" then
        log(string.format("%d: %s after %d uses", actionId, audit.Verdict, audit.Uses))
    end
end]],
    signature = "SpellGeometry.GetAuditActions(): integer[]",
    summary = "Every enemy action the hazard self-check has totals for, the most recently used first.",
    returns = { row("actionIds", "integer[]", "Action IDs.") } })
add({ tab = "areas", id = "SpellGeometry.GetAudit", name = "GetAudit", kind = "function", action = "auditList",
    signature = "SpellGeometry.GetAudit(actionId, withDistances?): Api.SpellGeometry.Audit?",
    summary = "How the areas predicted for one enemy action compared with who it really hit.",
    parameters = { row("actionId", "integer", "Action row ID."), row("withDistances", "boolean?", "True adds damage against distance (four arrays of 16).") },
    returns = { row("audit", "Api.SpellGeometry.Audit?", "Verdict, Uses, HitInside, HitOutside, HitWithoutArea, MissInside, FarthestHit, NearestMiss, MaxDamageShare, the last predicted shape, and where the game put the cast's ground omen (OmenPath, OmenDistance, OmenAngle, OmenSizeX, OmenSizeZ, OmenConsistent, OmenFarthestHit, OmenNearestMiss), what was learned (Kind, SafeDistance, HitAfter) and Mechanic (its GetMechanics row); nil when never seen.") } })
add({ tab = "areas", id = "SpellGeometry.GetMarkerAuditIds", name = "GetMarkerAuditIds", kind = "function", action = "markerAudit",
    example = [[
for _, lockOnId in ipairs(SpellGeometry.GetMarkerAuditIds()) do
    local marker = SpellGeometry.GetMarkerAudit(lockOnId)
    log(string.format("marker %d: %s, action %s after %.1f s", lockOnId, tostring(marker.Kind), tostring(marker.ActionId), marker.DelayMean or 0))
end]],
    signature = "SpellGeometry.GetMarkerAuditIds(): integer[]",
    summary = "Every head marker the hazard self-check has totals for, the most recently seen first.",
    returns = { row("lockOnIds", "integer[]", "Lock-on IDs.") } })
add({ tab = "areas", id = "SpellGeometry.GetMarkerAudit", name = "GetMarkerAudit", kind = "function", action = "markerAudit",
    signature = "SpellGeometry.GetMarkerAudit(lockOnId): Api.SpellGeometry.MarkerAudit?",
    summary = "What followed one head marker: Mechanic (its GetMechanics row: what the dodge takes it for), Kind (spread, stack, shared, tankbuster), the action, the delay, Radius and ClearDistance.",
    parameters = { row("lockOnId", "integer", "Lock-on ID.") },
    returns = { row("audit", "Api.SpellGeometry.MarkerAudit?", "nil when never seen on a party member.") } })
add({ tab = "areas", id = "SpellGeometry.GetMechanics", name = "GetMechanics", kind = "function", action = "mechanics",
    example = [[
for _, mechanic in ipairs(SpellGeometry.GetMechanics({ Key = "lockon" })) do
    log(string.format("%s %d: %s (%s, %d seen)", mechanic.Key, mechanic.Id, mechanic.Kind, tostring(mechanic.Origin), mechanic.Samples))
end]],
    signature = "SpellGeometry.GetMechanics(filter?): Api.SpellGeometry.Mechanic[]",
    summary = "Every mechanic the dodge knows, as it classifies it now, with the evidence, the shipped data and the corrections: shape, Rotation, Heading, HitAfter, Duration, Roles and Parts.",
    parameters = { row("filter", "Api.SpellGeometry.MechanicFilter?", "Key, Kind, Territory; anything else raises.") },
    returns = { row("mechanics", "Api.SpellGeometry.Mechanic[]", "Sorted by key, then ID. One table per row: call it when a list is shown.") } })
add({ tab = "observe", id = "SpellGeometry.GetNextPush", name = "GetNextPush", kind = "function", action = "nextPush",
    example = [[
local seconds, x, _, z, thrownOut = SpellGeometry.GetNextPush()
log(seconds and string.format("Pushed in %.1f s to %.1f, %.1f%s", seconds, x, z, thrownOut and ", out of the arena" or "") or "No push")]],
    signature = "SpellGeometry.GetNextPush(): number?, number?, number?, number?, boolean?",
    summary = "The next knockback or pull for you and where it leaves you from here.",
    returns = { row("activatesIn", "number?", "Seconds until the push; nil without one that moves you."), row("x, y, z", "number?", "Where you land; your place when no area with a push holds you."),
        row("thrownOut", "boolean?", "Past the arena of your danger grid.") } })
add({ tab = "observe", id = "SpellGeometry.GetGazes", name = "GetGazes", kind = "function", action = "gazes",
    example = [[
for _, gaze in ipairs(SpellGeometry.GetGazes() or {}) do
    log(string.format("Look %s %.1f, %.1f in %.1f s", gaze.Toward and "at" or "away from", gaze.X, gaze.Z, gaze.ActivatesIn))
end]],
    signature = "SpellGeometry.GetGazes(): Api.SpellGeometry.Gaze[]?",
    summary = "The gazes on you: where from, when, and whether to look away or at it.",
    returns = { row("gazes", "Api.SpellGeometry.Gaze[]?", "ActionId, X, Y, Z, ActivatesIn, ExpiresIn, Toward; nil without any.") } })
add({ tab = "areas", id = "SpellGeometry.SetMechanicOverride", name = "SetMechanicOverride", kind = "function", action = "mechanicOverride",
    example = [[
local set, reason = SpellGeometry.SetMechanicOverride("lockon", 62, { Kind = "stack", Note = "com_share0c" })
if not set then log(reason) end
SpellGeometry.SetMechanicOverride("lockon", 62, nil)]],
    signature = "SpellGeometry.SetMechanicOverride(key, id, fields?): boolean, string?",
    summary = "Sets or removes your correction of one mechanic; it applies at once and is saved locally.",
    parameters = { row("key", "Api.SpellGeometry.MechanicKey", "action, lockon, vfx, status, statuslost, mapeffect, animation, object or tether."), row("id", "integer", "Row ID."),
        row("fields", "Api.SpellGeometry.MechanicFields?", "Kind, Ignore, shape and size, Rotation or Heading, HitAfter, EarliestHitAfter, Duration, Roles, Anchor, SourceBaseId, Hits, Takers, Look, Push ({ Distance, Direction? }), Parts (further parts of the hit), Weight, Note; nil removes the correction.") },
    returns = { row("set", "boolean", ""), row("reason", "string?", "Why nothing changed.") },
    sideEffect = "Sets a correction of an unused lock-on ID (4000000) and removes it again; none of your corrections is touched." })
add({ tab = "areas", id = "SpellGeometry.GetMechanicRows", name = "GetMechanicRows", kind = "function", action = "mechanicRows",
    example = [[
local rows = SpellGeometry.GetMechanicRows("action", 40642)
if rows then log(rows) end]],
    signature = "SpellGeometry.GetMechanicRows(key, id): string?",
    summary = "One mechanic as Mechanics.txt lines, ready to paste: the shipped row with your correction over it, one line per part.",
    parameters = { row("key", "Api.SpellGeometry.MechanicKey", "Raises for an unknown key."), row("id", "integer", "Row ID.") },
    returns = { row("rows", "string?", "Lines joined by \\n; nil without a shipped row or a correction.") } })
add({ tab = "areas", id = "SpellGeometry.ClearMechanicOverrides", name = "ClearMechanicOverrides", kind = "function",
    signature = "SpellGeometry.ClearMechanicOverrides(): integer",
    summary = "Removes every correction you made. Not run here.",
    returns = { row("removed", "integer", "How many mechanics changed.") } })
add({ tab = "areas", id = "SpellGeometry.ClearAudit", name = "ClearAudit", kind = "function",
    signature = "SpellGeometry.ClearAudit()", summary = "Forgets the self-check's totals and deletes its local file. Not run from the Explorer." })
add({ tab = "areas", id = "SpellGeometry.GetRecordings", name = "GetRecordings", kind = "function", action = "recordings",
    example = [[
local newest = SpellGeometry.GetRecordings()[1]
if newest then
    -- Draw and count only; Walk = true lets the dodge walk the character.
    SpellGeometry.StartReplay(newest.Id, { At = "player", Walk = false })
end
local replay = SpellGeometry.GetReplay()
if replay and replay.State == "ended" then
    log(string.format("%d hits in %.0f s", replay.Hits, replay.Seconds))
end]],
    signature = "SpellGeometry.GetRecordings(filter?): Api.SpellGeometry.Recording[]",
    summary = "The recorded fights, newest first: Id, Territory, StartedUnix, Seconds, Areas, Uses, HitsOnPlayer, TargetBaseId.",
    parameters = { row("filter", "{ Key, Id }?", "Only the fights that hold that mechanic; anything else raises.") },
    returns = { row("recordings", "Api.SpellGeometry.Recording[]", "May be empty on the first call while the folder is read.") } })
add({ tab = "areas", id = "SpellGeometry.GetReplay", name = "GetReplay", kind = "function", action = "recordings",
    signature = "SpellGeometry.GetReplay(): Api.SpellGeometry.Replay?",
    summary = "The running or last replay: State, Time, Seconds, Hits, HitWeight, SecondsInside, Walks, PlaceChanges, Occurrence, Occurrences, NextHit and its Dodge (State, Why, CastBudget, Urgent, ArriveIn, place, Safe, HitWeight).",
    returns = { row("replay", "Api.SpellGeometry.Replay?", "nil when none was started.") } })
add({ tab = "areas", id = "SpellGeometry.StartReplay", name = "StartReplay", kind = "function",
    signature = "SpellGeometry.StartReplay(id, options?): boolean, string",
    summary = "Plays a recorded fight's danger areas on the grid; the dodge plans and walks against them and hits are counted. Not run from the Explorer: it can walk the character.",
    parameters = { row("id", "string", "A Recording's Id, or \"mechanic:<key>:<id>\" for a preview of one mechanic."), row("options", "Api.SpellGeometry.ReplayOptions?", "At (player or origin), From, Walk, Speed, Only = { Key, Id }, Occurrence, Loop.") },
    returns = { row("started", "boolean", ""), row("status", "string", "loading, or why not.") } })
add({ tab = "areas", id = "SpellGeometry.PauseReplay", name = "PauseReplay", kind = "function",
    signature = "SpellGeometry.PauseReplay(paused): boolean", summary = "Pauses or resumes the replay.",
    parameters = { row("paused", "boolean", "True pauses.") },
    returns = { row("done", "boolean", "False without a replay.") } })
add({ tab = "areas", id = "SpellGeometry.StepReplay", name = "StepReplay", kind = "function",
    signature = "SpellGeometry.StepReplay(seconds?): boolean", summary = "Plays a paused replay on by a step and counts the hits passed.",
    parameters = { row("seconds", "number?", "Above 0 and at most 10; default 0.1.") },
    returns = { row("stepped", "boolean", "False when not paused.") } })
add({ tab = "areas", id = "SpellGeometry.SeekReplay", name = "SeekReplay", kind = "function",
    signature = "SpellGeometry.SeekReplay(seconds): boolean", summary = "Jumps to a time of the replay.",
    parameters = { row("seconds", "number", "Seconds from the fight's start.") },
    returns = { row("done", "boolean", "False without a replay.") } })
add({ tab = "areas", id = "SpellGeometry.StopReplay", name = "StopReplay", kind = "function", action = "stopReplay", command = true,
    signature = "SpellGeometry.StopReplay()", summary = "Ends the replay and removes its areas and grid." })
add({ tab = "areas", id = "SpellGeometry.DeleteRecording", name = "DeleteRecording", kind = "function",
    signature = "SpellGeometry.DeleteRecording(id): boolean", summary = "Deletes one recorded fight. Not run from the Explorer.",
    parameters = { row("id", "string", "A Recording's Id.") },
    returns = { row("deleted", "boolean", "") } })
add({ tab = "areas", id = "SpellGeometry.ClearDangerGrid", name = "ClearDangerGrid", kind = "function", action = "clearGrid", command = true,
    signature = "SpellGeometry.ClearDangerGrid()", summary = "Removes the danger grid when this addon set it." })

add({ tab = "options", id = "SpellGeometry.GetOptions", name = "GetOptions", kind = "function", liveKey = "sg.options",
    action = "options", sideEffect = "Lists every option in effect.",
    signature = "SpellGeometry.GetOptions(): Api.SpellGeometry.Options", summary = "Options in effect: user settings and addon layers.",
    returns = { row("options", "Api.SpellGeometry.Options", "Drawing and prediction settings.") } })
add({ tab = "options", id = "SpellGeometry.SetDrawingEnabled", name = "SetDrawingEnabled", kind = "function", action = "toggleDrawing", command = true,
    sideEffect = "Hides API-Explorer's drawing layer, or shows it again.",
    signature = "SpellGeometry.SetDrawingEnabled(enabled): boolean",
    summary = "Hides or shows telegraphs in this addon's drawing layer. The user's settings stay unchanged.",
    parameters = { row("enabled", "boolean", "False hides the drawing.") }, returns = { row("applied", "boolean", "The layer changed.") } })
add({ tab = "options", id = "SpellGeometry.SetOptions", name = "SetOptions", kind = "function", command = true,
    example = "SpellGeometry.SetOptions({ drawLabels = false })",
    signature = "SpellGeometry.SetOptions(options): boolean",
    summary = "Changes the calling addon's drawing layer; only drawing fields, which can only hide or shorten.",
    parameters = { row("options", "Api.SpellGeometry.Options", "Drawing fields to change.") },
    returns = { row("applied", "boolean", "False for an out-of-range distance; the layer is unchanged then.") },
    failure = "Other keys and wrong types raise." })
add({ tab = "options", id = "SpellGeometry.SetPredictionEnabled", name = "SetPredictionEnabled", kind = "function", command = true,
    example = "SpellGeometry.SetPredictionEnabled(false)",
    signature = "SpellGeometry.SetPredictionEnabled(enabled): boolean", summary = "Hides predicted areas in the drawing only.",
    parameters = { row("enabled", "boolean", "False hides predicted areas.") }, returns = { row("applied", "boolean", "The layer changed.") } })
add({ tab = "options", id = "SpellGeometry.ResetOptions", name = "ResetOptions", kind = "function", action = "resetOptions", command = true,
    signature = "SpellGeometry.ResetOptions()", summary = "Removes this addon's drawing layer." })

local eventNames = {
    { "CastStarted", "casterId, actionId, totalSeconds" },
    { "CastEnded", "casterId, actionId" },
    { "TetherChanged", "sourceId, slot, previousTetherId, previousTargetId, tetherId, targetId" },
    { "MarkerAdded", "objectId, lockOnId, mechanic" },
    { "VfxAdded", "objectId, otherObjectId, path" },
    { "GroundVfxAdded", "path, x, y, z, sizeX, sizeY, sizeZ" },
    { "ObjectAnimationPlayed", "objectId, first, second" },
}
local events = add({ tab = "events", id = "Event.SpellGeometry", name = "SpellGeometry", kind = "read-only table",
    signature = "Event.SpellGeometry: Api.Event.SpellGeometry", summary = "Cast, tether and marker events.", children = {} })
for _, spec in ipairs(eventNames) do
    events.children[#events.children + 1] = {
        id = "Event.SpellGeometry." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.SpellGeometry." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = "Latest " .. spec[1] .. " event while monitoring.", liveKey = "Event.SpellGeometry." .. spec[1],
    }
end
ApiExplorerRegistry.Register(group)

local SpellGeometryApiExplorer = {}

local function joinValues(...)
    local values = {}
    for index = 1, select("#", ...) do
        values[index] = App.Display((select(index, ...)))
    end
    return table.concat(values, ", ")
end

-- The fields each iterator's Run lists, one column per field.
local listColumns = {
    casts = { "Index", "CasterId", "ActionId", "ActionType", "IsHostile", "CastTargetId", "HasTarget",
        "CastRemainingSeconds", "ElapsedSeconds", "Heading", "HitboxRadius", "OmenId" },
    omens = { "Index", "CasterId", "OmenId", "ActionId", "ActionType", "IsHostile", "IsCasting",
        "CastTargetId", "CastRemainingSeconds", "Slot" },
    areas = { "Index", "Source", "Shape", "Label", "Mechanic", "X", "Y", "Z", "Heading", "Radius", "InnerRadius",
        "HalfAngle", "HalfWidth", "Length", "ActionId", "CasterId", "ActivatesIn", "ExpiresIn", "Validated", "Counts", "NotCountedBecause", "Learned", "Weight", "Id", "Owner" },
    tethers = { "Index", "SourceId", "TargetId", "TetherId", "Slot", "HasTarget" },
}
local listIterators = {
    casts = { "SpellGeometry.IterateCasts", "IterateCasts", "No casts." },
    omens = { "SpellGeometry.IterateOmens", "IterateOmens", "No omens." },
    areas = { "SpellGeometry.IterateDangerAreas", "IterateDangerAreas", "No danger areas." },
    tethers = { "SpellGeometry.IterateTethers", "IterateTethers", "No tethers." },
}

local optionNames = { "enabled", "predictCasts", "observeOmens", "scriptedAreas", "includeUnclassifiedCasters",
    "drawEnabled", "drawObserved", "drawPredicted", "drawScripted", "drawLargeAreas", "drawLabels", "drawFill",
    "drawThroughGeometry", "trackTethers", "drawTethers", "drawGrid", "learn", "record", "drawDistance", "drawHorizon" }

function SpellGeometryApiExplorer.Create(app, state)
    state.actionId = 7
    state.omenId = 1
    state.drawingHidden = false
    state.eventHandles = {}
    state.monitoring = false
    state.lastResult = ""
end

function SpellGeometryApiExplorer.Apply(app, state, pending)
    if pending.actionId ~= nil then state.actionId = math.max(0, math.min(4294967295, pending.actionId)) end
    if pending.omenId ~= nil then state.omenId = math.max(0, math.min(4294967295, pending.omenId)) end
end

local function countOf(iterate)
    local count = 0
    for _ in iterate() do count = count + 1 end
    return count
end

local function refreshObserve(app)
    local castOk, castText = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateCasts", function()
        local count, firstAction = 0, nil
        for _, cast in SpellGeometry.IterateCasts() do
            count = count + 1
            firstAction = firstAction or cast.ActionId
        end
        return count .. " casts" .. (firstAction and (", first action " .. firstAction) or "")
    end)
    app.live["sg.casts"] = castOk and castText or "Unavailable"
    local omenOk, omens = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateOmens", countOf, SpellGeometry.IterateOmens)
    app.live["sg.omens"] = omenOk and (omens .. " omens") or "Unavailable"
    local areaOk, areaText, inDanger = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateDangerAreas", function()
        local player = Entities.GetPlayer()
        local x, _, z
        if player then x, _, z = player:GetPosition() end
        local count, first, inside = 0, nil, false
        for _, area in SpellGeometry.IterateDangerAreas() do
            count = count + 1
            first = first or area
            if x and area:ContainsXZ(x, z) then inside = true end
        end
        local text = count .. " areas" .. (first and string.format(", first %s shape %d from %s",
            first.Label ~= "" and first.Label or tostring(first.ActionId), first.Shape, first.Source) or "")
        return text, x and App.FormatBoolean(inside) or "n/a: no player"
    end)
    app.live["sg.areas"] = areaOk and areaText or "Unavailable"
    app.live["sg.inDanger"] = areaOk and inDanger or "Unavailable"
    local markedOk, marked = app:CheckedCall("SpellGeometry", "SpellGeometry.HasReactions", SpellGeometry.HasReactions)
    app.live["sg.marked"] = markedOk and App.FormatBoolean(marked) or "Unavailable"
    local tetherOk, tethers = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateTethers", countOf, SpellGeometry.IterateTethers)
    app.live["sg.tethers"] = tetherOk and (tethers .. " tethers") or "Unavailable"
end

function SpellGeometryApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "SpellGeometry" then
        return
    end
    local tab = app.selectedTabId
    if tab == "observe" then
        refreshObserve(app)
    elseif tab == "options" then
        local optionOk, options = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOptions", SpellGeometry.GetOptions)
        app.live["sg.options"] = optionOk and string.format("drawing %s, fill %s, labels %s, distance %.0f",
            App.FormatBoolean(options.drawEnabled), App.FormatBoolean(options.drawFill), App.FormatBoolean(options.drawLabels),
            options.drawDistance) or "Unavailable"
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("SpellGeometry", "Event.SpellGeometry", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventNames) do
        local name = spec[1]
        local key = "Event.SpellGeometry." .. name
        local subscribed, handle = app:CheckedCall("SpellGeometry", key, Event.On, Event.SpellGeometry[name], function(...)
            app.live[key] = joinValues(...)
        end)
        if not subscribed or not handle then
            stopMonitoring(app, state)
            return
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
end

-- One row per position of an iterator, built inside one protected call.
local function listIterator(app, action)
    local spec = listIterators[action]
    local columns = listColumns[action]
    local result = App.TableResult(columns)
    result.empty = spec[3]
    local ok, failure = app:CheckedCall("SpellGeometry", spec[1], function()
        for _, item in SpellGeometry[spec[2]]() do
            local row = App.AddRow(result)
            for index, field in ipairs(columns) do
                row[index] = App.Display(item[field])
            end
        end
    end)
    return ok and result or ("Iteration failed; discarded partial results: " .. App.FormatResult(failure))
end

-- A returned record as one row per named field.
local function fieldsResult(record, names)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        App.AddRow(result, name, record[name])
    end
    return result
end

function SpellGeometryApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    if listIterators[action] then
        state.lastResult = listIterator(app, action)
        return
    end
    local ok, result
    if action == "actionGeometry" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetActionGeometry", SpellGeometry.GetActionGeometry, state.actionId)
        if ok and result then
            result = fieldsResult(result, { "actionId", "castType", "effectRange", "width", "omenId", "alternateOmenId", "isTargetArea" })
        end
    elseif action == "omenGeometry" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOmenGeometry", SpellGeometry.GetOmenGeometry, state.omenId)
        if ok and result then
            result = fieldsResult(result, { "omenId", "castType", "path", "flags" })
        end
    elseif action == "options" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOptions", SpellGeometry.GetOptions)
        if ok and result then
            result = fieldsResult(result, optionNames)
        end
    elseif action == "scriptedArea" then
        local player = Entities.GetPlayer()
        local x, y, z
        if player then x, y, z = player:GetPosition() end
        if not x then
            state.lastResult = "No player."
            return
        end
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetScriptedArea", SpellGeometry.SetScriptedArea, "explorer.soak", {
            Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = 5,
            Label = "Explorer soak", Mechanic = "soak", Validated = true,
        }, 2, 4)
    elseif action == "dangerGrid" then
        local player = Entities.GetPlayer()
        local x, y, z
        if player then x, y, z = player:GetPosition() end
        if not x then
            state.lastResult = "No player."
            return
        end
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetDangerGrid", SpellGeometry.SetDangerGrid, {
            X = x, Y = y, Z = z, Radius = 12,
            Areas = { { Shape = SpellGeometry.Shape.Circle, X = x + 4, Z = z, Radius = 3, ActivatesIn = 5, ExpiresIn = 6 } },
            SafeZones = { { Shape = SpellGeometry.Shape.Circle, X = x - 4, Z = z, Radius = 2 } },
        })
    elseif action == "gridPlan" then
        local player = Entities.GetPlayer()
        local x, y, z
        if player then x, y, z = player:GetPosition() end
        if not x then
            state.lastResult = "No player."
            return
        end
        SpellGeometry.SetDangerGrid({
            X = x, Y = y, Z = z, Radius = 12, FromX = x, FromY = y, FromZ = z, Plan = true, Speed = 6, Padding = 1,
            Areas = { { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 4, ActivatesIn = 4, ExpiresIn = 5 } },
        })
        local valid, safe, moveIn, toX, _, toZ, arriveIn, holdFor, sprint, hitSeconds, elapsedMs = SpellGeometry.GetDangerGridPlan()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetDangerGridPlan", SpellGeometry.GetDangerGridPlan)
        state.lastResult = valid and string.format("safe %s, leave in %.2f s for %.1f, %.1f (arrive %.2f s, hold %.1f s), sprint %s, hit %.2f s, %.1f ms",
            tostring(safe), moveIn or -1, toX or 0, toZ or 0, arriveIn or -1, holdFor or -1, tostring(sprint), hitSeconds or 0, elapsedMs or 0) or "No way yet; press again."
        return
    elseif action == "dangerIn" then
        local player = Entities.GetPlayer()
        local x, _, z
        if player then x, _, z = player:GetPosition() end
        if not x then
            state.lastResult = "No player."
            return
        end
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetDangerIn", SpellGeometry.GetDangerIn, x, z)
        state.lastResult = not ok and App.FormatResult(result) or result and string.format("Danger in %.1f s.", result) or "No danger here."
        return
    elseif action == "nextPush" then
        local called, seconds, x, _, z, thrownOut = app:CheckedCall("SpellGeometry", "SpellGeometry.GetNextPush", SpellGeometry.GetNextPush)
        state.lastResult = not called and App.FormatResult(seconds) or seconds
            and string.format("Pushed in %.1f s to %.1f, %.1f%s.", seconds, x, z, thrownOut and ", out of the arena" or "") or "No push."
        return
    elseif action == "gazes" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetGazes", SpellGeometry.GetGazes)
        state.lastResult = not ok and App.FormatResult(result) or (result and #result or 0) .. " gazes"
        return
    elseif action == "lastingAreas" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetLastingAreas", SpellGeometry.GetLastingAreas)
        state.lastResult = ok and (#result .. " areas") or App.FormatResult(result)
        return
    elseif action == "ignoreNone" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetIgnoredActions", SpellGeometry.SetIgnoredActions, nil)
        state.lastResult = ok and ("Cleared: " .. tostring(result)) or App.FormatResult(result)
        return
    elseif action == "recordings" then
        local list = SpellGeometry.GetRecordings()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetRecordings", SpellGeometry.GetRecordings)
        local replay = SpellGeometry.GetReplay()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetReplay", SpellGeometry.GetReplay)
        local newest = list[1]
        state.lastResult = string.format("%d recordings%s; replay %s", #list, newest and string.format(" (newest %s, %.0f s, %d areas, %d hits on you)", newest.Id, newest.Seconds, newest.Areas, newest.HitsOnPlayer) or "",
            replay and string.format("%s at %.1f of %.0f s, %d hits", replay.State, replay.Time, replay.Seconds, replay.Hits) or "none")
        return
    elseif action == "stopReplay" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.StopReplay", SpellGeometry.StopReplay)
        state.lastResult = ok and "Stopped." or App.FormatResult(result)
        return
    elseif action == "mechanics" then
        local rows = SpellGeometry.GetMechanics()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetMechanics", SpellGeometry.GetMechanics, { Key = "object" })
        local counts, kinds = {}, {}
        for _, mechanic in ipairs(rows) do
            if not counts[mechanic.Kind] then
                kinds[#kinds + 1] = mechanic.Kind
            end
            counts[mechanic.Kind] = (counts[mechanic.Kind] or 0) + 1
        end
        table.sort(kinds)
        for index, kind in ipairs(kinds) do
            kinds[index] = kind .. " " .. counts[kind]
        end
        state.lastResult = #rows .. " mechanics" .. (#kinds > 0 and ": " .. table.concat(kinds, ", ") or "")
        return
    elseif action == "mechanicOverride" then
        -- An ID no marker has, so no correction of the user's is touched; never ClearMechanicOverrides.
        local probe = 4000000
        local _, set, reason = app:CheckedCall("SpellGeometry", "SpellGeometry.SetMechanicOverride", SpellGeometry.SetMechanicOverride, "lockon", probe, { Kind = "stack" })
        local shown = "not listed"
        local rows = SpellGeometry.GetMechanics({ Key = "lockon" })
        for index = 1, #rows do
            if rows[index].Id == probe then
                shown = tostring(rows[index].Kind) .. " from " .. tostring(rows[index].Origin)
            end
        end
        SpellGeometry.SetMechanicOverride("lockon", probe, nil)
        state.lastResult = set and ("Lock-on " .. probe .. " read " .. shown .. "; removed again.") or tostring(reason)
        return
    elseif action == "mechanicRows" then
        -- A shipped row (Soulweave, a placed donut).
        local _, rows = app:CheckedCall("SpellGeometry", "SpellGeometry.GetMechanicRows", SpellGeometry.GetMechanicRows, "action", 40642)
        state.lastResult = rows and tostring(rows) or "Action 40642 has no row."
        return
    elseif action == "markerAudit" then
        local ids = SpellGeometry.GetMarkerAuditIds()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetMarkerAuditIds", SpellGeometry.GetMarkerAuditIds)
        local parts = {}
        for index = 1, math.min(#ids, 6) do
            local marker = SpellGeometry.GetMarkerAudit(ids[index])
            parts[#parts + 1] = string.format("%d %s (%d seen)", ids[index], marker and marker.Mechanic and marker.Mechanic.Kind or "-", marker and marker.Markers or 0)
        end
        if ids[1] then
            app:CheckedCall("SpellGeometry", "SpellGeometry.GetMarkerAudit", SpellGeometry.GetMarkerAudit, ids[1])
        end
        state.lastResult = #ids == 0 and "No head marker seen yet." or (#ids .. " markers; newest: " .. table.concat(parts, ", "))
        return
    elseif action == "auditList" then
        local ids = SpellGeometry.GetAuditActions()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetAuditActions", SpellGeometry.GetAuditActions)
        local parts = {}
        for index = 1, math.min(#ids, 6) do
            local audit = SpellGeometry.GetAudit(ids[index])
            parts[#parts + 1] = string.format("%d %s%s (%d uses)", ids[index], audit and audit.Verdict or "?", audit and audit.Kind and (", " .. audit.Kind) or "", audit and audit.Uses or 0)
        end
        if ids[1] then
            app:CheckedCall("SpellGeometry", "SpellGeometry.GetAudit", SpellGeometry.GetAudit, ids[1])
        end
        state.lastResult = #ids == 0 and "No enemy action seen yet." or (#ids .. " actions; newest: " .. table.concat(parts, ", "))
        return
    elseif action == "gridDodge" then
        local dodge, castBudget, toX, _, toZ, safe, hitSeconds, hitWeight, blocked, why, urgent = SpellGeometry.GetDangerDodge()
        app:CheckedCall("SpellGeometry", "SpellGeometry.GetDangerDodge", SpellGeometry.GetDangerDodge)
        state.lastResult = string.format("%s%s, cast budget %s, urgent %s, place %s, safe %s, hit %.2f s (weight %.2f), blocked %s", tostring(dodge), why and (" (" .. why .. ")") or "",
            castBudget and string.format("%.2f s", castBudget) or "-", tostring(urgent), toX and string.format("%.1f, %.1f", toX, toZ) or "-", tostring(safe), hitSeconds or 0, hitWeight or 0, tostring(blocked))
        return
    elseif action == "clearGrid" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.ClearDangerGrid", SpellGeometry.ClearDangerGrid)
        state.lastResult = ok and "Cleared." or App.FormatResult(result)
        return
    elseif action == "removeArea" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.RemoveScriptedArea", SpellGeometry.RemoveScriptedArea, "explorer.soak")
    elseif action == "clearAreas" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.ClearScriptedAreas", SpellGeometry.ClearScriptedAreas)
        state.lastResult = ok and "Cleared." or App.FormatResult(result)
        return
    elseif action == "toggleDrawing" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetDrawingEnabled", SpellGeometry.SetDrawingEnabled, state.drawingHidden)
        if ok then
            state.drawingHidden = not state.drawingHidden
            result = app:ReturnsResult("SpellGeometry", action, result)
            result.note = state.drawingHidden and "Hidden in API-Explorer's layer." or "No longer hidden."
        end
    elseif action == "resetOptions" then
        state.drawingHidden = false
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.ResetOptions", SpellGeometry.ResetOptions)
        state.lastResult = ok and "Layer removed." or App.FormatResult(result)
        return
    else
        return
    end
    if not ok then
        state.lastResult = App.FormatResult(result)
    elseif type(result) == "table" then
        state.lastResult = result
    else
        state.lastResult = app:ReturnsResult("SpellGeometry", action, result)
    end
end

function SpellGeometryApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.monitor = { action = "monitor", stateKey = "monitoring" }
group.inputs = {
    actionGeometry = { { key = "actionId", label = "actionId", type = "int", tooltip = "Action row ID" } },
    omenGeometry = { { key = "omenId", label = "omenId", type = "int", tooltip = "Omen row ID" } },
}

group.create = SpellGeometryApiExplorer.Create
group.apply = SpellGeometryApiExplorer.Apply
group.refresh = SpellGeometryApiExplorer.Refresh
group.execute = SpellGeometryApiExplorer.Execute
group.dispose = SpellGeometryApiExplorer.Dispose
end
