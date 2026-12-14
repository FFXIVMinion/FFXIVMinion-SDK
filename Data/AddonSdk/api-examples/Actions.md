# Actions

Actions reads and uses the local player's actions: a handle per action (`Actions.GetAction`)
with its cooldown, charges and usability, queries over the actions on the hotbars, the job
kit with tags (API-Lib), the combo, queue and animation lock, the job gauge, duty actions,
and what actions were seen doing in combat. Most tasks start with `Actions.GetJobKit` or
`Actions.GetAction(ActionType.Action, id)`, then `action:GetUseStatus(target)` (0 is usable)
and `action:GetInRangeOrLoS(target)` before `Actions.Use`. Live values are nil while no
character is loaded.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Change the Beastmaster pet slots

Functions that request the pet list once and set or clear the pets in the slots.

Changes game state. Uses `Api.Actions.Beastmaster.RequestPetList`, `Api.Actions.Beastmaster.SetSelectedPets`, `Api.Actions.Beastmaster.SetSelectedPet`, `Api.Actions.Beastmaster.ClearSelectedPet`.

```lua
-- One request per session; read GetPetListState in a later update.
local function RequestPets()
    return Actions.Beastmaster.RequestPetList()
end

-- Replaces all three slots; 0 empties one.
local function SetPets(first, second, third)
    return Actions.Beastmaster.SetSelectedPets(first, second, third)
end

-- Changes one slot and keeps the others (API-Lib).
local function SetPet(slot, petId)
    if petId == 0 then
        return Actions.Beastmaster.ClearSelectedPet(slot)
    end
    return Actions.Beastmaster.SetSelectedPet(slot, petId)
end
```

### Check whether a job action can be used on the target

The first attack of the job kit: its handle, cooldown and charges, usability, range and sight, and its sheet row.

Read-only; needs a character in game. Uses `Actions.GetJobKit`, `Actions.GetAction`, `Api.Action:GetUseStatus`, `Api.Action:CanUseOnTarget`, `Api.Action:GetInRangeOrLoS`, `Actions.GetActionData`.

```lua
-- The job kit (API-Lib) is sorted by level; take the first action that may hit an enemy.
local kitAction
for _, entry in ipairs(Actions.GetJobKit() or {}) do
    if entry.canTargetHostile and not entry.isPvP then
        kitAction = entry
        break
    end
end
if not kitAction then
    log("Action: this job's kit has no hostile action")
    return
end
local action = Actions.GetAction(ActionType.Action, kitAction.actionId) -- keep the handle; it stays valid
local target = Target.Get() or Entities.GetPlayer()
-- GetUseStatus: 0 is usable now; GetInRangeOrLoS: 0 in range and sight, 566 out of range.
log(string.format("Action %d %s (shown as %s): status %s, target allowed %s, range/sight %s, charges %s/%s, cooldown %s/%s ms",
    kitAction.actionId, tostring(action.Name), tostring(action.AdjustedId), tostring(action:GetUseStatus(target)),
    tostring(action:CanUseOnTarget(target)), tostring(action:GetInRangeOrLoS(target)), tostring(action.CurrentCharges),
    tostring(action.MaxCharges), tostring(action.CooldownElapsed), tostring(action.AdjustedCooldown)))
local row = Actions.GetActionData(action) -- the Action sheet row
log("Sheet range " .. tostring(row and row.Range) .. ", cast " .. tostring(kitAction.castSeconds) .. " s")
```

### List the actions on the hotbars

Every unique action ID on the hotbars, with its name, and how many are ready now.

Read-only; needs a character in game. Uses `Actions.GetHotbarActions`, `Actions.GetAction`.

```lua
local names, ready = {}, 0
for _, actionId in Actions.GetHotbarActions() do
    local action = Actions.GetAction(ActionType.Action, actionId)
    names[#names + 1] = tostring(action and action.Name or actionId)
    if action and action:GetUseStatus() == 0 and not action.IsOnCooldown then
        ready = ready + 1
    end
end
log(string.format("Hotbars: %d actions, %d ready: %s", #names, ready, table.concat(names, ", ", 1, math.min(#names, 12))))
```

### List the active Blue Mage spells

The spell in each active slot; 0 is an empty slot.

Read-only; needs a character in game. Uses `Api.Actions.BlueMage.GetSlot`.

```lua
local spells = {}
for slot = 1, Actions.BlueMage.SlotCount do
    local actionId = Actions.BlueMage.GetSlot(slot)
    if actionId and actionId ~= 0 then
        spells[#spells + 1] = slot .. "=" .. actionId
    end
end
log(string.format("Blue Mage: %d slots, %s", Actions.BlueMage.SlotCount,
    #spells > 0 and table.concat(spells, ", ") or "no spells set"))
```

### Read the Beastmaster pets

Whether the pet list arrived, the unlocked pets and the pet in each slot.

Read-only; needs a character in game. Uses `Api.Actions.Beastmaster.GetPetListState`, `Api.Actions.Beastmaster.GetUnlockedPetCount`, `Api.Actions.Beastmaster.IsPetUnlocked`, `Api.Actions.Beastmaster.GetUnlockedPets`, `Api.Actions.Beastmaster.GetSelectedPet`.

```lua
local beastmaster = Actions.Beastmaster
local state = beastmaster.GetPetListState()
if state ~= beastmaster.PetListState.Received then
    -- Arrives once per session after RequestPetList (see the next recipe).
    log("Pet list: not received (state " .. tostring(state) .. ")")
    return
end
local selected = {}
for slot = 1, beastmaster.SlotCount do
    selected[#selected + 1] = tostring(beastmaster.GetSelectedPet(slot))
end
log(string.format("Pet list: %s unlocked (%s), pet 1 unlocked %s, slots %s", tostring(beastmaster.GetUnlockedPetCount()),
    table.concat(beastmaster.GetUnlockedPets() or {}, ", "), tostring(beastmaster.IsPetUnlocked(1)),
    table.concat(selected, ", ")))
```

### Read the combo, queue, cooldowns and job gauge

What a rotation checks every update: combo, last action, animation lock, queued action, the GCD and the gauge.

Read-only; needs a character in game. Uses `Actions.GetCombo`, `Actions.GetLastUsed`, `Actions.GetAnimationLock`, `Actions.GetQueued`, `Actions.IsQueuedReady`, `Actions.GetCooldownGroupDetail`, `Actions.GetGauge`.

```lua
local GCD_GROUP = 57 -- the game's 0-based recast index of the GCD (sheet group 58)
local active, elapsedMs, totalMs = Actions.GetCooldownGroupDetail(GCD_GROUP)
log(string.format("GCD: %s, %s of %s ms", tostring(active), tostring(elapsedMs), tostring(totalMs)))
local comboSeconds, comboAction = Actions.GetCombo()
local lastType, lastId, secondsAgo = Actions.GetLastUsed()
log(string.format("Combo %s s after %s; last action %s/%s %s s ago; animation lock %s s",
    tostring(comboSeconds), tostring(comboAction), tostring(lastType), tostring(lastId), tostring(secondsAgo),
    tostring(Actions.GetAnimationLock())))
local queued, queuedType, queuedId = Actions.GetQueued()
log(string.format("Queued %s (%s/%s), ready %s", tostring(queued), tostring(queuedType), tostring(queuedId),
    tostring(Actions.IsQueuedReady())))
local gauge = Actions.GetGauge() -- nil for base classes
if gauge then
    local values = {}
    for _, name in ipairs(Actions.GaugeFields[gauge.ClassJobId] or {}) do
        values[#values + 1] = name .. "=" .. tostring(gauge[name])
    end
    log("Gauge: " .. table.concat(values, ", "))
end
```

### Read the duty actions

The action in each duty action slot with uses left, as the Duty Action bar shows them.

Read-only; needs a duty. Uses `Actions.GetDutyActionId`, `Actions.GetDutyActionCharges`.

```lua
local slots = {}
for slot = 1, 2 do
    local actionId = Actions.GetDutyActionId(slot)
    if actionId and actionId ~= 0 then
        local usesLeft, mostUses = Actions.GetDutyActionCharges(slot)
        local action = Actions.GetAction(ActionType.Action, actionId)
        slots[#slots + 1] = string.format("%d: %s (%s of %s uses)", slot, tostring(action and action.Name or actionId),
            tostring(usesLeft), tostring(mostUses))
    end
end
log("Duty actions: " .. (#slots > 0 and table.concat(slots, "; ") or "none in this duty"))
```

### Read what an action was seen doing

Uses, damage, heals, statuses applied and learned tags of the first kit action, as the combat learner recorded them.

Read-only; needs a character in game. Uses `Actions.IsLearningEffects`, `Actions.GetLearnedEffects`, `Api.LearnedEffects:IterateStatuses`, `Api.LearnedEffects:IterateTags`.

```lua
local kit = Actions.GetJobKit() or {}
local actionId = kit[1] and kit[1].actionId
local effects = actionId and Actions.GetLearnedEffects(actionId) -- nil until the action was seen in combat
log("Learner: on " .. tostring(Actions.IsLearningEffects()) .. ", action " .. tostring(actionId) .. ": "
    .. (effects and string.format("%s uses, %s average damage", tostring(effects.Uses), tostring(effects.AverageDamage))
        or "not seen yet"))
if effects then
    local statuses, tags = {}, {}
    for statusId, count in effects:IterateStatuses("hostile") do
        statuses[#statuses + 1] = statusId .. " x" .. count
    end
    for _, tag in effects:IterateTags() do
        tags[#tags + 1] = tag
    end
    log("Statuses on enemies: " .. table.concat(statuses, ", ") .. "; tags: " .. table.concat(tags, ", "))
end
```

### Switch the combat learner

Functions that turn the learner on or off and delete everything it saw.

Changes game state. Uses `Actions.SetLearningEffects`, `Actions.ForgetAllLearnedEffects`.

```lua
-- Saved with the learner's file; every client shares it.
local function SetLearning(enabled)
    return Actions.SetLearningEffects(enabled)
end

-- Deletes all learned knowledge; cannot be undone.
local function ForgetEverything()
    return Actions.ForgetAllLearnedEffects()
end
```

### Use an action when it is ready

Functions that use an action on the target or on the ground only after the usability and range checks, and cancel a cast.

Changes game state. Uses `Actions.GetAction`, `Api.Action:GetUseStatus`, `Api.Action:GetInRangeOrLoS`, `Actions.GetAnimationLock`, `Actions.PulseHotbarAction`, `Actions.Use`, `Actions.UseOnGround`, `Actions.CancelCast`.

```lua
-- Uses a job action on the current target; returns submitted, status or false, reason.
local function UseOnTarget(actionId)
    local action = Actions.GetAction(ActionType.Action, actionId)
    local target = Target.Get()
    if not action or not target then
        return false, "no action or no target"
    end
    if action:GetUseStatus(target) ~= 0 or action:GetInRangeOrLoS(target) ~= 0 then
        return false, "not usable on the target now"
    end
    if (Actions.GetAnimationLock() or 0) > 0 then
        return false, "animation lock"
    end
    Actions.PulseHotbarAction(actionId) -- the hotbar press animation, as a player's click
    return Actions.Use(ActionType.Action, actionId, target)
end

-- Places a ground-targeted action (such as Asylum) at your feet.
local function UseAtFeet(actionId)
    local player = Entities.GetPlayer()
    if not player then
        return false, "no character"
    end
    local x, y, z = player:GetPosition()
    return Actions.UseOnGround(ActionType.Action, actionId, x, y, z)
end

-- Cancels the cast, such as when its target died.
local function StopCasting()
    return Actions.CancelCast()
end
```

## Functions

### `Api.ActionQuery:Add(field, comparison, value)`

Adds one condition.

```lua
query:Add(ActionValue.CurrentCharges,
    ValueCompare.Greater, 0)
```

### `Api.ActionQuery:Clear()`

Removes all conditions from this query.

```lua
query:Clear()
```

### `Actions.CreateQuery()`

Creates an empty reusable ActionQuery.

```lua
-- Create once (OnLoad); reuse it every update.
local query = Actions.CreateQuery()
query:Add(ActionValue.IsUsable,
    ValueCompare.Equal, true)
query:SetTarget(Target.Get())
for action in Actions.Iterate(query) do
    log(action.ActionId, action.Name)
end
```

### `Api.ActionQuery:GetConditionCount()`

Returns the number of conditions, from zero through 32.

```lua
local count = query:GetConditionCount()
```

### `Actions.GetJobKitAction(actionId, classJobId, pvp)`

One action of a job kit by action ID.

Notes: Needs API-Lib.

```lua
local entry = Actions.GetJobKitAction(7505)
if entry then log(entry.name, entry.tags) end
```

### `Api.ActionQuery:GetTarget()`

Returns the target used by UseStatus and IsUsable conditions.

```lua
local targetId = query:GetTarget()
```

### `Actions.Iterate(query)`

Use directly in a for loop to visit matching actions without a result array. for action in Actions.Iterate(query) do ... end Visits unique combat actions on live hotbars, at most 288.

```lua
-- Create once (OnLoad); reuse it every update.
local query = Actions.CreateQuery()
query:Add(ActionValue.IsUsable,
    ValueCompare.Equal, true)
query:SetTarget(Target.Get())
for action in Actions.Iterate(query) do
    log(action.ActionId, action.Name)
end
```

### `Api.ActionQuery:Remove(field)`

Removes every condition for one ActionValue field.

```lua
query:Remove(ActionValue.IsUsable)
```

### `Api.ActionQuery:SetTarget(target)`

Sets the target used by UseStatus and IsUsable conditions.

```lua
query:SetTarget(Target.Get())
query:SetTarget(nil) -- no target
```

## Shown in recipes

- `Api.Action:GetUseStatus(target)`: Returns the game's usability code: 0 means usable; nil when unavailable. See recipe "Check whether a job action can be used on the target".
- `Api.Action:CanUseOnTarget(target)`: Returns whether the action may target this object, such as an enemy for an attack. See recipe "Check whether a job action can be used on the target".
- `Api.Action:GetInRangeOrLoS(target, source)`: Checks range, facing and line of sight from source to target, as the game does before a cast. See recipe "Check whether a job action can be used on the target".
- `Api.Actions.BlueMage.GetSlot(slot)`: Returns the Blue Mage spell ID in a slot: 0 for an empty slot, nil while no character is loaded. See recipe "List the active Blue Mage spells".
- `Api.Actions.Beastmaster.GetPetListState()`: See recipe "Read the Beastmaster pets".
- `Api.Actions.Beastmaster.GetUnlockedPetCount()`: See recipe "Read the Beastmaster pets".
- `Api.Actions.Beastmaster.IsPetUnlocked(petId)`: Raises outside 1..MaxPetId. See recipe "Read the Beastmaster pets".
- `Api.Actions.Beastmaster.GetUnlockedPets()`: Returns the unlocked pet IDs in ascending order as a new table. See recipe "Read the Beastmaster pets".
- `Api.Actions.Beastmaster.GetSelectedPet(slot)`: Raises outside 1..SlotCount. See recipe "Read the Beastmaster pets".
- `Api.Actions.Beastmaster.RequestPetList()`: Asks the server for the pet list. See recipe "Change the Beastmaster pet slots".
- `Api.Actions.Beastmaster.SetSelectedPets(first, second, third)`: Replaces all slots; 0 empties a slot. See recipe "Change the Beastmaster pet slots".
- `Api.Actions.Beastmaster.SetSelectedPet(slot, petId)`: Puts a pet into one slot and keeps the others; a pet in another slot moves. See recipe "Change the Beastmaster pet slots".
- `Api.Actions.Beastmaster.ClearSelectedPet(slot)`: Empties one slot and keeps the others. See recipe "Change the Beastmaster pet slots".
- `Actions.GetAction(actionType, actionId)`: Returns the action handle for a nonzero action type and ID. See recipe "Check whether a job action can be used on the target".
- `Actions.GetHotbarActions()`: Use directly in a for loop to visit unique action IDs on live hotbars. for index, actionId in Actions.GetHotbarActions() do ... end The 1-based index is the position in the unique hotbar action list, not a hotbar slot. See recipe "List the actions on the hotbars".
- `Actions.Use(actionType, actionId, target)`: Uses an action. See recipe "Use an action when it is ready".
- `Actions.PulseHotbarAction(actionId)`: Plays the press animation on hotbar slots (hotbars 1 to 10) that hold the action, also through its trait upgrade. See recipe "Use an action when it is ready".
- `Actions.GetJobKit(classJobId, pvp)`: The actions of a job with their tags, sorted by level: job, base class and role actions and follow-ups such as Paradox, including ones not unlocked yet. See recipe "Check whether a job action can be used on the target".
- `Api.LearnedEffects:IterateStatuses(kind)`: Use directly in a for loop: for statusId, count in effects:IterateStatuses("hostile") do ... end Statuses in ascending Status row ID order. See recipe "Read what an action was seen doing".
- `Api.LearnedEffects:IterateTags()`: Use directly in a for loop: for index, tag in effects:IterateTags() do ... end Learned tags: damage, heal, dot, hot, debuff, partyBuff, selfBuffSeen, multiTarget. See recipe "Read what an action was seen doing".
- `Actions.GetLearnedEffects(actionId, sessionOnly)`: What one action was seen doing in combat; nil until it was seen. See recipe "Read what an action was seen doing".
- `Actions.IsLearningEffects()`: Whether the combat learner records what players' actions do (Actions.GetLearnedEffects). See recipe "Read what an action was seen doing".
- `Actions.SetLearningEffects(enabled)`: Switches the combat learner on or off; saved with its knowledge file, shared by every client. See recipe "Switch the combat learner".
- `Actions.ForgetAllLearnedEffects()`: Deletes everything the combat learner saw, all time and this session, with its knowledge file. See recipe "Switch the combat learner".
- `Actions.UseOnGround(actionType, actionId, x, y, z, target)`: Uses an action at a world position. See recipe "Use an action when it is ready".
- `Actions.IsQueuedReady()`: Returns whether the queued action is ready to execute, or nil when the ActionManager is unavailable. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetCooldownGroupDetail(group)`: Returns cooldown details for a recast group, or nothing when the detail is unavailable. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetCombo()`: Returns the active combo timer in seconds and action ID, or nothing when unavailable. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetLastUsed()`: The local player's last action whose effect the game received: a finished cast or an instant, whether it hit or not. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetAnimationLock()`: Returns the remaining animation lock in seconds, or nil when unavailable. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetQueued()`: Returns the queued action. queued is false when nothing is queued; nothing is returned when unavailable. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetGauge()`: The current job's gauge handle, the same one on every call, or nil while the job has no gauge (base classes) or no character is loaded. See recipe "Read the combo, queue, cooldowns and job gauge".
- `Actions.GetDutyActionId(slot)`: Returns the duty action ID for a slot, or nil when unavailable or past the current duty's slots. See recipe "Read the duty actions".
- `Actions.GetDutyActionCharges(slot)`: Uses left and the most uses of the duty action in a slot (In from the Cold's Medical Kit: 9 of 99), as the Duty Action bar shows them. See recipe "Read the duty actions".
- `Actions.CancelCast()`: Attempts to cancel the current cast. See recipe "Use an action when it is ready".
- `Actions.GetActionData(action)`: Returns cached static data for an action. See recipe "Check whether a job action can be used on the target".
