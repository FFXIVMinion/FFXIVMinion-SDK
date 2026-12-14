-- Combat recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. The rotation step uses an action, so it is
-- a function you call.
do
ApiExplorerRegistry.AddRecipes("Combat", [[
Combat holds the API-Lib helpers a combat routine needs: job roles, distances and
positionals, enemy counts in circles, cones and lines, danger areas and safe spots, GCD
and weave timing, party healing targets, and trackers you own (time to kill, pull clock,
actions in flight). Most tasks start with `Combat.GetHitboxDistance` (the distance action
ranges use), `Combat.GetGcdRemaining` and `Combat.GetLowestHpMember`. Entity arguments take an
entity or its object ID; positions are horizontal (X and Z). Needs API-Lib.]], {
    {
        id = "Roles",
        title = "Tell the role of a job",
        summary = "The role of your job and of a few fixed jobs, with each role test.",
        uses = { "Combat.GetRole", "Combat.IsTank", "Combat.IsHealer", "Combat.IsDps", "Combat.IsMelee",
            "Combat.IsPhysicalRanged", "Combat.IsCaster", "Combat.GetEntityRole" },
        safe = true,
        needs = "character",
        expect = "^Your role: [0-4]",
        example = [[
-- ClassJob row IDs are stable: 19 Paladin, 24 White Mage, 22 Dragoon, 23 Bard, 25 Black Mage.
local jobs = { 19, 24, 22, 23, 25 }
local lines = {}
for _, jobId in ipairs(jobs) do
    lines[#lines + 1] = string.format("%d: role %d tank %s healer %s dps %s melee %s ranged %s caster %s", jobId,
        Combat.GetRole(jobId), tostring(Combat.IsTank(jobId)), tostring(Combat.IsHealer(jobId)), tostring(Combat.IsDps(jobId)),
        tostring(Combat.IsMelee(jobId)), tostring(Combat.IsPhysicalRanged(jobId)), tostring(Combat.IsCaster(jobId)))
end
-- Combat.Role: None 0, Tank 1, Melee 2, Ranged 3, Healer 4.
log("Your role: " .. Combat.GetEntityRole(Entities.GetPlayer()) .. "; " .. table.concat(lines, "; "))]],
    },
    {
        id = "TargetPosition",
        title = "Measure range and positional to the target",
        summary = "Center and hitbox distance, melee range, the side you stand on, where the target will be in a second, boss test and your own DoT on it.",
        uses = { "Combat.GetDistance2D", "Combat.GetHitboxDistance", "Combat.IsInMeleeRange", "Combat.GetFacingAngle",
            "Combat.GetPositional", "Combat.PredictPosition", "Combat.IsBoss", "Combat.GetOwnStatus" },
        safe = true,
        needs = "target",
        expect = "^Target: %d+%.%d yalms",
        example = [[
local player, target = Entities.GetPlayer(), Target.Get()
local x, _, z = Combat.PredictPosition(target, 1)
local DIA = 1871 -- Status row of White Mage's Dia; any status ID works
local remaining = Combat.GetOwnStatus(target, DIA)
log(string.format("Target: %.1f yalms center, %.1f to the hitbox, melee %s, %s (%.0f degrees off its facing), boss %s",
    Combat.GetDistance2D(player, target), Combat.GetHitboxDistance(player, target), tostring(Combat.IsInMeleeRange(target)),
    tostring(Combat.GetPositional(target)), math.deg(Combat.GetFacingAngle(target) or 0), tostring(Combat.IsBoss(target))))
log(string.format("In 1 s at %.1f, %.1f; my Dia %s", x or 0, z or 0, remaining and string.format("%.1f s left", remaining) or "not on it"))]],
    },
    {
        id = "CountEnemies",
        title = "Count enemies an area attack would hit",
        summary = "Enemies around you, in a cone and a line ahead, in an area table, and what the first area action of the kit would hit.",
        uses = { "Combat.CountInCircle", "Combat.CountInCone", "Combat.CountInRect", "Combat.CountInArea", "Combat.IsInArea",
            "Combat.CountActionTargets" },
        safe = true,
        needs = "character",
        expect = "^Enemies: %d+ within 5",
        example = [[
local player = Entities.GetPlayer()
local x, _, z = player:GetPosition()
local heading = player.Rotation
local area = { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 10 }
log(string.format("Enemies: %d within 5 yalms, %d in a 90 degree cone, %d in a 15 yalm line, %d within 10 (inside it: %s)",
    Combat.CountInCircle(x, z, 5), Combat.CountInCone(x, z, heading, math.pi / 4, 8), Combat.CountInRect(x, z, heading, 15, 2),
    Combat.CountInArea(area), tostring(Combat.IsInArea(area, x, z))))
for _, action in ipairs(Actions.GetJobKit() or {}) do
    if action.effectRange > 0 and action.canTargetHostile then
        log(string.format("%s would hit %d", action.name, Combat.CountActionTargets(action, Target.Get())))
        break
    end
end]],
    },
    {
        id = "Danger",
        title = "Check for danger and find a safe spot",
        summary = "The danger area over you, if any, and the nearest point outside every area (geometry only).",
        uses = { "Combat.GetDangerAt", "Combat.FindSafePosition" },
        safe = true,
        needs = "character",
        expect = "^Danger: ",
        example = [[
local area = Combat.GetDangerAt({ horizon = 3 }) -- areas going off within 3 s
if not area then
    log("Danger: none over you")
    return
end
-- FindReachableSafePosition also checks the navmesh and the time to walk there.
local x, z, distance = Combat.FindSafePosition({ padding = 1 })
log(string.format("Danger: %s from %s in %.1f s; safe %s", tostring(area.Label or area.ActionId), tostring(area.Source),
    area.ActivatesIn or 0, x and string.format("%.1f yalms away at %.1f, %.1f", distance, x, z) or "nowhere within 15 yalms"))]],
    },
    {
        id = "Timing",
        title = "Time GCDs and weaves",
        summary = "GCD left, the lock before any action, how many oGCDs fit, the queue window, and the GCD test of the kit's actions.",
        uses = { "Combat.GetGcdRemaining", "Combat.GetEffectiveAnimationLock", "Combat.GetWeaveSlots", "Combat.IsInQueueWindow",
            "Combat.IsGcdAction", "Combat.ToRecastIndex" },
        safe = true,
        needs = "character",
        expect = "^GCD: ",
        example = [[
local remaining, total = Combat.GetGcdRemaining()
log(string.format("GCD: %s of %s s left, locked %.2f s, %d weave slots, in queue window %s", tostring(remaining),
    tostring(total), Combat.GetEffectiveAnimationLock(), Combat.GetWeaveSlots(), tostring(Combat.IsInQueueWindow())))
local gcds, abilities = 0, 0
for _, action in ipairs(Actions.GetJobKit() or {}) do
    if Combat.IsGcdAction(action) then
        gcds = gcds + 1
    elseif action.cooldownGroup > 0 then
        abilities = abilities + 1
        -- The kit's sheet group as the index Actions.GetCooldownGroupDetail takes.
        local _, elapsedMs = Actions.GetCooldownGroupDetail(Combat.ToRecastIndex(action.cooldownGroup))
        if abilities == 1 then
            log(action.name .. " cooldown elapsed " .. tostring(elapsedMs) .. " ms")
        end
    end
end
log(string.format("Kit: %d GCD actions, %d with their own cooldown", gcds, abilities))]],
    },
    {
        id = "PartyCare",
        title = "Pick heal, raise and cleanse targets",
        summary = "The lowest member after pending heals, members below 80 percent, the main tank and its target, raise and cleanse targets, your pet.",
        uses = { "Combat.GetLowestHpMember", "Combat.CountMembersBelow", "Combat.CountMembers", "Combat.GetMemberAtPosition",
            "Combat.GetTankTarget", "Combat.FindRaiseTarget", "Combat.FindMemberWithRole", "Combat.FindCleanseTarget",
            "Combat.GetHpAfterPending", "Combat.GetOwnPet" },
        safe = true,
        needs = "character",
        expect = "^Lowest: ",
        example = [[
-- Alone, the helpers count yourself; Duty Support and Trust allies count as members.
local lowest, percent = Combat.GetLowestHpMember({ maxDistance = 30, afterPending = true })
local hp = lowest and Combat.GetHpAfterPending(lowest)
log(string.format("Lowest: %s at %s%% (%s HP after pending), %d below 80%%, %d in 30 yalms",
    lowest and lowest.Name or "none", percent and string.format("%.0f", percent) or "-", tostring(hp),
    Combat.CountMembersBelow(80, 30, true), Combat.CountMembers(function() return true end, 30)))
local tank = Combat.GetMemberAtPosition("MT")
local tankTarget = Combat.GetTankTarget()
local raise, cleanse = Combat.FindRaiseTarget(30), Combat.FindCleanseTarget(30)
local healer = Combat.FindMemberWithRole(Combat.Role.Healer)
local pet = Combat.GetOwnPet()
log(string.format("Tank %s on %s; raise %s, cleanse %s, other healer %s, pet %s", tank and tank.Name or "-",
    tankTarget and tankTarget.Name or "-", raise and raise.Name or "-", cleanse and cleanse.Name or "-",
    healer and healer.Name or "-", pet and pet.Name or "-"))]],
    },
    {
        id = "FindStatus",
        title = "Find a status by ID or name",
        summary = "Status rows for a picker: by ID here, by a part of the name in the client language.",
        uses = { "Combat.FindStatuses" },
        safe = true,
        expect = "^Status 158: .+",
        example = [[
local REGEN = 158 -- Status row 158, Regen: a stable ID
local found = Combat.FindStatuses(REGEN, 1)
local status = found[1]
log(string.format("Status %d: %s (icon %s); name search finds %d", REGEN, status and status.name or "?",
    tostring(status and status.icon), #Combat.FindStatuses(status and status.name or "", 5)))]],
    },
    {
        id = "Rotation",
        title = "Keep a DoT up without sending it twice",
        summary = "A rotation step with a time-to-kill estimate, a pull clock and an in-flight tracker confirmed by the combat event.",
        uses = { "Combat.CreateTimeToKill", "Api.Combat.TimeToKill:Update", "Api.Combat.TimeToKill:Get",
            "Api.Combat.TimeToKill:Reset", "Combat.CreatePullClock", "Api.Combat.PullClock:Update",
            "Api.Combat.PullClock:IsInPull", "Api.Combat.PullClock:GetElapsed", "Api.Combat.PullClock:GetLastPull",
            "Combat.CreateInFlightTracker", "Api.Combat.InFlightTracker:Sent", "Api.Combat.InFlightTracker:Confirm",
            "Api.Combat.InFlightTracker:Update", "Api.Combat.InFlightTracker:IsInFlight", "Api.Combat.InFlightTracker:Count",
            "Api.Combat.InFlightTracker:Reset", "Combat.GetOwnStatus", "Combat.FindAggressor" },
        example = [[
local DIA_ACTION, DIA_STATUS = 16532, 1871 -- White Mage's Dia: Action and Status rows
local timeToKill = Combat.CreateTimeToKill({ window = 15 })
local pullClock = Combat.CreatePullClock({ endDelay = 1.5 })
local inFlight = Combat.CreateInFlightTracker({ timeout = 1.5 })

-- Call once from OnLoad: the server's result confirms what was sent.
local function SubscribeEffects()
    return Event.On(Event.Combat.ActionEffect, function(_, sourceId, targetId, actionId)
        local player = Entities.GetPlayer()
        if player and sourceId == player.ObjectId then
            inFlight:Confirm(actionId, targetId)
        end
    end)
end

-- Call every update from your mode or routine.
local function RotationStep()
    timeToKill:Update()
    pullClock:Update()
    inFlight:Update()
    local target = Target.Get()
    if not target or not pullClock:IsInPull() then
        return
    end
    local left = Combat.GetOwnStatus(target, DIA_STATUS) or 0
    local dies = timeToKill:Get(target) -- nil until enough samples
    local worth = dies == nil or dies > 12
    if left < 3 and worth and not inFlight:IsInFlight(DIA_ACTION, target.ObjectId) then
        if Actions.Use(ActionType.Action, DIA_ACTION, target) then
            inFlight:Sent(DIA_ACTION, target.ObjectId)
        end
    end
    log(string.format("Pull %.0f s, %d in flight", pullClock:GetElapsed() or 0, inFlight:Count()))
end

-- After a pull: its length and whether it was a wipe; forget the samples.
local function PullEnded()
    local seconds, wiped = pullClock:GetLastPull()
    timeToKill:Reset()
    inFlight:Reset()
    return seconds, wiped
end

-- Before walking on: an idle enemy that would notice you at the destination.
local function WouldPull(x, z)
    local player = Entities.GetPlayer()
    return Combat.FindAggressor(x, z, player.Level, 2)
end]],
    },
})
end
