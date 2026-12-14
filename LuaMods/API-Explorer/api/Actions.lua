-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ActionsApiExplorer = {}

local group = {
    id = "Actions", icon = Icons.Bolt,
    source = "FFXIVMinion.d.lua / Actions",
    summary = "Live actions, hotbar queries, and cached action sheets.",
    tabs = {
        { id = "actions", label = "Actions" },
        { id = "action", label = "Action" },
        { id = "iterator", label = "Iterator" },
    },
    members = {},
}
local members = group.members
local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind, signature = signature,
        summary = summary, parameters = parameters, returns = returns,
        action = action, liveKey = liveKey,
    }
    members[#members + 1] = member
    return member
end
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end
local typeId = row("actionType", "integer", "ActionType value.")
local actionId = row("actionId", "integer", "Action ID.")
local commandTarget = row("target", "(Api.Entity|integer)?", "Entity or object ID; nil lets the game choose (you, where the action allows it).")
local objectTarget = row("target", "(Api.Entity|integer)?", "Entity or object ID; nil means you.")
local statusResult = { row("status", "integer?", "0 means usable; nil when unavailable.") }
local commandResult = { row("submitted", "boolean", "Request sent."),
    row("status", "string", "Submitted, Rejected or Unavailable.") }

add("actions", "Actions.GetAction", "GetAction", "function",
    "Actions.GetAction(actionType: integer, actionId: integer): Api.Action?",
    "The handle of one action; zero IDs return nil. Keep it: it stays valid until Lua unloads. " ..
        "The Action tab shows its values.", { typeId, actionId },
    { row("action", "Api.Action?", "Action handle or nil.") }, "getAction")
add("actions", "Actions.GetActionData", "GetActionData", "function",
    "Actions.GetActionData(action: Api.Action): Api.GameData.CachedRow?",
    "Sheet row of an Action, CraftAction or PetAction handle. API-Lib.",
    { row("action", "Api.Action", "Action handle.") },
    { row("row", "Api.GameData.CachedRow?", "Row or nil.") }, "actionData")
add("actions", "Actions.GetDutyActionId", "GetDutyActionId", "function",
    "Actions.GetDutyActionId(slot: integer): integer?", "Duty action in slot 1 or 2.",
    { row("slot", "integer", "Duty slot, 1 or 2.") },
    { row("actionId", "integer?", "Action ID or nil.") }, "dutyAction")
add("actions", "Actions.GetDutyActionCharges", "GetDutyActionCharges", "function",
    "Actions.GetDutyActionCharges(slot: integer): integer?, integer?", "Uses left and most uses of the duty action in slot 1 or 2.",
    { row("slot", "integer", "Duty slot, 1 or 2.") },
    { row("current", "integer?", "Uses left; nil without an action there."), row("max", "integer?", "Most uses; 0 without limited uses.") },
    "dutyCharges")
add("actions", "Actions.GetCooldownGroupDetail", "GetCooldownGroupDetail", "function",
    "Actions.GetCooldownGroupDetail(group: integer): boolean, integer, integer, integer",
    "Recast group timing in milliseconds; nothing when unavailable.", { row("group", "integer", "Recast group ID.") }, {
        row("active", "boolean", "Cooldown active."), row("elapsedMs", "integer", "Elapsed milliseconds."),
        row("totalMs", "integer", "Total milliseconds."), row("actionId", "integer", "Action ID."),
    }, "cooldownDetail")
add("actions", "Actions.GetCombo", "GetCombo", "function",
    "Actions.GetCombo(): number, integer", "Current combo timer and action; nothing when unavailable.", nil,
    { row("timerSeconds", "number", "Seconds left."), row("actionId", "integer", "Combo action ID.") }, nil, "combo")
add("actions", "Actions.GetLastUsed", "GetLastUsed", "function",
    "Actions.GetLastUsed(): integer?, integer?, number?", "Your last action whose effect the game received: a finished cast or an instant.", nil,
    { row("actionType", "integer?", "ActionType; nothing before the first action."), row("actionId", "integer?", "Action ID."),
        row("secondsAgo", "number?", "Seconds since.") }, nil, "lastUsed")
add("actions", "Actions.GetAnimationLock", "GetAnimationLock", "function",
    "Actions.GetAnimationLock(): number?", "Animation lock in seconds.", nil,
    { row("seconds", "number?", "Seconds left.") }, nil, "animationLock")
add("actions", "Actions.GetQueued", "GetQueued", "function",
    "Actions.GetQueued(): boolean, integer?, integer?, integer?", "Queued action; nothing when unavailable.", nil, {
        row("queued", "boolean", "Action queued."), row("actionType", "integer?", "ActionType value."),
        row("actionId", "integer?", "Action ID."), row("targetId", "integer?", "Target object ID."),
    }, nil, "queued")
add("actions", "Actions.IsQueuedReady", "IsQueuedReady", "function",
    "Actions.IsQueuedReady(): boolean?", "Queued action is ready.", nil,
    { row("ready", "boolean?", "Ready to run.") }, nil, "queuedReady")
add("actions", "Actions.GetHotbarActions", "GetHotbarActions", "function",
    "for index, actionId in Actions.GetHotbarActions() do ... end",
    "Unique combat action IDs on live hotbars.", nil, {
        row("index", "integer", "Position in the unique hotbar list."),
        row("actionId", "integer", "Combat action ID."),
    }, "hotbarActions").returnsLabel = "Yields"
add("actions", "Actions.GetGauge", "GetGauge", "function",
    "Actions.GetGauge(): Api.JobGauge?",
    "The current job's gauge: one reused handle with a named property per value (gauge.SoulVoice). " ..
        "Properties of other jobs are nil. Shown for your job.", nil,
    { row("gauge", "Api.JobGauge?", "Reused handle, or nil while the job has no gauge.") }, nil, "gauge")
add("actions", "Actions.GaugeFields", "GaugeFields", "read-only table",
    "Actions.GaugeFields: table<integer, string[]>",
    "Gauge property names per ClassJob row, in game order. Timers are milliseconds, flags raw bit fields.", nil,
    { row("names", "string[]", "Property names of one ClassJob row.") }, nil, "gaugeFields")
add("actions", "Actions.CancelCast", "CancelCast", "function",
    "Actions.CancelCast(): boolean, string", "Request cast cancellation.", nil,
    { row("submitted", "boolean", "Request sent."), row("result", "string", "Submitted or Unavailable.") }, "cancelCast")
add("actions", "Actions.Use", "Use", "function",
    "Actions.Use(actionType: integer, actionId: integer, target?: Api.Entity|integer): boolean, string",
    "Uses an action. Without a target the game uses you, where the action allows it.",
    { typeId, actionId, commandTarget }, commandResult, "use")
add("actions", "Actions.GetJobKit", "GetJobKit", "function",
    "Actions.GetJobKit(classJobId?: integer, pvp?: boolean): Api.JobKitAction[]?",
    "The actions of a job with their tags, sorted by level: job and role actions and follow-ups " ..
        "such as Paradox, including ones not unlocked yet. API-Lib.",
    { row("classJobId", "integer?", "Defaults to the current job."), row("pvp", "boolean?", "PvP actions.") },
    { row("kit", "Api.JobKitAction[]?", "Kit actions; nil while no character is loaded and no job was given.") }, "jobKit")
add("actions", "Actions.GetJobKitAction", "GetJobKitAction", "function",
    "Actions.GetJobKitAction(actionId: integer, classJobId?: integer, pvp?: boolean): Api.JobKitAction?",
    "One action of a job kit by ID. API-Lib.",
    { actionId, row("classJobId", "integer?", "Defaults to the current job."), row("pvp", "boolean?", "PvP actions.") },
    { row("action", "Api.JobKitAction?", "Nil when the kit does not list it.") }).example =
    "local entry = Actions.GetJobKitAction(7505)\nif entry then log(entry.name, entry.tags) end"
add("actions", "Actions.GetLearnedEffects", "GetLearnedEffects", "function",
    "Actions.GetLearnedEffects(actionId: integer, sessionOnly?: boolean): Api.LearnedEffects?",
    "What an action does in combat, learned while the Combat inspector's " ..
        "\"Learn from combat\" switch is on (off by default): uses, targets hit, damage, heals, statuses it applies or " ..
        "removes, and tags such as dot or partyBuff. Learned from every player in view and kept across " ..
        "sessions. Use it to tell what an action really does, for example which statuses it applies.",
    { actionId, row("sessionOnly", "boolean?", "Only what was learned since the DLL loaded.") },
    { row("effects", "Api.LearnedEffects?", "Nil until the action was seen. effects:IterateStatuses(kind) " ..
        "and effects:IterateTags() list the statuses and tags.") }, "learnedEffects")
add("actions", "Actions.IsLearningEffects", "IsLearningEffects", "function",
    "Actions.IsLearningEffects(): boolean",
    "Whether the combat learner records what players' actions do. Off by default.",
    {}, { row("learning", "boolean", "False also when there is no learner.") }, nil, "learningEffects")
add("actions", "Actions.SetLearningEffects", "SetLearningEffects", "function",
    "Actions.SetLearningEffects(enabled: boolean): boolean",
    "Switches the combat learner on or off; saved with its knowledge file, shared by every client. " ..
        "The Combat inspector's brain button does the same.",
    { row("enabled", "boolean", "True to record.") },
    { row("changed", "boolean", "False when there is no learner.") }).sideEffect = "Changes the learner for every client."
add("actions", "Actions.ForgetAllLearnedEffects", "ForgetAllLearnedEffects", "function",
    "Actions.ForgetAllLearnedEffects(): boolean",
    "Deletes everything the combat learner saw, all time and this session, with its knowledge file. Cannot be undone; " ..
        "the Combat inspector's trash button does it after two clicks.",
    {}, { row("done", "boolean", "False when there is no learner.") }).sideEffect = "Deletes every learned action history."
add("actions", "Actions.PulseHotbarAction", "PulseHotbarAction", "function",
    "Actions.PulseHotbarAction(actionId: integer): boolean",
    "Plays the press animation on hotbar slots that hold the action. Does not use it.", { actionId },
    { row("pulsed", "boolean", "True when a visible hotbar holds the action.") }, "pulseHotbar")
add("actions", "Actions.UseOnGround", "UseOnGround", "function",
    "Actions.UseOnGround(actionType: integer, actionId: integer, x: number, y: number, z: number, target?: Api.Entity|integer): boolean, string",
    "Uses a ground-targeted action at a world position.", { typeId, actionId, row("x", "number", "World X."),
        row("y", "number", "World Y."), row("z", "number", "World Z."), commandTarget }, commandResult, "useOnGround")

local blueMage = add("actions", "Actions.BlueMage", "BlueMage", "table",
    "Actions.BlueMage: Api.Actions.BlueMage", "Blue Mage action slots.")
blueMage.children = { {
    id = "Actions.BlueMage.GetSlot", name = "GetSlot", kind = "function",
    signature = "Actions.BlueMage.GetSlot(slot: integer): integer?",
    summary = "Blue Mage spell ID in slot 1 to Actions.BlueMage.SlotCount.",
    parameters = { row("slot", "integer", "Slot, 1 to Actions.BlueMage.SlotCount.") },
    returns = { row("actionId", "integer?", "Spell ID, zero when empty, nil when unavailable.") }, action = "blueMageSlot",
} }

local beastmaster = add("actions", "Actions.Beastmaster", "Beastmaster", "table",
    "Actions.Beastmaster: Api.Actions.Beastmaster", "Beastmaster pets. The gauge is Actions.GetGauge.")
beastmaster.children = {}
local function addBeastmaster(name, signature, summary, parameters, returns, action, liveKey)
    local member = {
        id = "Actions.Beastmaster." .. name, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    beastmaster.children[#beastmaster.children + 1] = member
    return member
end
for _, spec in ipairs({ { "MaxPetId", "Highest pet ID the game counts." }, { "SlotCount", "Selected pet slots." } }) do
    beastmaster.children[#beastmaster.children + 1] = {
        id = "Actions.Beastmaster." .. spec[1], name = spec[1], kind = "integer constant",
        signature = "Actions.Beastmaster." .. spec[1] .. ": integer", summary = spec[2],
        liveKey = "beastmaster." .. spec[1],
    }
end
local beastmasterState = {
    id = "Actions.Beastmaster.PetListState", name = "PetListState", kind = "read-only table",
    signature = "Actions.Beastmaster.PetListState: Api.Actions.Beastmaster.PetListState",
    summary = "Pet list request states.", children = {},
}
for _, name in ipairs({ "None", "Requested", "Received" }) do
    beastmasterState.children[#beastmasterState.children + 1] = {
        id = beastmasterState.id .. "." .. name, name = name, kind = "integer constant",
        signature = beastmasterState.id .. "." .. name .. ": integer",
        liveKey = "beastmaster.PetListState." .. name,
    }
end
beastmaster.children[#beastmaster.children + 1] = beastmasterState
local beastmasterGetters = {
    { "GetPetListState", "integer?", "PetListState value, or nil while unreadable." },
    { "GetUnlockedPetCount", "integer?", "Unlocked pet count; nil until the list is received." },
}
for _, spec in ipairs(beastmasterGetters) do
    addBeastmaster(spec[1], "Actions.Beastmaster." .. spec[1] .. "(): " .. spec[2],
        spec[3], nil, { row("value", spec[2], spec[3]) }, "beastmaster" .. spec[1],
        "beastmaster." .. spec[1])
end
local petIdInput = row("petId", "integer", "Pet ID, 1 to MaxPetId.")
local petSlotInput = row("slot", "integer", "Slot, 1 to SlotCount.")
addBeastmaster("IsPetUnlocked", "Actions.Beastmaster.IsPetUnlocked(petId: integer): boolean?",
    "Check one pet unlock.", { petIdInput }, { row("unlocked", "boolean?", "Nil until the list is received.") },
    "beastmasterIsPetUnlocked")
addBeastmaster("GetUnlockedPets", "Actions.Beastmaster.GetUnlockedPets(): integer[]?",
    "Unlocked pet IDs in ascending order. API-Lib.", nil,
    { row("petIds", "integer[]?", "New table, or nil until the list is received.") }, "beastmasterGetUnlockedPets")
addBeastmaster("GetSelectedPet", "Actions.Beastmaster.GetSelectedPet(slot: integer): integer?",
    "Pet ID in a selected slot.", { petSlotInput },
    { row("petId", "integer?", "Pet ID, 0 for an empty slot, nil while unreadable.") }, "beastmasterGetSelectedPet")
local requestResult = { row("submitted", "boolean", "Request sent."),
    row("status", "string", "Submitted, Pending, Rejected, Unavailable or NativeFault.") }
addBeastmaster("RequestPetList", "Actions.Beastmaster.RequestPetList(): boolean, string",
    "Request the pet list once per session.", nil, requestResult, "beastmasterRequestPetList")
local slotResult = { row("submitted", "boolean", "Request sent."),
    row("status", "string", "Submitted, Rejected (locked pet or refused), Unavailable or NativeFault.") }
addBeastmaster("SetSelectedPets", "Actions.Beastmaster.SetSelectedPets(first: integer, second: integer, third: integer): boolean, string",
    "Replace all pet slots; 0 empties a slot.", {
        row("first", "integer", "First pet ID, or 0."),
        row("second", "integer", "Second pet ID, or 0."),
        row("third", "integer", "Third pet ID, or 0."),
    }, slotResult, "beastmasterSetSelectedPets")
addBeastmaster("SetSelectedPet", "Actions.Beastmaster.SetSelectedPet(slot: integer, petId: integer): boolean, string",
    "Set one slot and keep the others. API-Lib.", { petSlotInput, petIdInput }, slotResult, "beastmasterSetSelectedPet")
addBeastmaster("ClearSelectedPet", "Actions.Beastmaster.ClearSelectedPet(slot: integer): boolean, string",
    "Empty one slot and keep the others. API-Lib.", { petSlotInput }, slotResult, "beastmasterClearSelectedPet")
local snapshotFields = {
    { "ActionId", "integer?", "Action ID, as passed to GetAction." },
    { "ActionType", "integer?", "ActionType value." },
    { "Name", "string?", "Name from the type's Data.bin sheet." },
    { "IconId", "integer?", "Icon from the type's Data.bin sheet." },
    { "Cost", "integer?", "Current resource cost." },
    { "AdjustedId", "integer?", "Trait-adjusted action ID; the ID shown after an upgrade trait." },
    { "SpellId", "integer?", "Action sheet row the game resolves; equals ActionId for ActionType.Action." },
    { "CooldownGroup", "integer?", "Recast group ID." },
    { "CurrentCharges", "integer?", "Current charges." },
    { "MaxCharges", "integer?", "Maximum charges." },
    { "AdjustedCastTime", "integer?", "Adjusted cast time in milliseconds." },
    { "AdjustedCooldown", "integer?", "Adjusted recast time in milliseconds." },
    { "CooldownElapsed", "integer?", "Elapsed recast time in milliseconds." },
    { "IsOnCooldown", "boolean?", "Action is on cooldown." },
    { "IsHighlighted", "boolean?", "Action is highlighted." },
    { "IsGroundTargeted", "boolean?", "Action targets the ground." },
    { "IsInRange", "boolean?", "Current target is in range." },
}
for _, spec in ipairs(snapshotFields) do
    add("action", "Action." .. spec[1], spec[1], "property",
        "action." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "action." .. spec[1])
end
add("action", "Action.GetUseStatus", "GetUseStatus", "function",
    "action:GetUseStatus(target?: Api.Entity|integer): integer?",
    "The game's usability code; 0 means usable. Range and line of sight are not part of it.",
    { row("target", "(Api.Entity|integer)?", "Entity or object ID; only a few actions check it.") }, statusResult, "snapshotStatus")
add("action", "Action.CanUseOnTarget", "CanUseOnTarget", "function",
    "action:CanUseOnTarget(target?: Api.Entity|integer): boolean?",
    "Whether the action may target this object, such as an enemy for an attack.", { objectTarget },
    { row("canUse", "boolean?", "Nil when the object is missing or the action is not ActionType.Action.") }, "canUseOnTarget")
add("action", "Action.GetInRangeOrLoS", "GetInRangeOrLoS", "function",
    "action:GetInRangeOrLoS(target: Api.Entity|integer, source?: Api.Entity|integer): integer?",
    "Range, facing and line-of-sight check from source to target.",
    { row("target", "Api.Entity|integer", "Entity or object ID."),
        row("source", "(Api.Entity|integer)?", "Entity or object ID; nil means you.") },
    { row("status", "integer?", "0 in range and in sight, 562 sight blocked, 565 not facing the target, " ..
        "566 out of range. On yourself only range counts, so it is 0. Nil when an object is missing or the " ..
        "action is not ActionType.Action.") }, "rangeStatus")
local staticFields = {
    { "Name", "string", "Action name." }, { "Icon", "integer", "Icon ID." },
    { "ActionCategory", "integer", "ActionCategory sheet ID." },
    { "ClassJob", "integer", "ClassJob sheet ID." },
    { "ClassJobLevel", "integer", "Required job level." },
    { "Cast100ms", "integer", "Base cast time in 100 ms units." },
    { "Recast100ms", "integer", "Base recast time in 100 ms units." },
    { "Range", "integer", "Base range." }, { "EffectRange", "integer", "Effect radius." },
    { "MaxCharges", "integer", "Base maximum charges." },
    { "CastType", "integer", "CastType value." },
    { "CanTargetSelf", "boolean", "Can target self." },
    { "CanTargetParty", "boolean", "Can target party." },
    { "CanTargetHostile", "boolean", "Can target enemies." },
    { "IsPvP", "boolean", "PvP action." },
    { "Action", "integer", "Linked Action row ID for PetAction." },
}
local static = add("action", "Actions.StaticData", "Static data", "table",
    "Actions.GetActionData(action): Api.GameData.CachedRow?",
    "Cached game data for the selected action.")
static.children = {}
for _, spec in ipairs(staticFields) do
    static.children[#static.children + 1] = {
        id = "ActionData." .. spec[1], name = spec[1], kind = "static property",
        signature = "Actions.GetActionData(action)." .. spec[1] .. ": " .. spec[2] .. "?",
        summary = spec[3], liveKey = "static." .. spec[1], staticData = true,
    }
end
local queryExample = [[
-- Create once (OnLoad); reuse it every update.
local query = Actions.CreateQuery()
query:Add(ActionValue.IsUsable,
    ValueCompare.Equal, true)
query:SetTarget(Target.Get())
for action in Actions.Iterate(query) do
    log(action.ActionId, action.Name)
end]]
add("iterator", "Actions.CreateQuery", "CreateQuery", "function",
    "Actions.CreateQuery(): Api.ActionQuery", "Create an empty AND query.", nil,
    { row("query", "Api.ActionQuery", "Reusable query.") }).example = queryExample
local iterate = add("iterator", "Actions.Iterate", "Iterate", "function",
    "for action in Actions.Iterate(query) do ... end",
    "Unique combat actions on live hotbars; at most 288.",
    { row("query", "Api.ActionQuery", "Action query.") },
    { row("action", "Api.Action", "Matching action.") }, "iterate")
iterate.returnsLabel = "Yields"
iterate.sideEffect = "Runs the chosen example query and lists its actions."
iterate.example = queryExample
add("iterator", "ActionQuery.Add", "Add", "function",
    "query:Add(field: integer, comparison: integer, value: boolean|integer)",
    "Add an AND condition; at most 32.", {
        row("field", "integer", "ActionValue field."),
        row("comparison", "integer", "ValueCompare operation."),
        row("value", "boolean|integer", "Field value."),
    }).example = "query:Add(ActionValue.CurrentCharges,\n    ValueCompare.Greater, 0)"
add("iterator", "ActionQuery.Remove", "Remove", "function",
    "query:Remove(field: integer)", "Remove all conditions for a field.",
    { row("field", "integer", "ActionValue field.") }).example = "query:Remove(ActionValue.IsUsable)"
add("iterator", "ActionQuery.Clear", "Clear", "function",
    "query:Clear()", "Remove all conditions.").example = "query:Clear()"
add("iterator", "ActionQuery.SetTarget", "SetTarget", "function",
    "query:SetTarget(target?: Api.Entity|integer)",
    "Sets the target of UseStatus and IsUsable conditions.",
    { row("target", "(Api.Entity|integer)?", "Entity or object ID; nil means no target.") }).example =
    "query:SetTarget(Target.Get())\nquery:SetTarget(nil) -- no target"
add("iterator", "ActionQuery.GetTarget", "GetTarget", "function",
    "query:GetTarget(): integer?", "Target of UseStatus and IsUsable conditions.", nil,
    { row("targetId", "integer?", "Object ID; nil while no target is set.") }).example = "local targetId = query:GetTarget()"
add("iterator", "ActionQuery.GetConditionCount", "GetConditionCount", "function",
    "query:GetConditionCount(): integer", "Current condition count (0 to 32).", nil,
    { row("count", "integer", "Condition count.") }).example = "local count = query:GetConditionCount()"

-- Calls that change game or addon state.
local commandIds = {
    ["Actions.CancelCast"] = true, ["Actions.Use"] = true, ["Actions.UseOnGround"] = true,
    ["Actions.PulseHotbarAction"] = true,
    ["Actions.SetLearningEffects"] = true, ["Actions.ForgetAllLearnedEffects"] = true,
    ["Actions.Beastmaster.RequestPetList"] = true, ["Actions.Beastmaster.SetSelectedPets"] = true,
    ["Actions.Beastmaster.SetSelectedPet"] = true, ["Actions.Beastmaster.ClearSelectedPet"] = true,
}
local function markCommands(list)
    for _, member in ipairs(list) do
        if commandIds[member.id] then
            member.command = true
        end
        if member.children then
            markCommands(member.children)
        end
    end
end
markCommands(members)
ApiExplorerRegistry.Register(group)

local actionTypeLabels = {}
local actionTypeValues = {}
for value = 1, 255 do
    local name = ActionTypeNames[value]
    if name then
        actionTypeLabels[#actionTypeLabels + 1] = name
        actionTypeValues[#actionTypeValues + 1] = value
    end
end

-- The example queries of Actions.Iterate. A preset with a target sets your
-- current target as the target of its IsUsable condition.
local queryPresets = {
    { label = "All hotbar actions", conditions = {} },
    { label = "Usable now, no target", conditions = { { "IsUsable", "Equal", true } } },
    { label = "Usable on your target", target = true, conditions = { { "IsUsable", "Equal", true } } },
    { label = "On cooldown", conditions = { { "IsOnCooldown", "Equal", true } } },
    { label = "With charges", conditions = { { "MaxCharges", "Greater", 1 } } },
    { label = "Highlighted", conditions = { { "IsHighlighted", "Equal", true } } },
    { label = "Ground targeted", conditions = { { "IsGroundTargeted", "Equal", true } } },
}
local queryPresetLabels = {}
for index, preset in ipairs(queryPresets) do
    queryPresetLabels[index] = preset.label
end

local function named(value, names)
    return names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

local function actionName(actionIdValue)
    local action = Actions.GetAction(ActionType.Action, actionIdValue)
    return action and action.Name or "(unnamed)"
end

-- Members that take a target. Commands and GetUseStatus accept no target; object checks
-- need one, so "none" falls back to you there.
local targetActions = {
    use = "none", useOnGround = "none", snapshotStatus = "none",
    canUseOnTarget = "object", rangeStatus = "object",
}
local function effectiveTargetMode(state, action)
    if state.targetMode == "none" and targetActions[action] == "object" then
        return "player"
    end
    return state.targetMode
end

-- The target argument for a mode: nil for none, else an object ID. The second value
-- names the object, or explains why it is missing.
local function targetFor(mode)
    if mode == "none" then
        return nil, "nil"
    end
    if mode == "target" then
        local target = Target.Get()
        if target and target.ObjectId then
            return target.ObjectId, tostring(target.ObjectId) .. " (" .. tostring(target.Name or "?") .. ")"
        end
        return nil, "You have no target."
    end
    local player = Entities.GetPlayer()
    if player and player.ObjectId then
        return player.ObjectId, tostring(player.ObjectId) .. " (" .. tostring(player.Name or "?") .. ")"
    end
    return nil, "No character is loaded."
end

local RANGE_STATUS_NAMES = { [0] = "in range and in sight", [562] = "sight blocked",
    [565] = "not facing the target", [566] = "out of range" }

-- Picker entries: the current job's kit, then hotbar actions outside it.
local function buildPickerEntries(app)
    local entries = {}
    local seen = {}
    local ok, kit = app:CheckedCall("Actions", "Actions.GetJobKit", Actions.GetJobKit)
    if ok and kit then
        for _, entry in ipairs(kit) do
            if not seen[entry.actionId] then
                seen[entry.actionId] = true
                entries[#entries + 1] = {
                    id = entry.actionId,
                    label = string.format("Lv %d  %s  (%d)", entry.level, entry.name, entry.actionId),
                    search = string.lower(entry.name) .. " " .. tostring(entry.actionId),
                }
            end
        end
    end
    app:CheckedCall("Actions", "Actions.GetHotbarActions", function()
        for _, id in Actions.GetHotbarActions() do
            if not seen[id] then
                seen[id] = true
                local name = actionName(id)
                entries[#entries + 1] = {
                    id = id,
                    label = string.format("Hotbar  %s  (%d)", name, id),
                    search = string.lower(name) .. " " .. tostring(id),
                }
            end
        end
    end)
    return entries
end

-- The picker shows the entries that match the filter; its first label counts them.
-- pickIndex follows the chosen action, so the picker shows it when it is listed.
local function filterPickerEntries(state)
    local needle = string.lower(state.pickerFilter)
    local visible = {}
    for _, entry in ipairs(state.pickerEntries) do
        if needle == "" or string.find(entry.search, needle, 1, true) then
            visible[#visible + 1] = entry
        end
    end
    local labels = { Theme.Count(#visible, "kit or hotbar action") }
    state.pickIndex = 0
    for index, entry in ipairs(visible) do
        labels[index + 1] = entry.label
        if state.actionType == ActionType.Action and entry.id == state.actionId then
            state.pickIndex = index
        end
    end
    state.pickerVisible = visible
    state.pickerLabels = labels
end

local function actionSnapshot(app, state)
    if state.actionId < 1 or state.actionType < 1 then
        return nil, "Choose a nonzero action type and ID."
    end
    local ok, snapshot = app:CheckedCall("Actions", "Actions.GetAction",
        Actions.GetAction, state.actionType, state.actionId)
    if not ok then return nil, App.FormatResult(snapshot) end
    if not snapshot then return nil, "No action handle is available." end
    return snapshot
end

function ActionsApiExplorer.Create(app, state)
    state.actionType = ActionType.Action
    state.actionId = 1
    state.actionLabel = ""
    state.dutySlot = 1
    state.blueMageSlot = 1
    state.petSlot, state.petId = 1, 1
    state.petFirst, state.petSecond, state.petThird = 0, 0, 0
    state.cooldownGroup = 0
    state.targetMode = "none"
    state.x, state.y, state.z = 0, 0, 0
    state.kitJobId = 0
    state.kitPvp = false
    state.sessionOnly = false
    state.queryPreset = 0
    state.pickerEntries = {}
    state.pickerFilter = ""
    state.pickerJobId = nil
    filterPickerEntries(state)
    state.staticKey = nil
    state.staticRow = nil
    state.nextActionRefreshAt = 0
    local ok, query = app:CheckedCall("Actions", "Actions.CreateQuery", Actions.CreateQuery)
    state.query = ok and query or nil
end

local function clampSlot(value, maximum)
    return math.max(1, math.min(maximum, value))
end

function ActionsApiExplorer.Apply(app, state, pending)
    if pending.pickIndex ~= nil and state.pickerVisible[pending.pickIndex] then
        pending.actionType = ActionType.Action
        pending.actionId = state.pickerVisible[pending.pickIndex].id
    end
    if pending.actionType ~= nil or pending.actionId ~= nil then
        if pending.actionType ~= nil then state.actionType = pending.actionType end
        if pending.actionId ~= nil then
            state.actionId = math.max(0, math.min(4294967295, pending.actionId))
        end
        state.staticKey = nil
        state.staticRow = nil
        state.nextActionRefreshAt = 0
        filterPickerEntries(state)
    end
    if pending.pickerFilter ~= nil then
        state.pickerFilter = pending.pickerFilter
        filterPickerEntries(state)
    end
    local maxPetId = Actions.Beastmaster.MaxPetId
    local petSlots = Actions.Beastmaster.SlotCount
    if pending.dutySlot ~= nil then state.dutySlot = clampSlot(pending.dutySlot, 2) end
    if pending.blueMageSlot ~= nil then state.blueMageSlot = clampSlot(pending.blueMageSlot, Actions.BlueMage.SlotCount or 24) end
    if pending.petSlot ~= nil then state.petSlot = clampSlot(pending.petSlot, petSlots) end
    if pending.petId ~= nil then state.petId = clampSlot(pending.petId, maxPetId) end
    if pending.petFirst ~= nil then state.petFirst = math.max(0, math.min(maxPetId, pending.petFirst)) end
    if pending.petSecond ~= nil then state.petSecond = math.max(0, math.min(maxPetId, pending.petSecond)) end
    if pending.petThird ~= nil then state.petThird = math.max(0, math.min(maxPetId, pending.petThird)) end
    if pending.cooldownGroup ~= nil then state.cooldownGroup = math.max(0, math.min(255, pending.cooldownGroup)) end
    if pending.kitJobId ~= nil then state.kitJobId = math.max(0, math.min(255, pending.kitJobId)) end
    if pending.kitPvp ~= nil then state.kitPvp = pending.kitPvp == true end
    if pending.sessionOnly ~= nil then state.sessionOnly = pending.sessionOnly == true end
    if pending.targetMode ~= nil then state.targetMode = pending.targetMode end
    if pending.x ~= nil then state.x = pending.x end
    if pending.y ~= nil then state.y = pending.y end
    if pending.z ~= nil then state.z = pending.z end
    if pending.queryPreset ~= nil then
        state.queryPreset = math.max(0, math.min(#queryPresets - 1, pending.queryPreset))
    end
end

local function refreshActionsSection(app)
    local ok, value = app:CheckedCall("Actions", "Actions.IsQueuedReady", Actions.IsQueuedReady)
    app.live.queuedReady = ok and App.Display(value) or "Unavailable"
    ok, value = app:CheckedCall("Actions", "Actions.IsLearningEffects", Actions.IsLearningEffects)
    app.live.learningEffects = ok and App.Display(value) or "Unavailable"
    ok, value = app:CheckedCall("Actions", "Actions.GetAnimationLock", Actions.GetAnimationLock)
    app.live.animationLock = ok and App.Display(value) .. " s" or "Unavailable"
    local comboOk, seconds, id = app:CheckedCall("Actions", "Actions.GetCombo", Actions.GetCombo)
    app.live.combo = comboOk and (App.Display(seconds) .. " s; action " ..
        (id and id > 0 and (tostring(id) .. " (" .. actionName(id) .. ")") or App.Display(id))) or "Unavailable"
    local lastOk, lastType, lastId, lastAgo = app:CheckedCall("Actions", "Actions.GetLastUsed", Actions.GetLastUsed)
    app.live.lastUsed = lastOk and (App.Display(named(lastType, ActionTypeNames)) .. ", " .. App.Display(lastId) .. "; "
        .. (lastAgo and string.format("%.1f s ago", lastAgo) or "none yet")) or "Unavailable"
    local queuedOk, queued, actionType, actionIdValue, target = app:CheckedCall("Actions", "Actions.GetQueued", Actions.GetQueued)
    app.live.queued = queuedOk and (App.Display(queued) .. "; " .. App.Display(named(actionType, ActionTypeNames)) ..
        ", " .. App.Display(actionIdValue) .. "; target " .. App.Display(target)) or "Unavailable"
    for _, spec in ipairs(beastmasterGetters) do
        local method = Actions.Beastmaster[spec[1]]
        local readOk, result = app:CheckedCall("Actions", "Actions.Beastmaster." .. spec[1], method)
        app.live["beastmaster." .. spec[1]] = readOk and App.Display(result) or "Unavailable"
    end
    app.live["beastmaster.MaxPetId"] = tostring(Actions.Beastmaster.MaxPetId)
    app.live["beastmaster.SlotCount"] = tostring(Actions.Beastmaster.SlotCount)
    for name, stateValue in pairs(Actions.Beastmaster.PetListState) do
        app.live["beastmaster.PetListState." .. name] = tostring(stateValue)
    end
    local gaugeOk, gaugeText = app:CheckedCall("Actions", "Actions.GetGauge", function()
        local gauge = Actions.GetGauge()
        local names = gauge and Actions.GaugeFields[gauge.ClassJobId]
        if not names then return "No gauge for this job" end
        local parts = {}
        for index = 1, #names do
            parts[index] = names[index] .. " " .. App.Display(gauge[names[index]])
        end
        return table.concat(parts, ", ")
    end)
    app.live.gauge = gaugeOk and gaugeText or App.FormatResult(gaugeText)
    local jobs = 0
    for _ in pairs(Actions.GaugeFields) do jobs = jobs + 1 end
    app.live.gaugeFields = tostring(jobs) .. " jobs"
end

-- The picker lists the kit of the current job: rebuilt when the job changes.
local function refreshPicker(app, state)
    local ok, player = app:CheckedCall("Actions", "Actions.GetJobKit", Entities.GetPlayer)
    local jobId = ok and player and player.ClassJobId or nil
    if jobId ~= state.pickerJobId then
        state.pickerJobId = jobId
        state.pickerEntries = buildPickerEntries(app)
        filterPickerEntries(state)
    end
end

function ActionsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Actions" then return end
    if app.selectedTabId == "actions" then
        refreshActionsSection(app)
        return
    end
    if app.selectedTabId ~= "action" then return end
    local now = MonotonicNow()
    if now < state.nextActionRefreshAt then return end
    state.nextActionRefreshAt = now + 500
    refreshPicker(app, state)
    local snapshot, failure = actionSnapshot(app, state)
    state.actionLabel = snapshot and (tostring(snapshot.Name or "(unnamed)") .. ", icon " .. App.Display(snapshot.IconId)) or failure

    for _, spec in ipairs(snapshotFields) do
        local key = "action." .. spec[1]
        if snapshot then
            local ok, value = app:CheckedCall("Actions", "Action." .. spec[1],
                function() return snapshot[spec[1]] end)
            if spec[1] == "ActionType" then
                value = named(value, ActionTypeNames)
            end
            app.live[key] = ok and App.Display(value) or "Unavailable"
        else
            app.live[key] = failure
        end
    end
    local staticKey = tostring(state.actionType) .. "/" .. tostring(state.actionId)
    if state.staticKey ~= staticKey then
        state.staticRow = nil
        if snapshot then
            local ok, data = app:CheckedCall("Actions", "Actions.GetActionData", Actions.GetActionData, snapshot)
            if ok then
                state.staticRow = data
                state.staticKey = staticKey
            end
        end
    end
    for _, spec in ipairs(staticFields) do
        app.live["static." .. spec[1]] = state.staticRow and App.Display(state.staticRow[spec[1]]) or "n/a"
    end
end

-- Runs the chosen example query and lists its actions.
local function runQuery(app, state)
    if not state.query then
        return "No query is available."
    end
    local preset = queryPresets[state.queryPreset + 1]
    local target = nil
    if preset.target then
        local targetText
        target, targetText = targetFor("target")
        if not target then
            return targetText
        end
    end
    local result = App.TableResult({ "ActionId", "Name", "CurrentCharges", "MaxCharges", "IsOnCooldown", "IsHighlighted" })
    -- Publish the list only after the whole iteration succeeded.
    local ok, failure = app:CheckedCall("Actions", "Actions.Iterate", function()
        state.query:Clear()
        for _, condition in ipairs(preset.conditions) do
            state.query:Add(ActionValue[condition[1]], ValueCompare[condition[2]], condition[3])
        end
        state.query:SetTarget(target)
        for action in Actions.Iterate(state.query) do
            App.AddRow(result, action.ActionId, action.Name, action.CurrentCharges, action.MaxCharges,
                action.IsOnCooldown, action.IsHighlighted)
        end
    end)
    if not ok then
        return "Iteration failed; partial results discarded: " .. App.FormatResult(failure)
    end
    result.note = preset.label .. ": " .. Theme.Count(#result.rows, "action")
    result.empty = "No hotbar action matches."
    return result
end

local function listHotbar(app)
    local result = App.TableResult({ "index", "actionId", "name" })
    result.empty = "No hotbar actions."
    local ok, failure = app:CheckedCall("Actions", "Actions.GetHotbarActions", function()
        for index, id in Actions.GetHotbarActions() do
            App.AddRow(result, index, id, actionName(id))
        end
    end)
    if not ok then return "Iteration failed; partial results discarded: " .. App.FormatResult(failure) end
    return result
end

local function listJobKit(app, state)
    local jobId = state.kitJobId > 0 and state.kitJobId or nil
    local ok, kit = app:CheckedCall("Actions", "Actions.GetJobKit", Actions.GetJobKit, jobId, state.kitPvp)
    if not ok then return App.FormatResult(kit) end
    if not kit then return app:ReturnsResult("Actions", "jobKit", nil) end
    local result = App.TableResult({ "level", "actionId", "name", "category", "tags" })
    result.empty = "The kit is empty."
    for _, entry in ipairs(kit) do
        -- Kit entries are read-only views; copy the tags for table.concat.
        local tags = {}
        for _, tag in ipairs(entry.tags) do tags[#tags + 1] = tag end
        App.AddRow(result, entry.level, entry.actionId, entry.name, entry.category, table.concat(tags, ", "))
    end
    return result
end

local function learnedEffects(app, state)
    local result = App.TableResult({ "Field", "Value" })
    local ok, failure = app:CheckedCall("Actions", "Actions.GetLearnedEffects", function()
        local effects = Actions.GetLearnedEffects(state.actionId, state.sessionOnly)
        if not effects then
            result.empty = "Not seen yet. Use the action while \"Learn from combat\" is on (Combat inspector)."
            return
        end
        for _, field in ipairs({ "ActionId", "Uses", "TargetsPerUse", "DamageHits", "AverageDamage", "CriticalRate",
            "DirectHitRate", "HealHits", "AverageHeal", "ComboNext", "AnimationLock" }) do
            App.AddRow(result, field, effects[field])
        end
        local tags = {}
        for _, tag in effects:IterateTags() do tags[#tags + 1] = tag end
        App.AddRow(result, "IterateTags()", table.concat(tags, ", "))
        for _, kind in ipairs({ "self", "friendly", "hostile", "removed" }) do
            local statuses = {}
            for statusId, count in effects:IterateStatuses(kind) do
                statuses[#statuses + 1] = tostring(statusId) .. " x" .. string.format("%.0f", count)
            end
            App.AddRow(result, "IterateStatuses(\"" .. kind .. "\")", table.concat(statuses, ", "))
        end
    end)
    return ok and result or App.FormatResult(failure)
end

local function actionDataRows(app, state)
    local snapshot, failure = actionSnapshot(app, state)
    if not snapshot then return failure end
    local ok, data = app:CheckedCall("Actions", "Actions.GetActionData", Actions.GetActionData, snapshot)
    if not ok then return App.FormatResult(data) end
    if not data then return app:ReturnsResult("Actions", "actionData", nil) end
    local names = {}
    for name in pairs(data) do names[#names + 1] = tostring(name) end
    table.sort(names)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        App.AddRow(result, name, data[name])
    end
    return result
end

local beastmasterMethods = {
    beastmasterGetPetListState = "GetPetListState", beastmasterGetUnlockedPetCount = "GetUnlockedPetCount",
    beastmasterIsPetUnlocked = "IsPetUnlocked",
    beastmasterGetUnlockedPets = "GetUnlockedPets", beastmasterGetSelectedPet = "GetSelectedPet",
    beastmasterRequestPetList = "RequestPetList", beastmasterSetSelectedPets = "SetSelectedPets",
    beastmasterSetSelectedPet = "SetSelectedPet", beastmasterClearSelectedPet = "ClearSelectedPet",
}

local function runBeastmaster(app, state, action)
    local methodName = beastmasterMethods[action]
    local method = Actions.Beastmaster[methodName]
    local args = {}
    if action == "beastmasterIsPetUnlocked" then
        args[1] = state.petId
    elseif action == "beastmasterGetSelectedPet" or action == "beastmasterClearSelectedPet" then
        args[1] = state.petSlot
    elseif action == "beastmasterSetSelectedPet" then
        args[1], args[2] = state.petSlot, state.petId
    elseif action == "beastmasterSetSelectedPets" then
        args[1], args[2], args[3] = state.petFirst, state.petSecond, state.petThird
    end
    local ok, value, reason = app:CheckedCall("Actions", "Actions.Beastmaster." .. methodName,
        method, unpack(args))
    if not ok then return App.FormatResult(value) end
    if action == "beastmasterGetUnlockedPets" and value then
        local result = App.TableResult({ "index", "petId" })
        result.empty = "No unlocked pets."
        for index, petId in ipairs(value) do
            App.AddRow(result, index, petId)
        end
        return result
    end
    return app:ReturnsResult("Actions", action, value, reason)
end

-- The target argument of the action, its text for the result, and a reason when it is missing.
local function actionTarget(app, state, action)
    local mode = effectiveTargetMode(state, action)
    local ok, target, text = app:CheckedCall("Actions", "Target.Get", targetFor, mode)
    if not ok then return nil, nil, App.FormatResult(target) end
    if mode ~= "none" and not target then return nil, nil, text end
    return target, text
end

local function runActionMethod(app, state, action)
    if beastmasterMethods[action] then return runBeastmaster(app, state, action) end
    if action == "cancelCast" then
        local ok, submitted, result = app:CheckedCall("Actions", "Actions.CancelCast", Actions.CancelCast)
        return ok and app:ReturnsResult("Actions", action, submitted, result) or App.FormatResult(submitted)
    end
    if action == "jobKit" then return listJobKit(app, state) end
    if action == "learnedEffects" then return learnedEffects(app, state) end
    if action == "hotbarActions" then return listHotbar(app) end
    if action == "pulseHotbar" then
        local ok, value = app:CheckedCall("Actions", "Actions.PulseHotbarAction", Actions.PulseHotbarAction, state.actionId)
        return ok and app:ReturnsResult("Actions", action, value) or App.FormatResult(value)
    end
    if action == "dutyAction" then
        local ok, value = app:CheckedCall("Actions", "Actions.GetDutyActionId", Actions.GetDutyActionId, state.dutySlot)
        return ok and app:ReturnsResult("Actions", action, value and value > 0 and (tostring(value) .. " (" .. actionName(value) .. ")") or value)
            or App.FormatResult(value)
    end
    if action == "dutyCharges" then
        local ok, current, most = app:CheckedCall("Actions", "Actions.GetDutyActionCharges", Actions.GetDutyActionCharges, state.dutySlot)
        return ok and app:ReturnsResult("Actions", action, current, most) or App.FormatResult(current)
    end
    if action == "blueMageSlot" then
        local ok, value = app:CheckedCall("Actions", "Actions.BlueMage.GetSlot",
            Actions.BlueMage.GetSlot, state.blueMageSlot)
        return ok and app:ReturnsResult("Actions", action, value and value > 0 and (tostring(value) .. " (" .. actionName(value) .. ")") or value)
            or App.FormatResult(value)
    end
    if action == "cooldownDetail" then
        local ok, active, elapsed, total, cooldownAction = app:CheckedCall("Actions",
            "Actions.GetCooldownGroupDetail", Actions.GetCooldownGroupDetail, state.cooldownGroup)
        return ok and app:ReturnsResult("Actions", action, active, elapsed, total, cooldownAction) or App.FormatResult(active)
    end
    if state.actionId < 1 or state.actionType < 1 then return "Choose a nonzero action type and ID." end
    if action == "getAction" then
        local snapshot, failure = actionSnapshot(app, state)
        if not snapshot then return failure end
        -- The handle itself shows no values; the Action section reads them.
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "action.ActionId", snapshot.ActionId)
        App.AddRow(result, "action.ActionType", named(snapshot.ActionType, ActionTypeNames))
        App.AddRow(result, "action.Name", snapshot.Name)
        return result
    end
    if action == "actionData" then return actionDataRows(app, state) end
    local target, targetText, failure = nil, nil, nil
    if targetActions[action] then
        target, targetText, failure = actionTarget(app, state, action)
        if failure then return failure end
    end
    local ok, value, status
    if action == "snapshotStatus" or action == "canUseOnTarget" or action == "rangeStatus" then
        local snapshot, snapshotFailure = actionSnapshot(app, state)
        if not snapshot then return snapshotFailure end
        if action == "snapshotStatus" then
            ok, value = app:CheckedCall("Actions", "Action.GetUseStatus", snapshot.GetUseStatus, snapshot, target)
        elseif action == "canUseOnTarget" then
            ok, value = app:CheckedCall("Actions", "Action.CanUseOnTarget", snapshot.CanUseOnTarget, snapshot, target)
        else
            ok, value = app:CheckedCall("Actions", "Action.GetInRangeOrLoS", snapshot.GetInRangeOrLoS, snapshot, target)
            if ok then
                value = named(value, RANGE_STATUS_NAMES)
            end
        end
    elseif action == "use" then
        ok, value, status = app:CheckedCall("Actions", "Actions.Use", Actions.Use, state.actionType, state.actionId, target)
    elseif action == "useOnGround" then
        ok, value, status = app:CheckedCall("Actions", "Actions.UseOnGround", Actions.UseOnGround,
            state.actionType, state.actionId, state.x, state.y, state.z, target)
    else
        return "Unknown Actions action."
    end
    if not ok then return App.FormatResult(value) end
    local result = app:ReturnsResult("Actions", action, value, status)
    App.AddRow(result, "target passed", targetText)
    return result
end

function ActionsApiExplorer.Execute(app, state, action)
    if action == "iterate" then
        state.lastResult = runQuery(app, state)
        return
    end
    state.lastResult = runActionMethod(app, state, action)
end

-- What the rows of the Action section describe, and the inputs of each call.
local actionTypeInput = { key = "actionType", label = "actionType", type = "choice",
    options = actionTypeLabels, values = actionTypeValues }
local actionIdInput = { key = "actionId", label = "actionId", type = "int" }
group.subjects = {
    action = {
        actionTypeInput,
        actionIdInput,
        { key = "pickerFilter", label = "Find", type = "text", hint = "Name or ID",
            tooltip = "Filter the kit of your current job and your hotbar actions" },
        { key = "pickIndex", label = "Pick", type = "choice", optionsKey = "pickerLabels",
            tooltip = "Choose an action of your current job or from your hotbars" },
    },
}
group.subjectNote = "actionLabel"

local commandTargetInput = { key = "targetMode", label = "target", type = "choice",
    options = { "nil: the game chooses", "you", "your target" }, values = { "none", "player", "target" } }
local objectTargetInput = { key = "targetMode", label = "target", type = "choice",
    options = { "you", "your target" }, values = { "player", "target" },
    tooltip = "nil means you" }
local function intInput(key, label, tooltip)
    return { key = key, label = label, type = "int", tooltip = tooltip }
end
local dutySlotInput = intInput("dutySlot", "slot", "1 or 2")
local petSlotField = intInput("petSlot", "slot", "1 to Actions.Beastmaster.SlotCount")
local petIdField = intInput("petId", "petId", "1 to Actions.Beastmaster.MaxPetId")
group.inputs = {
    getAction = { actionTypeInput, actionIdInput },
    actionData = { actionTypeInput, actionIdInput },
    use = { actionTypeInput, actionIdInput, commandTargetInput },
    useOnGround = {
        actionTypeInput, actionIdInput,
        { key = "x", label = "x", type = "float" },
        { key = "y", label = "y", type = "float" },
        { key = "z", label = "z", type = "float" },
        commandTargetInput,
    },
    snapshotStatus = { commandTargetInput },
    canUseOnTarget = { objectTargetInput },
    rangeStatus = { objectTargetInput },
    pulseHotbar = { actionIdInput },
    learnedEffects = { actionIdInput, { key = "sessionOnly", label = "sessionOnly", type = "bool" } },
    jobKit = {
        intInput("kitJobId", "classJobId", "ClassJob row ID; 0 here means the current job"),
        { key = "kitPvp", label = "pvp", type = "bool" },
    },
    dutyAction = { dutySlotInput },
    dutyCharges = { dutySlotInput },
    blueMageSlot = { intInput("blueMageSlot", "slot", "1 to Actions.BlueMage.SlotCount") },
    cooldownDetail = { intInput("cooldownGroup", "group", "Recast group ID, 0 to 255") },
    iterate = { { key = "queryPreset", label = "query", type = "choice", options = queryPresetLabels,
        tooltip = "An example query; the Example above shows how to build one" } },
    beastmasterIsPetUnlocked = { petIdField },
    beastmasterGetSelectedPet = { petSlotField },
    beastmasterClearSelectedPet = { petSlotField },
    beastmasterSetSelectedPet = { petSlotField, petIdField },
    beastmasterSetSelectedPets = {
        intInput("petFirst", "first", "Pet ID, or 0"),
        intInput("petSecond", "second", "Pet ID, or 0"),
        intInput("petThird", "third", "Pet ID, or 0"),
    },
}

group.create = ActionsApiExplorer.Create
group.apply = ActionsApiExplorer.Apply
group.refresh = ActionsApiExplorer.Refresh
group.execute = ActionsApiExplorer.Execute
end
