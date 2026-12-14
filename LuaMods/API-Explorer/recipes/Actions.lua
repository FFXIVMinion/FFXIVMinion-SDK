-- Actions recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Using actions, Beastmaster pet changes and
-- the learner switches are functions you call.
do
ApiExplorerRegistry.AddRecipes("Actions", [[
Actions reads and uses the local player's actions: a handle per action (`Actions.GetAction`)
with its cooldown, charges and usability, queries over the actions on the hotbars, the job
kit with tags (API-Lib), the combo, queue and animation lock, the job gauge, duty actions,
and what actions were seen doing in combat. Most tasks start with `Actions.GetJobKit` or
`Actions.GetAction(ActionType.Action, id)`, then `action:GetUseStatus(target)` (0 is usable)
and `action:GetInRangeOrLoS(target)` before `Actions.Use`. Live values are nil while no
character is loaded.]], {
    {
        id = "CheckAction",
        title = "Check whether a job action can be used on the target",
        summary = "The first attack of the job kit: its handle, cooldown and charges, usability, range and sight, and its sheet row.",
        uses = { "Actions.GetJobKit", "Actions.GetAction", "Api.Action:GetUseStatus", "Api.Action:CanUseOnTarget",
            "Api.Action:GetInRangeOrLoS", "Actions.GetActionData" },
        safe = true,
        needs = "character",
        expect = "^Action [1-9]%d* ",
        example = [[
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
log("Sheet range " .. tostring(row and row.Range) .. ", cast " .. tostring(kitAction.castSeconds) .. " s")]],
    },
    {
        id = "CombatState",
        title = "Read the combo, queue, cooldowns and job gauge",
        summary = "What a rotation checks every update: combo, last action, animation lock, queued action, the GCD and the gauge.",
        uses = { "Actions.GetCombo", "Actions.GetLastUsed", "Actions.GetAnimationLock", "Actions.GetQueued",
            "Actions.IsQueuedReady", "Actions.GetCooldownGroupDetail", "Actions.GetGauge" },
        safe = true,
        needs = "character",
        expect = "^GCD: ",
        example = [[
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
end]],
    },
    {
        id = "HotbarActions",
        title = "List the actions on the hotbars",
        summary = "Every unique action ID on the hotbars, with its name, and how many are ready now.",
        uses = { "Actions.GetHotbarActions", "Actions.GetAction" },
        safe = true,
        needs = "character",
        expect = "^Hotbars: %d+ actions",
        example = [[
local names, ready = {}, 0
for _, actionId in Actions.GetHotbarActions() do
    local action = Actions.GetAction(ActionType.Action, actionId)
    names[#names + 1] = tostring(action and action.Name or actionId)
    if action and action:GetUseStatus() == 0 and not action.IsOnCooldown then
        ready = ready + 1
    end
end
log(string.format("Hotbars: %d actions, %d ready: %s", #names, ready, table.concat(names, ", ", 1, math.min(#names, 12))))]],
    },
    {
        id = "UseAction",
        title = "Use an action when it is ready",
        summary = "Functions that use an action on the target or on the ground only after the usability and range checks, and cancel a cast.",
        uses = { "Actions.GetAction", "Api.Action:GetUseStatus", "Api.Action:GetInRangeOrLoS", "Actions.GetAnimationLock",
            "Actions.PulseHotbarAction", "Actions.Use", "Actions.UseOnGround", "Actions.CancelCast" },
        example = [[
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
end]],
    },
    {
        id = "DutyActions",
        title = "Read the duty actions",
        summary = "The action in each duty action slot with uses left, as the Duty Action bar shows them.",
        uses = { "Actions.GetDutyActionId", "Actions.GetDutyActionCharges" },
        safe = true,
        needs = "duty",
        expect = "^Duty actions: ",
        example = [[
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
log("Duty actions: " .. (#slots > 0 and table.concat(slots, "; ") or "none in this duty"))]],
    },
    {
        id = "LearnedEffects",
        title = "Read what an action was seen doing",
        summary = "Uses, damage, heals, statuses applied and learned tags of the first kit action, as the combat learner recorded them.",
        uses = { "Actions.IsLearningEffects", "Actions.GetLearnedEffects", "Api.LearnedEffects:IterateStatuses",
            "Api.LearnedEffects:IterateTags" },
        safe = true,
        needs = "character",
        expect = "^Learner: ",
        example = [[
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
end]],
    },
    {
        id = "LearnerSwitch",
        title = "Switch the combat learner",
        summary = "Functions that turn the learner on or off and delete everything it saw.",
        uses = { "Actions.SetLearningEffects", "Actions.ForgetAllLearnedEffects" },
        example = [[
-- Saved with the learner's file; every client shares it.
local function SetLearning(enabled)
    return Actions.SetLearningEffects(enabled)
end

-- Deletes all learned knowledge; cannot be undone.
local function ForgetEverything()
    return Actions.ForgetAllLearnedEffects()
end]],
    },
    {
        id = "BlueMageSpells",
        title = "List the active Blue Mage spells",
        summary = "The spell in each active slot; 0 is an empty slot.",
        uses = { "Api.Actions.BlueMage.GetSlot" },
        safe = true,
        needs = "character",
        expect = "^Blue Mage: [1-9]%d* slots",
        example = [[
local spells = {}
for slot = 1, Actions.BlueMage.SlotCount do
    local actionId = Actions.BlueMage.GetSlot(slot)
    if actionId and actionId ~= 0 then
        spells[#spells + 1] = slot .. "=" .. actionId
    end
end
log(string.format("Blue Mage: %d slots, %s", Actions.BlueMage.SlotCount,
    #spells > 0 and table.concat(spells, ", ") or "no spells set"))]],
    },
    {
        id = "BeastmasterPets",
        title = "Read the Beastmaster pets",
        summary = "Whether the pet list arrived, the unlocked pets and the pet in each slot.",
        uses = { "Api.Actions.Beastmaster.GetPetListState", "Api.Actions.Beastmaster.GetUnlockedPetCount",
            "Api.Actions.Beastmaster.IsPetUnlocked", "Api.Actions.Beastmaster.GetUnlockedPets",
            "Api.Actions.Beastmaster.GetSelectedPet" },
        safe = true,
        needs = "character",
        expect = "^Pet list: ",
        example = [[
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
    table.concat(selected, ", ")))]],
    },
    {
        id = "BeastmasterSlots",
        title = "Change the Beastmaster pet slots",
        summary = "Functions that request the pet list once and set or clear the pets in the slots.",
        uses = { "Api.Actions.Beastmaster.RequestPetList", "Api.Actions.Beastmaster.SetSelectedPets",
            "Api.Actions.Beastmaster.SetSelectedPet", "Api.Actions.Beastmaster.ClearSelectedPet" },
        example = [[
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
end]],
    },
})
end
