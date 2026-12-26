-- Quest completion checks, accepted work, leves and hunting logs.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
QuestApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Quest", icon = Icons.Book or Icons.Scroll or Icons.Info,
    source = "FFXIVMinion.d.lua / Quest, Event.Quest",
    summary = "Quest progress, accepted work, leves and hunting logs.",
    tabs = {
        { id = "checks", label = "Checks" },
        { id = "work", label = "Work" },
        { id = "leves", label = "Leves" },
        { id = "huntingLog", label = "Hunting Log" },
        { id = "records", label = "Bills and books" },
        { id = "tracked", label = "Tracked" },
        { id = "societies", label = "Societies" },
        { id = "snipe", label = "Snipe" },
        { id = "events", label = "Events" },
    },
    members = {},
}

local function add(tab, member)
    member.tab = tab
    member.kind = member.kind or "function"
    group.members[#group.members + 1] = member
    return member
end

-- Checks take one ID.
local checks = {
    { "IsComplete", "questId", "Quest row ID or 16-bit ID.", "boolean?", "Quest completed." },
    { "IsAccepted", "questId", "Quest row ID or 16-bit ID.", "boolean?", "Quest accepted." },
    { "GetSequence", "questId", "Quest row ID or 16-bit ID.", "integer?", "Sequence; 0 when not accepted." },
    { "IsDailyQuestCompleted", "questId", "Quest row ID or 16-bit ID.", "boolean?", "Completed today." },
    { "IsLegacyQuestComplete", "legacyQuestId", "Legacy quest ID.", "boolean?", "Legacy quest completed." },
    { "IsLevequestComplete", "leveId", "Leve row ID.", "boolean?", "Leve completed." },
    { "IsQuestRepeatFlagSet", "flag", "QuestRepeatFlag 0 to 15.", "boolean?", "Flag set." },
    { "IsRecipeComplete", "recipeId", "Recipe row ID.", "boolean?", "Recipe crafted." },
    { "IsGatheringItemGathered", "gatheringItemId", "GatheringItem row ID.", "boolean?", "Item gathered." },
    { "IsAlliedSocietyRankedUpToday", "alliedSocietyId", "BeastTribe row ID (the sheet keeps the old name).", "boolean?", "Ranked up today." },
    { "IsCrystariumDeliveryQuestComplete", "questId", "Quest row ID or 16-bit ID.", "boolean?", "Delivery completed." },
}
local checkActions = { GetQuestName = true }
for _, spec in ipairs(checks) do
    checkActions[spec[1]] = true
    add("checks", {
        id = "Quest." .. spec[1], name = spec[1],
        signature = "Quest." .. spec[1] .. "(" .. spec[2] .. ": integer): " .. spec[4], summary = spec[5],
        parameters = { row(spec[2], "integer", spec[3]) }, returns = { row("value", spec[4], spec[5]) },
        action = spec[1],
    })
end
local liveReads = {
    { "GetAlliedSocietyAllowances", "integer?", "Allied society quest allowances left today." },
    { "GetLeveAllowances", "integer?", "Leve allowances left." },
    { "GetNextLeveAllowancesTimestamp", "integer?", "Unix seconds of the next refill." },
}
for _, spec in ipairs(liveReads) do
    add(spec[1] == "GetAlliedSocietyAllowances" and "checks" or "leves", {
        id = "Quest." .. spec[1], name = spec[1], signature = "Quest." .. spec[1] .. "(): " .. spec[2],
        summary = spec[3], returns = { row("value", spec[2], spec[3]) }, liveKey = "Quest." .. spec[1],
    })
end

-- Allied societies and Custom Deliveries.
add("societies", { id = "Quest.GetAlliedSocietyRank", name = "GetAlliedSocietyRank",
    signature = "Quest.GetAlliedSocietyRank(alliedSocietyId: integer): integer?, integer?, integer?",
    summary = "An allied society's rank and reputation.", parameters = { row("alliedSocietyId", "integer", "BeastTribe row ID, 1 to 20.") },
    returns = { row("rank", "integer?", "BeastReputationRank row; 0 while locked."), row("reputation", "integer?", "Within the current rank."),
        row("neededReputation", "integer?", "What the current rank needs; 0 at the highest rank.") }, action = "alliedSocietyRank" })
add("societies", { id = "Quest.GetAlliedSociety", name = "GetAlliedSociety",
    signature = "Quest.GetAlliedSociety(alliedSocietyId: integer): Api.Quest.AlliedSociety?",
    summary = "An allied society's name, kind, unlock and rank quests, and quest givers. API-Lib.",
    parameters = { row("alliedSocietyId", "integer", "BeastTribe row ID, 1 to 20.") },
    returns = { row("society", "Api.Quest.AlliedSociety?", "New table; nil for an unknown ID.") }, action = "alliedSociety" })
add("societies", { id = "Quest.GetAlliedSocietyIds", name = "GetAlliedSocietyIds", signature = "Quest.GetAlliedSocietyIds(): integer[]",
    summary = "Every allied society ID, oldest first. API-Lib.", returns = { row("ids", "integer[]", "New list.") },
    liveKey = "Quest.GetAlliedSocietyIds" })
add("societies", { id = "Quest.GetAlliedSocietyDailies", name = "GetAlliedSocietyDailies",
    signature = "Quest.GetAlliedSocietyDailies(alliedSocietyId: integer): integer[]?",
    summary = "The daily quests the society's quest givers offer today. API-Lib.",
    parameters = { row("alliedSocietyId", "integer", "BeastTribe row ID, 1 to 20.") },
    returns = { row("quests", "integer[]?", "Quest row IDs by giver; empty while locked; nil while the rank or seed cannot be read.") },
    action = "alliedSocietyDailies" })
add("societies", { id = "Quest.GetDailyQuestSeed", name = "GetDailyQuestSeed", signature = "Quest.GetDailyQuestSeed(): integer?",
    summary = "The number today's allied society quests are drawn from.", returns = { row("seed", "integer?", "0 to 255.") },
    liveKey = "Quest.GetDailyQuestSeed" })
add("societies", { id = "Quest.GetCustomDeliveryAllowances", name = "GetCustomDeliveryAllowances",
    signature = "Quest.GetCustomDeliveryAllowances(): integer?, integer?", summary = "Custom Deliveries left this week.",
    returns = { row("remaining", "integer?", "Deliveries left over all clients."), row("resetTimestamp", "integer?", "Unix seconds of the weekly reset.") },
    liveKey = "Quest.GetCustomDeliveryAllowances" })
add("societies", { id = "Quest.GetCustomDeliveryClient", name = "GetCustomDeliveryClient",
    signature = "Quest.GetCustomDeliveryClient(clientId: integer): Api.Quest.CustomDeliveryClient?",
    summary = "A Custom Delivery client's rank, satisfaction and allowances.",
    parameters = { row("clientId", "integer", "SatisfactionNpc row ID, 1 to 12.") },
    returns = { row("client", "Api.Quest.CustomDeliveryClient?", "New table; nil for an unknown client.") }, action = "customDeliveryClient" })

add("work", { id = "Quest.GetQuest", name = "GetQuest", signature = "Quest.GetQuest(slot: integer): Api.Quest.QuestWork?",
    summary = "An accepted quest by journal slot.", parameters = { row("slot", "integer", "Native slot 0 to 29; slots can have gaps.") },
    returns = { row("quest", "Api.Quest.QuestWork?", "Reused handle; nil for an empty slot.") },
    action = "listQuests", sideEffect = "Lists every slot that holds a quest." })
add("work", { id = "Quest.GetDailyQuest", name = "GetDailyQuest", signature = "Quest.GetDailyQuest(slot: integer): Api.Quest.DailyQuestWork?",
    summary = "An accepted daily quest by slot.", parameters = { row("slot", "integer", "Native slot 0 to 11.") },
    returns = { row("dailyQuest", "Api.Quest.DailyQuestWork?", "Reused handle; nil for an empty slot.") },
    action = "listDailies", sideEffect = "Lists every slot that holds a daily quest." })
add("leves", { id = "Quest.GetLeve", name = "GetLeve", signature = "Quest.GetLeve(slot: integer): Api.Quest.LeveWork?",
    summary = "An accepted leve by slot.", parameters = { row("slot", "integer", "Native slot 0 to 15.") },
    returns = { row("leve", "Api.Quest.LeveWork?", "Reused handle; nil for an empty slot.") },
    action = "listLeves", sideEffect = "Lists every slot that holds a leve." })
add("leves", { id = "Quest.GetActiveLeve", name = "GetActiveLeve", signature = "Quest.GetActiveLeve(): integer?, integer?",
    summary = "The leve you are running.",
    returns = { row("leveId", "integer?", "Leve row ID; nil without a running leve."), row("difficulty", "integer?", "Chosen difficulty.") },
    liveKey = "Quest.GetActiveLeve" })
add("leves", { id = "Quest.GetActiveLeveMarker", name = "GetActiveLeveMarker", signature = "Quest.GetActiveLeveMarker(): number?, number?, number?",
    summary = "The running leve's map marker, such as a Guide leve's destination.",
    returns = { row("x", "number?", "World X; nil without a marker."), row("y", "number?", "World Y."), row("z", "number?", "World Z.") },
    liveKey = "Quest.GetActiveLeveMarker" })
add("leves", { id = "Quest.InitiateLeve", name = "InitiateLeve",
    signature = "Quest.InitiateLeve(leveId: integer, difficulty: integer): boolean, string, integer?",
    summary = "Start the leve selected in the journal.",
    parameters = { row("leveId", "integer", "Leve row ID."), row("difficulty", "integer", "0 to the journal maximum.") },
    returns = { row("submitted", "boolean", "Native result 0."), row("status", "string", "Submitted, Rejected, Unavailable or NativeFault."),
        row("code", "integer?", "Native result.") },
    action = "initiateLeve", command = true })
add("leves", { id = "Quest.RetryLeve", name = "RetryLeve", signature = "Quest.RetryLeve(leveId: integer): boolean, string",
    summary = "Retry the leve selected in the journal.", parameters = { row("leveId", "integer", "Leve row ID.") },
    returns = { row("submitted", "boolean", "Accepted."), row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") },
    action = "retryLeve", command = true })

add("leves", { id = "Quest.AbandonLeve", name = "AbandonLeve", signature = "Quest.AbandonLeve(leveId: integer): boolean, string",
    summary = "Abandon an accepted levequest; its allowance is lost.", parameters = { row("leveId", "integer", "Leve row ID.") },
    returns = { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Rejected (not accepted), Unavailable or NativeFault.") },
    action = "abandonLeve", command = true, sideEffect = "Removes the levequest from the journal." })
add("work", { id = "Quest.Abandon", name = "Abandon", signature = "Quest.Abandon(questId: integer): boolean, string",
    summary = "Abandon an accepted quest; its progress is lost.", parameters = { row("questId", "integer", "Quest row ID or 16-bit ID.") },
    returns = { row("submitted", "boolean", "Request sent; confirm with Quest.IsAccepted."), row("status", "string", "Submitted, Rejected (not accepted), Unavailable or NativeFault.") },
    action = "abandon", command = true, sideEffect = "Removes the quest from the journal." })

add("huntingLog", { id = "Quest.GetHuntingLogEntry", name = "GetHuntingLogEntry",
    signature = "Quest.GetHuntingLogEntry(logIndex: integer, entry: integer): Api.Quest.HuntingLogEntry?",
    summary = "One target of a hunting log's current rank, with its name and kills. API-Lib.",
    sideEffect = "Lists every target of the log's current rank.",
    parameters = { row("logIndex", "integer", "Native log index 0 to 11."), row("entry", "integer", "1 to 10.") },
    returns = { row("entry", "Api.Quest.HuntingLogEntry?", "Nil when the rank has no such entry.") },
    action = "huntingLogEntries" })
add("checks", { id = "Quest.GetQuestName", name = "GetQuestName", signature = "Quest.GetQuestName(questId: integer): string?",
    summary = "Name of a quest. API-Lib.", parameters = { row("questId", "integer", "Quest row ID or 16-bit ID.") },
    returns = { row("name", "string?", "Nil for an unknown quest.") }, action = "GetQuestName" })
add("checks", { id = "Quest.GetSteps", name = "GetSteps", signature = "Quest.GetSteps(questId: integer): Api.Quest.Steps?",
    summary = "A quest's journal lines with their quest step, text and places, and who gives it. API-Lib.",
    sideEffect = "Lists the journal lines of the quest.",
    parameters = { row("questId", "integer", "Quest row ID or 16-bit ID.") },
    returns = { row("steps", "Api.Quest.Steps?", "QuestId, Name, IssuerBaseId, Issuer and Steps (Sequence, Text, Quantity, Locations); nil for an unknown quest.") },
    action = "getSteps" })
add("checks", { id = "Quest.GetScriptText", name = "GetScriptText", signature = "Quest.GetScriptText(questId: integer, rowId: integer): string?, string?",
    summary = "One row of a quest's script text, in the game data's language, with its key. API-Lib.",
    sideEffect = "Lists the rows of the quest that are not journal lines: the words the quest wants said or typed.",
    parameters = { row("questId", "integer", "Quest row ID or 16-bit ID."), row("rowId", "integer", "Row of the quest's text sheet.") },
    returns = { row("text", "string?", "Nil for an unknown quest, row or text sheet, and for dialogue rows."), row("key", "string?", "Such as TEXT_LUCKTA301_03952_SAYTODO_000_220.") },
    action = "getScriptText" })
add("checks", { id = "Quest.GetNpcQuests", name = "GetNpcQuests", signature = "Quest.GetNpcQuests(baseId: integer): Api.Quest.NpcQuest[]",
    summary = "The quests an NPC takes part in, the ones it gives first. API-Lib.",
    sideEffect = "Lists the quests of the NPC.",
    parameters = { row("baseId", "integer", "ENpcBase row ID.") },
    returns = { row("quests", "Api.Quest.NpcQuest[]", "QuestId, Name, Gives and Level; empty for an unknown NPC.") },
    action = "getNpcQuests" })
add("huntingLog", { id = "Quest.GetHuntingLog", name = "GetHuntingLog",
    signature = "Quest.GetHuntingLog(index: integer): Api.Quest.HuntingLog",
    summary = "Rank and kill counts of one hunting log.",
    parameters = { row("index", "integer", "Native log index 0 to 11; the class logs come first, Grand Company logs are 8 to 10.") },
    returns = { row("log", "Api.Quest.HuntingLog", "Rank and kill counts.") },
    action = "listHuntingLogs", sideEffect = "Lists all 12 logs with the kills of their first entry." })

add("records", { id = "Quest.GetHuntBills", name = "GetHuntBills", signature = "Quest.GetHuntBills(): Api.Quest.HuntBill[]?",
    summary = "Every kind of hunt bill: what the board offers, whether one is carried and its kills. API-Lib.",
    sideEffect = "Lists the kinds, and the enemies of the carried bills.",
    returns = { row("bills", "Api.Quest.HuntBill[]?", "TypeId, IsWeekly, IsUnlocked, QuestId, EventItemId, OfferedOrderId, TakenOrderId, IsTaken and Targets; nil without a character.") },
    action = "getHuntBills" })
add("records", { id = "Quest.GetHuntOrder", name = "GetHuntOrder", signature = "Quest.GetHuntOrder(orderId: integer): Api.Quest.HuntTarget[]",
    summary = "The enemies of one hunt bill, with their zone and area. API-Lib.",
    parameters = { row("orderId", "integer", "MobHuntOrder row ID, such as a bill's OfferedOrderId.") },
    returns = { row("targets", "Api.Quest.HuntTarget[]", "Name, Needed, TerritoryId, PlaceName and FateId; empty for an unknown bill.") },
    action = "getHuntOrder" })
add("records", { id = "Quest.GetWondrousTails", name = "GetWondrousTails", signature = "Quest.GetWondrousTails(): Api.Quest.WondrousTails?",
    summary = "The Wondrous Tails journal: its duties, seals, second chance points and end. API-Lib.",
    returns = { row("journal", "Api.Quest.WondrousTails?", "Nil without the journal.") }, action = "getWondrousTails" })
add("records", { id = "Quest.GetFashionReport", name = "GetFashionReport", signature = "Quest.GetFashionReport(): Api.Quest.FashionReport?",
    summary = "The week's Fashion Report: theme, hints, best score and judgings left. API-Lib.",
    returns = { row("report", "Api.Quest.FashionReport?", "Nil until GameGUI.OpenFashionReport was answered.") }, action = "getFashionReport" })
add("records", { id = "Quest.GetRelicBook", name = "GetRelicBook", signature = "Quest.GetRelicBook(): Api.Quest.RelicBook?",
    summary = "The open Trials of the Braves book of a Zodiac weapon with its progress. API-Lib.",
    returns = { row("book", "Api.Quest.RelicBook?", "Enemies, Dungeons, Fates and Leves; nil without a book.") }, action = "getRelicBook" })
add("records", { id = "Quest.GetTreasureMap", name = "GetTreasureMap", signature = "Quest.GetTreasureMap(): Api.Quest.TreasureMap?",
    summary = "The carried deciphered treasure map and where its treasure is buried. API-Lib.",
    returns = { row("map", "Api.Quest.TreasureMap?", "Nil without one. SpotId 0 also until the map was opened once since login.") }, action = "getTreasureMap" })
add("records", { id = "Quest.GetUndecipheredMaps", name = "GetUndecipheredMaps", signature = "Quest.GetUndecipheredMaps(): Api.Quest.UndecipheredMap[]",
    summary = "The undeciphered treasure maps in the bags. API-Lib.",
    returns = { row("maps", "Api.Quest.UndecipheredMap[]", "ItemId, TreasureHuntRankId, MaxPartySize, ContainerType and Slot.") },
    action = "getUndecipheredMaps" })
add("records", { id = "Quest.DecipherTreasureMap", name = "DecipherTreasureMap", signature = "Quest.DecipherTreasureMap(itemId: integer): boolean, string",
    summary = "Decipher a treasure map from the bags. API-Lib.",
    parameters = { row("itemId", "integer", "The undeciphered map's Item row ID.") },
    returns = { row("submitted", "boolean", "Cast started."),
        row("status", "string", "NotFound, AlreadyCarried with a deciphered map, or a status of Actions.Use.") },
    action = "decipherTreasureMap", command = true, sideEffect = "The map becomes a key item that cannot be sold." })

add("tracked", { id = "Quest.IterateTrackedQuests", name = "IterateTrackedQuests",
    signature = "for index, questId, sequence, objectiveCount, currentObjective in Quest.IterateTrackedQuests() do ... end",
    summary = "Quests shown in the To-Do list.", returnsLabel = "Yields",
    returns = { row("index", "integer", "Position, as GetTrackedQuest takes it."), row("questId", "integer", "Quest row ID."),
        row("sequence", "integer", "Quest step."), row("objectiveCount", "integer", "Objectives of the step."),
        row("currentObjective", "integer", "Objective in progress.") },
    liveKey = "Quest.IterateTrackedQuests" })
add("tracked", { id = "Quest.GetTrackedQuest", name = "GetTrackedQuest",
    signature = "Quest.GetTrackedQuest(index: integer): integer?, integer?, integer?, integer?",
    summary = "A quest in the To-Do list.", sideEffect = "Lists every tracked quest with its objectives and locations.",
    parameters = { row("index", "integer", "Position, starting at 1.") },
    returns = { row("questId", "integer?", "Quest row ID; nil for an empty position."), row("sequence", "integer?", "Quest step."),
        row("objectiveCount", "integer?", "Objectives of the step."), row("currentObjective", "integer?", "Objective in progress.") },
    action = "listTracked" })
add("tracked", { id = "Quest.GetTrackedQuestObjective", name = "GetTrackedQuestObjective",
    signature = "Quest.GetTrackedQuestObjective(index: integer, objective: integer): boolean?, integer?, integer?, integer?, integer?, integer?, integer?, integer?",
    summary = "One objective of a tracked quest.",
    parameters = { row("index", "integer", "Position in the To-Do list, starting at 1."), row("objective", "integer", "1 to objectiveCount.") },
    returns = { row("isTodoChecked", "boolean?", "Checked off."), row("sequence", "integer?", "Quest step it belongs to."),
        row("territoryTypeId", "integer?", "Zone."), row("mapId", "integer?", "Map."),
        row("levelCount", "integer?", "Locations; read them with GetTrackedQuestLevel."),
        row("heldCount", "integer?", "Done so far."), row("neededCount", "integer?", "Needed; 0 for a line without a count."),
        row("itemId", "integer?", "Item it counts, 1,000,000 higher for HQ; 0 when the quest names none.") },
    example = [[
local checked, sequence, territoryId, mapId, levels,
    held, needed = Quest.GetTrackedQuestObjective(1, 1)]] })
add("tracked", { id = "Quest.GetTrackedQuestLevel", name = "GetTrackedQuestLevel",
    signature = "Quest.GetTrackedQuestLevel(index: integer, objective: integer, level: integer): integer?, number?, number?, number?, number?",
    summary = "One location of a tracked quest's objective.",
    parameters = { row("index", "integer", "Position in the To-Do list."), row("objective", "integer", "Objective."), row("level", "integer", "1 to levelCount.") },
    returns = { row("levelId", "integer?", "Level row ID."), row("x", "number?", "World X."), row("y", "number?", "World Y."),
        row("z", "number?", "World Z."), row("radius", "number?", "Yalms around the point.") },
    example = [[
local levelId, x, y, z, radius =
    Quest.GetTrackedQuestLevel(1, 1, 1)]] })

add("snipe", { id = "Quest.Snipe.GetState", name = "Snipe.GetState", signature = "Quest.Snipe.GetState(): Api.Quest.SnipeState?",
    summary = "The scope minigame a quest event started; nil outside it.",
    returns = { row("state", "Api.Quest.SnipeState?", "Aim, limits, origin, result and targets.") },
    liveKey = "Quest.Snipe.GetState", action = "snipeState", role = "values" })
add("snipe", { id = "Quest.Snipe.SetAim", name = "Snipe.SetAim", signature = "Quest.Snipe.SetAim(x: number, y: number, distance: number): boolean, string",
    summary = "Set the aim, clamped to the game's limits.",
    parameters = { row("x", "number", "Degrees right of BaseYaw."), row("y", "number", "Degrees up."), row("distance", "number", "Yalms.") },
    returns = { row("submitted", "boolean", "Aim stored."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    command = true, example = [[
local state = Quest.Snipe.GetState()
Quest.Snipe.SetAim(state.AimX + 2, state.AimY,
    state.AimDistance)]] })
add("snipe", { id = "Quest.Snipe.AimAt", name = "Snipe.AimAt", signature = "Quest.Snipe.AimAt(x: number, y: number, z: number): boolean, string",
    summary = "Aim at a world position. API-Lib.", sideEffect = "Aims at the middle of the first target not hit yet.",
    parameters = { row("x", "number", "World X."), row("y", "number", "World Y."), row("z", "number", "World Z.") },
    returns = { row("submitted", "boolean", "Aim stored."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    action = "snipeAimNext", command = true })
add("snipe", { id = "Quest.Snipe.Shoot", name = "Snipe.Shoot", signature = "Quest.Snipe.Shoot(): boolean, string",
    summary = "Shoot at the current aim, as a click does.", sideEffect = "Fires the shot; a protected target fails the minigame.",
    returns = { row("submitted", "boolean", "Shot requested."), row("status", "string", "Submitted, Pending, Unavailable or NativeFault.") },
    action = "snipeShoot", command = true })

local eventNames = { { "WorkChanged", "kind" }, { "HuntingLogChanged", "index" } }
local events = add("events", { id = "Event.Quest", name = "Quest", kind = "read-only table",
    signature = "Event.Quest: Api.Event.Quest", summary = "Quest event selectors.", children = {} })
for _, spec in ipairs(eventNames) do
    events.children[#events.children + 1] = {
        id = "Event.Quest." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.Quest." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = "Latest " .. spec[1] .. " event while monitoring.", liveKey = "Event.Quest." .. spec[1],
    }
end
ApiExplorerRegistry.Register(group)

local function display(value)
    return App.Display(value)
end

local function joinValues(...)
    local values = {}
    for index = 1, select("#", ...) do values[index] = display(select(index, ...)) end
    return table.concat(values, ", ")
end

local function questName(app, questId)
    if type(questId) ~= "number" then return questId end
    local ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, "Quest", questId)
    local name = ok and data and data.Name
    return name and name ~= "" and (tostring(questId) .. " (" .. tostring(name) .. ")") or questId
end

-- One row per occupied slot; `describe` returns the values after the slot.
local function listSlots(columns, last, get, describe)
    local result = App.TableResult(columns)
    result.empty = "No slot is in use."
    for slot = 0, last do
        local handle = get(slot)
        if handle then App.AddRow(result, slot, describe(handle)) end
    end
    return result
end

-- A table returned by a call as one row per field.
local function fieldResult(value, fields)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(fields) do
        App.AddRow(result, field, value[field])
    end
    return result
end

local customDeliveryFields = { "Rank", "MaxRank", "Satisfaction", "NeededSatisfaction", "UsedAllowances", "MaxAllowances",
    "RemainingAllowances", "Level", "RankQuestComplete" }
local snipeFields = { "IsAiming", "ShotReady", "Result", "HasAimTarget", "AimTargetName", "AimX", "AimY", "AimDistance",
    "MinAimX", "MaxAimX", "MinAimY", "MaxAimY", "MinAimDistance", "MaxAimDistance" }

function QuestApiExplorer.Create(app, state)
    state.number = 0
    state.difficulty = 0
    state.eventHandles = {}
    state.monitoring = false
    state.sectionStatus = {}
    state.nextRefreshAt = 0
    state.lastResult = ""
end

function QuestApiExplorer.Apply(app, state, pending)
    if pending.number ~= nil then state.number = math.max(0, math.min(4294967295, pending.number)) end
    if pending.difficulty ~= nil then state.difficulty = math.max(0, math.min(255, pending.difficulty)) end
end

function QuestApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Quest" then return end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500
    for _, spec in ipairs(liveReads) do
        local ok, value = app:CheckedCall("Quest", "Quest." .. spec[1], Quest[spec[1]])
        app.live["Quest." .. spec[1]] = ok and display(value) or "Unavailable"
    end

    -- Why a section has nothing to show, on its bar.
    local trackedOk, trackedCount = app:CheckedCall("Quest", "Quest.IterateTrackedQuests", function()
        local tracked = 0
        for _ in Quest.IterateTrackedQuests() do tracked = tracked + 1 end
        return tracked
    end)
    app.live["Quest.IterateTrackedQuests"] = trackedOk and (tostring(trackedCount) .. " quests") or "Unavailable"
    state.sectionStatus.tracked = trackedOk and trackedCount == 0 and "no tracked quests" or nil
    local snipeOk, snipe = app:CheckedCall("Quest", "Quest.Snipe.GetState", Quest.Snipe.GetState)
    state.sectionStatus.snipe = snipeOk and not snipe and "no scope minigame" or nil
    if not snipeOk then
        app.live["Quest.Snipe.GetState"] = "Unavailable"
    elseif not snipe then
        app.live["Quest.Snipe.GetState"] = "nil"
    else
        app.live["Quest.Snipe.GetState"] = "aiming " .. display(snipe.IsAiming) .. ", ready " .. display(snipe.ShotReady) ..
            ", " .. tostring(#snipe.Targets) .. " targets"
    end

    local tab = app.selectedTabId
    if tab == "leves" then
        local activeOk, leveId, difficulty = app:CheckedCall("Quest", "Quest.GetActiveLeve", Quest.GetActiveLeve)
        app.live["Quest.GetActiveLeve"] = activeOk and joinValues(leveId, difficulty) or "Unavailable"
        local markerOk, markerX, markerY, markerZ = app:CheckedCall("Quest", "Quest.GetActiveLeveMarker", Quest.GetActiveLeveMarker)
        app.live["Quest.GetActiveLeveMarker"] = markerOk and joinValues(markerX, markerY, markerZ) or "Unavailable"
    elseif tab == "societies" then
        local seedOk, seed = app:CheckedCall("Quest", "Quest.GetDailyQuestSeed", Quest.GetDailyQuestSeed)
        app.live["Quest.GetDailyQuestSeed"] = seedOk and display(seed) or "Unavailable"
        local weekOk, remaining, reset = app:CheckedCall("Quest", "Quest.GetCustomDeliveryAllowances", Quest.GetCustomDeliveryAllowances)
        app.live["Quest.GetCustomDeliveryAllowances"] = weekOk and joinValues(remaining, reset) or "Unavailable"
        local idsOk, ids = app:CheckedCall("Quest", "Quest.GetAlliedSocietyIds", Quest.GetAlliedSocietyIds)
        app.live["Quest.GetAlliedSocietyIds"] = idsOk and table.concat(ids, ", ") or "Unavailable"
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("Quest", "Event.Quest", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventNames) do
        local name = spec[1]
        local ok, handle = app:CheckedCall("Quest", "Event.Quest." .. name, Event.On, Event.Quest[name], function(...)
            app.live["Event.Quest." .. name] = joinValues(...)
        end)
        if not ok or not handle then
            stopMonitoring(app, state)
            return false
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
    return true
end

-- The list actions, each building its table inside one protected call.
local listActions = {
    listQuests = { "Quest.GetQuest", function(app)
        return listSlots({ "slot", "questId", "sequence", "flags", "acceptClassJob", "variables 1-6" }, 29, Quest.GetQuest, function(work)
            local variables = {}
            for index = 1, 6 do variables[index] = display(work:GetVariable(index)) end
            return questName(app, work.QuestId), work.Sequence, work.Flags, work.AcceptClassJob, table.concat(variables, " ")
        end)
    end },
    listDailies = { "Quest.GetDailyQuest", function(app)
        return listSlots({ "slot", "questId", "flags", "isCompleted" }, 11, Quest.GetDailyQuest, function(work)
            return questName(app, work.QuestId), work.Flags, work.IsCompleted
        end)
    end },
    listLeves = { "Quest.GetLeve", function()
        return listSlots({ "slot", "leveId", "sequence", "flags", "leveSeed", "clearClass" }, 15, Quest.GetLeve, function(work)
            return work.LeveId, work.Sequence, work.Flags, work.LeveSeed, work.ClearClass
        end)
    end },
    listHuntingLogs = { "Quest.GetHuntingLog", function()
        local result = App.TableResult({ "index", "rank", "flags", "entry 1 kills" })
        for index = 0, 11 do
            local log = Quest.GetHuntingLog(index)
            App.AddRow(result, index, log.Rank, log.Flags,
                joinValues(log:GetCount(1, 1), log:GetCount(1, 2), log:GetCount(1, 3), log:GetCount(1, 4)))
        end
        return result
    end },
    listTracked = { "Quest.GetTrackedQuest", function(app)
        local result = App.TableResult({ "index", "questId", "sequence", "current", "objective", "checked", "objective sequence",
            "territoryTypeId", "mapId", "held", "needed", "itemId", "levels: levelId (x, y, z, radius)" })
        result.empty = "No tracked quests."
        for index, questId, sequence, objectives, current in Quest.IterateTrackedQuests() do
            local name = questName(app, questId)
            if (objectives or 0) == 0 then
                App.AddRow(result, index, name, sequence, current)
            end
            for objective = 1, objectives or 0 do
                local checked, objectiveSequence, territory, map, levels, held, needed, item = Quest.GetTrackedQuestObjective(index, objective)
                local places = {}
                for level = 1, levels or 0 do
                    local levelId, x, y, z, radius = Quest.GetTrackedQuestLevel(index, objective, level)
                    places[level] = display(levelId) .. " (" .. joinValues(x, y, z, radius) .. ")"
                end
                App.AddRow(result, index, name, sequence, current, objective, checked, objectiveSequence, territory, map,
                    held, needed, item, table.concat(places, "; "))
            end
        end
        return result
    end },
    snipeState = { "Quest.Snipe.GetState", function(app, state)
        local snipe = Quest.Snipe.GetState()
        if not snipe then
            return app:ReturnsResult("Quest", "snipeState", nil)
        end
        local result = fieldResult(snipe, snipeFields)
        for index, target in ipairs(snipe.Targets) do
            App.AddRow(result, "Targets[" .. index .. "]", string.format("%s, kind %d, done %s (%.1f, %.1f, %.1f)",
                target.Name, target.Kind, display(target.Done), target.X, target.Y, target.Z))
        end
        return result
    end },
    alliedSociety = { "Quest.GetAlliedSociety", function(app, state)
        local society = Quest.GetAlliedSociety(state.number)
        if not society then
            return app:ReturnsResult("Quest", "alliedSociety", nil)
        end
        local result = fieldResult(society, { "Id", "Name", "Kind", "MaxRank", "Expansion", "Currency" })
        App.AddRow(result, "UnlockQuest", questName(app, society.UnlockQuest))
        local ranks = {}
        for rank in pairs(society.RankQuests) do ranks[#ranks + 1] = rank end
        table.sort(ranks)
        for _, rank in ipairs(ranks) do
            App.AddRow(result, "RankQuests[" .. rank .. "]", questName(app, society.RankQuests[rank]))
        end
        App.AddRow(result, "Givers", table.concat(society.Givers, ", "))
        return result
    end },
    alliedSocietyDailies = { "Quest.GetAlliedSocietyDailies", function(app, state)
        local quests = Quest.GetAlliedSocietyDailies(state.number)
        if not quests then
            return app:ReturnsResult("Quest", "alliedSocietyDailies", nil)
        end
        local result = App.TableResult({ "index", "questId", "completed today" })
        result.empty = "None: the society is locked."
        for index, questId in ipairs(quests) do
            App.AddRow(result, index, questName(app, questId), Quest.IsDailyQuestCompleted(questId))
        end
        return result
    end },
    customDeliveryClient = { "Quest.GetCustomDeliveryClient", function(app, state)
        local client = Quest.GetCustomDeliveryClient(state.number)
        if not client then
            return app:ReturnsResult("Quest", "customDeliveryClient", nil)
        end
        return fieldResult(client, customDeliveryFields)
    end },
    huntingLogEntries = { "Quest.GetHuntingLogEntry", function(app, state)
        local result = App.TableResult({ "entry", "rank", "isComplete", "target", "killed", "needed", "name" })
        result.empty = "The log's current rank has no entries."
        for entry = 1, 10 do
            local value = Quest.GetHuntingLogEntry(math.min(state.number, 11), entry)
            if value then
                for _, target in ipairs(value.Targets) do
                    local npc = GameData.GetCachedRow("BNpcName", target.BNpcNameId)
                    local targetName = npc and npc.Singular and (tostring(target.BNpcNameId) .. " (" .. tostring(npc.Singular) .. ")")
                    App.AddRow(result, entry, value.Rank, value.IsComplete, targetName or target.BNpcNameId,
                        target.Killed, target.Needed, value.Name)
                end
            end
        end
        return result
    end },
    getHuntBills = { "Quest.GetHuntBills", function(app)
        local bills = Quest.GetHuntBills()
        if not bills then
            return app:ReturnsResult("Quest", "getHuntBills", nil)
        end
        local result = App.TableResult({ "typeId", "weekly", "unlocked", "offered", "taken", "carried", "target", "killed", "needed", "place" })
        for _, bill in ipairs(bills) do
            App.AddRow(result, bill.TypeId, bill.IsWeekly, bill.IsUnlocked, bill.OfferedOrderId, bill.TakenOrderId, bill.IsTaken)
            for _, target in ipairs(bill.Targets) do
                App.AddRow(result, bill.TypeId, nil, nil, nil, nil, nil, target.Name, target.Killed, target.Needed, target.PlaceName)
            end
        end
        return result
    end },
    getHuntOrder = { "Quest.GetHuntOrder", function(_, state)
        local result = App.TableResult({ "nameId", "name", "needed", "territoryId", "place", "fateId" })
        result.empty = "No such bill."
        for _, target in ipairs(Quest.GetHuntOrder(state.number)) do
            App.AddRow(result, target.BNpcNameId, target.Name, target.Needed, target.TerritoryId, target.PlaceName, target.FateId)
        end
        return result
    end },
    getWondrousTails = { "Quest.GetWondrousTails", function(app)
        local journal = Quest.GetWondrousTails()
        if not journal then
            return app:ReturnsResult("Quest", "getWondrousTails", nil)
        end
        local result = App.TableResult({ "place", "seal", "duty", "state" })
        local hours = math.floor((journal.ExpiresAt - (World.GetServerTime() or 0)) / 3600)
        App.AddRow(result, "journal", journal.SealCount .. " seals", journal.SecondChancePoints .. " second chance points",
            hours >= 0 and ("ends in " .. hours .. " h") or "expired")
        for index, duty in ipairs(journal.Duties) do
            App.AddRow(result, index, journal.Seals[index], duty.Name or duty.OrderId, duty.State)
        end
        return result
    end },
    getFashionReport = { "Quest.GetFashionReport", function(app)
        local report = Quest.GetFashionReport()
        if not report then
            return app:ReturnsResult("Quest", "getFashionReport", nil)
        end
        local result = App.TableResult({ "slot", "themeId", "name" })
        App.AddRow(result, "week", report.ThemeId, report.Theme)
        App.AddRow(result, "best score", report.HighScore, report.Remaining .. " judgings left")
        for _, slot in ipairs(report.Slots) do
            App.AddRow(result, slot.Slot, slot.ThemeId, slot.Name)
        end
        return result
    end },
    getRelicBook = { "Quest.GetRelicBook", function(app)
        local book = Quest.GetRelicBook()
        if not book then
            return app:ReturnsResult("Quest", "getRelicBook", nil)
        end
        local result = App.TableResult({ "kind", "name", "progress" })
        for _, enemy in ipairs(book.Enemies) do
            App.AddRow(result, "Enemy", enemy.Name, enemy.Killed .. "/" .. enemy.Needed)
        end
        for _, kind in ipairs({ "Dungeons", "Fates", "Leves" }) do
            for _, objective in ipairs(book[kind]) do
                App.AddRow(result, kind, objective.Name, objective.IsComplete)
            end
        end
        return result
    end },
    getUndecipheredMaps = { "Quest.GetUndecipheredMaps", function()
        local result = App.TableResult({ "itemId", "rankId", "partySize", "container", "slot" })
        result.empty = "No undeciphered map in the bags."
        for _, map in ipairs(Quest.GetUndecipheredMaps()) do
            App.AddRow(result, map.ItemId, map.TreasureHuntRankId, map.MaxPartySize, map.ContainerType, map.Slot)
        end
        return result
    end },
    getTreasureMap = { "Quest.GetTreasureMap", function(app)
        local map = Quest.GetTreasureMap()
        if not map then
            return app:ReturnsResult("Quest", "getTreasureMap", nil)
        end
        local result = App.TableResult({ "rank", "itemId", "eventItemId", "party", "spot", "territoryId", "x", "y", "z" })
        App.AddRow(result, map.TreasureHuntRankId, map.ItemId, map.EventItemId, map.MaxPartySize, map.SpotId, map.TerritoryId, map.X, map.Y, map.Z)
        return result
    end },
    getSteps = { "Quest.GetSteps", function(app, state)
        local steps = Quest.GetSteps(state.number)
        if not steps then
            return app:ReturnsResult("Quest", "getSteps", nil)
        end
        local result = App.TableResult({ "sequence", "territoryId", "x", "y", "z", "objectBaseId", "highQuality", "text" })
        result.note = tostring(steps.Name) .. ", given by " .. display(steps.IssuerBaseId)
        result.empty = "The quest has no journal lines."
        for _, step in ipairs(steps.Steps) do
            local place = step.Locations[1] or {}
            App.AddRow(result, step.Sequence, place.TerritoryId, place.X, place.Y, place.Z, place.ObjectBaseId,
                step.HighQuality, step.Text)
        end
        return result
    end },
    getScriptText = { "Quest.GetScriptText", function(app, state)
        local result = App.TableResult({ "rowId", "key", "text" })
        result.empty = "No such rows."
        for rowId = 0, 399 do
            local text, key = Quest.GetScriptText(state.number, rowId)
            if text and key and not key:find("_TODO_", 1, true) then
                App.AddRow(result, rowId, key, text)
            end
        end
        return result
    end },
    getNpcQuests = { "Quest.GetNpcQuests", function(app, state)
        local result = App.TableResult({ "questId", "level", "gives", "name" })
        result.empty = "No quests."
        for _, entry in ipairs(Quest.GetNpcQuests(state.number)) do
            App.AddRow(result, entry.QuestId, entry.Level, entry.Gives, entry.Name)
        end
        return result
    end },
}

function QuestApiExplorer.Execute(app, state, action)
    -- A call's return values, each named as its contract names it.
    local function returns(memberId, fn, ...)
        local ok, a, b, c = app:CheckedCall("Quest", memberId, fn, ...)
        state.lastResult = ok and app:ReturnsResult("Quest", action, a, b, c) or App.FormatResult(a)
    end

    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
    elseif listActions[action] then
        local spec = listActions[action]
        local ok, result = app:CheckedCall("Quest", spec[1], spec[2], app, state)
        state.lastResult = ok and result or App.FormatResult(result)
    elseif checkActions[action] then
        returns("Quest." .. action, Quest[action], state.number)
    elseif action == "alliedSocietyRank" then
        returns("Quest.GetAlliedSocietyRank", Quest.GetAlliedSocietyRank, state.number)
    elseif action == "initiateLeve" then
        returns("Quest.InitiateLeve", Quest.InitiateLeve, state.number, state.difficulty)
    elseif action == "decipherTreasureMap" then
        returns("Quest.DecipherTreasureMap", Quest.DecipherTreasureMap, state.number)
    elseif action == "retryLeve" then
        returns("Quest.RetryLeve", Quest.RetryLeve, state.number)
    elseif action == "abandon" then
        returns("Quest.Abandon", Quest.Abandon, state.number)
    elseif action == "abandonLeve" then
        returns("Quest.AbandonLeve", Quest.AbandonLeve, state.number)
    elseif action == "snipeAimNext" then
        returns("Quest.Snipe.AimAt", function()
            local snipe = Quest.Snipe.GetState()
            for _, target in ipairs(snipe and snipe.Targets or {}) do
                if target.Kind == 1 and not target.Done then
                    return Quest.Snipe.AimAt(target.X, target.Y + 1, target.Z)
                end
            end
            return false, "Unavailable"
        end)
    elseif action == "snipeShoot" then
        returns("Quest.Snipe.Shoot", Quest.Snipe.Shoot)
    end
end

-- The inputs of each call; all IDs share one value.
group.monitor = { action = "monitor", stateKey = "monitoring" }
local function number(label, tooltip)
    return { { key = "number", label = label, type = "int", tooltip = tooltip } }
end
group.inputs = {
    alliedSocietyRank = number("alliedSocietyId", "BeastTribe row ID, 1 to 20"),
    alliedSociety = number("alliedSocietyId", "BeastTribe row ID, 1 to 20"),
    alliedSocietyDailies = number("alliedSocietyId", "BeastTribe row ID, 1 to 20"),
    customDeliveryClient = number("clientId", "SatisfactionNpc row ID, 1 to 12"),
    huntingLogEntries = number("logIndex", "0 to 11"),
    getHuntOrder = number("orderId", "MobHuntOrder row ID"),
    decipherTreasureMap = number("itemId", "Item row ID of an undeciphered map"),
    getSteps = number("questId", "Quest row ID or 16-bit ID"),
    getScriptText = number("questId", "Quest row ID or 16-bit ID"),
    getNpcQuests = number("baseId", "ENpcBase row ID"),
    GetQuestName = number("questId", "Quest row ID or 16-bit ID"),
    retryLeve = number("leveId", "Leve row ID"),
    abandonLeve = number("leveId", "Leve row ID"),
    abandon = number("questId", "Quest row ID or 16-bit ID"),
    initiateLeve = {
        { key = "number", label = "leveId", type = "int", tooltip = "Leve row ID" },
        { key = "difficulty", label = "difficulty", type = "int", tooltip = "0 to the journal maximum" },
    },
}
for _, spec in ipairs(checks) do
    group.inputs[spec[1]] = number(spec[2], spec[3])
end

function QuestApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.create = QuestApiExplorer.Create
group.apply = QuestApiExplorer.Apply
group.refresh = QuestApiExplorer.Refresh
group.execute = QuestApiExplorer.Execute
group.dispose = QuestApiExplorer.Dispose
end
