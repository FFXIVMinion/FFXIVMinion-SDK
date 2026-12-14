-- SpellGeometry, ActionEffects, Timeline, Reactions and Cactbot recipes, for the
-- Recipes sections and the generated api-examples files. Scripted areas, drawing
-- layers and subscriptions are functions you call; the safe examples create
-- timelines and engines that subscribe to nothing and stop again.
do
ApiExplorerRegistry.AddRecipes("SpellGeometry", [[
SpellGeometry reads the telegraphs around you, refreshed once per update: omens (the game's ground
markers), enemy casts, danger areas (observed, predicted from casts and scripted by addons) and
tethers. Handles are valid for the update they were read in. An addon can add its own scripted
areas and hide parts of the native drawing for as long as it runs; the user's saved settings never
change.]], {
    {
        id = "ReadTelegraphs",
        title = "Read the telegraphs around you",
        summary = "Omens, casts, danger areas (and whether you stand in one) and tethers in this update.",
        uses = { "SpellGeometry.IterateOmens", "SpellGeometry.IterateCasts", "SpellGeometry.IterateDangerAreas",
            "SpellGeometry.IterateTethers", "SpellGeometry.ContainsXZ", "Api.SpellGeometry.Omen:GetPosition",
            "Api.SpellGeometry.Omen:GetAxis", "Api.SpellGeometry.Omen:GetCastTargetPosition", "Api.SpellGeometry.Cast:GetTargetPosition",
            "Api.SpellGeometry.DangerArea:ContainsXZ", "Api.SpellGeometry.Tether:GetSourcePosition",
            "Api.SpellGeometry.Tether:GetTargetPosition" },
        safe = true,
        needs = "character",
        expect = "^Telegraphs: %d+ omens, %d+ casts, %d+ danger areas",
        example = [[
local px, _, pz = Entities.GetPlayer():GetPosition()
local lines = {}
local omens, casts, areas, onMe, nearMe, tethers = 0, 0, 0, 0, 0, 0
for _, omen in SpellGeometry.IterateOmens() do
    omens = omens + 1
    local x, _, z = omen:GetPosition()
    local axisX, _, axisZ = omen:GetAxis(3)
    local targetX, _, targetZ = omen:GetCastTargetPosition()
    lines[#lines + 1] = string.format("omen %s of action %s at %.1f, %.1f (Z axis %.2f, %.2f), aimed at %s",
        tostring(omen.OmenId), tostring(omen.ActionId), x or 0, z or 0, axisX or 0, axisZ or 0,
        targetX and string.format("%.1f, %.1f", targetX, targetZ) or "nothing")
end
for _, cast in SpellGeometry.IterateCasts() do
    casts = casts + 1
    local targetX, _, targetZ = cast:GetTargetPosition()
    lines[#lines + 1] = string.format("cast %s by %s, %.1f s left, at %s", tostring(cast.ActionId),
        tostring(cast.CasterId), cast.CastRemainingSeconds or 0,
        targetX and string.format("%.1f, %.1f", targetX, targetZ) or "a target")
end
for _, area in SpellGeometry.IterateDangerAreas() do
    areas = areas + 1
    if area:ContainsXZ(px, pz) then
        onMe = onMe + 1
    elseif SpellGeometry.ContainsXZ(area, px, pz, 3) then -- within 3 yalms of its edge
        nearMe = nearMe + 1
    end
end
for _, tether in SpellGeometry.IterateTethers() do
    tethers = tethers + 1
    local sx, _, sz = tether:GetSourcePosition()
    local tx, _, tz = tether:GetTargetPosition()
    if sx and tx then
        lines[#lines + 1] = string.format("tether %s, %.1f yalms long", tostring(tether.TetherId),
            math.sqrt((tx - sx) ^ 2 + (tz - sz) ^ 2))
    end
end
log(string.format("Telegraphs: %d omens, %d casts, %d danger areas (%d on you, %d within 3 yalms), %d tethers%s",
    omens, casts, areas, onMe, nearMe, tethers, #lines > 0 and ("; " .. table.concat(lines, "; ")) or ""))]],
    },
    {
        id = "ActionShape",
        title = "Read an action's area shape",
        summary = "The cast type, range, width and omen of Holy III from the game data.",
        uses = { "SpellGeometry.GetActionGeometry", "SpellGeometry.GetOmenGeometry" },
        safe = true,
        expect = "^Holy III: cast type %d+, range %d",
        example = [[
local HOLY_III = 25860 -- Action row
local action = SpellGeometry.GetActionGeometry(HOLY_III)
local omen = action and action.omenId ~= 0 and SpellGeometry.GetOmenGeometry(action.omenId)
log(string.format("Holy III: cast type %s, range %s, width %s, target area %s, omen %s", tostring(action and action.castType),
    tostring(action and action.effectRange), tostring(action and action.width), tostring(action and action.isTargetArea),
    omen and (omen.omenId .. " " .. omen.path) or "none"))]],
    },
    {
        id = "ScriptedArea",
        title = "Mark your own danger area",
        summary = "Functions that mark a circle around an entity as danger for some seconds, check a point against it and remove it.",
        uses = { "SpellGeometry.SetScriptedArea", "SpellGeometry.ContainsXZ", "SpellGeometry.RemoveScriptedArea",
            "SpellGeometry.ClearScriptedAreas" },
        example = [[
local area = nil
-- The area joins SpellGeometry.IterateDangerAreas (and the dodging) and is drawn
-- like the game's; it ends after seconds, on a zone change or when the addon unloads.
local function MarkAround(entity, radius, seconds)
    local x, y, z = entity:GetPosition()
    area = { Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = radius, Label = "Keep away" }
    return SpellGeometry.SetScriptedArea("keepAway", area, 0, seconds)
end

local function IsInMarked(x, z)
    return area ~= nil and SpellGeometry.ContainsXZ(area, x, z)
end

local function Unmark(all)
    area = nil
    if all then
        SpellGeometry.ClearScriptedAreas() -- every area of this addon
        return true
    end
    return SpellGeometry.RemoveScriptedArea("keepAway")
end]],
    },
    {
        id = "QuietDrawing",
        title = "Hide parts of the telegraph drawing",
        summary = "Functions that thin out or hide the native drawing while your addon runs, and hand it back.",
        uses = { "SpellGeometry.GetOptions", "SpellGeometry.SetOptions", "SpellGeometry.SetPredictionEnabled",
            "SpellGeometry.SetDrawingEnabled", "SpellGeometry.ResetOptions" },
        example = [[
-- Your layer can only hide: it never shows what the user turned off.
local function DrawLess()
    local options = SpellGeometry.GetOptions() -- the user's settings with every addon's layer
    SpellGeometry.SetPredictionEnabled(false) -- only areas the game shows
    return SpellGeometry.SetOptions({ drawLabels = false, drawDistance = math.min(options.drawDistance, 30) })
end

local function HideAll(hidden)
    return SpellGeometry.SetDrawingEnabled(not hidden)
end

local function DrawAsTheUserWants()
    SpellGeometry.ResetOptions() -- also happens when the addon unloads
end]],
    },
})

ApiExplorerRegistry.AddRecipes("ActionEffects", [[
ActionEffects reads what already hit a character on the server but does not show yet: the effects
of actions whose animation has not landed (damage, heals, statuses). Add them to the HP you read to
know the HP a moment ahead. Its EffectType and HotDotTickType tables name the values of
Event.Combat.]], {
    {
        id = "PendingOnYou",
        title = "Estimate your HP after pending hits",
        summary = "The effects still on their way to you and the HP they leave.",
        uses = { "ActionEffects.GetPendingCount", "ActionEffects.IteratePending" },
        safe = true,
        needs = "character",
        expect = "^Pending on you: %d+ effects",
        example = [[
local player = Entities.GetPlayer()
local Type = ActionEffects.EffectType
local damage, healing, statuses = 0, 0, 0
for _, _, _, value, _, effectType, _, _, appliesToSource in ActionEffects.IteratePending(player) do
    if not appliesToSource then
        if effectType == Type.Damage or effectType == Type.BlockedDamage or effectType == Type.ParriedDamage then
            damage = damage + value
        elseif effectType == Type.Heal then
            healing = healing + value
        elseif effectType == Type.ApplyStatusTarget then
            statuses = statuses + 1 -- value is the Status row
        end
    end
end
local hp = math.max(0, math.min((player.Hp or 0) - damage + healing, player.MaxHp or 0))
log(string.format("Pending on you: %d effects, %d damage, %d healing, %d statuses; HP %d now, about %d after them",
    ActionEffects.GetPendingCount(player) or 0, damage, healing, statuses, player.Hp or 0, hp))]],
    },
})

ApiExplorerRegistry.AddRecipes("Timeline", [[
Timeline runs an encounter script: entries at seconds after the pull, each with an optional alert
and scripted area shown ahead of time, and syncs that jump the clock when a cast, a marker, a status
or a line of text is seen. Subscribe its `GetSubscriptions` pairs with `Event.On` and call
`Update` from your OnUpdate, so its alerts and areas belong to your addon.]], {
    {
        id = "TimelineSync",
        title = "Run a timeline and sync it",
        summary = "A manual timeline that a line of text jumps to its second phase, with the entries reached and those ahead.",
        uses = { "Timeline.Validate", "Timeline.Create", "Api.Timeline.Instance:OnEntry", "Api.Timeline.Instance:OnSync",
            "Api.Timeline.Instance:Start", "Api.Timeline.Instance:Feed", "Api.Timeline.Instance:Update",
            "Api.Timeline.Instance:IterateUpcoming", "Api.Timeline.Instance:GetUpcoming", "Api.Timeline.Instance:GetTime",
            "Api.Timeline.Instance:IsRunning", "Api.Timeline.Instance:GetEntries", "Api.Timeline.Instance:Stop",
            "Api.Timeline.Instance:Reset" },
        safe = true,
        needs = "character",
        expect = "^Timeline at %d+ s, running true: reached .*; synced Phase two by Text",
        example = [[
local definition = {
    name = "example", start = "manual",
    entries = {
        { time = 5, name = "Opener" },
        { time = 20, name = "Phase two", sync = { event = "Text", text = "phase two", window = 30 } },
        { time = 30, name = "Enrage" },
    },
}
local valid, problems = Timeline.Validate(definition)
assert(valid, problems and problems[1])
local timeline = Timeline.Create(definition)
local reached, synced = {}, {}
timeline:OnEntry(function(entry) reached[#reached + 1] = entry.name end)
timeline:OnSync(function(entry, _, eventName) synced[#synced + 1] = entry.name .. " by " .. eventName end)
timeline:Start(0)
timeline:Feed("Text", "The boss begins phase two!") -- what its Event.Chat subscription would pass
timeline:Update()
local ahead = {}
for _, entry, remaining in timeline:IterateUpcoming(60) do
    ahead[#ahead + 1] = string.format("%s in %.0f s", entry.name, remaining)
end
log(string.format("Timeline at %.0f s, running %s: reached %s; synced %s; ahead %s (%d of %d entries)", timeline:GetTime() or -1,
    tostring(timeline:IsRunning()), table.concat(reached, ", "), table.concat(synced, ", "), table.concat(ahead, ", "),
    #timeline:GetUpcoming(60), #timeline:GetEntries()))
timeline:Stop()
timeline:Reset()]],
    },
    {
        id = "EncounterScript",
        title = "Run an encounter timeline with reactions",
        summary = "Functions that start a timeline with a reaction engine on its entries, advance both every update and stop them.",
        uses = { "Reactions.Create", "Api.Reactions.Engine:AttachTimeline", "Api.Timeline.Instance:GetSubscriptions",
            "Api.Reactions.Engine:GetSubscriptions", "Event.On", "Api.Timeline.Instance:Update", "Api.Reactions.Engine:Update",
            "Event.Off", "Api.Reactions.Engine:Reset", "Api.Timeline.Instance:Reset" },
        example = [[
local running = nil

-- timeline: from Timeline.Create, for example a cactbot timeline (see Cactbot).
local function StartEncounter(timeline)
    local engine = Reactions.Create({
        name = "encounter",
        reactions = {
            { id = "buster", on = "Timeline", alert = "Tank buster",
              when = function(context) return context.entry:find("Buster", 1, true) ~= nil end },
        },
    })
    engine:AttachTimeline(timeline)
    local handles = {}
    for _, list in ipairs({ timeline:GetSubscriptions(), engine:GetSubscriptions() }) do
        for _, pair in ipairs(list) do
            handles[#handles + 1] = Event.On(pair[1], pair[2]) -- owned by your addon
        end
    end
    running = { timeline = timeline, engine = engine, handles = handles }
end

local function UpdateEncounter() -- from OnUpdate
    if running then
        running.timeline:Update()
        running.engine:Update()
    end
end

local function StopEncounter()
    if not running then
        return
    end
    for _, handle in ipairs(running.handles) do
        Event.Off(handle)
    end
    running.engine:Reset()
    running.timeline:Reset()
    running = nil
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Reactions", [[
Reactions runs rules of the form "on this event, when this matches, show an alert, mark an area or
run a function", with delays and cooldowns. `Reactions.Describe()` lists the event kinds and keys.
Like a timeline, an engine subscribes nothing itself: pass its `GetSubscriptions` pairs to
`Event.On` and call `Update` every update.]], {
    {
        id = "ReactionEngine",
        title = "React to statuses and timeline entries",
        summary = "An engine fed by hand: Regen on you and a timeline entry, with one reaction turned off.",
        uses = { "Reactions.Describe", "Reactions.Validate", "Reactions.Create", "Api.Reactions.Context:GetTarget",
            "Api.Reactions.Context:GetSource", "Api.Reactions.Engine:Handle", "Api.Reactions.Engine:AttachTimeline",
            "Api.Reactions.Engine:SetEnabled", "Api.Reactions.Engine:GetStats", "Api.Reactions.Engine:GetReactions",
            "Api.Reactions.Engine:GetSubscriptions", "Api.Reactions.Engine:Reset" },
        safe = true,
        needs = "character",
        expect = "^Reactions: fired 2, failures 0, 2 reactions",
        example = [[
local REGEN = 158 -- Status row
local player = Entities.GetPlayer()
local seen = {}
local definition = {
    name = "example",
    reactions = {
        { id = "regen", on = "StatusGained", match = { statusId = REGEN, onPlayer = true },
          run = function(context)
              local target, source = context:GetTarget(), context:GetSource()
              seen[#seen + 1] = string.format("%s gained Regen from %s", target and target.Name or "?", source and source.Name or "nobody")
          end },
        { id = "phase", on = "Timeline", when = function(context) return context.entry == "Phase two" end,
          run = function(context) seen[#seen + 1] = "timeline reached " .. context.entry end },
    },
}
assert(Reactions.Validate(definition))
local engine = Reactions.Create(definition)
-- Arguments as Event.Entities.StatusGained passes them: targetId, statusId, param, sourceId.
engine:Handle("StatusGained", player.ObjectId, REGEN, 0, player.ObjectId)
engine:SetEnabled("regen", false)
engine:Handle("StatusGained", player.ObjectId, REGEN, 0, player.ObjectId) -- ignored now
local timeline = Timeline.Create({ start = "manual", entries = { { time = 0, name = "Phase two" } } })
engine:AttachTimeline(timeline)
timeline:Start(0)
timeline:Update()
local fired, failures = engine:GetStats()
local kinds = 0
for _ in pairs(Reactions.Describe().kinds) do
    kinds = kinds + 1
end
log(string.format("Reactions: fired %d, failures %d, %d reactions, %d subscriptions, %d event kinds; %s", fired, failures,
    #engine:GetReactions(), #engine:GetSubscriptions(), kinds, table.concat(seen, "; ")))
engine:Reset()
timeline:Reset()]],
    },
})

ApiExplorerRegistry.AddRecipes("Timeline", [[
Cactbot reads cactbot's public raid data, bundled with API-Lib: per territory a trigger file (casts
with their responses) and a timeline that `Cactbot.ParseTimeline` turns into a `Timeline.Create`
definition. Show `Cactbot.Attribution` wherever the data appears.]], {
    {
        id = "CactbotHere",
        title = "Find cactbot data for this zone",
        summary = "Whether the data is there, the timelines it lists, and this territory's triggers and timeline.",
        uses = { "Cactbot.GetStatus", "Cactbot.RequestEncounter", "Cactbot.ListTimelines" },
        safe = true,
        needs = "character",
        expect = "^Cactbot: available %a+, %d+ timelines; territory %d+: %a+",
        example = [[
local status = Cactbot.GetStatus()
local territoryId = World.GetContext().TerritoryTypeId
local state, encounter = Cactbot.RequestEncounter(territoryId) -- call again while "pending"
local here = tostring(encounter)
if state == "ready" then
    here = string.format("%s, %d triggers%s", tostring(encounter.zoneName), #encounter.triggers.triggers,
        encounter.timeline and ", a timeline" or "")
end
local timelines = Cactbot.ListTimelines()
log(string.format("Cactbot: available %s, %d timelines; territory %d: %s (%s); commit %s", tostring(status.available),
    timelines and #timelines or 0, territoryId, state, here, tostring(status.bundledCommit)))]],
    },
    {
        id = "CactbotParse",
        title = "Parse cactbot text",
        summary = "A timeline, a trigger file, zone IDs and a file listing parsed from sample text.",
        uses = { "Cactbot.ParseTimeline", "Timeline.Validate", "Cactbot.ParseTriggers", "Cactbot.ParseZoneIds",
            "Cactbot.ParseListing" },
        safe = true,
        expect = "^Cactbot parse: [1-9]%d* timeline entries",
        example = [[
local timelineText = [=[
0.0 "--sync--" InCombat { inGameCombat: "1" } window 0,1
10.0 "Raidwide" Ability { id: "8DF1", source: "Sample Boss" }
20.0 "Cleave" StartsUsing { id: "8DF2" } window 20,20 duration 3
]=]
local triggerText = [=[
const triggerSet = {
  id: 'Sample',
  zoneId: ZoneId.Sastasha,
  timelineFile: 'sample.txt',
  triggers: [
    { id: 'Sample Raidwide', type: 'StartsUsing', netRegex: { id: '8DF1', source: 'Sample Boss' }, response: Responses.aoe() },
  ],
};
]=]
local definition, notes = Cactbot.ParseTimeline(timelineText, "sample")
local valid = Timeline.Validate(definition)
local triggers = Cactbot.ParseTriggers(triggerText)
local first = triggers.triggers[1]
local zones = Cactbot.ParseZoneIds("const data = { 'Sastasha': 1036, 'TheTamTaraDeepcroft': 1037 };")
local listing = Cactbot.ParseListing('{"tree":[{"path":"ui/raidboss/data/02-arr/dungeon/sastasha.txt"},'
    .. '{"path":"ui/raidboss/data/02-arr/dungeon/sastasha.ts"}],"truncated":false}')
log(string.format("Cactbot parse: %d timeline entries (valid %s, %d notes), %d triggers (%s: %s, intent %s), zone %s, "
    .. "Sastasha %s, %d timeline and %d trigger files", #definition.entries, tostring(valid), #notes, #triggers.triggers,
    first and first.id or "none", first and tostring(first.response) or "-", first and tostring(Cactbot.ResponseIntents[first.response or ""]) or "-",
    tostring(triggers.zoneNames[1]), tostring(zones.Sastasha), #listing.timelines, #listing.triggers))]],
    },
    {
        id = "CactbotTimeline",
        title = "Load a cactbot timeline for this zone",
        summary = "A function to call every update until it returns this territory's timeline or the reason there is none.",
        uses = { "Cactbot.ListTimelines", "Cactbot.RequestTimeline", "Timeline.Create" },
        example = [[
-- Returns nil while loading, then the timeline, or nil and a reason.
local function LoadZoneTimeline(territoryId)
    local timelines, status = Cactbot.ListTimelines()
    if not timelines then
        return nil, status ~= "pending" and status or nil
    end
    for _, listed in ipairs(timelines) do
        if listed.territoryId == territoryId then
            local state, definition = Cactbot.RequestTimeline(listed.path)
            if state == "pending" then
                return nil
            end
            if state ~= "ready" then
                return nil, tostring(definition)
            end
            return Timeline.Create(definition) -- start "combat" unless the file says otherwise
        end
    end
    return nil, "no cactbot timeline for this territory"
end]],
    },
}, "Cactbot")
end
