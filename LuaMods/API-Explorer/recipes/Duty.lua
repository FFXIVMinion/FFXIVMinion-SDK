-- Duty recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Queueing, leaving and window answers are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Duty", [[
Duty reads and drives instanced content: the current duty and its content director (objectives,
script bytes, map effects), the Duty Finder settings and queue, duty availability per job, and
the windows around a duty (ready check, votes, commendations, quest battle difficulty). It also
covers deep dungeons, critical engagements, Occult Crescent support jobs, Eureka and Bozja. Most tasks start with
`Duty.GetCurrentContentFinderConditionId` (0 outside duties) and `Duty.GetContentDirector()`.
Window answers are GameGUI actions (API-Lib): they press the button only while that window is open.]], {
    {
        id = "WhereInDuty",
        title = "Tell which duty you are in",
        summary = "The current content's IDs, type and name, whether it can be left or is cleared, and a running countdown.",
        uses = { "Duty.GetCurrentContentFinderConditionId", "Duty.GetCurrentContentId", "Duty.GetCurrentContentType",
            "Duty.GetCurrentContentName", "Duty.CanLeaveCurrentContent", "Duty.IsCleared", "Duty.GetCountdown" },
        safe = true,
        needs = "character",
        expect = "^Content: ",
        example = [[
local finderId = Duty.GetCurrentContentFinderConditionId() -- 0 outside duties
local _, countdown = Duty.GetCountdown()
log(string.format("Content: %s (finder %s, content %s, type %s), can leave %s, cleared %s, countdown %s",
    Duty.GetCurrentContentName() or "none", tostring(finderId), tostring(Duty.GetCurrentContentId()),
    tostring(Duty.GetCurrentContentType()), tostring(Duty.CanLeaveCurrentContent()), tostring(Duty.IsCleared()),
    countdown and string.format("%.0f s", countdown) or "none"))]],
    },
    {
        id = "DutyProgress",
        title = "Read the duty's objectives and script state",
        summary = "The content director's title, objectives with counts, time left, script bytes and bits, scene flags, event objects, map effects and the last text it showed.",
        uses = { "Duty.GetContentDirector", "Api.Duty.Director:GetTodo", "Api.Duty.Director:GetUnionData",
            "Duty.HasDataBit", "Api.Duty.Director:GetSceneFlags", "Api.Duty.Director:GetEventObject",
            "Api.Duty.Director:GetMapEffect", "Api.Duty.Director:GetInstanceContentText",
            "Api.Duty.Director:GetLastInstanceContentText" },
        safe = true,
        needs = "duty",
        expect = "^Director %d+",
        example = [[
local director = Duty.GetContentDirector()
if not director then
    log("No content director")
    return
end
log(string.format("Director %d: %s, sequence %s, %s s left, cleared %s", director.EventId, tostring(director.Title),
    tostring(director.Sequence), tostring(director.ContentTimeLeft and math.floor(director.ContentTimeLeft)),
    tostring(director.IsCleared)))
for index = 1, director.TodoCount or 0 do
    local _, text, complete, _, current, needed = director:GetTodo(index)
    if text then
        log(string.format("  %s %s (%s/%s)", complete and "[x]" or "[ ]", text, tostring(current), tostring(needed)))
    end
end
-- Script bytes: each duty uses them its own way, such as one bit per finished stage.
log(string.format("Byte 1 = %s, its bit 0 %s; scene flags %s", tostring(director:GetUnionData(1)),
    tostring(Duty.HasDataBit(1, 0)), tostring(director:GetSceneFlags())))
if (director.EventObjectCount or 0) > 0 then
    log("First event object: " .. tostring(director:GetEventObject(1)))
end
if (director.MapEffectCount or 0) > 0 then
    local layoutId, state = director:GetMapEffect(1)
    log(string.format("Map effect 1: layout %s state %s", tostring(layoutId), tostring(state)))
end
local rowId = director:GetLastInstanceContentText()
log("Last text: " .. tostring(rowId and director:GetInstanceContentText(rowId)))]],
    },
    {
        id = "AllDirectors",
        title = "List every director and the HUD objective",
        summary = "Quest battles, leves, FATEs and content directors in the director list, the HUD's objective block, and field operation objectives.",
        uses = { "Duty.IterateDirectors", "Duty.GetDirector", "Api.Duty.Director:GetFieldOperationTodoCount",
            "Api.Duty.Director:GetFieldOperationTodo" },
        safe = true,
        needs = "character",
        expect = "^Directors: %d+",
        example = [[
local titles = {}
for _, director in Duty.IterateDirectors() do
    titles[#titles + 1] = string.format("%s (%08X)", tostring(director.Title), director.EventId)
end
log(string.format("Directors: %d %s", #titles, table.concat(titles, ", ")))
local hud = Duty.DirectorTodo -- the objective block the HUD shows
log(string.format("HUD: shown %s, %s: %s", tostring(hud.IsShown), tostring(hud.Title), tostring(hud.Objective)))
local first = Duty.GetDirector(1)
local count = first and first:GetFieldOperationTodoCount(0) -- Eureka, Bozja, Occult Crescent
if count and count > 0 then
    local _, text = first:GetFieldOperationTodo(0, 1)
    log("Field objective: " .. tostring(text))
end]],
    },
    {
        id = "CanEnter",
        title = "Check whether a duty can be entered",
        summary = "Whether the current job meets Sastasha's requirements, how it can be entered, and today's roulette bonus and penalty.",
        uses = { "Duty.GetDutyAvailability", "Api.Duty.InstanceContent.IsRouletteIncomplete",
            "Api.Duty.InstanceContent.GetPenaltyRemainingInMinutes", "Api.Duty.InstanceContent.IsLimitedTimeBonusActive",
            "Api.Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId",
            "Api.Duty.InstanceContent.GetSpectatorId" },
        safe = true,
        needs = "character",
        expect = "^Sastasha: %a+",
        example = [[
local SASTASHA = 4 -- ContentFinderCondition row 4: a stable ID
local available, status, details = Duty.GetDutyAvailability(SASTASHA)
log(string.format("Sastasha: %s (%s), level %s of %d, Duty Support %s, Duty Finder %s", status, tostring(available),
    tostring(details and details.ClassJobLevel), details and details.RequiredLevel or 0,
    tostring(details and details.IsDutySupport), tostring(details and details.IsInDutyFinder)))
local LEVELING_ROULETTE = 1 -- ContentRoulette row 1
local content = Duty.InstanceContent
log(string.format("Leveling bonus open %s, penalty %s min, limited bonus %s, ranked host %s, spectator 1 %s",
    tostring(content.IsRouletteIncomplete(LEVELING_ROULETTE)), tostring(content.GetPenaltyRemainingInMinutes(0)),
    tostring(content.IsLimitedTimeBonusActive()), tostring(content.GetRankedCrystallineConflictHostingDataCenterId()),
    tostring(content.GetSpectatorId(1))))]],
    },
    {
        id = "QueueState",
        title = "Read the Duty Finder queue",
        summary = "The Duty Finder settings, the queue state, the queued and popped entries by name and the roles found.",
        uses = { "Api.Duty.QueueInfo:GetQueuedEntry", "Api.Duty.QueueInfo:GetPoppedQueueEntry", "Duty.GetQueueEntryName" },
        safe = true,
        needs = "character",
        expect = "^Queue state %d",
        example = [[
local finder = Duty.ContentsFinder
local queue = finder.QueueInfo
local entries = {}
for index = 1, 5 do
    local contentType, id = queue:GetQueuedEntry(index)
    if contentType and contentType ~= 0 then
        entries[#entries + 1] = tostring(Duty.GetQueueEntryName(contentType, id))
    end
end
-- ContentsFinderQueueState: 0 None, 2 Queued, 3 Ready (the ready check), 5 InContent.
log(string.format("Queue state %s, entries: %s; unrestricted %s, level sync %s", tostring(queue.QueueState),
    #entries > 0 and table.concat(entries, ", ") or "none", tostring(finder.IsUnrestrictedParty),
    tostring(finder.IsLevelSync)))
if queue.QueueState == ContentsFinderQueueState.Ready then
    local contentType, id = queue:GetPoppedQueueEntry()
    local found = queue.DisplayInfoState
    log(string.format("Popped: %s; tanks %s/%s", tostring(Duty.GetQueueEntryName(contentType, id)),
        tostring(found.TanksFound), tostring(found.TanksNeeded)))
end]],
    },
    {
        id = "QueueForDuty",
        title = "Queue for a duty and answer the ready check",
        summary = "Functions that set the Duty Finder options, queue duties or a roulette, register with Duty Support, and press Commence, Wait or Withdraw.",
        uses = { "Api.Duty.ContentsFinder:SetSettings", "Api.Duty.QueueInfo:QueueDuties", "Api.Duty.QueueInfo:QueueRoulette",
            "Api.Duty.QueueInfo:CancelQueue", "Duty.RegisterDutySupport", "Duty.ConfirmCommence", "Duty.ConfirmWait",
            "Duty.ConfirmWithdraw" },
        example = [[
-- Queue once and wait; cancelling and queueing again in a loop gets the account penalized.
local function QueueUnsynced(...)
    local finder = Duty.ContentsFinder
    finder:SetSettings({ IsUnrestrictedParty = false, IsLevelSync = true })
    return finder.QueueInfo:QueueDuties(...) -- ContentFinderCondition IDs, such as 4 (Sastasha)
end

local function QueueLeveling()
    return Duty.ContentsFinder.QueueInfo:QueueRoulette(1) -- ContentRoulette 1: Leveling
end

local function LeaveQueue()
    return Duty.ContentsFinder.QueueInfo:CancelQueue()
end

-- Call once per update until it returns true: each call does the next window step.
local function StartWithDutySupport(contentFinderConditionId)
    local submitted, status = Duty.RegisterDutySupport(contentFinderConditionId)
    return submitted, status -- Opening, Selecting, NotListed, InParty ...
end

-- The ready check (ContentsFinderConfirm): accept, wait, or withdraw (then GameGUI.AnswerYesNo(true)).
local function AnswerReadyCheck(choice)
    if choice == "commence" then
        return Duty.ConfirmCommence()
    elseif choice == "wait" then
        return Duty.ConfirmWait()
    end
    return Duty.ConfirmWithdraw()
end]],
    },
    {
        id = "DutyWindows",
        title = "Answer the windows around a duty",
        summary = "Functions that leave the duty, follow the party into a sealed area, answer a vote, commend a player, pick a quest battle's difficulty and handle Keybound Brawler.",
        uses = { "Duty.LeaveCurrentContent", "Duty.AnswerSealedArea", "Duty.GetVote", "Duty.AnswerVote",
            "Duty.GetCommendCount", "Duty.Commend", "Duty.ProceedQuestBattle", "Duty.RegisterKeyboundBrawler",
            "Duty.CloseKeyboundResult" },
        example = [[
local function LeaveDuty()
    if Duty.CanLeaveCurrentContent() then
        return Duty.LeaveCurrentContent()
    end
    return false, "cannot leave now"
end

-- "Move immediately to sealed area?" Any other Yes/No stays open.
local function FollowIntoSealedArea()
    return Duty.AnswerSealedArea(true)
end

-- Vote to dismiss a member: no; vote to abandon: yes.
local function AnswerOpenVote()
    local kind = Duty.GetVote()
    if not kind then
        return false, "no vote"
    end
    return Duty.AnswerVote(kind == "Abandon")
end

local function CommendFirst()
    local count = Duty.GetCommendCount()
    if count and count > 0 then
        return Duty.Commend(1)
    end
    return false, "no commendation window"
end

-- Solo quest battle: 2 Very Easy, 1 Easy, 0 Normal.
local function StartQuestBattle()
    return Duty.ProceedQuestBattle(2)
end

local function KeyboundBrawler(resultShown)
    if resultShown then
        return Duty.CloseKeyboundResult()
    end
    return Duty.RegisterKeyboundBrawler()
end]],
    },
    {
        id = "DeepDungeonState",
        title = "Read a deep dungeon floor",
        summary = "Floor, set, cairns and gear levels, carried pomanders, stones, the room map, party rooms, chests and the floor's effects.",
        uses = { "Api.Duty.DeepDungeon:GetItem", "Api.Duty.DeepDungeon:GetStone", "Api.Duty.DeepDungeon:GetRoomFlags",
            "Api.Duty.DeepDungeon:GetPartyMember", "Api.Duty.DeepDungeon:GetChest", "Duty.GetPomanderSlot",
            "Duty.GetDeepDungeonStoneRow", "Duty.GetDeepDungeonFloorMessages" },
        safe = true,
        needs = "deepdungeon",
        expect = "^Floor %d+",
        example = [[
local dungeon = Duty.DeepDungeon
log(string.format("Floor %d (dungeon %d), passage %d/11, return %d/11, weapon +%d armor +%d", dungeon.Floor,
    dungeon.DeepDungeonId, dungeon.PassageProgress, dungeon.ReturnProgress, dungeon.WeaponLevel, dungeon.ArmorLevel))
local carried = {}
for slot = 0, 15 do
    local itemId, count = dungeon:GetItem(slot)
    if itemId and itemId ~= 0 and (count or 0) > 0 then
        carried[#carried + 1] = itemId .. " x" .. count
    end
end
local SAFETY = 1 -- DeepDungeonItem row 1: Pomander of Safety
log("Pomanders: " .. table.concat(carried, ", ") .. "; Safety in slot " .. tostring(Duty.GetPomanderSlot(SAFETY)))
if dungeon.HasStones and (dungeon.StoneCount or 0) > 0 then
    local stoneId, stoneType = dungeon:GetStone(0)
    local row, sheet = Duty.GetDeepDungeonStoneRow(0)
    log(string.format("Stone 0: %s type %s (%s row %s)", tostring(stoneId), tostring(stoneType), tostring(sheet),
        tostring(row and row.RowId)))
end
local revealed = 0
for room = 0, 24 do
    if bit.band(dungeon:GetRoomFlags(room) or 0, 128) ~= 0 then -- 128: Revealed
        revealed = revealed + 1
    end
end
local _, myRoom = dungeon:GetPartyMember(1)
local chestType, chestRoom = dungeon:GetChest(1)
local status, ban, danger = Duty.GetDeepDungeonFloorMessages()
log(string.format("%d rooms revealed, member 1 in room %s, chest 1 type %s in room %s; %s %s %s", revealed,
    tostring(myRoom), tostring(chestType), tostring(chestRoom), tostring(status), tostring(ban), tostring(danger)))]],
    },
    {
        id = "DeepDungeonRun",
        title = "Enter a deep dungeon and use pomanders",
        summary = "Functions for the entry menu and save slots, pomanders and stones, the results screen and appraising hoard sacks.",
        uses = { "Duty.EnterDeepDungeon", "Duty.GetDeepDungeonSaves", "Duty.SelectDeepDungeonSave",
            "Duty.CloseDeepDungeonSaves", "Duty.CloseDeepDungeonMenu", "Api.Duty.DeepDungeon:UsePomander",
            "Api.Duty.DeepDungeon:UseStone", "Duty.ExitDeepDungeonResult", "Duty.AppraiseHoard", "Duty.CloseHoardList",
            "Duty.NextHoardResult", "Duty.CloseHoardResult" },
        example = [[
-- At the NPC: Enter in the menu, then a save slot that can go on (or an empty one).
local function ChooseSave()
    local saves = Duty.GetDeepDungeonSaves() -- nil while the slots are not shown
    if not saves then
        return Duty.EnterDeepDungeon()
    end
    for _, save in ipairs(saves) do
        if not save.IsFinished then
            return Duty.SelectDeepDungeonSave(save.Slot)
        end
    end
    Duty.CloseDeepDungeonSaves()
    return Duty.CloseDeepDungeonMenu()
end

local function UsePomander(deepDungeonItemId)
    local slot = Duty.GetPomanderSlot(deepDungeonItemId)
    if not slot then
        return false, "not carried"
    end
    return Duty.DeepDungeon:UsePomander(slot)
end

local function UseFirstStone()
    return Duty.DeepDungeon:UseStone(0)
end

local function LeaveResults()
    return Duty.ExitDeepDungeonResult()
end

-- A bishop's Lockbox list: appraise, confirm with GameGUI.AnswerYesNo(true), page through, close.
local function AppraiseStep(step)
    if step == "start" then
        return Duty.AppraiseHoard()
    elseif step == "next" then
        return Duty.NextHoardResult()
    elseif step == "close" then
        return Duty.CloseHoardResult()
    end
    return Duty.CloseHoardList()
end]],
    },
    {
        id = "FieldOperation",
        title = "List critical engagements and support jobs",
        summary = "The critical engagements listed in Bozja or Occult Crescent with state and time, the one you take part in, and the Occult Crescent knowledge and support job levels.",
        uses = { "Duty.IterateDynamicEvents", "Duty.FindDynamicEvent", "Duty.GetDynamicEventEnemyTypeName",
            "Api.Duty.DynamicEvents:GetEvent", "Api.Duty.OccultCrescent:GetSupportJob" },
        safe = true,
        needs = "fieldop",
        expect = "^Engagements: %d+",
        example = [[
local listed = {}
for index, id, state, participants, progress, _, secondsLeft in Duty.IterateDynamicEvents() do
    listed[#listed + 1] = string.format("%d: %d (%s) state %d, %d players, %d%%, %d s", index, id,
        tostring(Duty.GetDynamicEventEnemyTypeName(id)), state, participants, progress, secondsLeft)
end
local events = Duty.DynamicEvents
log(string.format("Engagements: %d %s; mine %s", #listed, table.concat(listed, "; "), tostring(events.CurrentEventId)))
if events.CurrentEventId and events.CurrentEventId ~= 0 then
    local slot = Duty.FindDynamicEvent(events.CurrentEventId)
    local _, _, _, _, _, _, x, _, z = events:GetEvent(slot)
    log(string.format("Mine is slot %s at %.0f, %.0f", tostring(slot), x or 0, z or 0))
end
local crescent = Duty.OccultCrescent
if crescent.IsActive then
    local level, experience = crescent:GetSupportJob(crescent.CurrentSupportJob)
    log(string.format("Support job %d level %s (%s exp), knowledge %d/%d", crescent.CurrentSupportJob, tostring(level),
        tostring(experience), crescent.CurrentKnowledge, crescent.NeededKnowledge))
end]],
    },
    {
        id = "EurekaAndBozja",
        title = "Read Eureka and Bozja progress and use a lost action",
        summary = "Two functions: one tells the elemental experience and magia board, or the mettle and holster; the other uses a lost action the holster holds.",
        uses = { "Api.Duty.Eureka:GetElements", "Api.Duty.Bozja:GetHolster", "Api.Duty.Bozja:UseHolsterAction" },
        example = [[
local function FieldProgress()
    local eureka, bozja = Duty.Eureka, Duty.Bozja
    if eureka.IsActive then
        local fire, ice, wind, earth, lightning, water = eureka:GetElements()
        return string.format("Elemental experience %d/%d, board %d %d %d %d %d %d", eureka.CurrentExperience, eureka.NeededExperience,
            fire, ice, wind, earth, lightning, water)
    elseif bozja.IsActive then
        return string.format("Rank %d, %d mettle, %d lost actions", bozja.ResistanceRank, bozja.CurrentMettle, #bozja:GetHolster())
    end
    return nil
end

-- actionId: a MYCTemporaryItem row; slot: duty action slot 0 or 1.
local function UseLostAction(actionId, slot)
    for _, held in ipairs(Duty.Bozja:GetHolster() or {}) do
        if held == actionId then
            return Duty.Bozja:UseHolsterAction(actionId, slot)
        end
    end
    return false, "not in the holster"
end]],
    },
    {
        id = "ChangeSupportJob",
        title = "Change the Occult Crescent support job",
        summary = "A function that switches to an unlocked support job.",
        uses = { "Api.Duty.OccultCrescent:GetSupportJob", "Api.Duty.OccultCrescent:ChangeSupportJob" },
        example = [[
-- supportJob: an MKDSupportJob row ID. Level 0 is locked.
local function UseSupportJob(supportJob)
    local level = Duty.OccultCrescent:GetSupportJob(supportJob)
    if not level or level == 0 then
        return false, "locked"
    end
    return Duty.OccultCrescent:ChangeSupportJob(supportJob)
end]],
    },
})
end
