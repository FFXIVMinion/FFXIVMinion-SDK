-- Native unlock checks and the Adventure join helpers. Checks show the Name
-- of their static row, read through GameData.GetCachedRow.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
UnlockApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Unlock", icon = Icons.Shield,
    source = "FFXIVMinion.d.lua / Unlock, UnlockConditionType",
    summary = "Character unlock checks and cached game data.",
    tabs = {
        { id = "checks", label = "Checks" },
        { id = "conditions", label = "Conditions" },
        { id = "achievements", label = "Achievements" },
        { id = "gathering", label = "Gathering" },
        { id = "data", label = "Data" },
    },
    members = {},
}

local native = {}
local function add(tab, id, name, signature, summary, parameters, resultType, maximum, defaultId, sheet)
    local member = {
        tab = tab, id = id, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = { row("result", resultType, "True, false, or nil when unavailable.") },
        action = name,
    }
    group.members[#group.members + 1] = member
    native[name] = {
        memberId = id, maximum = maximum, defaultId = defaultId,
        sheet = sheet,
    }
end

add("checks", "Unlock.IsChallengeLogComplete", "IsChallengeLogComplete",
    "Unlock.IsChallengeLogComplete(rowId: integer): boolean?",
    "Challenge Log completion.", { row("rowId", "integer", "ContentsNote row ID, 1 to 104.") },
    "boolean?", 104, 1, "ContentsNote")
add("checks", "Unlock.IsSecretRecipeBookUnlocked", "IsSecretRecipeBookUnlocked",
    "Unlock.IsSecretRecipeBookUnlocked(bookId: integer): boolean?",
    "Secret recipe book unlock.", { row("bookId", "integer", "SecretRecipeBook ID, 0 to 111.") },
    "boolean?", 111, 1, "SecretRecipeBook")
add("checks", "Unlock.IsOrchestrionRollUnlocked", "IsOrchestrionRollUnlocked",
    "Unlock.IsOrchestrionRollUnlocked(rollId: integer): boolean?",
    "Orchestrion roll unlock.", { row("rollId", "integer", "Orchestrion ID, 0 to 895.") },
    "boolean?", 895, 1, "Orchestrion")
add("checks", "Unlock.IsAdventureComplete", "IsAdventureComplete",
    "Unlock.IsAdventureComplete(bitIndex: integer): boolean?",
    "Adventure completion bit.", { row("bitIndex", "integer", "Bit index, 0 to 343; not a sheet row ID.") },
    "boolean?", 343, 0)
add("checks", "Unlock.IsGlassesUnlocked", "IsGlassesUnlocked",
    "Unlock.IsGlassesUnlocked(glassesId: integer): boolean?",
    "Glasses unlock.", { row("glassesId", "integer", "Glasses ID, 0 to 65535.") },
    "boolean?", 65535, 1, "Glasses")
add("checks", "Unlock.IsTripleTriadCardUnlocked", "IsTripleTriadCardUnlocked",
    "Unlock.IsTripleTriadCardUnlocked(cardId: integer): boolean?",
    "Triple Triad card unlock.", { row("cardId", "integer", "Card ID, 0 to 65535.") },
    "boolean?", 65535, 1, "TripleTriadCard")
add("checks", "Unlock.IsBardingUnlocked", "IsBardingUnlocked",
    "Unlock.IsBardingUnlocked(buddyEquipId: integer): boolean?",
    "Barding unlock.", { row("buddyEquipId", "integer", "BuddyEquip ID, 0 to 111.") },
    "boolean?", 111, 1, "BuddyEquip")

add("conditions", "Unlock.CheckCondition", "CheckCondition",
    "Unlock.CheckCondition(conditionType: integer, value: integer): boolean?",
    "Game unlock condition.", {
        row("conditionType", "UnlockConditionType", "Condition kind, 1 to 12; the game answers false for kinds it does not handle."),
        row("value", "integer", "ID for the selected condition kind."),
    }, "boolean?", 65535, 1)
add("conditions", "Unlock.IsLinkOrQuestComplete", "IsLinkOrQuestComplete",
    "Unlock.IsLinkOrQuestComplete(id: integer, minSequence?: integer, allowNewGamePlusBypass?: boolean): boolean?",
    "Unlock link or quest progress.", {
        row("id", "integer", "Unlock link below 0x10000; encoded quest ID otherwise."),
        row("minSequence", "integer?", "Quest sequence, 0 to 255; default 0."),
        row("allowNewGamePlusBypass", "boolean?", "Allow the native New Game+ bypass."),
    }, "boolean?", 4294967295, 1)

for _, kind in ipairs({ "Miner", "Botanist", "Fishing" }) do
    local name = "Is" .. kind .. "FolkloreTomeUnlocked"
    add("gathering", "Unlock." .. name, name,
        "Unlock." .. name .. "(bitIndex: integer): boolean?",
        kind .. " folklore tome bit.", { row("bitIndex", "integer", "Bit index from the gathering row, 0 to 15.") },
        "boolean?", 15, 0)
end
add("gathering", "Unlock.IsAetherCurrentZoneComplete", "IsAetherCurrentZoneComplete",
    "Unlock.IsAetherCurrentZoneComplete(rowId: integer): boolean?",
    "All currents in a zone.", { row("rowId", "integer", "AetherCurrentCompFlgSet row ID, 1 to 32.") },
    "boolean?", 32, 1)
add("gathering", "Unlock.IsAetherCurrentUnlocked", "IsAetherCurrentUnlocked",
    "Unlock.IsAetherCurrentUnlocked(rowId: integer): boolean?",
    "One aether current.", { row("rowId", "integer", "AetherCurrent row ID, 2818048 to 2818495.") },
    "boolean?", 2818495, 2818048)
add("gathering", "Unlock.IsSpearfishingNotebookUnlocked", "IsSpearfishingNotebookUnlocked",
    "Unlock.IsSpearfishingNotebookUnlocked(notebookId: integer): boolean?",
    "Spearfishing log area bit.", { row("notebookId", "integer", "SpearfishingNotebook row ID; outside the array raises.") },
    "boolean?", 4294967295, 1)

-- Achievements: the list and the progress of one, each sent by the server when asked.
local MAX_ACHIEVEMENT = 4079
local achievementId = { row("achievementId", "integer", "Achievement row ID, 1 to " .. MAX_ACHIEVEMENT .. ".") }
local requestReturns = { row("submitted", "boolean", "Whether it was sent."),
    row("status", "string", "Submitted, Pending, Unavailable or NativeFault.") }
add("achievements", "Unlock.IsAchievementComplete", "IsAchievementComplete",
    "Unlock.IsAchievementComplete(achievementId: integer): boolean?",
    "Whether an achievement is earned; nil until RequestAchievements was answered.", achievementId, "boolean?", MAX_ACHIEVEMENT, 1, "Achievement")
add("achievements", "Unlock.GetAchievementProgress", "GetAchievementProgress",
    "Unlock.GetAchievementProgress(achievementId: integer): integer?, integer?",
    "Progress of the achievement asked for last.", achievementId, "integer?", MAX_ACHIEVEMENT, 1, "Achievement")
group.members[#group.members].returns = { row("current", "integer?", "Nil unless the last answer was this achievement's."), row("needed", "integer?", "") }
add("achievements", "Unlock.RequestAchievementProgress", "RequestAchievementProgress",
    "Unlock.RequestAchievementProgress(achievementId: integer): boolean, string",
    "Asks the server for one achievement's progress; one request a second.", achievementId, "boolean", MAX_ACHIEVEMENT, 1, "Achievement")
group.members[#group.members].returns = requestReturns
group.members[#group.members].command = true
group.members[#group.members + 1] = {
    tab = "achievements", id = "Unlock.RequestAchievements", name = "RequestAchievements", kind = "function",
    signature = "Unlock.RequestAchievements(): boolean, string",
    summary = "Asks the server for the list of earned achievements.",
    returns = requestReturns, action = "RequestAchievements", command = true,
}

-- Only linked-row joins are helpers; plain rows use GameData.GetCachedRow.
local dataMethods = {}
local dataSpecs = {
    { "GetAdventurePlaceName", "Adventure", "string?", "name", "Adventure location name." },
    { "GetAdventureWeatherName", "Adventure", "string?", "name", "Adventure weather name." },
}
for _, spec in ipairs(dataSpecs) do
    local method, sheet, resultType, resultName, summary = spec[1], spec[2], spec[3], spec[4], spec[5]
    dataMethods[method] = spec
    group.members[#group.members + 1] = {
        tab = "data", id = "Unlock." .. method, name = method, kind = "function",
        signature = "Unlock." .. method .. "(rowId: integer): " .. resultType,
        summary = summary,
        parameters = { row("rowId", "integer", sheet .. " row ID.") },
        returns = { row(resultName, resultType, "Value or nil.") },
        action = method, staticData = true,
    }
end
ApiExplorerRegistry.Register(group)

local conditionChoices, conditionLabels = {}, {}
for _, name in ipairs({
    "QuestComplete", "UnlockLink", "InstanceContentUnlocked",
    "InstanceContentCompleted", "EmoteUnlocked", "CompanionUnlocked",
    "MountUnlocked", "OrnamentUnlocked", "FramersKitUnlocked",
    "AlwaysTrue", "QuestAccepted",
}) do
    conditionChoices[#conditionChoices + 1] = UnlockConditionType[name]
    conditionLabels[#conditionLabels + 1] = name
end

-- Flat state keys of each call's ID input.
local function idKey(action)
    return "id." .. action
end

local function rowKey(method)
    return "row." .. method
end

function UnlockApiExplorer.Create(app, state)
    for action, spec in pairs(native) do
        state[idKey(action)] = spec.defaultId
    end
    for method in pairs(dataMethods) do
        state[rowKey(method)] = 1
    end
    state.conditionType = UnlockConditionType.UnlockLink
    state.minSequence = 0
    state.allowNewGamePlusBypass = false
    state.lastResult = ""
end

function UnlockApiExplorer.Apply(app, state, pending)
    for action, spec in pairs(native) do
        local value = pending[idKey(action)]
        if value ~= nil then
            state[idKey(action)] = math.max(spec.defaultId, math.min(spec.maximum, value))
        end
    end
    for method in pairs(dataMethods) do
        local value = pending[rowKey(method)]
        if value ~= nil then
            state[rowKey(method)] = math.max(0, math.min(4294967295, value))
        end
    end
    if pending.conditionType ~= nil then
        for _, value in ipairs(conditionChoices) do
            if value == pending.conditionType then
                state.conditionType = value
            end
        end
    end
    if pending.minSequence ~= nil then
        state.minSequence = math.max(0, math.min(255, pending.minSequence))
    end
    if pending.allowNewGamePlusBypass ~= nil then
        state.allowNewGamePlusBypass = pending.allowNewGamePlusBypass
    end
end

function UnlockApiExplorer.Execute(app, state, action)
    if dataMethods[action] then
        local ok, result = app:CheckedCall("Unlock", "Unlock." .. action, Unlock[action], state[rowKey(action)])
        state.lastResult = ok and app:ReturnsResult("Unlock", action, result) or App.FormatResult(result)
        return
    end
    if action == "RequestAchievements" then
        local ok, submitted, status = app:CheckedCall("Unlock", "Unlock.RequestAchievements", Unlock.RequestAchievements)
        state.lastResult = ok and app:ReturnsResult("Unlock", action, submitted, status) or App.FormatResult(submitted)
        return
    end
    local spec = native[action]
    if not spec then
        return
    end
    local value = state[idKey(action)]
    local ok, unlocked, second
    if action == "CheckCondition" then
        ok, unlocked = app:CheckedCall("Unlock", spec.memberId, Unlock.CheckCondition,
            state.conditionType, value)
    elseif action == "IsLinkOrQuestComplete" then
        ok, unlocked = app:CheckedCall("Unlock", spec.memberId, Unlock.IsLinkOrQuestComplete,
            value, state.minSequence, state.allowNewGamePlusBypass)
    else
        ok, unlocked, second = app:CheckedCall("Unlock", spec.memberId, Unlock[action], value)
    end
    if not ok then
        state.lastResult = App.FormatResult(unlocked)
        return
    end
    local result = app:ReturnsResult("Unlock", action, unlocked, second)
    if spec.sheet and value > 0 then
        local rowOk, data = app:CheckedCall("GameData", "GameData.GetCachedRow",
            GameData.GetCachedRow, spec.sheet, value)
        local name = rowOk and data and data.Name
        if name and name ~= "" then
            App.AddRow(result, spec.sheet .. " Name", name)
        end
    end
    state.lastResult = result
end

-- One ID input per call, labelled with the call's parameter name.
group.inputs = {}
for _, member in ipairs(group.members) do
    local action = member.action
    local parameter = member.parameters and member.parameters[#member.parameters]
    if dataMethods[action] then
        group.inputs[action] = { { key = rowKey(action), label = parameter.name, type = "int", tooltip = parameter.description } }
    elseif action == "CheckCondition" then
        group.inputs[action] = {
            { key = "conditionType", label = "conditionType", type = "choice", options = conditionLabels, values = conditionChoices,
                tooltip = "UnlockConditionType" },
            { key = idKey(action), label = "value", type = "int", tooltip = "ID for the selected condition kind" },
        }
    elseif action == "IsLinkOrQuestComplete" then
        group.inputs[action] = {
            { key = idKey(action), label = "id", type = "int", tooltip = "Unlock link below 0x10000; encoded quest ID otherwise" },
            { key = "minSequence", label = "minSequence", type = "int", tooltip = "0 to 255" },
            { key = "allowNewGamePlusBypass", label = "allowNewGamePlusBypass", type = "bool" },
        }
    elseif native[action] then
        group.inputs[action] = { { key = idKey(action), label = parameter.name, type = "int", tooltip = parameter.description } }
    end
end

group.create = UnlockApiExplorer.Create
group.apply = UnlockApiExplorer.Apply
group.execute = UnlockApiExplorer.Execute
end
