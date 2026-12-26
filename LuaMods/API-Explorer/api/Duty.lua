-- Duty Finder, current content, directors, Deep Dungeons and field operations.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
DutyApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Duty", icon = Icons.Dungeon or Icons.Flag or Icons.Info,
    source = "FFXIVMinion.d.lua / Duty, Event.Duty",
    summary = "Duty Finder, current content, directors and content state.",
    tabs = {
        { id = "finder", label = "Finder" },
        { id = "content", label = "Content" },
        { id = "directors", label = "Directors" },
        { id = "deepDungeon", label = "Deep Dungeon" },
        { id = "occult", label = "Occult Crescent" },
        { id = "eureka", label = "Eureka" },
        { id = "bozja", label = "Bozja" },
        { id = "pvp", label = "PvP" },
        { id = "island", label = "Island Sanctuary" },
        { id = "dynamicEvents", label = "Critical Engagements" },
        { id = "events", label = "Events" },
    },
    members = {},
}

local function add(tab, member)
    member.tab = tab
    group.members[#group.members + 1] = member
    return member
end

local submittedReturns = {
    row("submitted", "boolean", "The game accepted the request."),
    row("status", "string", "Submitted, Unavailable or NativeFault."),
}

-- A read-only object shown as one row per property; values refresh live.
local objects = {}
local function addObject(tab, id, signature, summary, fields)
    local member = add(tab, { id = id, name = id:match("([%w]+)$"), kind = "object", signature = signature, summary = summary, children = {} })
    for _, spec in ipairs(fields) do
        member.children[#member.children + 1] = {
            id = id .. "." .. spec[1], name = spec[1], kind = spec[2] .. " property",
            signature = id .. "." .. spec[1] .. ": " .. spec[2], summary = spec[3],
            returns = { row("value", spec[2], spec[3]) }, liveKey = id .. "." .. spec[1],
        }
    end
    objects[id] = fields
    return member
end
local function addFunction(member, parent)
    member.kind = member.kind or "function"
    if parent then
        parent.children[#parent.children + 1] = member
    end
    return member
end

-- Finder ------------------------------------------------------------------
local finderFields = {
    { "LootRules", "integer?", "ContentsFinderLootRule value." },
    { "IsUnrestrictedParty", "boolean?", "Unrestricted party." },
    { "IsMinimalIL", "boolean?", "Minimum item level." },
    { "IsSilenceEcho", "boolean?", "Silence Echo." },
    { "IsExplorerMode", "boolean?", "Explorer Mode." },
    { "IsLevelSync", "boolean?", "Level sync." },
    { "IsLimitedLevelingRoulette", "boolean?", "Limited leveling roulette." },
}
local finder = addObject("finder", "Duty.ContentsFinder", "Duty.ContentsFinder: Api.Duty.ContentsFinder", "Duty Finder settings.", finderFields)
addFunction({
    id = "Duty.ContentsFinder.SetSettings", name = "SetSettings",
    signature = "ContentsFinder:SetSettings(settings: table): boolean, string",
    summary = "Changes the settings the next queue sends. Fields left out keep their value. Queue languages are the System.Config options ContentsFinderUseLangTypeJA, EN, DE and FR.",
    parameters = { row("settings", "table", "LootRules, IsUnrestrictedParty, IsMinimalIL, IsSilenceEcho, IsExplorerMode and IsLevelSync.") },
    returns = submittedReturns,
    failure = "Raises for an unknown field or a value of the wrong type.",
}, finder)

local queueFields = {
    { "QueueState", "integer?", "ContentsFinderQueueState value." },
    { "QueuedClassJobId", "integer?", "ClassJob row ID." },
    { "QueuedContentRouletteId", "integer?", "ContentRoulette row ID." },
    { "EnteredQueueTimestamp", "integer?", "Unix seconds." },
    { "QueueReadyTimestamp", "integer?", "Unix seconds." },
    { "NextQueueUpdateTimestamp", "integer?", "Unix seconds." },
    { "ClampedPositionInQueue", "integer?", "Queue position." },
    { "PositionInQueue", "integer?", "Queue position." },
    { "PoppedContentLootRule", "integer?", "ContentsFinderLootRule value." },
    { "PoppedContentIsInProgress", "boolean?", "Duty in progress." },
    { "PoppedContentInProgressStartTimestamp", "integer?", "Unix seconds." },
    { "PoppedContentIsUnrestrictedParty", "boolean?", "Popped setting." },
    { "PoppedContentIsMinimalIL", "boolean?", "Popped setting." },
    { "PoppedContentIsLevelSync", "boolean?", "Popped setting." },
    { "PoppedContentIsSilenceEcho", "boolean?", "Popped setting." },
    { "PoppedContentIsExplorerMode", "boolean?", "Popped setting." },
    { "PoppedContentIsLimitedLeveling", "boolean?", "Popped setting." },
}
local queue = addObject("finder", "Duty.ContentsFinder.QueueInfo", "Duty.ContentsFinder.QueueInfo: Api.Duty.QueueInfo",
    "Queue state; popped values apply while QueueState is Ready or Accepted.", queueFields)
addFunction({
    id = "Duty.QueueInfo.GetQueuedEntry", name = "GetQueuedEntry",
    signature = "QueueInfo:GetQueuedEntry(index: integer): integer?, integer?",
    summary = "One of five queued entries; ContentType 0 is empty.",
    parameters = { row("index", "integer", "1 to 5.") },
    returns = { row("contentType", "integer?", "ContentsType value."), row("id", "integer?", "ContentRoulette or ContentFinderCondition row ID.") },
    action = "queuedEntry",
}, queue)
addFunction({
    id = "Duty.QueueInfo.GetPoppedQueueEntry", name = "GetPoppedQueueEntry",
    signature = "QueueInfo:GetPoppedQueueEntry(): integer?, integer?", summary = "The popped entry.",
    returns = { row("contentType", "integer?", "ContentsType value."), row("id", "integer?", "Row ID.") },
    liveKey = "Duty.QueueInfo.GetPoppedQueueEntry",
}, queue)
addFunction({
    id = "Duty.QueueInfo.QueueDuties", name = "QueueDuties",
    signature = "QueueInfo:QueueDuties(...: integer): boolean, string", summary = "Queue for one to five duties.",
    parameters = { row("...", "integer", "ContentFinderCondition row IDs.") }, returns = submittedReturns,
    failure = "Raises for no IDs, more than five, or invalid numbers.", action = "queueDuties",
}, queue)
addFunction({
    id = "Duty.QueueInfo.QueueRoulette", name = "QueueRoulette",
    signature = "QueueInfo:QueueRoulette(contentRouletteId: integer): boolean, string", summary = "Queue for a roulette.",
    parameters = { row("contentRouletteId", "integer", "ContentRoulette row ID.") }, returns = submittedReturns,
    action = "queueRoulette",
}, queue)
addFunction({
    id = "Duty.QueueInfo.CancelQueue", name = "CancelQueue",
    signature = "QueueInfo:CancelQueue(): boolean, string", summary = "Leave the queue.",
    returns = submittedReturns, action = "cancelQueue",
}, queue)

local infoFields = {
    { "ContentType", "integer?", "QueueContentType value." },
    { "IsReservingServer", "boolean?", "Reserving a server." },
    { "PositionInQueue", "integer?", "Queue position." },
    { "AverageWaitTime", "integer?", "Minutes." },
    { "TanksFound", "integer?", "" }, { "TanksNeeded", "integer?", "" },
    { "HealersFound", "integer?", "" }, { "HealersNeeded", "integer?", "" },
    { "DPSFound", "integer?", "" }, { "DPSNeeded", "integer?", "" },
    { "PlayersFound", "integer?", "" }, { "PlayersNeeded", "integer?", "" },
}
addObject("finder", "Duty.ContentsFinder.QueueInfo.DisplayInfoState",
    "QueueInfo.DisplayInfoState: Api.Duty.QueueInfoState", "What the queue window shows.", infoFields)

add("finder", {
    id = "Duty.GetDutyAvailability", name = "GetDutyAvailability", kind = "function",
    signature = "Duty.GetDutyAvailability(contentFinderConditionId: integer, classJobId?: integer): boolean, string, Api.Duty.Availability?",
    summary = "Whether you meet a duty's requirements: expansion, unlock, job, level and item level. API-Lib.",
    sideEffect = "Checks the duty ID entered here with your current job.",
    parameters = { row("contentFinderConditionId", "integer", "ContentFinderCondition row ID, such as 4 for Sastasha."),
        row("classJobId", "integer?", "ClassJob row ID; nil is your current job.") },
    returns = { row("available", "boolean", "Every requirement is met."),
        row("status", "string", "Available, or the first unmet requirement such as ItemLevelTooLow."),
        row("details", "Api.Duty.Availability?", "Levels, item levels, the unlock and how the duty can be entered; nil for an unknown duty.") },
    action = "availability",
})
local instanceContent = add("finder", {
    id = "Duty.InstanceContent", name = "InstanceContent", kind = "read-only table",
    signature = "Duty.InstanceContent: Api.Duty.InstanceContent", summary = "Penalties, roulette bonuses and PvP spectators.", children = {},
})
addFunction({ id = "Duty.InstanceContent.GetPenaltyRemainingInMinutes", name = "GetPenaltyRemainingInMinutes",
    signature = "Duty.InstanceContent.GetPenaltyRemainingInMinutes(index: integer): integer?", summary = "Minutes left of a duty finder penalty. Shown: penalty 0.",
    parameters = { row("index", "integer", "Penalty 0 or 1.") },
    returns = { row("minutes", "integer?", "Minutes left; 0 without a penalty.") }, liveKey = "Duty.InstanceContent.GetPenaltyRemainingInMinutes" }, instanceContent)
addFunction({ id = "Duty.InstanceContent.IsRouletteIncomplete", name = "IsRouletteIncomplete",
    signature = "Duty.InstanceContent.IsRouletteIncomplete(contentRouletteId: integer): boolean?",
    summary = "Roulette bonus still available today.", parameters = { row("contentRouletteId", "integer", "ContentRoulette row ID.") },
    returns = { row("incomplete", "boolean?", "Bonus available.") }, action = "rouletteIncomplete" }, instanceContent)
addFunction({ id = "Duty.InstanceContent.GetRouletteRoleInNeed", name = "GetRouletteRoleInNeed",
    signature = "Duty.InstanceContent.GetRouletteRoleInNeed(contentRouletteId: integer): string?",
    summary = "The role with the \"Adventurer in Need\" reward now.", parameters = { row("contentRouletteId", "integer", "ContentRoulette row ID.") },
    returns = { row("role", "string?", "Tank, Healer, DPS or None; nil for a roulette without this reward.") }, action = "rouletteRole" }, instanceContent)
addFunction({ id = "Duty.InstanceContent.IsLimitedTimeBonusActive", name = "IsLimitedTimeBonusActive",
    signature = "Duty.InstanceContent.IsLimitedTimeBonusActive(): boolean?", summary = "A limited-time duty bonus is active.",
    returns = { row("active", "boolean?", "Nil while unreadable.") }, liveKey = "Duty.InstanceContent.IsLimitedTimeBonusActive" }, instanceContent)
addFunction({ id = "Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId",
    name = "GetRankedCrystallineConflictHostingDataCenterId",
    signature = "Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId(): integer?",
    summary = "The data center that hosts ranked Crystalline Conflict.",
    returns = { row("dataCenterId", "integer?", "Data center ID; nil while unreadable.") }, liveKey = "Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId" }, instanceContent)

-- Content -----------------------------------------------------------------
local contentFunctions = {
    { "GetCurrentContentId", "integer?", "EventFramework current content ID." },
    { "GetCurrentContentType", "integer?", "ContentType value." },
    { "GetCurrentContentFinderConditionId", "integer?", "ContentFinderCondition row ID; 0 outside duties." },
    { "CanLeaveCurrentContent", "boolean?", "The content can be left." },
    { "GetVote", "string?", "Dismiss or Abandon while a vote asks you; nil otherwise. Answer with Duty.AnswerVote. API-Lib." },
    { "GetCommendCount", "integer?", "Players the open Player Commendation window can commend; nil while it is closed. Commend with Duty.Commend. API-Lib." },
}
for _, spec in ipairs(contentFunctions) do
    add("content", {
        id = "Duty." .. spec[1], name = spec[1], kind = "function",
        signature = "Duty." .. spec[1] .. "(): " .. spec[2], summary = spec[3],
        returns = { row("value", spec[2], spec[3]) }, liveKey = "Duty." .. spec[1],
    })
end
add("content", {
    id = "Duty.GetCountdown", name = "GetCountdown", kind = "function",
    signature = "Duty.GetCountdown(): boolean?, number?, integer?",
    summary = "The pull countdown. Start one with Chat.Send(\"/countdown 10\").",
    returns = { row("active", "boolean?", "Nil while no character is loaded."), row("remainingSeconds", "number?", "Nil while none runs."),
        row("initiatorId", "integer?", "Entity ID of the player who started it.") },
    liveKey = "Duty.GetCountdown",
})
add("content", {
    id = "Duty.GetCurrentContentName", name = "GetCurrentContentName", kind = "function",
    signature = "Duty.GetCurrentContentName(): string?", summary = "Name of the duty you are in. API-Lib.",
    returns = { row("name", "string?", "ContentFinderCondition name.") }, liveKey = "Duty.GetCurrentContentName",
})
add("content", {
    id = "Duty.IsCleared", name = "IsCleared", kind = "function",
    signature = "Duty.IsCleared(): boolean?", summary = "Whether the server cleared the duty you are in; true until you leave. API-Lib.",
    returns = { row("cleared", "boolean?", "Nil outside instance content.") }, liveKey = "Duty.IsCleared",
})
add("content", {
    id = "Duty.HasDataBit", name = "HasDataBit", kind = "function",
    signature = "Duty.HasDataBit(index: integer, bitIndex: integer): boolean?",
    summary = "Whether one bit of the duty script's variable byte is set; each duty uses them its own way, such as one bit per finished stage. API-Lib.",
    parameters = { row("index", "integer", "Byte 1 to 12."), row("bitIndex", "integer", "Bit 0 (lowest) to 7.") },
    returns = { row("set", "boolean?", "Nil outside a duty.") }, liveKey = "Duty.HasDataBit",
})
add("content", {
    id = "Duty.LeaveCurrentContent", name = "LeaveCurrentContent", kind = "function",
    signature = "Duty.LeaveCurrentContent(): boolean, string", summary = "Leave the current duty; the game checks whether it can.",
    returns = submittedReturns, action = "leave",
})
local todoFields = {
    { "IsShown", "boolean?", "HUD objective block shown." },
    { "IsFullUpdatePending", "boolean?", "Update pending." },
    { "Title", "string?", "Title." },
    { "Objective", "string?", "Objective." },
    { "ReliefText", "string?", "Relief text." },
    { "Director", "Api.Duty.Director?", "Director shown in the HUD." },
}
addObject("content", "Duty.DirectorTodo", "Duty.DirectorTodo: Api.Duty.DirectorTodo", "The HUD objective block.", todoFields)
addObject("content", "Duty.FateDirectorTodo", "Duty.FateDirectorTodo: Api.Duty.DirectorTodo", "The FATE objective block.", todoFields)

-- Directors ---------------------------------------------------------------
add("directors", {
    id = "Duty.IterateDirectors", name = "IterateDirectors", kind = "function",
    signature = "for index, director in Duty.IterateDirectors() do ... end", summary = "Every director in DirectorModule.",
    returns = { row("index", "integer", "List position, as GetDirector takes it."), row("director", "Api.Duty.Director", "Director handle.") },
    returnsLabel = "Yields", liveKey = "Duty.IterateDirectors",
})
add("directors", {
    id = "Duty.GetDirector", name = "GetDirector", kind = "function",
    signature = "Duty.GetDirector(index: integer): Api.Duty.Director?", summary = "The director at a list position. Shown: the one selected above.",
    parameters = { row("index", "integer", "List position, starting at 1.") },
    returns = { row("director", "Api.Duty.Director?", "Director handle; nil for an empty position.") }, liveKey = "Duty.GetDirector",
})
add("directors", {
    id = "Duty.GetContentDirector", name = "GetContentDirector", kind = "function",
    signature = "Duty.GetContentDirector(): Api.Duty.Director?", summary = "The director of the duty you are in.",
    returns = { row("director", "Api.Duty.Director?", "Nil outside a duty.") }, liveKey = "Duty.GetContentDirector",
})
local directorFields = {
    { "EventId", "integer", "EventId; high 16 bits are EventHandlerContent." },
    { "IsValid", "boolean", "The director exists in this update; the check for a kept handle." },
    { "IconId", "integer?", "" }, { "EventType", "integer?", "" }, { "EventParam", "integer?", "" },
    { "EventGameObjectEntityId", "integer?", "" }, { "Scene", "integer?", "" }, { "SceneGameObjectEntityId", "integer?", "" },
    { "LuaStatus", "integer?", "" }, { "ContentId", "integer?", "Content row ID." }, { "ContentFlags", "integer?", "1 is Explorer Mode." },
    { "Sequence", "integer?", "" }, { "EventItemId", "integer?", "" },
    { "DirectorStartTimestamp", "integer?", "Unix seconds." }, { "DirectorEndTimestamp", "integer?", "Unix seconds." },
    { "Title", "string?", "" }, { "Objective", "string?", "" }, { "ReliefText", "string?", "" },
    { "HasTimer", "boolean?", "" }, { "TimeRemaining", "integer?", "Seconds." }, { "RecommendedLevel", "integer?", "" },
    { "TodoCount", "integer?", "0 to 10." }, { "EventObjectCount", "integer?", "" },
    { "IsContentDirector", "boolean", "" }, { "InstanceContentType", "integer?", "InstanceContentType value." },
    { "IsCleared", "boolean?", "The duty is cleared; instance content directors only." },
    { "ContentTimeLeft", "number?", "Seconds." }, { "CurrentLevel", "integer?", "" }, { "MaxLevel", "integer?", "" },
    { "ContentTimeMax", "integer?", "Seconds." }, { "InstanceContentTextStartRowId", "integer?", "" },
    { "InstanceContentTextRowCount", "integer?", "" }, { "MapEffectCount", "integer?", "" },
    { "ContentDirectorManagedSGRowId", "integer?", "" },
}
local director = addObject("directors", "Duty.Director", "Api.Duty.Director", "The selected director.", directorFields)
addFunction({ id = "Duty.Director.GetTodo", name = "GetTodo",
    signature = "director:GetTodo(index: integer): integer?, string?, boolean?, boolean?, integer?, integer?, integer?, integer?",
    summary = "One objective of the director's to-do list.", sideEffect = "Lists every objective of the selected director.",
    parameters = { row("index", "integer", "1 to TodoCount.") },
    returns = { row("type", "integer?", "TodoType value; it decides which counts apply."), row("text", "string?", "Objective text."),
        row("complete", "boolean?", "Done."), row("checkOnCompletion", "boolean?", "Checked off when done."),
        row("currentCount", "integer?", "Progress."), row("neededCount", "integer?", "Goal."),
        row("endTimestamp", "integer?", "Unix seconds."), row("duration", "integer?", "Seconds.") },
    action = "todos" }, director)
addFunction({ id = "Duty.Director.GetFieldOperationTodoCount", name = "GetFieldOperationTodoCount",
    signature = "director:GetFieldOperationTodoCount(set: integer): integer?",
    summary = "Objectives of a field operation (Eureka, Bozja, Occult Crescent) beyond GetTodo.",
    sideEffect = "Lists both sets of the selected director.",
    parameters = { row("set", "integer", "0 or 1.") },
    returns = { row("count", "integer?", "Objectives in the set.") },
    action = "fieldTodos" }, director)
addFunction({ id = "Duty.Director.GetFieldOperationTodo", name = "GetFieldOperationTodo",
    signature = "director:GetFieldOperationTodo(set: integer, index: integer): integer?, string?, boolean?, boolean?, integer?, integer?, integer?, integer?",
    summary = "One field operation objective; same values as GetTodo.",
    sideEffect = "Lists both sets of the selected director.",
    parameters = { row("set", "integer", "0 or 1."), row("index", "integer", "1 to the set's count.") },
    returns = { row("type", "integer?", "TodoType value; it decides which counts apply."), row("text", "string?", "Objective text."),
        row("complete", "boolean?", "Done."), row("checkOnCompletion", "boolean?", "Checked off when done."),
        row("currentCount", "integer?", "Progress."), row("neededCount", "integer?", "Goal."),
        row("endTimestamp", "integer?", "Unix seconds."), row("duration", "integer?", "Seconds.") },
    action = "fieldTodos" }, director)
addFunction({ id = "Duty.Director.GetMapEffect", name = "GetMapEffect",
    signature = "director:GetMapEffect(index: integer): integer?, integer?, integer?", summary = "One map effect: an arena change the duty switches on or off.",
    sideEffect = "Lists the map effects of the selected director.",
    parameters = { row("index", "integer", "1 to MapEffectCount.") },
    returns = { row("layoutId", "integer?", "Layout instance ID."), row("state", "integer?", "Current state."), row("flags", "integer?", "Flag bits.") },
    action = "mapEffects" }, director)
addFunction({ id = "Duty.Director.GetEventObject", name = "GetEventObject",
    signature = "director:GetEventObject(index: integer): integer?, integer?", summary = "One object the duty script uses.",
    sideEffect = "Lists the event objects of the selected director.",
    parameters = { row("index", "integer", "1 to EventObjectCount.") },
    returns = { row("entityId", "integer?", "Entity ID."), row("objectIndex", "integer?", "Position in the object table.") },
    action = "eventObjects" }, director)
addFunction({ id = "Duty.Director.GetInstanceContentText", name = "GetInstanceContentText",
    signature = "director:GetInstanceContentText(rowId: integer): string?", summary = "A text of the duty, such as a mechanic call-out.",
    parameters = { row("rowId", "integer", "InstanceContentTextData row ID.") },
    returns = { row("text", "string?", "Nil when the duty has not loaded that row.") }, action = "instanceText" }, director)
addFunction({ id = "Duty.Director.GetLastInstanceContentText", name = "GetLastInstanceContentText",
    signature = "director:GetLastInstanceContentText(): integer?, integer?",
    summary = "The last text row the duty resolved: an objective or a line it showed.",
    returns = { row("rowId", "integer?", "InstanceContentTextData row ID; nil before the first, or for another director."),
        row("sequence", "integer?", "Grows with every resolved row, a repeat included.") },
    action = "lastInstanceText" }, director)
addFunction({ id = "Duty.Director.GetSceneFlags", name = "GetSceneFlags",
    signature = "director:GetSceneFlags(): integer?, integer?",
    summary = "Advanced: raw scene flag bits; their meaning depends on the content.",
    returns = { row("low", "integer?", "Low 32 bits."), row("high", "integer?", "High 32 bits.") },
    action = "sceneFlags" }, director)
addFunction({ id = "Duty.Director.GetUnionData", name = "GetUnionData",
    signature = "director:GetUnionData(index: integer): integer?",
    summary = "One of the duty script's variable bytes, set by the server; each duty uses them its own way, such as progress bits.",
    sideEffect = "Lists all 12 bytes of the selected director.",
    parameters = { row("index", "integer", "1 to 12.") },
    returns = { row("value", "integer?", "Byte value.") },
    action = "unionData" }, director)

-- Deep Dungeon ------------------------------------------------------------
local deepDungeonFields = {
    { "IsActive", "boolean", "You are in a deep dungeon." },
    { "DeepDungeonId", "integer?", "DeepDungeon row ID." }, { "Floor", "integer?", "" }, { "SetIndex", "integer?", "" },
    { "ReturnProgress", "integer?", "" }, { "PassageProgress", "integer?", "" },
    { "WeaponLevel", "integer?", "" }, { "ArmorLevel", "integer?", "" }, { "SyncedGearLevel", "integer?", "" },
    { "HoardCount", "integer?", "" }, { "GimmickEffectIdCurrent", "integer?", "" }, { "GimmickEffectIdNext", "integer?", "" },
    { "BonusLootItemId", "integer?", "" }, { "StatusId", "integer?", "DeepDungeonStatus row ID." },
    { "BanId", "integer?", "DeepDungeonBan row ID." }, { "DangerId", "integer?", "DeepDungeonDanger row ID." },
    { "IsHoardSensed", "boolean?", "The floor holds an accursed hoard, sensed with a Pomander of Intuition." },
    { "LayoutInitializationType", "integer?", "Floor layout: 1 and 2 the two room tilesets, 5 the Hall of Fallacies; others have no room map." },
    { "HasStones", "boolean?", "" }, { "StoneCount", "integer?", "" }, { "StoneState", "integer?", "" },
}
local deepDungeon = addObject("deepDungeon", "Duty.DeepDungeon", "Duty.DeepDungeon: Api.Duty.DeepDungeon",
    "The current deep dungeon floor.", deepDungeonFields)
addFunction({ id = "Duty.DeepDungeon.GetItem", name = "GetItem",
    signature = "DeepDungeon:GetItem(slot: integer): integer?, integer?, boolean?, boolean?", summary = "One pomander slot.",
    sideEffect = "Lists all 16 pomander slots.",
    parameters = { row("slot", "integer", "0 to 15 (DeepDungeon PomanderSlot).") },
    returns = { row("itemId", "integer?", "DeepDungeonItem row."), row("count", "integer?", "Held."),
        row("isUsable", "boolean?", "Usable now."), row("isActive", "boolean?", "Its effect is running.") },
    action = "pomanders" }, deepDungeon)
addFunction({ id = "Duty.DeepDungeon.GetStone", name = "GetStone",
    signature = "DeepDungeon:GetStone(slot: integer): integer?, integer?", summary = "One magicite or demiclone slot.",
    sideEffect = "Lists the stones.",
    parameters = { row("slot", "integer", "0 to StoneCount - 1.") },
    returns = { row("id", "integer?", "Stone row ID."), row("type", "integer?", "1 or 2; selects the stone sheet.") },
    action = "stones" }, deepDungeon)
addFunction({ id = "Duty.DeepDungeon.GetRoomFlags", name = "GetRoomFlags",
    signature = "DeepDungeon:GetRoomFlags(room: integer): integer?", summary = "Doors and markers of one room on the floor map.",
    sideEffect = "Lists the 25 rooms, the party and the chests.",
    parameters = { row("room", "integer", "Room index 0 to 24.") },
    returns = { row("flags", "integer?", "Bits: 1 N, 2 S, 4 W, 8 E, 16 Return, 32 Passage, 64 Home, 128 Revealed.") },
    action = "rooms" }, deepDungeon)
addFunction({ id = "Duty.GetDeepDungeonFloorMessages", name = "GetDeepDungeonFloorMessages",
    signature = "Duty.GetDeepDungeonFloorMessages(): string?, string?, string?",
    summary = "The floor's status, ban and danger messages. API-Lib.",
    returns = { row("status", "string?", "Floor status message."), row("ban", "string?", "Banned action message."),
        row("danger", "string?", "Danger message.") }, liveKey = "Duty.GetDeepDungeonFloorMessages" }, deepDungeon)
addFunction({ id = "Duty.GetDeepDungeonSaves", name = "GetDeepDungeonSaves",
    signature = "Duty.GetDeepDungeonSaves(): { Slot: integer, IsEmpty: boolean, IsFinished: boolean, Texts: string[] }[]?",
    summary = "The save slots of the open deep dungeon save window. API-Lib.",
    returns = { row("saves", "table[]?", "Per slot: Slot 1 or 2, IsEmpty, IsFinished (failed or completed) and its Texts. Nil while the window is closed.") },
    liveKey = "Duty.GetDeepDungeonSaves" }, deepDungeon)
addFunction({ id = "Duty.DeepDungeon.UsePomander", name = "UsePomander",
    signature = "DeepDungeon:UsePomander(slot: integer): boolean, string", summary = "Use a pomander.",
    parameters = { row("slot", "integer", "0 to 15.") }, returns = submittedReturns, action = "usePomander" }, deepDungeon)
addFunction({ id = "Duty.DeepDungeon.UseStone", name = "UseStone",
    signature = "DeepDungeon:UseStone(slot: integer): boolean, string", summary = "Use a magicite or demiclone.",
    parameters = { row("slot", "integer", "0 to 2.") }, returns = submittedReturns, action = "useStone" }, deepDungeon)

-- Occult Crescent ---------------------------------------------------------
local occultFields = {
    { "IsActive", "boolean", "You are in Occult Crescent." },
    { "CurrentSupportJob", "integer?", "MKDSupportJob row ID." },
    { "CurrentKnowledge", "integer?", "" }, { "NeededKnowledge", "integer?", "" },
    { "NeededJobExperience", "integer?", "" }, { "Silver", "integer?", "" }, { "Gold", "integer?", "" },
    { "KnowledgeLevelSync", "integer?", "" },
}
local occult = addObject("occult", "Duty.OccultCrescent", "Duty.OccultCrescent: Api.Duty.OccultCrescent",
    "Occult Crescent state.", occultFields)
addFunction({ id = "Duty.OccultCrescent.GetSupportJob", name = "GetSupportJob",
    signature = "OccultCrescent:GetSupportJob(supportJob: integer): integer?, integer?", summary = "Level and experience of a support job.",
    sideEffect = "Lists all 24 support jobs.",
    parameters = { row("supportJob", "integer", "MKDSupportJob row ID, 0 to 23.") },
    returns = { row("level", "integer?", "0 while locked."), row("experience", "integer?", "Experience.") },
    action = "supportJobs" }, occult)
addFunction({ id = "Duty.OccultCrescent.ChangeSupportJob", name = "ChangeSupportJob",
    signature = "OccultCrescent:ChangeSupportJob(supportJob: integer): boolean, string", summary = "Change the support job.",
    parameters = { row("supportJob", "integer", "MKDSupportJob row ID, 0 to 23.") }, returns = submittedReturns, action = "changeSupportJob" }, occult)

-- Eureka and Bozja --------------------------------------------------------
local eureka = addObject("eureka", "Duty.Eureka", "Duty.Eureka: Api.Duty.Eureka", "Eureka state.", {
    { "IsActive", "boolean", "You are in Eureka." },
    { "CurrentExperience", "integer?", "Elemental experience." }, { "NeededExperience", "integer?", "For the next elemental level." },
    { "MagiaAetherCharge", "integer?", "" }, { "MagiaAether", "integer?", "" }, { "Magicite", "integer?", "" },
})
addFunction({ id = "Duty.Eureka.GetElements", name = "GetElements",
    signature = "Eureka:GetElements(): integer?, integer?, integer?, integer?, integer?, integer?", summary = "The magia board's elements.",
    returns = { row("fire", "integer?", ""), row("ice", "integer?", ""), row("wind", "integer?", ""),
        row("earth", "integer?", ""), row("lightning", "integer?", ""), row("water", "integer?", "") },
    action = "eurekaElements" }, eureka)
-- The Logos Manipulator's buttons (AddLogosMneme, MixLogosMnemes and the rest) are in the GameGUIActions group.
addFunction({ id = "Duty.Eureka.GetLogos", name = "GetLogos",
    signature = "Eureka:GetLogos(): Api.Duty.EurekaLogos?", summary = "Mnemes, held logos actions and the open Logos Manipulator.",
    returns = { row("logos", "Api.Duty.EurekaLogos?", "A new table, nil until logos actions are unlocked and loaded.") }, action = "eurekaLogos" }, eureka)
addFunction({ id = "Duty.Eureka.UseLogosActions", name = "UseLogosActions",
    signature = "Eureka:UseLogosActions(slot: integer): boolean, string", summary = "Turn held logos actions into the duty actions.",
    parameters = { row("slot", "integer", "Position in GetLogos().Slots, from 1.") },
    returns = submittedReturns, action = "useLogosActions" }, eureka)
local bozja = addObject("bozja", "Duty.Bozja", "Duty.Bozja: Api.Duty.Bozja", "Bozjan Southern Front and Zadnor state.", {
    { "IsActive", "boolean", "The content's data arrived." },
    { "CurrentMettle", "integer?", "" }, { "ResistanceRank", "integer?", "" },
})
addFunction({ id = "Duty.Bozja.GetHolster", name = "GetHolster",
    signature = "Bozja:GetHolster(): integer[]?", summary = "The lost actions in the holster.",
    returns = { row("actionIds", "integer[]?", "MYCTemporaryItem row IDs, one per copy.") }, action = "bozjaHolster" }, bozja)
addFunction({ id = "Duty.Bozja.UseHolsterAction", name = "UseHolsterAction",
    signature = "Bozja:UseHolsterAction(actionId: integer, slot: integer): boolean, string",
    summary = "Put a lost action into a duty action slot, or use a lost item.",
    parameters = { row("actionId", "integer", "MYCTemporaryItem row ID."), row("slot", "integer", "Duty action slot, 0 or 1. The Explorer uses 0.") },
    returns = submittedReturns, action = "useHolsterAction" }, bozja)

-- PvP ---------------------------------------------------------------------
local pvp = addObject("pvp", "Duty.PvP", "Duty.PvP: Api.Duty.PvP", "Crystalline Conflict, Frontline and Rival Wings matches.", {})
addFunction({ id = "Duty.PvP.GetMatch", name = "GetMatch",
    signature = "PvP:GetMatch(): Api.Duty.PvPMatch?", summary = "State, score and objectives of the current match.",
    returns = { row("match", "Api.Duty.PvPMatch?", "A new table, nil outside a match.") }, action = "pvpMatch" }, pvp)

-- Island Sanctuary --------------------------------------------------------
-- The buttons (EntrustPlot, CollectGranary, ScheduleCraft and the rest) are in the GameGUIActions group.
local function addIsland(name, arguments, result, summary, parameters, returns, action, sideEffect)
    add("island", { id = "Duty.IslandSanctuary." .. name, name = name, kind = "function",
        signature = "Duty.IslandSanctuary." .. name .. "(" .. arguments .. "): " .. result, summary = summary .. " API-Lib.",
        parameters = parameters, returns = returns, action = action, sideEffect = sideEffect })
end
local unlockedReturns = { row("unlocked", "boolean?", "Nil away from the island.") }
addIsland("GetState", "", "Api.Duty.IslandSanctuary.State?", "Rank, vision, buildings, favors and the products' supply and demand.", nil,
    { row("island", "Api.Duty.IslandSanctuary.State?", "Nil away from the island. Favors and Products arrive after their request.") }, "islandState")
addIsland("GetMode", "", "integer?, integer?, string?", "The mode of the island's action bar.", nil,
    { row("modeId", "integer?", "0 Free, 1 Gather, 2 Sow, 3 Water, 4 Cull, 5 Capture, 6 Feed, 7 Pet, 8 Beckon."), row("itemId", "integer?", "The item the mode uses."), row("name", "string?", "") }, "islandMode")
addIsland("SetMode", "modeId: integer, itemId?: integer", "boolean, string", "Change the mode.",
    { row("modeId", "integer", "0 Free, 1 Gather, 2 Sow, 3 Water, 4 Cull, 5 Capture, 6 Feed, 7 Pet, 8 Beckon."), row("itemId", "integer?", "Such as the seeds to sow.") }, submittedReturns, "islandSetMode", "Changes the mode.")
addIsland("GetPlots", "", "Api.Duty.IslandSanctuary.Plot[]?", "The plots of the cropland.", nil,
    { row("plots", "Api.Duty.IslandSanctuary.Plot[]?", "By plot number.") }, "islandPlots")
addIsland("GetAnimals", "", "Api.Duty.IslandSanctuary.Animal[]?", "The animals in the pasture.", nil,
    { row("animals", "Api.Duty.IslandSanctuary.Animal[]?", "") }, "islandAnimals")
addIsland("GetExpeditions", "", "Api.Duty.IslandSanctuary.Expedition[]?", "The granaries' expeditions and what they brought.", nil,
    { row("expeditions", "Api.Duty.IslandSanctuary.Expedition[]?", "By granary number.") }, "islandExpeditions")
addIsland("GetSchedule", "", "Api.Duty.IslandSanctuary.Craft[]?", "The workshops' crafts of the cycle the server sent last.", nil,
    { row("crafts", "Api.Duty.IslandSanctuary.Craft[]?", "Nil until RequestSchedule was sent once.") }, "islandSchedule")
addIsland("IsItemUnlocked", "pouchItemId: integer", "boolean?", "Whether the isleventory shows an item.",
    { row("pouchItemId", "integer", "MJIItemPouch row ID, from 0.") }, unlockedReturns, "islandItem")
addIsland("IsRecipeUnlocked", "recipeId: integer", "boolean?", "Whether the crafting log shows a recipe.",
    { row("recipeId", "integer", "MJIRecipe row ID, from 0.") }, unlockedReturns, "islandRecipe")
addIsland("GetRecipes", "", "Api.Duty.IslandSanctuary.Recipe[]?", "The recipes of the crafting log and how often you can craft them.", nil,
    { row("recipes", "Api.Duty.IslandSanctuary.Recipe[]?", "Nil away from the island.") }, "islandRecipes")
addIsland("GetBuildingOffer", "index?: integer", "Api.Duty.IslandSanctuary.BuildingOffer?", "What the open construction window needs.",
    { row("index", "integer?", "Window occurrence, from 1.") },
    { row("offer", "Api.Duty.IslandSanctuary.BuildingOffer?", "Nil while the window is not ready.") }, "islandBuilding")
addIsland("GetExportItems", "index?: integer", "Api.Duty.IslandSanctuary.ExportItem[]?", "The rows of the open export window's tab.",
    { row("index", "integer?", "Window occurrence, from 1.") },
    { row("items", "Api.Duty.IslandSanctuary.ExportItem[]?", "Nil while the window is not ready.") }, "islandExport")
addIsland("Craft", "recipeId: integer, count?: integer", "boolean, string", "Craft a recipe of the crafting log.",
    { row("recipeId", "integer", "MJIRecipe row ID, from 0."), row("count", "integer?", "1 to 999. The Explorer crafts one.") }, submittedReturns,
    "islandCraft", "Uses the materials.")
addIsland("IsFunctionUnlocked", "functionId: integer", "boolean?", "Whether the visions and the rank reached a function.",
    { row("functionId", "integer", "MJIFunction row ID.") }, unlockedReturns, "islandFunction")
addIsland("RequestDemand", "", "boolean, string", "Ask the server for supply and demand.", nil, submittedReturns, "islandDemand", "Sends one request.")
addIsland("RequestFavors", "", "boolean, string", "Ask the server for the favors.", nil, submittedReturns, "islandFavors", "Sends one request.")

local dynamicEventFields = {
    { "IsActive", "boolean", "The current content has critical engagements." },
    { "CurrentEventId", "integer?", "DynamicEvent row ID you take part in." },
    { "EventCount", "integer", "Event slots." },
}
local dynamicEvents = addObject("dynamicEvents", "Duty.DynamicEvents", "Duty.DynamicEvents: Api.Duty.DynamicEvents",
    "Critical engagements in Bozja, Delubrum Reginae and Occult Crescent.", dynamicEventFields)
addFunction({ id = "Duty.DynamicEvents.GetEvent", name = "GetEvent",
    signature = "DynamicEvents:GetEvent(index: integer): integer?, integer?, integer?, integer?, integer?, integer?, number?, number?, number?",
    summary = "One critical engagement.", sideEffect = "Lists the critical engagements.",
    parameters = { row("index", "integer", "1 to EventCount.") },
    returns = { row("id", "integer?", "DynamicEvent row."), row("state", "integer?", "DynamicEventState value."),
        row("participants", "integer?", "Players taking part."), row("progress", "integer?", "Percent."),
        row("startTimestamp", "integer?", "Unix seconds."), row("secondsLeft", "integer?", "Seconds."),
        row("x", "number?", "Map marker X."), row("y", "number?", "Map marker Y."), row("z", "number?", "Map marker Z.") },
    action = "dynamicEvents" }, dynamicEvents)

-- Events ------------------------------------------------------------------
local eventNames = {
    { "QueueStateChanged", "previous, current" },
    { "ContentChanged", "previousEventId, eventId" },
    { "SequenceChanged", "eventId, previous, current" },
    { "DeepDungeonFloorChanged", "previous, current" },
    { "MapEffectChanged", "index, layoutId, previousState, state, flags, animation" },
    { "CountdownStarted", "seconds, initiatorId" },
    { "CountdownEnded", "completed" },
}
local events = add("events", { id = "Event.Duty", name = "Duty", kind = "read-only table",
    signature = "Event.Duty: Api.Event.Duty", summary = "Duty event selectors.", children = {} })
for _, spec in ipairs(eventNames) do
    events.children[#events.children + 1] = {
        id = "Event.Duty." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.Duty." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = "Latest " .. spec[1] .. " event while monitoring.", liveKey = "Event.Duty." .. spec[1],
    }
end
ApiExplorerRegistry.Register(group)

-- Runtime -----------------------------------------------------------------
local function display(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    if type(value) == "userdata" then return tostring(value) end
    return tostring(value)
end

local function readField(object, name)
    return object[name]
end

local function joinValues(...)
    local values = {}
    for index = 1, select("#", ...) do values[index] = display(select(index, ...)) end
    return table.concat(values, ", ")
end

local function refreshObject(app, id, source)
    for _, spec in ipairs(objects[id]) do
        local key = id .. "." .. spec[1]
        if source == nil then
            app.live[key] = "nil"
        else
            local ok, value = app:CheckedCall("Duty", key, readField, source, spec[1])
            app.live[key] = ok and display(value) or "Unavailable"
        end
    end
end

local function eventHandlerName(eventId)
    local handler = math.floor(eventId / 65536)
    return EventHandlerContentNames[handler] or string.format("0x%X", handler)
end

local function directorLabel(app, handle)
    local ok, title = app:CheckedCall("Duty", "Duty.Director.Title", readField, handle, "Title")
    local text = eventHandlerName(handle.EventId) .. " " .. tostring(handle.EventId % 65536)
    if ok and title and title ~= "" then text = text .. " - " .. title end
    return text
end

local function selectedDirector(app, state)
    if state.directorIndex <= 0 then
        local ok, value = app:CheckedCall("Duty", "Duty.GetContentDirector", Duty.GetContentDirector)
        return ok and value or nil
    end
    local ok, value = app:CheckedCall("Duty", "Duty.GetDirector", Duty.GetDirector, state.directorIndex)
    return ok and value or nil
end

function DutyApiExplorer.Create(app, state)
    state.number = 1
    state.idsText = ""
    state.directorIndex = 0
    state.directorLabels = { "Content director" }
    state.eventHandles = {}
    state.monitoring = false
    state.nextRefreshAt = 0
    state.lastResult = ""
end

function DutyApiExplorer.Apply(app, state, pending)
    if pending.number ~= nil then state.number = math.max(0, math.min(4294967295, pending.number)) end
    if pending.idsText ~= nil then state.idsText = pending.idsText end
    if pending.directorIndex ~= nil then
        state.directorIndex = pending.directorIndex
        state.nextRefreshAt = 0
    end
end

local function refreshFinder(app)
    refreshObject(app, "Duty.ContentsFinder", Duty.ContentsFinder)
    refreshObject(app, "Duty.ContentsFinder.QueueInfo", Duty.ContentsFinder.QueueInfo)
    refreshObject(app, "Duty.ContentsFinder.QueueInfo.DisplayInfoState", Duty.ContentsFinder.QueueInfo.DisplayInfoState)
    local queueInfo = Duty.ContentsFinder.QueueInfo
    local ok, a, b = app:CheckedCall("Duty", "Duty.QueueInfo.GetPoppedQueueEntry", queueInfo.GetPoppedQueueEntry, queueInfo)
    app.live["Duty.QueueInfo.GetPoppedQueueEntry"] = ok and joinValues(a, b) or "Unavailable"
    local penaltyOk, penalty = app:CheckedCall("Duty", "Duty.InstanceContent.GetPenaltyRemainingInMinutes",
        Duty.InstanceContent.GetPenaltyRemainingInMinutes, 0)
    app.live["Duty.InstanceContent.GetPenaltyRemainingInMinutes"] = penaltyOk and display(penalty) or "Unavailable"
    for _, name in ipairs({ "IsLimitedTimeBonusActive", "GetRankedCrystallineConflictHostingDataCenterId" }) do
        local valueOk, value = app:CheckedCall("Duty", "Duty.InstanceContent." .. name, Duty.InstanceContent[name])
        app.live["Duty.InstanceContent." .. name] = valueOk and display(value) or "Unavailable"
    end
end

local function refreshContent(app)
    for _, spec in ipairs(contentFunctions) do
        local ok, value = app:CheckedCall("Duty", "Duty." .. spec[1], Duty[spec[1]])
        app.live["Duty." .. spec[1]] = ok and display(value) or "Unavailable"
    end
    local nameOk, name = app:CheckedCall("Duty", "Duty.GetCurrentContentName", Duty.GetCurrentContentName)
    app.live["Duty.GetCurrentContentName"] = nameOk and display(name) or "Unavailable"
    local clearedOk, cleared = app:CheckedCall("Duty", "Duty.IsCleared", Duty.IsCleared)
    app.live["Duty.IsCleared"] = clearedOk and display(cleared) or "Unavailable"
    -- The set bits of byte 1, the one duty scripts most often use for stages.
    local bitsOk, bits = app:CheckedCall("Duty", "Duty.HasDataBit", function()
        local set = {}
        for bitIndex = 0, 7 do
            local value = Duty.HasDataBit(1, bitIndex)
            if value == nil then
                return nil
            end
            if value then
                set[#set + 1] = tostring(bitIndex)
            end
        end
        return #set > 0 and ("byte 1 bits " .. table.concat(set, ", ")) or "byte 1: none set"
    end)
    app.live["Duty.HasDataBit"] = bitsOk and display(bits) or "Unavailable"
    local countdownOk, active, remaining, initiator = app:CheckedCall("Duty", "Duty.GetCountdown", Duty.GetCountdown)
    if not countdownOk then
        app.live["Duty.GetCountdown"] = "Unavailable"
    elseif active then
        app.live["Duty.GetCountdown"] = string.format("%.1f s, started by %s", remaining, tostring(initiator))
    else
        app.live["Duty.GetCountdown"] = display(active)
    end
    refreshObject(app, "Duty.DirectorTodo", Duty.DirectorTodo)
    refreshObject(app, "Duty.FateDirectorTodo", Duty.FateDirectorTodo)
end

local function refreshDirectors(app, state)
    local labels = { "Content director" }
    local listOk, failure = app:CheckedCall("Duty", "Duty.IterateDirectors", function()
        for index, handle in Duty.IterateDirectors() do
            labels[index + 1] = tostring(index) .. "  " .. directorLabel(app, handle)
        end
    end)
    local count = #labels - 1
    app.live["Duty.IterateDirectors"] = listOk and (tostring(count) .. " directors") or App.FormatResult(failure)
    state.directorLabels = labels
    if state.directorIndex > count then state.directorIndex = 0 end
    local contentOk, content = app:CheckedCall("Duty", "Duty.GetContentDirector", Duty.GetContentDirector)
    app.live["Duty.GetContentDirector"] = contentOk and (content and directorLabel(app, content) or "nil") or "Unavailable"
    local selected = selectedDirector(app, state)
    app.live["Duty.GetDirector"] = selected and directorLabel(app, selected) or "nil"
    refreshObject(app, "Duty.Director", selected)
end

function DutyApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Duty" then return end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500
    -- Why a section has nothing to show, on its bar.
    state.sectionStatus = state.sectionStatus or {}
    local status = state.sectionStatus
    local inDuty = Duty.GetContentDirector() ~= nil
    status.directors = not inDuty and "no content director" or nil
    status.deepDungeon = not Duty.DeepDungeon.IsActive and "not in a deep dungeon" or nil
    status.occult = not Duty.OccultCrescent.IsActive and "not in Occult Crescent" or nil
    status.eureka = not (Duty.Eureka and Duty.Eureka.IsActive) and "not in Eureka" or nil
    status.bozja = not (Duty.Bozja and Duty.Bozja.IsActive) and "not in Bozja" or nil
    status.pvp = not (Duty.PvP and Duty.PvP:GetMatch()) and "not in a PvP match" or nil
    status.dynamicEvents = not Duty.DynamicEvents.IsActive and "none in this content" or nil

    local tab = app.selectedTabId
    if tab == "finder" then
        refreshFinder(app)
    elseif tab == "content" then
        refreshContent(app)
    elseif tab == "directors" then
        refreshDirectors(app, state)
    elseif tab == "deepDungeon" then
        refreshObject(app, "Duty.DeepDungeon", Duty.DeepDungeon)
        local ok, status, ban, danger = app:CheckedCall("Duty", "Duty.GetDeepDungeonFloorMessages", Duty.GetDeepDungeonFloorMessages)
        app.live["Duty.GetDeepDungeonFloorMessages"] = ok and joinValues(status, ban, danger) or "Unavailable"
        local savesOk, saves = app:CheckedCall("Duty", "Duty.GetDeepDungeonSaves", Duty.GetDeepDungeonSaves)
        app.live["Duty.GetDeepDungeonSaves"] = savesOk and (saves and (tostring(#saves) .. " slots") or "Window closed") or "Unavailable"
    elseif tab == "occult" then
        refreshObject(app, "Duty.OccultCrescent", Duty.OccultCrescent)
    elseif tab == "eureka" then
        refreshObject(app, "Duty.Eureka", Duty.Eureka)
    elseif tab == "bozja" then
        refreshObject(app, "Duty.Bozja", Duty.Bozja)
    elseif tab == "dynamicEvents" then
        refreshObject(app, "Duty.DynamicEvents", Duty.DynamicEvents)
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("Duty", "Event.Duty", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventNames) do
        local name = spec[1]
        local ok, handle = app:CheckedCall("Duty", "Event.Duty." .. name, Event.On, Event.Duty[name], function(...)
            app.live["Event.Duty." .. name] = joinValues(...)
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

-- One row per index of a 1-based or 0-based range; `read` returns the row's
-- values after the index, or nothing to leave the index out.
local function addIndexed(result, index, ...)
    if select("#", ...) > 0 then
        App.AddRow(result, index, ...)
    end
end

local function listRange(columns, first, last, read)
    local result = App.TableResult(columns)
    for index = first, last do
        addIndexed(result, index, read(index))
    end
    return result
end

-- An item's name, its ID while the name is missing; nil for no item.
local function itemName(itemId)
    local item = itemId and GameData.GetCachedRow("Item", itemId)
    return item and item.Name or itemId
end

local function named(value, names)
    return names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

local todoColumns = { "index", "type", "text", "complete", "checkOnCompletion", "currentCount", "neededCount", "endTimestamp", "duration" }

local function todoRow(todoType, ...)
    if todoType == nil then
        return
    end
    return named(todoType, TodoTypeNames), ...
end

-- The calls of the selected director, each as a table of its return values.
local directorActions = {
    todos = function(director)
        return listRange(todoColumns, 1, director.TodoCount or 0, function(index)
            return todoRow(director:GetTodo(index))
        end)
    end,
    fieldTodos = function(director)
        local columns = { "set" }
        for index, name in ipairs(todoColumns) do columns[index + 1] = name end
        local result = App.TableResult(columns)
        for set = 0, 1 do
            for index = 1, director:GetFieldOperationTodoCount(set) or 0 do
                local row = { todoRow(director:GetFieldOperationTodo(set, index)) }
                if #row > 0 then
                    App.AddRow(result, set, index, (table.unpack or unpack)(row, 1, 8))
                end
            end
        end
        return result
    end,
    sceneFlags = function(director, app)
        return app:ReturnsResult("Duty", "sceneFlags", director:GetSceneFlags())
    end,
    unionData = function(director)
        return listRange({ "index", "value" }, 1, 12, function(index) return director:GetUnionData(index) end)
    end,
    mapEffects = function(director)
        return listRange({ "index", "layoutId", "state", "flags" }, 1, director.MapEffectCount or 0, function(index)
            return director:GetMapEffect(index)
        end)
    end,
    eventObjects = function(director)
        return listRange({ "index", "entityId", "objectIndex" }, 1, director.EventObjectCount or 0, function(index)
            return director:GetEventObject(index)
        end)
    end,
    lastInstanceText = function(director)
        local rowId, sequence = director:GetLastInstanceContentText()
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "rowId", rowId)
        App.AddRow(result, "sequence", sequence)
        App.AddRow(result, "text of the row", rowId and director:GetInstanceContentText(rowId))
        return result
    end,
    instanceText = function(director, app, state)
        return app:ReturnsResult("Duty", "instanceText", director:GetInstanceContentText(state.number))
    end,
}

function DutyApiExplorer.Execute(app, state, action)
    local queueInfo = Duty.ContentsFinder.QueueInfo
    local deepDungeon = Duty.DeepDungeon
    local occult = Duty.OccultCrescent
    -- A call's return values, each named as its contract names it; a failed call shows its error.
    local function returns(memberId, fn, ...)
        local ok, a, b, c, d = app:CheckedCall("Duty", memberId, fn, ...)
        state.lastResult = ok and app:ReturnsResult("Duty", action, a, b, c, d) or App.FormatResult(a)
    end
    -- A list built inside one protected call.
    local function list(memberId, build)
        local ok, result = app:CheckedCall("Duty", memberId, build)
        state.lastResult = ok and result or App.FormatResult(result)
    end

    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
    elseif action == "queuedEntry" then
        returns("Duty.QueueInfo.GetQueuedEntry", queueInfo.GetQueuedEntry, queueInfo, state.number)
    elseif action == "queueDuties" then
        local ids = {}
        for text in state.idsText:gmatch("%d+") do ids[#ids + 1] = tonumber(text) end
        returns("Duty.QueueInfo.QueueDuties", queueInfo.QueueDuties, queueInfo, (table.unpack or unpack)(ids))
    elseif action == "queueRoulette" then
        returns("Duty.QueueInfo.QueueRoulette", queueInfo.QueueRoulette, queueInfo, state.number)
    elseif action == "cancelQueue" then
        returns("Duty.QueueInfo.CancelQueue", queueInfo.CancelQueue, queueInfo)
    elseif action == "availability" then
        local ok, available, status, details = app:CheckedCall("Duty", "Duty.GetDutyAvailability", Duty.GetDutyAvailability, state.number)
        if not ok then
            state.lastResult = App.FormatResult(available)
            return
        end
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "available", available)
        App.AddRow(result, "status", status)
        if details then
            for _, field in ipairs({ "Name", "TerritoryTypeId", "ClassJobId", "ClassJobLevel", "RequiredLevel", "ItemLevel",
                "RequiredItemLevel", "IsUnlocked", "IsDutySupport", "IsInDutyFinder", "AllowUndersized" }) do
                App.AddRow(result, "details." .. field, details[field])
            end
        else
            App.AddRow(result, "details", nil)
        end
        state.lastResult = result
    elseif action == "rouletteIncomplete" then
        returns("Duty.InstanceContent.IsRouletteIncomplete", Duty.InstanceContent.IsRouletteIncomplete, state.number)
    elseif action == "rouletteRole" then
        returns("Duty.InstanceContent.GetRouletteRoleInNeed", Duty.InstanceContent.GetRouletteRoleInNeed, state.number)
    elseif action == "leave" then
        returns("Duty.LeaveCurrentContent", Duty.LeaveCurrentContent)
    elseif directorActions[action] then
        local selected = selectedDirector(app, state)
        if not selected then
            state.lastResult = "No director: outside a duty the content director is nil."
            return
        end
        list("Duty.Director." .. action, function() return directorActions[action](selected, app, state) end)
    elseif action == "pomanders" then
        list("Duty.DeepDungeon.GetItem", function()
            return listRange({ "slot", "itemId", "count", "isUsable", "isActive", "name" }, 0, 15, function(slot)
                local itemId, count, usable, active = deepDungeon:GetItem(slot)
                local itemRow = itemId and itemId ~= 0 and GameData.GetCachedRow("DeepDungeonItem", itemId)
                return itemId, count, usable, active, itemRow and itemRow.Name or ""
            end)
        end)
    elseif action == "stones" then
        list("Duty.DeepDungeon.GetStone", function()
            return listRange({ "slot", "id", "type" }, 0, 2, function(slot) return deepDungeon:GetStone(slot) end)
        end)
    elseif action == "rooms" then
        list("Duty.DeepDungeon.GetRoomFlags", function()
            local result = App.TableResult({ "list", "index", "first", "second" })
            for room = 0, 24 do App.AddRow(result, "room flags", room, deepDungeon:GetRoomFlags(room)) end
            for index = 1, 4 do App.AddRow(result, "party: entityId, room", index, deepDungeon:GetPartyMember(index)) end
            for index = 1, 16 do App.AddRow(result, "chest: type, room", index, deepDungeon:GetChest(index)) end
            return result
        end)
    elseif action == "usePomander" then
        returns("Duty.DeepDungeon.UsePomander", deepDungeon.UsePomander, deepDungeon, state.number)
    elseif action == "useStone" then
        returns("Duty.DeepDungeon.UseStone", deepDungeon.UseStone, deepDungeon, state.number)
    elseif action == "supportJobs" then
        list("Duty.OccultCrescent.GetSupportJob", function()
            return listRange({ "supportJob", "level", "experience" }, 0, 23, function(job) return occult:GetSupportJob(job) end)
        end)
    elseif action == "changeSupportJob" then
        returns("Duty.OccultCrescent.ChangeSupportJob", occult.ChangeSupportJob, occult, state.number)
    elseif action == "eurekaElements" then
        local ok, fire, ice, wind, earth, lightning, water = app:CheckedCall("Duty", "Duty.Eureka.GetElements", Duty.Eureka.GetElements, Duty.Eureka)
        state.lastResult = ok and app:ReturnsResult("Duty", action, fire, ice, wind, earth, lightning, water) or App.FormatResult(fire)
    elseif action == "eurekaLogos" then
        list("Duty.Eureka.GetLogos", function()
            local result = App.TableResult({ "kind", "position", "name", "count" })
            local logos = Duty.Eureka:GetLogos()
            if not logos then return result end
            local function magiaName(id)
                local magia = GameData.GetCachedRow("EurekaMagiaAction", id)
                local magiaAction = magia and magia.Action and GameData.GetCachedRow("Action", magia.Action)
                return magiaAction and magiaAction.Name or ""
            end
            local function mnemeName(id)
                local mneme = GameData.GetCachedRow("EurekaMagiciteItem", id)
                return mneme and itemName(mneme.Item) or tostring(id)
            end
            local function addPair(kind, position, pair)
                App.AddRow(result, kind, position, magiaName(pair.First), "")
                App.AddRow(result, kind, position, magiaName(pair.Second), "")
            end
            addPair("active", "", logos.Active)
            for position, pair in ipairs(logos.Slots) do
                addPair("slot", position, pair)
            end
            for _, mneme in ipairs(logos.Mnemes) do
                App.AddRow(result, "mneme", mneme.MnemeId, mnemeName(mneme.MnemeId), mneme.Count)
            end
            if logos.Mixer then
                App.AddRow(result, "mixer state", logos.Mixer.State, "", "")
                for position, array in ipairs(logos.Mixer.Arrays) do
                    for _, id in ipairs(array) do
                        App.AddRow(result, "array", position, mnemeName(id), 1)
                    end
                end
                addPair("result", "", logos.Mixer.Results)
            end
            return result
        end)
    elseif action == "useLogosActions" then
        returns("Duty.Eureka.UseLogosActions", Duty.Eureka.UseLogosActions, Duty.Eureka, state.number)
    elseif action == "pvpMatch" then
        list("Duty.PvP.GetMatch", function()
            local result = App.TableResult({ "field", "value" })
            local function addFields(prefix, fields)
                local names = {}
                for name in pairs(fields) do names[#names + 1] = name end
                table.sort(names)
                for _, name in ipairs(names) do
                    local value = fields[name]
                    if type(value) == "table" then
                        addFields(prefix .. name .. ".", value)
                    else
                        App.AddRow(result, prefix .. name, tostring(value))
                    end
                end
            end
            addFields("", Duty.PvP:GetMatch() or {})
            return result
        end)
    elseif action == "bozjaHolster" then
        list("Duty.Bozja.GetHolster", function()
            local result = App.TableResult({ "actionId", "name" })
            for _, id in ipairs(Duty.Bozja:GetHolster() or {}) do
                local item = GameData.GetCachedRow("MYCTemporaryItem", id)
                local action = item and item.Action and GameData.GetCachedRow("Action", item.Action)
                App.AddRow(result, id, action and action.Name or "")
            end
            return result
        end)
    elseif action == "islandState" then
        list("Duty.IslandSanctuary.GetState", function()
            local result = App.TableResult({ "kind", "name", "value" })
            result.empty = "Not on the island."
            local island = Duty.IslandSanctuary.GetState()
            if not island then
                return result
            end
            App.AddRow(result, "Rank", island.Rank, island.Experience .. "/" .. island.NeededExperience)
            App.AddRow(result, "Vision", island.Vision, island.Objective)
            App.AddRow(result, "Cycle day", island.CycleDay, "groove " .. island.Groove .. ", rest " .. (island.RestCycles and table.concat(island.RestCycles, " ") or "unknown"))
            App.AddRow(result, "Cropland", "level " .. island.FarmLevel, island.PlotCount .. " plots")
            App.AddRow(result, "Pasture", "level " .. island.PastureLevel, island.AnimalLimit .. " animals")
            for _, kind in ipairs({ "Workshops", "Granaries", "Landmarks" }) do
                for index, building in ipairs(island[kind]) do
                    App.AddRow(result, kind, index, building.PlaceId == 0 and "not built" or
                        "place " .. building.PlaceId .. ", level " .. building.Level .. (building.IsUnderConstruction and ", " .. building.HoursLeft .. " h left" or ""))
                end
            end
            for _, favor in ipairs(island.Favors or {}) do
                App.AddRow(result, "Favor", itemName(favor.ItemId), favor.Delivered .. "/" .. favor.Needed)
            end
            for _, product in ipairs(island.Products or {}) do
                App.AddRow(result, "Product", itemName(product.ItemId), tostring(product.Supply) .. ", " .. tostring(product.DemandShift))
            end
            return result
        end)
    elseif action == "islandMode" then
        returns("Duty.IslandSanctuary.GetMode", Duty.IslandSanctuary.GetMode)
    elseif action == "islandSetMode" then
        returns("Duty.IslandSanctuary.SetMode", Duty.IslandSanctuary.SetMode, state.number)
    elseif action == "islandPlots" then
        list("Duty.IslandSanctuary.GetPlots", function()
            local result = App.TableResult({ "plot", "crop", "growth", "water", "caretaker", "yield" })
            for plot, entry in ipairs(Duty.IslandSanctuary.GetPlots() or {}) do
                App.AddRow(result, plot, itemName(entry.CropItemId) or "", entry.Growth, entry.Water,
                    entry.IsEntrusted and (entry.IsCareHalted and "halted" or "yes") or "no", entry.CaretakerYield)
            end
            return result
        end)
    elseif action == "islandAnimals" then
        list("Duty.IslandSanctuary.GetAnimals", function()
            local result = App.TableResult({ "entityId", "name", "food", "mood", "leavings", "caretaker", "gathered" })
            for _, animal in ipairs(Duty.IslandSanctuary.GetAnimals() or {}) do
                App.AddRow(result, animal.EntityId, animal.Name, animal.Food, animal.Mood, animal.HasLeavings,
                    animal.IsEntrusted and (animal.IsCareHalted and "halted" or "yes") or "no", animal.CareLeavings[1].Count .. " + " .. animal.CareLeavings[2].Count)
            end
            return result
        end)
    elseif action == "islandExpeditions" then
        list("Duty.IslandSanctuary.GetExpeditions", function()
            local result = App.TableResult({ "granary", "areaId", "daysLeft", "finishTime", "item", "count" })
            for granary, expedition in ipairs(Duty.IslandSanctuary.GetExpeditions() or {}) do
                App.AddRow(result, granary, expedition.AreaId, expedition.DaysLeft, expedition.FinishTime, "", "")
                for _, item in ipairs(expedition.Items) do
                    App.AddRow(result, granary, "", "", "", itemName(item.ItemId), item.Count)
                end
            end
            return result
        end)
    elseif action == "islandSchedule" then
        list("Duty.IslandSanctuary.GetSchedule", function()
            local result = App.TableResult({ "workshop", "hour", "item", "started" })
            for _, craft in ipairs(Duty.IslandSanctuary.GetSchedule() or {}) do
                App.AddRow(result, craft.Workshop, craft.Hour, itemName(craft.ItemId), craft.IsStarted)
            end
            return result
        end)
    elseif action == "islandItem" then
        returns("Duty.IslandSanctuary.IsItemUnlocked", Duty.IslandSanctuary.IsItemUnlocked, state.number)
    elseif action == "islandRecipe" then
        returns("Duty.IslandSanctuary.IsRecipeUnlocked", Duty.IslandSanctuary.IsRecipeUnlocked, state.number)
    elseif action == "islandRecipes" then
        list("Duty.IslandSanctuary.GetRecipes", function()
            local result = App.TableResult({ "recipeId", "item", "owned", "maxCrafts", "materials" })
            for _, recipe in ipairs(Duty.IslandSanctuary.GetRecipes() or {}) do
                local materials = {}
                for index, material in ipairs(recipe.Materials) do
                    materials[index] = (itemName(material.ItemId) or "Any") .. " " .. material.Count .. "/" .. material.Amount
                end
                App.AddRow(result, recipe.RecipeId, itemName(recipe.ItemId), recipe.IsOwned, recipe.MaxCrafts, table.concat(materials, ", "))
            end
            return result
        end)
    elseif action == "islandBuilding" then
        list("Duty.IslandSanctuary.GetBuildingOffer", function()
            local result = App.TableResult({ "field", "value", "needed" })
            local offer = Duty.IslandSanctuary.GetBuildingOffer()
            if offer then
                App.AddRow(result, "Name", offer.Name, "")
                App.AddRow(result, "Button", offer.Button, "")
                for _, material in ipairs(offer.Materials) do
                    App.AddRow(result, itemName(material.ItemId), material.Count, material.Amount)
                end
            end
            return result
        end)
    elseif action == "islandExport" then
        list("Duty.IslandSanctuary.GetExportItems", function()
            local result = App.TableResult({ "position", "item", "held", "price", "cowrie" })
            for _, item in ipairs(Duty.IslandSanctuary.GetExportItems() or {}) do
                App.AddRow(result, item.Position, itemName(item.ItemId), item.Count, item.Price, itemName(item.CowrieItemId))
            end
            return result
        end)
    elseif action == "islandCraft" then
        returns("Duty.IslandSanctuary.Craft", Duty.IslandSanctuary.Craft, state.number, 1)
    elseif action == "islandFunction" then
        returns("Duty.IslandSanctuary.IsFunctionUnlocked", Duty.IslandSanctuary.IsFunctionUnlocked, state.number)
    elseif action == "islandDemand" then
        returns("Duty.IslandSanctuary.RequestDemand", Duty.IslandSanctuary.RequestDemand)
    elseif action == "islandFavors" then
        returns("Duty.IslandSanctuary.RequestFavors", Duty.IslandSanctuary.RequestFavors)
    elseif action == "useHolsterAction" then
        returns("Duty.Bozja.UseHolsterAction", Duty.Bozja.UseHolsterAction, Duty.Bozja, state.number, 0)
    elseif action == "dynamicEvents" then
        local dynamicEvents = Duty.DynamicEvents
        list("Duty.DynamicEvents.GetEvent", function()
            return listRange({ "index", "id", "name", "state", "participants", "progress", "startTimestamp", "secondsLeft", "x", "y", "z" },
                1, 16, function(index)
                    local id, eventState, participants, progress, start, secondsLeft, x, y, z = dynamicEvents:GetEvent(index)
                    if id == nil then return end
                    local eventRow = GameData.GetCachedRow("DynamicEvent", id)
                    return id, eventRow and eventRow.Name or "", named(eventState, DynamicEventStateNames),
                        participants, progress, start, secondsLeft, x, y, z
                end)
        end)
    end
end

-- What the rows of a section describe, and the inputs of each call.
group.subjects = {
    directors = { { key = "directorIndex", label = "Director", type = "choice", optionsKey = "directorLabels" } },
}
group.monitor = { action = "monitor", stateKey = "monitoring" }

local function number(label, tooltip)
    return { { key = "number", label = label, type = "int", tooltip = tooltip } }
end
group.inputs = {
    queuedEntry = number("index", "1 to 5"),
    queueRoulette = number("contentRouletteId", "ContentRoulette row ID"),
    rouletteIncomplete = number("contentRouletteId", "ContentRoulette row ID"),
    instanceText = number("rowId", "InstanceContentTextData row ID"),
    usePomander = number("slot", "0 to 15"),
    useStone = number("slot", "0 to 2"),
    changeSupportJob = number("supportJob", "MKDSupportJob row ID, 0 to 23"),
    islandSetMode = number("modeId", "Mode ID, 0 to 8"),
    islandItem = number("pouchItemId", "MJIItemPouch row ID, from 0"),
    islandRecipe = number("recipeId", "MJIRecipe row ID, from 0"),
    islandCraft = number("recipeId", "MJIRecipe row ID, from 0"),
    islandFunction = number("functionId", "MJIFunction row ID"),
    useHolsterAction = number("actionId", "MYCTemporaryItem row ID"),
    availability = number("contentFinderConditionId", "ContentFinderCondition row ID, such as 4 for Sastasha"),
    queueDuties = { { key = "idsText", label = "IDs", type = "text", hint = "4, 5", tooltip = "One to five ContentFinderCondition row IDs" } },
}

function DutyApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.create = DutyApiExplorer.Create
group.apply = DutyApiExplorer.Apply
group.refresh = DutyApiExplorer.Refresh
group.execute = DutyApiExplorer.Execute
group.dispose = DutyApiExplorer.Dispose
end
