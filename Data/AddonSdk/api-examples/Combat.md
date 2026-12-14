# Combat

Combat holds the API-Lib helpers a combat routine needs: job roles, distances and
positionals, enemy counts in circles, cones and lines, danger areas and safe spots, GCD
and weave timing, party healing targets, and trackers you own (time to kill, pull clock,
actions in flight). Most tasks start with `Combat.GetHitboxDistance` (the distance action
ranges use), `Combat.GetGcdRemaining` and `Combat.GetLowestHpMember`. Entity arguments take an
entity or its object ID; positions are horizontal (X and Z). Needs API-Lib.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check for danger and find a safe spot

The danger area over you, if any, and the nearest point outside every area (geometry only).

Read-only; needs a character in game. Uses `Combat.GetDangerAt`, `Combat.FindSafePosition`.

```lua
local area = Combat.GetDangerAt({ horizon = 3 }) -- areas going off within 3 s
if not area then
    log("Danger: none over you")
    return
end
-- FindReachableSafePosition also checks the navmesh and the time to walk there.
local x, z, distance = Combat.FindSafePosition({ padding = 1 })
log(string.format("Danger: %s from %s in %.1f s; safe %s", tostring(area.Label or area.ActionId), tostring(area.Source),
    area.ActivatesIn or 0, x and string.format("%.1f yalms away at %.1f, %.1f", distance, x, z) or "nowhere within 15 yalms"))
```

### Count enemies an area attack would hit

Enemies around you, in a cone and a line ahead, in an area table, and what the first area action of the kit would hit.

Read-only; needs a character in game. Uses `Combat.CountInCircle`, `Combat.CountInCone`, `Combat.CountInRect`, `Combat.CountInArea`, `Combat.IsInArea`, `Combat.CountActionTargets`.

```lua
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
end
```

### Find a status by ID or name

Status rows for a picker: by ID here, by a part of the name in the client language.

Read-only. Uses `Combat.FindStatuses`.

```lua
local REGEN = 158 -- Status row 158, Regen: a stable ID
local found = Combat.FindStatuses(REGEN, 1)
local status = found[1]
log(string.format("Status %d: %s (icon %s); name search finds %d", REGEN, status and status.name or "?",
    tostring(status and status.icon), #Combat.FindStatuses(status and status.name or "", 5)))
```

### Keep a DoT up without sending it twice

A rotation step with a time-to-kill estimate, a pull clock and an in-flight tracker confirmed by the combat event.

Changes game state. Uses `Combat.CreateTimeToKill`, `Api.Combat.TimeToKill:Update`, `Api.Combat.TimeToKill:Get`, `Api.Combat.TimeToKill:Reset`, `Combat.CreatePullClock`, `Api.Combat.PullClock:Update`, `Api.Combat.PullClock:IsInPull`, `Api.Combat.PullClock:GetElapsed`, `Api.Combat.PullClock:GetLastPull`, `Combat.CreateInFlightTracker`, `Api.Combat.InFlightTracker:Sent`, `Api.Combat.InFlightTracker:Confirm`, `Api.Combat.InFlightTracker:Update`, `Api.Combat.InFlightTracker:IsInFlight`, `Api.Combat.InFlightTracker:Count`, `Api.Combat.InFlightTracker:Reset`, `Combat.GetOwnStatus`, `Combat.FindAggressor`.

```lua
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
end
```

### Measure range and positional to the target

Center and hitbox distance, melee range, the side you stand on, where the target will be in a second, boss test and your own DoT on it.

Read-only; needs a target. Uses `Combat.GetDistance2D`, `Combat.GetHitboxDistance`, `Combat.IsInMeleeRange`, `Combat.GetFacingAngle`, `Combat.GetPositional`, `Combat.PredictPosition`, `Combat.IsBoss`, `Combat.GetOwnStatus`.

```lua
local player, target = Entities.GetPlayer(), Target.Get()
local x, _, z = Combat.PredictPosition(target, 1)
local DIA = 1871 -- Status row of White Mage's Dia; any status ID works
local remaining = Combat.GetOwnStatus(target, DIA)
log(string.format("Target: %.1f yalms center, %.1f to the hitbox, melee %s, %s (%.0f degrees off its facing), boss %s",
    Combat.GetDistance2D(player, target), Combat.GetHitboxDistance(player, target), tostring(Combat.IsInMeleeRange(target)),
    tostring(Combat.GetPositional(target)), math.deg(Combat.GetFacingAngle(target) or 0), tostring(Combat.IsBoss(target))))
log(string.format("In 1 s at %.1f, %.1f; my Dia %s", x or 0, z or 0, remaining and string.format("%.1f s left", remaining) or "not on it"))
```

### Pick heal, raise and cleanse targets

The lowest member after pending heals, members below 80 percent, the main tank and its target, raise and cleanse targets, your pet.

Read-only; needs a character in game. Uses `Combat.GetLowestHpMember`, `Combat.CountMembersBelow`, `Combat.CountMembers`, `Combat.GetMemberAtPosition`, `Combat.GetTankTarget`, `Combat.FindRaiseTarget`, `Combat.FindMemberWithRole`, `Combat.FindCleanseTarget`, `Combat.GetHpAfterPending`, `Combat.GetOwnPet`.

```lua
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
    healer and healer.Name or "-", pet and pet.Name or "-"))
```

### Tell the role of a job

The role of your job and of a few fixed jobs, with each role test.

Read-only; needs a character in game. Uses `Combat.GetRole`, `Combat.IsTank`, `Combat.IsHealer`, `Combat.IsDps`, `Combat.IsMelee`, `Combat.IsPhysicalRanged`, `Combat.IsCaster`, `Combat.GetEntityRole`.

```lua
-- ClassJob row IDs are stable: 19 Paladin, 24 White Mage, 22 Dragoon, 23 Bard, 25 Black Mage.
local jobs = { 19, 24, 22, 23, 25 }
local lines = {}
for _, jobId in ipairs(jobs) do
    lines[#lines + 1] = string.format("%d: role %d tank %s healer %s dps %s melee %s ranged %s caster %s", jobId,
        Combat.GetRole(jobId), tostring(Combat.IsTank(jobId)), tostring(Combat.IsHealer(jobId)), tostring(Combat.IsDps(jobId)),
        tostring(Combat.IsMelee(jobId)), tostring(Combat.IsPhysicalRanged(jobId)), tostring(Combat.IsCaster(jobId)))
end
-- Combat.Role: None 0, Tank 1, Melee 2, Ranged 3, Healer 4.
log("Your role: " .. Combat.GetEntityRole(Entities.GetPlayer()) .. "; " .. table.concat(lines, "; "))
```

### Time GCDs and weaves

GCD left, the lock before any action, how many oGCDs fit, the queue window, and the GCD test of the kit's actions.

Read-only; needs a character in game. Uses `Combat.GetGcdRemaining`, `Combat.GetEffectiveAnimationLock`, `Combat.GetWeaveSlots`, `Combat.IsInQueueWindow`, `Combat.IsGcdAction`, `Combat.ToRecastIndex`.

```lua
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
log(string.format("Kit: %d GCD actions, %d with their own cooldown", gcds, abilities))
```

## Functions

### `Combat.CountActionTargets(action, target, options)`

Enemies the action would hit if used now on the target, from its Action sheet shape (SpellGeometry.GetActionGeometry): circles on the target for targeted actions (range above 0) and on you otherwise; cones and lines from you toward the target (or ahead without one).

Notes: Needs API-Lib.

```lua
local action = Actions.GetJobKitAction(7505)
if action then
    local hits = Combat.CountActionTargets(action,
        Target.Get())
end
```

### `Combat.CountMembers(accept, maxDistance)`

Living party members (or yourself alone) within reach that `accept` passes, such as members that carry one of your barriers.

Notes: Needs API-Lib.

```lua
local count = Combat.CountMembers(function(member)
    return member.HpPercent < 50
end, 30)
```

### `Combat.CreateInFlightTracker(options)`

A tracker owned by the caller for actions sent but not seen landing yet, so a routine does not send a buff or DoT twice.

Notes: Needs API-Lib.

```lua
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
end
```

### `Combat.CreatePullClock(options)`

A pull clock owned by the caller.

Notes: Needs API-Lib.

```lua
local clock = Combat.CreatePullClock()
-- every update:
clock:Update()
local elapsed = clock:GetElapsed()
```

### `Combat.CreateTimeToKill(options)`

Estimates how long enemies live, from their HP loss.

Notes: Needs API-Lib.

```lua
local ttk = Combat.CreateTimeToKill()
-- every update:
ttk:Update()
local seconds = ttk:Get(Target.Get())
```

### `Combat.FindReachableSafePosition(query, options)`

Like FindSafePosition, but walkable in time: safe ring points are snapped to the navmesh (SamplePosition), the walk is measured (straight Raycast, else FindDistanceAsync) and must end before the soonest area over the start goes off (distance / speed).

Notes: Needs API-Lib.

```lua
local navQuery = Navigation.CreateQuery()
-- every update while in danger:
local x, y, z = Combat.FindReachableSafePosition(
    navQuery, { horizon = 5 })
if x then
    -- walk to x, y, z
elseif y == "planning" then
    -- ask again next update
end
```

### `Combat.IsGcdAction(action)`

True for global-cooldown actions: recast group 58 as cooldownGroup or additionalCooldownGroup (NIN mudras, DNC steps).

Notes: Needs API-Lib.

```lua
local job = Entities.GetPlayer().ClassJobId
for _, action in ipairs(Actions.GetJobKit(job)) do
    if Combat.IsGcdAction(action) then
        log(action.name)
    end
end
```

### `Combat.ToRecastIndex(sheetGroup)`

The Action sheet CooldownGroup of Actions.GetJobKit (1-based, GCD 58) as the 0-based index Actions.GetCooldownGroupDetail takes (GCD 57).

Notes: Needs API-Lib.

```lua
local action = Actions.GetJobKitAction(7505)
if action then
    local index = Combat.ToRecastIndex(
        action.cooldownGroup)
end
```

## Shown in recipes

- `Combat.GetRole(classJobId)`: See recipe "Tell the role of a job".
- `Combat.IsTank(classJobId)`: True for a tank job or class (ClassJob row ID). See recipe "Tell the role of a job".
- `Combat.IsHealer(classJobId)`: True for a healer job or class (ClassJob row ID). See recipe "Tell the role of a job".
- `Combat.IsDps(classJobId)`: True for a melee or ranged DPS job or class (ClassJob row ID). See recipe "Tell the role of a job".
- `Combat.IsMelee(classJobId)`: True for a melee DPS job or class (ClassJob row ID); tanks are not melee here. See recipe "Tell the role of a job".
- `Combat.IsPhysicalRanged(classJobId)`: Bard, machinist and dancer. See recipe "Tell the role of a job".
- `Combat.IsCaster(classJobId)`: Magical ranged DPS. See recipe "Tell the role of a job".
- `Combat.GetEntityRole(entity)`: Combat.Role of the entity's current job. See recipe "Tell the role of a job".
- `Combat.GetDistance2D(first, second)`: Horizontal distance between two entities' centers. See recipe "Measure range and positional to the target".
- `Combat.GetHitboxDistance(first, second)`: Horizontal distance between two entities' hitbox edges: the center distance minus both hitbox radii, at least 0. See recipe "Measure range and positional to the target".
- `Combat.IsInMeleeRange(target, source)`: 3 yalms past the target's hitbox, measured to the source's center (default: the player). See recipe "Measure range and positional to the target".
- `Combat.GetFacingAngle(target, x, z)`: Angle between the target's facing and the direction to the point (default: the player). See recipe "Measure range and positional to the target".
- `Combat.GetPositional(target, x, z)`: Which 90 degree quarter of the target the point (default: the player) is in. See recipe "Measure range and positional to the target".
- `Combat.PredictPosition(entity, seconds)`: Straight-line prediction from the entity's current velocity. See recipe "Measure range and positional to the target".
- `Combat.IsInArea(area, x, z, padding)`: Whether a point lies inside an area; same test as SpellGeometry.ContainsXZ, in Lua. See recipe "Count enemies an area attack would hit".
- `Combat.GetDangerAt(options)`: First danger area containing the point (default: the player). See recipe "Check for danger and find a safe spot".
- `Combat.FindSafePosition(options)`: Nearest point outside every danger area, searched on rings around the start (default: the player). See recipe "Check for danger and find a safe spot".
- `Combat.CountInArea(area, query)`: Counts entities inside an area of any shape; an entity counts when its hitbox touches the area. See recipe "Count enemies an area attack would hit".
- `Combat.CountInCircle(x, z, radius, query)`: Counts entities whose hitbox touches a circle on the ground. See recipe "Count enemies an area attack would hit".
- `Combat.CountInCone(x, z, heading, halfAngle, radius, query)`: Counts entities whose hitbox touches a cone, such as a frontal cleave. See recipe "Count enemies an area attack would hit".
- `Combat.CountInRect(x, z, heading, length, halfWidth, query)`: Counts entities whose hitbox touches a rectangle that starts at the point, such as a line AoE. See recipe "Count enemies an area attack would hit".
- `Api.Combat.TimeToKill:Update()`: Samples HP of the query's entities (default: targetable living enemies). See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.TimeToKill:Get(entity)`: Seconds until HP reaches 0 at the loss rate over the window; nil without enough samples or while healing. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.TimeToKill:Reset()`: Forgets every sample, as after creation. See recipe "Keep a DoT up without sending it twice".
- `Combat.GetOwnStatus(entity, statusId)`: Remaining seconds and stack parameter of a status the player applied to the entity, or nil without one (entity:GetStatus returns any source's first copy). See recipe "Keep a DoT up without sending it twice".
- `Combat.FindStatuses(text, limit)`: Statuses whose name contains `text` in any case, or the status whose ID is `text` when it is a number; at most `limit`, in row order. See recipe "Find a status by ID or name".
- `Combat.FindAggressor(x, z, level, margin)`: The nearest idle aggressive enemy (IsHostile, not in combat, alive) that could notice a character of `level` standing at (x, z): within 12 yalms plus its hitbox and `margin`, and fewer than 10 levels below `level`. See recipe "Keep a DoT up without sending it twice".
- `Combat.GetGcdRemaining()`: Seconds until the GCD is ready (0 when ready) and the running GCD's length. See recipe "Time GCDs and weaves".
- `Combat.GetEffectiveAnimationLock()`: Animation lock plus the rest of the current cast: the time before any action can be used. See recipe "Time GCDs and weaves".
- `Combat.GetWeaveSlots(abilityLock)`: oGCDs that fit before the next GCD without delaying it. See recipe "Time GCDs and weaves".
- `Combat.IsInQueueWindow(window)`: True when the GCD ends within window seconds (default 0.5, the game's queue window), so a GCD request now is queued. See recipe "Time GCDs and weaves".
- `Api.Combat.PullClock:Update()`: Call once per update. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.PullClock:IsInPull()`: True from the first combat (or a countdown's zero) until combat has ended for the clock's end delay. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.PullClock:GetElapsed()`: Seconds since the pull started; negative while a countdown runs; nil otherwise. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.PullClock:GetLastPull()`: The last finished pull. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:Sent(actionId, targetId)`: After Actions.Use submitted the action. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:Confirm(actionId, targetId)`: From Event.Combat.ActionEffect when the source is the player. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:Update()`: Call once per update; drops entries older than the timeout. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:IsInFlight(actionId, targetId)`: See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:Count()`: Number of actions still in flight. See recipe "Keep a DoT up without sending it twice".
- `Api.Combat.InFlightTracker:Reset()`: Forgets every action in flight. See recipe "Keep a DoT up without sending it twice".
- `Combat.IsBoss(entity, ratio)`: Heuristic boss test, because the game has no flag: an enemy (TargetType.Enemy) with at least ratio (default 15) times the player's max HP. See recipe "Measure range and positional to the target".
- `Combat.GetOwnPet()`: The player's own pet (Carbuncle, a summoned primal, the fairy), or nil. See recipe "Pick heal, raise and cleanse targets".
- `Combat.GetLowestHpMember(options)`: The living party member (or yourself alone) with the lowest HP percent. See recipe "Pick heal, raise and cleanse targets".
- `Combat.CountMembersBelow(percent, maxDistance, afterPending)`: Living party members (or yourself alone) below an HP percent. See recipe "Pick heal, raise and cleanse targets".
- `Combat.GetMemberAtPosition(position)`: The entity at a raid position (MT, OT, H1, H2, D1 to D4). See recipe "Pick heal, raise and cleanse targets".
- `Combat.GetTankTarget()`: The current target of the main tank (MT). See recipe "Pick heal, raise and cleanse targets".
- `Combat.FindRaiseTarget(maxDistance, accept)`: The nearest dead party member nobody raises yet: no pending Raise status (148) and no member casting Raise (125), Resurrection (173), Ascend (3603), Verraise (7523) or Egeiro (24287) on them. See recipe "Pick heal, raise and cleanse targets".
- `Combat.FindMemberWithRole(role, maxDistance)`: The nearest living party member other than yourself whose job has a role. See recipe "Pick heal, raise and cleanse targets".
- `Combat.FindCleanseTarget(maxDistance)`: The nearest living party member (or yourself) with a status Esuna can remove: one the Status sheet marks dispellable (CanDispel) and detrimental (StatusCategory 2). See recipe "Pick heal, raise and cleanse targets".
- `Combat.GetHpAfterPending(target)`: HP once the damage (also blocked and parried) and heals already on their way land, from ActionEffects.IteratePending, clamped to 0 and max HP. See recipe "Pick heal, raise and cleanse targets".
