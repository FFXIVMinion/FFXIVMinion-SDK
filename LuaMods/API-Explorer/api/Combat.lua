-- Combat: API-Lib helpers for roles, positionals, ranges, danger areas, enemy
-- counts, time-to-kill, rotation state and party picks. Live values use you and
-- your target.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local roleNames = { [0] = "None", "Tank", "Melee", "Ranged", "Healer" }
-- Shared rows. Live values use your target, or you without one.
local jobInput = row("classJobId", "integer", "ClassJob row ID. Shown: your target's job, or yours without a target.")
local jobResult = row("result", "boolean", "True for that job.")
local function entityInput(name)
    return row(name, "Api.Entity|integer", "Entity or game object ID.")
end
local pointX = row("x", "number?", "World X of the point; nil uses your position.")
local pointZ = row("z", "number?", "World Z of the point.")
local areaInput = row("area", "Api.SpellGeometry.AreaInput|DangerArea",
    "An area table such as { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 5 } (see the AreaInput fields on the SpellGeometry page), or a danger area.")
local queryInput = row("query", "Api.EntityQuery?", "Which entities count: an Entities.CreateQuery() with conditions. Nil counts targetable living enemies.")
local countResult = row("count", "integer", "Entities whose hitbox touches the shape. Height (Y) is not checked.")

local group = {
    id = "Combat", icon = Icons.Shield or Icons.Bolt or Icons.Info,
    source = "FFXIVMinion.d.lua / Combat (API-Lib)",
    summary = "Roles, positionals, ranges, danger areas, enemy counts, time-to-kill, rotation state and party picks.",
    tabs = {
        { id = "roles", label = "Roles" },
        { id = "target", label = "Target" },
        { id = "areas", label = "Areas" },
        { id = "rotation", label = "Rotation" },
        { id = "party", label = "Party" },
    },
    members = {
        { tab = "roles", id = "Combat.GetRole", name = "GetRole", kind = "function", liveKey = "combat.role.GetRole",
            signature = "Combat.GetRole(classJobId: integer): integer", summary = "Combat.Role of a job.",
            parameters = { jobInput }, returns = { row("role", "integer", "Combat.Role value; None for an unknown job.") } },
        { tab = "roles", id = "Combat.IsTank", name = "IsTank", kind = "function", liveKey = "combat.role.IsTank",
            signature = "Combat.IsTank(classJobId: integer): boolean", summary = "The job is a tank.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.IsHealer", name = "IsHealer", kind = "function", liveKey = "combat.role.IsHealer",
            signature = "Combat.IsHealer(classJobId: integer): boolean", summary = "The job is a healer.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.IsDps", name = "IsDps", kind = "function", liveKey = "combat.role.IsDps",
            signature = "Combat.IsDps(classJobId: integer): boolean", summary = "The job is a melee or ranged DPS.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.IsMelee", name = "IsMelee", kind = "function", liveKey = "combat.role.IsMelee",
            signature = "Combat.IsMelee(classJobId: integer): boolean", summary = "The job is a melee DPS.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.IsPhysicalRanged", name = "IsPhysicalRanged", kind = "function", liveKey = "combat.role.IsPhysicalRanged",
            signature = "Combat.IsPhysicalRanged(classJobId: integer): boolean", summary = "Bard, machinist or dancer.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.IsCaster", name = "IsCaster", kind = "function", liveKey = "combat.role.IsCaster",
            signature = "Combat.IsCaster(classJobId: integer): boolean", summary = "A magical ranged DPS.",
            parameters = { jobInput }, returns = { jobResult } },
        { tab = "roles", id = "Combat.GetEntityRole", name = "GetEntityRole", kind = "function", liveKey = "combat.entityRole",
            signature = "Combat.GetEntityRole(entity: Api.Entity|integer): integer", summary = "Combat.Role of an entity's current job.",
            parameters = { entityInput("entity") },
            returns = { row("role", "integer", "Combat.Role value; None for an unknown entity or job.") } },
        { tab = "roles", id = "Combat.Role", name = "Role", kind = "read-only table", staticData = true,
            signature = "Combat.Role", summary = "None 0, Tank 1, Melee 2, Ranged 3, Healer 4." },

        { tab = "target", id = "Combat.GetPositional", name = "GetPositional", kind = "function", liveKey = "combat.positional",
            signature = "Combat.GetPositional(target, x?, z?): string?", summary = "Which side of the target a point is on, for positional actions.",
            parameters = { entityInput("target"), pointX, pointZ },
            returns = { row("side", "string?", "Front, Flank or Rear; nil when the target is missing.") } },
        { tab = "target", id = "Combat.GetFacingAngle", name = "GetFacingAngle", kind = "function", liveKey = "combat.facing",
            signature = "Combat.GetFacingAngle(target, x?, z?): number?", summary = "Angle between where the target faces and a point.",
            parameters = { entityInput("target"), pointX, pointZ },
            returns = { row("radians", "number?", "0 in front of the target, pi behind it.") } },
        { tab = "target", id = "Combat.IsInMeleeRange", name = "IsInMeleeRange", kind = "function", liveKey = "combat.melee",
            signature = "Combat.IsInMeleeRange(target, source?): boolean?", summary = "Within 3 yalms of the target's hitbox.",
            parameters = { entityInput("target"), row("source", "(Api.Entity|integer)?", "Entity or object ID; nil is you.") },
            returns = { row("inRange", "boolean?", "Nil when an entity is missing.") } },
        { tab = "target", id = "Combat.GetDistance2D", name = "GetDistance2D", kind = "function", liveKey = "combat.distance",
            signature = "Combat.GetDistance2D(first, second): number?", summary = "Horizontal distance between two entities' centers.",
            parameters = { entityInput("first"), entityInput("second") },
            returns = { row("distance", "number?", "Yalms; the order of the two does not matter.") } },
        { tab = "target", id = "Combat.GetHitboxDistance", name = "GetHitboxDistance", kind = "function", liveKey = "combat.hitbox",
            signature = "Combat.GetHitboxDistance(first, second): number?",
            summary = "Distance between two entities' hitbox edges, the distance action ranges use.",
            parameters = { entityInput("first"), entityInput("second") },
            returns = { row("distance", "number?", "Yalms, at least 0; the order of the two does not matter.") } },
        { tab = "target", id = "Combat.PredictPosition", name = "PredictPosition", kind = "function", liveKey = "combat.predict",
            signature = "Combat.PredictPosition(entity, seconds): number?, number?, number?", summary = "Where an entity will be, from its current velocity.",
            parameters = { entityInput("entity"), row("seconds", "number", "Seconds ahead.") },
            returns = { row("x", "number?", "World X."), row("y", "number?", "World Y."), row("z", "number?", "World Z.") } },
        { tab = "target", id = "Combat.CreateTimeToKill", name = "CreateTimeToKill", kind = "function", liveKey = "combat.ttk",
            signature = "Combat.CreateTimeToKill(options?): Api.Combat.TimeToKill", summary = "Estimates how long enemies live, from their HP loss.",
            parameters = { row("options", "table?", "window: seconds of HP history (15); minimumSeconds: samples needed (2); query: which entities (enemies).") },
            returns = { row("tracker", "Api.Combat.TimeToKill", "Call tracker:Update() every update and tracker:Get(entity) for seconds left.") } },

        { tab = "areas", id = "Combat.GetDangerAt", name = "GetDangerAt", kind = "function", liveKey = "combat.danger",
            signature = "Combat.GetDangerAt(options?): Api.SpellGeometry.DangerArea?", summary = "The danger area at a point.",
            parameters = { row("options", "table?", "x, z: the point (you); padding: yalms around it (0); horizon: skip areas starting later than this many seconds.") },
            returns = { row("area", "Api.SpellGeometry.DangerArea?", "The first area containing the point, or nil.") } },
        { tab = "areas", id = "Combat.FindSafePosition", name = "FindSafePosition", kind = "function", liveKey = "combat.safe",
            signature = "Combat.FindSafePosition(options?): number?, number?, number?", summary = "Nearest point outside every danger area. Walls and the navmesh are not checked.",
            parameters = { row("options", "table?", "x, z: start (you); padding 0.5; horizon 5 s; maxDistance 15; step 1.5; directions 16.") },
            returns = { row("x", "number?", "World X; nil when none is in reach."), row("z", "number?", "World Z."),
                row("distance", "number?", "Yalms from the start.") } },
        { tab = "areas", id = "Combat.FindReachableSafePosition", name = "FindReachableSafePosition", kind = "function",
            signature = "Combat.FindReachableSafePosition(query, options?): number?, number|string, number?, number?, number?",
            summary = "A safe point you can walk to before the area over you goes off, checked on the navmesh. Call again while the reason is planning.",
            parameters = { row("query", "Api.Navigation.Query", "A query the caller owns; it must not follow or be used elsewhere."),
                row("options", "table?", "padding 0.5; horizon 5 s; maxDistance 15; step 1.5; directions 16; speed 6; keepNear { x, z, range }; maxChecks 8; areas.") },
            returns = { row("x", "number?", "World X; nil when no point is reachable in time."),
                row("y", "number|string", "World Y, or the reason: noPlayer, busy, planning, noSafeSpot (no safe point within maxDistance) or tooFar (none walkable in time)."),
                row("z", "number?", "World Z."), row("distance", "number?", "Walk distance in yalms."),
                row("seconds", "number?", "Time left after arriving.") } },
        { tab = "areas", id = "Combat.IsInArea", name = "IsInArea", kind = "function", liveKey = "combat.inArea",
            signature = "Combat.IsInArea(area, x, z, padding?): boolean", summary = "Whether a point lies inside an area.",
            parameters = { areaInput, pointX, pointZ, row("padding", "number?", "Yalms added around the area; default 0.") },
            returns = { row("inside", "boolean", "The point is inside.") } },
        { tab = "areas", id = "Combat.CountInCircle", name = "CountInCircle", kind = "function", liveKey = "combat.count",
            signature = "Combat.CountInCircle(x, z, radius, query?): integer", summary = "Counts entities touching a circle, such as a point-blank AoE.",
            parameters = { row("x", "number", "World X of the center."), row("z", "number", "World Z of the center."),
                row("radius", "number", "Yalms."), queryInput },
            returns = { countResult } },
        { tab = "areas", id = "Combat.CountInCone", name = "CountInCone", kind = "function", liveKey = "combat.cone",
            signature = "Combat.CountInCone(x, z, heading, halfAngle, radius, query?): integer", summary = "Counts entities touching a cone, such as a frontal cleave.",
            parameters = { row("x", "number", "World X of the tip."), row("z", "number", "World Z of the tip."),
                row("heading", "number", "Direction in radians, like an entity's Rotation."),
                row("halfAngle", "number", "Half the opening in radians; math.pi / 4 is a 90 degree cone."),
                row("radius", "number", "Length in yalms."), queryInput },
            returns = { countResult } },
        { tab = "areas", id = "Combat.CountInRect", name = "CountInRect", kind = "function", liveKey = "combat.rect",
            signature = "Combat.CountInRect(x, z, heading, length, halfWidth, query?): integer", summary = "Counts entities touching a rectangle, such as a line AoE.",
            parameters = { row("x", "number", "World X of the start."), row("z", "number", "World Z of the start."),
                row("heading", "number", "Direction in radians, like an entity's Rotation."),
                row("length", "number", "Yalms."), row("halfWidth", "number", "Half the width in yalms."), queryInput },
            returns = { countResult } },
        { tab = "areas", id = "Combat.CountInArea", name = "CountInArea", kind = "function", liveKey = "combat.areaCount",
            signature = "Combat.CountInArea(area, query?): integer", summary = "Counts entities touching an area of any shape.",
            parameters = { areaInput, queryInput }, returns = { countResult } },

        { tab = "rotation", id = "Combat.GetGcdRemaining", name = "GetGcdRemaining", kind = "function", liveKey = "combat.gcd",
            signature = "Combat.GetGcdRemaining(): number?, number?", summary = "Time until the global cooldown is ready.",
            returns = { row("remaining", "number?", "Seconds; 0 when ready, nil when unavailable."), row("total", "number?", "Length of the running GCD in seconds.") } },
        { tab = "rotation", id = "Combat.GetEffectiveAnimationLock", name = "GetEffectiveAnimationLock", kind = "function", liveKey = "combat.lock",
            signature = "Combat.GetEffectiveAnimationLock(): number", summary = "Time before any action can be used: animation lock plus the rest of the cast.",
            returns = { row("seconds", "number", "Seconds.") } },
        { tab = "rotation", id = "Combat.GetWeaveSlots", name = "GetWeaveSlots", kind = "function", liveKey = "combat.weave",
            signature = "Combat.GetWeaveSlots(abilityLock?: number): integer", summary = "oGCDs that fit before the next GCD without delaying it.",
            parameters = { row("abilityLock", "number?", "Seconds one oGCD takes; default 0.6.") }, returns = { row("slots", "integer", "Number of oGCDs.") } },
        { tab = "rotation", id = "Combat.IsInQueueWindow", name = "IsInQueueWindow", kind = "function", liveKey = "combat.queue",
            signature = "Combat.IsInQueueWindow(window?: number): boolean", summary = "The GCD ends soon enough that a GCD request is queued.",
            parameters = { row("window", "number?", "Seconds; default 0.5, the game's queue window.") }, returns = { row("inWindow", "boolean", "A GCD request now is queued.") } },
        { tab = "rotation", id = "Combat.IsGcdAction", name = "IsGcdAction", kind = "function",
            signature = "Combat.IsGcdAction(action: Api.JobKitAction): boolean", summary = "The action uses the global cooldown (recast group 58).",
            parameters = { row("action", "Api.JobKitAction", "An action from Actions.GetJobKit.") }, returns = { row("isGcd", "boolean", "Global cooldown action.") } },
        { tab = "rotation", id = "Combat.ToRecastIndex", name = "ToRecastIndex", kind = "function",
            signature = "Combat.ToRecastIndex(sheetGroup: integer): integer", summary = "A job kit cooldown group as the index Actions.GetCooldownGroupDetail takes.",
            parameters = { row("sheetGroup", "integer", "cooldownGroup of a job kit action (GCD 58).") }, returns = { row("recastIndex", "integer", "sheetGroup minus 1 (GCD 57).") } },
        { tab = "rotation", id = "Combat.GetOwnStatus", name = "GetOwnStatus", kind = "function", liveKey = "combat.own",
            signature = "Combat.GetOwnStatus(entity, statusId): number?, integer?", summary = "A status you applied to an entity, such as your DoT.",
            parameters = { entityInput("entity"), row("statusId", "integer", "Status row ID.") },
            returns = { row("remainingSeconds", "number?", "Nil when you did not apply it."), row("parameter", "integer?", "Stacks or other parameter.") } },
        { tab = "rotation", id = "Combat.CountActionTargets", name = "CountActionTargets", kind = "function",
            signature = "Combat.CountActionTargets(action, target?, options?): integer", summary = "Enemies an action would hit if used now, from its shape.",
            parameters = { row("action", "Api.JobKitAction", "An action from Actions.GetJobKit."),
                row("target", "(Api.Entity|integer)?", "Entity or object ID the action is aimed at."),
                row("options", "table?", "halfAngle and halfWidth for shapes the sheet does not size; query: which entities count.") },
            returns = { countResult } },
        { tab = "rotation", id = "Combat.CreatePullClock", name = "CreatePullClock", kind = "function", liveKey = "combat.pull",
            signature = "Combat.CreatePullClock(options?): Api.Combat.PullClock", summary = "Tracks pulls: start, length and wipes.",
            parameters = { row("options", "table?", "endDelay: seconds out of combat before a pull ends (1.5).") },
            returns = { row("clock", "Api.Combat.PullClock", "Call clock:Update() every update; GetElapsed and GetLastPull read it.") } },
        { tab = "rotation", id = "Combat.CreateInFlightTracker", name = "CreateInFlightTracker", kind = "function",
            signature = "Combat.CreateInFlightTracker(options?): Api.Combat.InFlightTracker", summary = "Remembers actions sent but not landed yet, so a buff or DoT is not sent twice.",
            parameters = { row("options", "table?", "timeout: seconds an entry is kept (1.5).") },
            returns = { row("tracker", "Api.Combat.InFlightTracker", "Sent after Actions.Use, Confirm from Event.Combat, IsInFlight to check.") } },
        { tab = "rotation", id = "Combat.FindStatuses", name = "FindStatuses", kind = "function",
            signature = "Combat.FindStatuses(text: string|integer, limit?: integer): table[]",
            summary = "Statuses whose name contains the text, or the status with that ID; for editors and pickers.",
            parameters = { row("text", "string|integer", "Part of the name, or an ID."), row("limit", "integer?", "Default 20.") },
            returns = { row("statuses", "{ id, name, icon }[]", "New list in row order; empty for empty text.") },
            failure = "Raises when Data.bin is unavailable.", action = "findStatuses" },
        { tab = "rotation", id = "Combat.FindAggressor", name = "FindAggressor", kind = "function",
            signature = "Combat.FindAggressor(x: number, z: number, level: integer, margin?: number): Api.Entity?, number?",
            summary = "The nearest idle aggressive enemy that could notice a character of that level at a spot (12 yalms plus hitbox, not 10 levels below; estimates).",
            parameters = { row("x", "number", "World X."), row("z", "number", "World Z."), row("level", "integer", "The current job's level."), row("margin", "number?", "Extra yalms; default 0.") },
            returns = { row("enemy", "Api.Entity?", "Nil when none."), row("distance", "number?", "2D yalms to its center.") },
            action = "findAggressor", sideEffect = "Checks your position at your level." },
        { tab = "rotation", id = "Combat.IsBoss", name = "IsBoss", kind = "function", liveKey = "combat.boss",
            signature = "Combat.IsBoss(entity, ratio?): boolean?", summary = "Guesses a boss: an enemy with far more HP than you.",
            parameters = { entityInput("entity"), row("ratio", "number?", "Its max HP over yours; default 15.") },
            returns = { row("boss", "boolean?", "Nil while HP values are unavailable.") } },

        { tab = "party", id = "Combat.GetLowestHpMember", name = "GetLowestHpMember", kind = "function", liveKey = "combat.lowest",
            signature = "Combat.GetLowestHpMember(options?): Api.Entity?, number?", summary = "The living party member with the lowest HP, or you alone. Duty Support and Trust allies count as members.",
            parameters = { row("options", "table?", "maxDistance: yalms from you; belowPercent: only members below this HP percent; "
                .. "afterPending: HP after the damage and heals already on their way; accept: a function that refuses members, "
                .. "such as one a heal cannot reach.") },
            returns = { row("member", "Api.Entity?", "Nil when nobody matches."), row("percent", "number?", "HP percent.") } },
        { tab = "party", id = "Combat.GetOwnPet", name = "GetOwnPet", kind = "function", liveKey = "combat.pet",
            signature = "Combat.GetOwnPet(): Api.Entity?",
            summary = "Your own pet: Carbuncle, a summoned primal or the fairy. Not the chocobo, minions or other players' pets.",
            returns = { row("pet", "Api.Entity?", "Nil without a pet.") } },
        { tab = "party", id = "Combat.CountMembersBelow", name = "CountMembersBelow", kind = "function", liveKey = "combat.below",
            signature = "Combat.CountMembersBelow(percent, maxDistance?, afterPending?): integer", summary = "Living party members below an HP percent.",
            parameters = { row("percent", "number", "HP percent, 0 to 100."), row("maxDistance", "number?", "Yalms from you."),
                row("afterPending", "boolean?", "HP after the damage and heals already on their way.") },
            returns = { row("count", "integer", "Members below it.") } },
        { tab = "party", id = "Combat.CountMembers", name = "CountMembers", kind = "function",
            signature = "Combat.CountMembers(accept, maxDistance?): integer", summary = "Living party members that a function accepts.",
            parameters = { row("accept", "function", "Called with each living member in reach; true counts it."), row("maxDistance", "number?", "Yalms from you.") },
            returns = { row("count", "integer", "Members it accepted.") } },
        { tab = "party", id = "Combat.GetMemberAtPosition", name = "GetMemberAtPosition", kind = "function",
            signature = "Combat.GetMemberAtPosition(position: string): Api.Entity?", summary = "The member at a raid position. Duty Support and Trust allies by job role, you first.",
            parameters = { row("position", "string", "MT, OT, H1, H2 or D1 to D4.") }, returns = { row("member", "Api.Entity?", "Nil when the position is empty.") },
            action = "memberAtPosition" },
        { tab = "party", id = "Combat.GetTankTarget", name = "GetTankTarget", kind = "function", liveKey = "combat.tankTarget",
            signature = "Combat.GetTankTarget(): Api.Entity?", summary = "The main tank's current target.",
            returns = { row("target", "Api.Entity?", "Nil without a main tank or target.") } },
        { tab = "party", id = "Combat.FindRaiseTarget", name = "FindRaiseTarget", kind = "function", liveKey = "combat.raise",
            signature = "Combat.FindRaiseTarget(maxDistance?, accept?): Api.Entity?", summary = "The nearest dead member nobody is raising yet.",
            parameters = { row("maxDistance", "number?", "Yalms from you."),
                row("accept", "function?", "accept(member): false leaves that member out, such as one the raise cannot reach.") },
            returns = { row("member", "Api.Entity?", "Nil when nobody needs a raise.") } },
        { tab = "party", id = "Combat.FindMemberWithRole", name = "FindMemberWithRole", kind = "function", liveKey = "combat.roleMember",
            signature = "Combat.FindMemberWithRole(role, maxDistance?): Api.Entity?", summary = "The nearest living member other than you with a job role. Shown: the nearest healer.",
            parameters = { row("role", "integer", "Combat.Role: Tank 1, Melee 2, Ranged 3 (physical ranged and casters), Healer 4."),
                row("maxDistance", "number?", "Yalms from you.") },
            returns = { row("member", "Api.Entity?", "Nil without such a member in reach.") } },
        { tab = "party", id = "Combat.FindCleanseTarget", name = "FindCleanseTarget", kind = "function", liveKey = "combat.cleanse",
            signature = "Combat.FindCleanseTarget(maxDistance?): Api.Entity?", summary = "The nearest living member, you included, with a status Esuna can remove.",
            parameters = { row("maxDistance", "number?", "Yalms from you.") }, returns = { row("member", "Api.Entity?", "Nil when nobody in reach has one.") } },
        { tab = "party", id = "Combat.GetHpAfterPending", name = "GetHpAfterPending", kind = "function", liveKey = "combat.pending",
            signature = "Combat.GetHpAfterPending(target): integer?, number?", summary = "An entity's HP once the damage and heals already on their way land.",
            parameters = { entityInput("target") },
            returns = { row("hp", "integer?", "HP after them."), row("percent", "number?", "HP percent after them.") } },
    },
}

-- Lua for the calls the Explorer does not run.
local examples = {
    ["Combat.CreateTimeToKill"] = [[
local ttk = Combat.CreateTimeToKill()
-- every update:
ttk:Update()
local seconds = ttk:Get(Target.Get())]],
    ["Combat.CreatePullClock"] = [[
local clock = Combat.CreatePullClock()
-- every update:
clock:Update()
local elapsed = clock:GetElapsed()]],
    ["Combat.CreateInFlightTracker"] = [[
local inFlight = Combat.CreateInFlightTracker()
local actionId = 7505 -- an action row ID
local target = Target.Get()
if target then
    -- after Actions.Use:
    inFlight:Sent(actionId, target.ObjectId)
    -- before sending it again:
    if not inFlight:IsInFlight(actionId, target.ObjectId) then
        -- send it
    end
end]],
    ["Combat.FindReachableSafePosition"] = [[
local navQuery = Navigation.CreateQuery()
-- every update while in danger:
local x, y, z = Combat.FindReachableSafePosition(
    navQuery, { horizon = 5 })
if x then
    -- walk to x, y, z
elseif y == "planning" then
    -- ask again next update
end]],
    ["Combat.IsGcdAction"] = [[
local job = Entities.GetPlayer().ClassJobId
for _, action in ipairs(Actions.GetJobKit(job)) do
    if Combat.IsGcdAction(action) then
        log(action.name)
    end
end]],
    ["Combat.ToRecastIndex"] = [[
local action = Actions.GetJobKitAction(7505)
if action then
    local index = Combat.ToRecastIndex(
        action.cooldownGroup)
end]],
    ["Combat.CountActionTargets"] = [[
local action = Actions.GetJobKitAction(7505)
if action then
    local hits = Combat.CountActionTargets(action,
        Target.Get())
end]],
    ["Combat.CountMembers"] = [[
local count = Combat.CountMembers(function(member)
    return member.HpPercent < 50
end, 30)]],
}
for _, member in ipairs(group.members) do
    member.example = examples[member.id]
end
ApiExplorerRegistry.Register(group)

local CombatApiExplorer = {}

-- Raid positions GetMemberAtPosition takes.
local positions = { "MT", "OT", "H1", "H2", "D1", "D2", "D3", "D4" }

function CombatApiExplorer.Create(app, state)
    state.statusText = "Regen"
    state.statusLimit = 20
    state.position = "MT"
    state.sectionStatus = {}
    state.ttk = Combat.CreateTimeToKill()
    state.pull = Combat.CreatePullClock()
end

function CombatApiExplorer.Apply(app, state, pending)
    if pending.statusText ~= nil then state.statusText = pending.statusText end
    if pending.statusLimit ~= nil then state.statusLimit = math.max(1, math.min(500, pending.statusLimit)) end
    if pending.position ~= nil then state.position = pending.position end
end

-- Defined before every helper that uses it: a local is visible only below it.
local function set(app, key, ok, value)
    app.live[key] = ok and value or App.FormatResult(value)
end

local function entityLabel(entity)
    return entity and (tostring(entity.Name) .. " (" .. tostring(entity.ObjectId) .. ")") or "None"
end

local function statusName(statusId)
    local status = GameData.GetCachedRow("Status", statusId)
    return status and status.Name and status.Name ~= "" and status.Name or nil
end

-- Rotation values for the Rotation tab.
local function refreshRotation(app, state, target)
    local gcdOk, remaining, total = app:CheckedCall("Combat", "Combat.GetGcdRemaining", Combat.GetGcdRemaining)
    set(app, "combat.gcd", gcdOk, gcdOk and (remaining and string.format("%.2f of %.2f s", remaining, total or 0) or "nil") or remaining)
    local lockOk, lock = app:CheckedCall("Combat", "Combat.GetEffectiveAnimationLock", Combat.GetEffectiveAnimationLock)
    set(app, "combat.lock", lockOk, lockOk and (lock and string.format("%.2f s", lock) or "nil") or lock)
    local weaveOk, slots = app:CheckedCall("Combat", "Combat.GetWeaveSlots", Combat.GetWeaveSlots)
    set(app, "combat.weave", weaveOk, tostring(slots))
    local queueOk, inWindow = app:CheckedCall("Combat", "Combat.IsInQueueWindow", Combat.IsInQueueWindow)
    set(app, "combat.queue", queueOk, App.Display(inWindow))
    if state.pull then
        local elapsed = state.pull:GetElapsed()
        local last, wiped = state.pull:GetLastPull()
        app.live["combat.pull"] = (elapsed and string.format("%.1f s", elapsed) or "Not in a pull")
            .. (last and string.format("; last %.0f s%s", last, wiped and ", wipe" or "") or "")
    else
        app.live["combat.pull"] = "Unavailable"
    end
    if target then
        local ownOk, own = app:CheckedCall("Combat", "Combat.GetOwnStatus", function()
            local parts = {}
            for _, statusId in target:IterateStatuses() do
                local seconds = statusId and Combat.GetOwnStatus(target, statusId)
                if seconds then
                    local name = statusName(statusId)
                    parts[#parts + 1] = string.format("%d%s %.0f s", statusId, name and (" (" .. name .. ")") or "", seconds)
                end
            end
            return #parts > 0 and table.concat(parts, ", ") or "None from you"
        end)
        set(app, "combat.own", ownOk, own)
        local bossOk, boss = app:CheckedCall("Combat", "Combat.IsBoss", Combat.IsBoss, target)
        set(app, "combat.boss", bossOk, App.Display(boss))
    else
        app.live["combat.own"] = "No target"
        app.live["combat.boss"] = "No target"
    end
end

-- Party values for the Party tab.
local function refreshParty(app, player)
    local lowestOk, lowest, percent = app:CheckedCall("Combat", "Combat.GetLowestHpMember", Combat.GetLowestHpMember)
    -- A failed call returns its error in place of the values; `set` shows it.
    set(app, "combat.lowest", lowestOk, lowestOk and (lowest and string.format("%s %.0f %%", entityLabel(lowest), percent) or "None") or lowest)
    local petOk, pet = app:CheckedCall("Combat", "Combat.GetOwnPet", Combat.GetOwnPet)
    set(app, "combat.pet", petOk, entityLabel(pet))
    local belowOk, below = app:CheckedCall("Combat", "Combat.CountMembersBelow", Combat.CountMembersBelow, 80)
    set(app, "combat.below", belowOk, tostring(below) .. " below 80 %")
    local tankOk, tankTarget = app:CheckedCall("Combat", "Combat.GetTankTarget", Combat.GetTankTarget)
    set(app, "combat.tankTarget", tankOk, entityLabel(tankTarget))
    local raiseOk, raise = app:CheckedCall("Combat", "Combat.FindRaiseTarget", Combat.FindRaiseTarget)
    set(app, "combat.raise", raiseOk, entityLabel(raise))
    local roleOk, roleMember = app:CheckedCall("Combat", "Combat.FindMemberWithRole", Combat.FindMemberWithRole, Combat.Role.Healer)
    set(app, "combat.roleMember", roleOk, entityLabel(roleMember))
    local cleanseOk, cleanse = app:CheckedCall("Combat", "Combat.FindCleanseTarget", Combat.FindCleanseTarget)
    set(app, "combat.cleanse", cleanseOk, entityLabel(cleanse))
    if player then
        local pendingOk, hp, hpPercent = app:CheckedCall("Combat", "Combat.GetHpAfterPending", Combat.GetHpAfterPending, player)
        set(app, "combat.pending", pendingOk, pendingOk and (hp and string.format("%d (%.0f %%)", hp, hpPercent) or "nil") or hp)
    else
        app.live["combat.pending"] = "Unavailable"
    end
end

local roleChecks = { "IsTank", "IsHealer", "IsDps", "IsMelee", "IsPhysicalRanged", "IsCaster" }

-- Role values for your target's job, or yours without a target.
local function refreshRoles(app, target, player)
    local entity = target or player
    local who = target and "target" or "you"
    local classJobId = entity and entity.ClassJobId
    if not classJobId then
        for _, name in ipairs(roleChecks) do app.live["combat.role." .. name] = "No job" end
        app.live["combat.role.GetRole"] = "No job"
        app.live["combat.entityRole"] = "No target or character"
        return
    end
    local suffix = "  (" .. who .. ", ClassJob " .. tostring(classJobId) .. ")"
    local ok, role = app:CheckedCall("Combat", "Combat.GetRole", Combat.GetRole, classJobId)
    set(app, "combat.role.GetRole", ok, tostring(role) .. " (" .. tostring(roleNames[role] or "") .. ")" .. suffix)
    for _, name in ipairs(roleChecks) do
        local checkOk, value = app:CheckedCall("Combat", "Combat." .. name, Combat[name], classJobId)
        set(app, "combat.role." .. name, checkOk, App.Display(value) .. suffix)
    end
    local entityOk, entityRole = app:CheckedCall("Combat", "Combat.GetEntityRole", Combat.GetEntityRole, entity)
    set(app, "combat.entityRole", entityOk, tostring(entityRole) .. " (" .. tostring(roleNames[entityRole] or "") .. ")  (" .. who .. ")")
end

local function refreshTarget(app, state, target, player)
    if target and player then
        local positionalOk, side = app:CheckedCall("Combat", "Combat.GetPositional", Combat.GetPositional, target)
        set(app, "combat.positional", positionalOk, tostring(side))
        local angleOk, angle = app:CheckedCall("Combat", "Combat.GetFacingAngle", Combat.GetFacingAngle, target)
        set(app, "combat.facing", angleOk, angleOk and (angle and string.format("%.0f degrees", math.deg(angle)) or "nil") or angle)
        local meleeOk, inRange = app:CheckedCall("Combat", "Combat.IsInMeleeRange", Combat.IsInMeleeRange, target)
        set(app, "combat.melee", meleeOk, App.Display(inRange))
        local distanceOk, distance = app:CheckedCall("Combat", "Combat.GetDistance2D", Combat.GetDistance2D, player, target)
        set(app, "combat.distance", distanceOk, distanceOk and (distance and string.format("%.2f yalms from you to your target", distance) or "nil") or distance)
        local edgeOk, edge = app:CheckedCall("Combat", "Combat.GetHitboxDistance", Combat.GetHitboxDistance, player, target)
        set(app, "combat.hitbox", edgeOk, edgeOk and (edge and string.format("%.2f yalms between your and your target's hitbox", edge) or "nil") or edge)
        local predictOk, px, _, pz = app:CheckedCall("Combat", "Combat.PredictPosition", Combat.PredictPosition, target, 1)
        set(app, "combat.predict", predictOk, predictOk and (px and string.format("%.2f, %.2f", px, pz) or "nil") or px)
        local seconds = state.ttk and state.ttk:Get(target)
        app.live["combat.ttk"] = seconds and string.format("%.0f s", seconds) or "Not enough samples"
    else
        for _, key in ipairs({ "combat.positional", "combat.facing", "combat.melee", "combat.distance", "combat.hitbox", "combat.predict", "combat.ttk" }) do
            app.live[key] = "No target"
        end
    end
end

-- Shape counts around you: a 5 yalm circle, a 90 degree 8 yalm cone and a
-- 10 by 4 yalm line ahead, and a 5 yalm circle on your target as an area table.
local targetCircle = { Shape = 1, X = 0, Z = 0, Radius = 5 }
local function refreshAreas(app, target, player)
    local dangerOk, area = app:CheckedCall("Combat", "Combat.GetDangerAt", Combat.GetDangerAt)
    local areaName = area and ((area.Label and area.Label ~= "") and area.Label or ("action " .. tostring(area.ActionId)))
    set(app, "combat.danger", dangerOk, areaName or "Safe")
    local safeOk, sx, sz, safeDistance = app:CheckedCall("Combat", "Combat.FindSafePosition", Combat.FindSafePosition)
    set(app, "combat.safe", safeOk, safeOk and (sx and string.format("%.1f, %.1f (%.1f yalms away)", sx, sz, safeDistance) or "None within 15 yalms") or sx)
    local x, _, z
    if player then
        x, _, z = player:GetPosition()
    end
    if not x then return end
    local heading = player.Rotation or 0
    local countOk, count = app:CheckedCall("Combat", "Combat.CountInCircle", Combat.CountInCircle, x, z, 5)
    set(app, "combat.count", countOk, tostring(count) .. " enemies within 5 yalms of you")
    local coneOk, cone = app:CheckedCall("Combat", "Combat.CountInCone", Combat.CountInCone, x, z, heading, math.pi / 4, 8)
    set(app, "combat.cone", coneOk, tostring(cone) .. " in a 90 degree, 8 yalm cone ahead of you")
    local rectOk, rect = app:CheckedCall("Combat", "Combat.CountInRect", Combat.CountInRect, x, z, heading, 10, 2)
    set(app, "combat.rect", rectOk, tostring(rect) .. " in a 10 by 4 yalm line ahead of you")
    local tx, _, tz = target and target:GetPosition()
    if tx then
        targetCircle.X, targetCircle.Z = tx, tz
        local areaOk, areaCount = app:CheckedCall("Combat", "Combat.CountInArea", Combat.CountInArea, targetCircle)
        set(app, "combat.areaCount", areaOk, tostring(areaCount) .. " within 5 yalms of your target")
        local insideOk, inside = app:CheckedCall("Combat", "Combat.IsInArea", Combat.IsInArea, targetCircle, x, z)
        set(app, "combat.inArea", insideOk, "You are within 5 yalms of your target: " .. App.Display(inside))
    else
        app.live["combat.areaCount"] = "No target"
        app.live["combat.inArea"] = "No target"
    end
end

function CombatApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Combat" then return end
    local target = Target.Get()
    local player = Entities.GetPlayer()
    state.sectionStatus.target = not target and "no target" or nil
    -- The trackers learn from every refresh while the group is open.
    if state.ttk then
        app:CheckedCall("Combat", "Combat.CreateTimeToKill", state.ttk.Update, state.ttk)
    end
    if state.pull then
        app:CheckedCall("Combat", "Combat.CreatePullClock", state.pull.Update, state.pull)
    end

    local tab = app.selectedTabId
    if tab == "roles" then
        refreshRoles(app, target, player)
    elseif tab == "target" then
        refreshTarget(app, state, target, player)
    elseif tab == "areas" then
        refreshAreas(app, target, player)
    elseif tab == "rotation" then
        refreshRotation(app, state, target)
    elseif tab == "party" then
        refreshParty(app, player)
    end
end

function CombatApiExplorer.Execute(app, state, action)
    if action == "findStatuses" then
        local query = tonumber(state.statusText) or state.statusText
        local ok, statuses = app:CheckedCall("Combat", "Combat.FindStatuses", Combat.FindStatuses, query, state.statusLimit)
        if not ok then
            state.lastResult = App.FormatResult(statuses)
            return
        end
        local result = App.TableResult({ "id", "icon", "name" })
        result.empty = "No status matches."
        for _, status in ipairs(statuses) do
            App.AddRow(result, status.id, status.icon, status.name)
        end
        state.lastResult = result
    elseif action == "memberAtPosition" then
        local ok, member = app:CheckedCall("Combat", "Combat.GetMemberAtPosition", Combat.GetMemberAtPosition, state.position)
        state.lastResult = ok and app:ReturnsResult("Combat", action, member and entityLabel(member)) or App.FormatResult(member)
    elseif action == "findAggressor" then
        local player = Entities.GetPlayer()
        local x, _, z
        if player then
            x, _, z = player:GetPosition()
        end
        if not x then
            state.lastResult = "No character."
            return
        end
        local ok, enemy, distance = app:CheckedCall("Combat", "Combat.FindAggressor", Combat.FindAggressor, x, z, player.Level or 1)
        state.lastResult = ok and app:ReturnsResult("Combat", action, enemy and entityLabel(enemy), distance) or App.FormatResult(enemy)
    end
end

group.inputs = {
    findStatuses = {
        { key = "statusText", label = "text", type = "text", hint = "Part of the name, or an ID" },
        { key = "statusLimit", label = "limit", type = "int" },
    },
    memberAtPosition = { { key = "position", label = "position", type = "choice", options = positions, values = positions } },
}

group.create = CombatApiExplorer.Create
group.apply = CombatApiExplorer.Apply
group.refresh = CombatApiExplorer.Refresh
group.execute = CombatApiExplorer.Execute
end
