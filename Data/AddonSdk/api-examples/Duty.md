# Duty

Duty reads and drives instanced content: the current duty and its content director (objectives,
script bytes, map effects), the Duty Finder settings and queue, duty availability per job, and
the windows around a duty (ready check, votes, commendations, quest battle difficulty). It also
covers deep dungeons, critical engagements, Occult Crescent support jobs, Eureka and Bozja. Most tasks start with
`Duty.GetCurrentContentFinderConditionId` (0 outside duties) and `Duty.GetContentDirector()`.
Window answers are GameGUI actions (API-Lib): they press the button only while that window is open.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Answer the windows around a duty

Functions that leave the duty, follow the party into a sealed area, answer a vote, commend a player, pick a quest battle's difficulty and handle Keybound Brawler.

Changes game state. Uses `Duty.LeaveCurrentContent`, `Duty.AnswerSealedArea`, `Duty.GetVote`, `Duty.AnswerVote`, `Duty.GetCommendCount`, `Duty.Commend`, `Duty.ProceedQuestBattle`, `Duty.RegisterKeyboundBrawler`, `Duty.CloseKeyboundResult`.

```lua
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
end
```

### Change the Occult Crescent support job

A function that switches to an unlocked support job.

Changes game state. Uses `Api.Duty.OccultCrescent:GetSupportJob`, `Api.Duty.OccultCrescent:ChangeSupportJob`.

```lua
-- supportJob: an MKDSupportJob row ID. Level 0 is locked.
local function UseSupportJob(supportJob)
    local level = Duty.OccultCrescent:GetSupportJob(supportJob)
    if not level or level == 0 then
        return false, "locked"
    end
    return Duty.OccultCrescent:ChangeSupportJob(supportJob)
end
```

### Check whether a duty can be entered

Whether the current job meets Sastasha's requirements, how it can be entered, and today's roulette bonus and penalty.

Read-only; needs a character in game. Uses `Duty.GetDutyAvailability`, `Api.Duty.InstanceContent.IsRouletteIncomplete`, `Api.Duty.InstanceContent.GetPenaltyRemainingInMinutes`, `Api.Duty.InstanceContent.IsLimitedTimeBonusActive`, `Api.Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId`, `Api.Duty.InstanceContent.GetSpectatorId`.

```lua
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
    tostring(content.GetSpectatorId(1))))
```

### Enter a deep dungeon and use pomanders

Functions for the entry menu and save slots, pomanders and stones, the results screen and appraising hoard sacks.

Changes game state. Uses `Duty.EnterDeepDungeon`, `Duty.GetDeepDungeonSaves`, `Duty.SelectDeepDungeonSave`, `Duty.CloseDeepDungeonSaves`, `Duty.CloseDeepDungeonMenu`, `Api.Duty.DeepDungeon:UsePomander`, `Api.Duty.DeepDungeon:UseStone`, `Duty.ExitDeepDungeonResult`, `Duty.AppraiseHoard`, `Duty.CloseHoardList`, `Duty.NextHoardResult`, `Duty.CloseHoardResult`.

```lua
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
end
```

### List critical engagements and support jobs

The critical engagements listed in Bozja or Occult Crescent with state and time, the one you take part in, and the Occult Crescent knowledge and support job levels.

Read-only; needs Bozja or Occult Crescent. Uses `Duty.IterateDynamicEvents`, `Duty.FindDynamicEvent`, `Duty.GetDynamicEventEnemyTypeName`, `Api.Duty.DynamicEvents:GetEvent`, `Api.Duty.OccultCrescent:GetSupportJob`.

```lua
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
end
```

### List every director and the HUD objective

Quest battles, leves, FATEs and content directors in the director list, the HUD's objective block, and field operation objectives.

Read-only; needs a character in game. Uses `Duty.IterateDirectors`, `Duty.GetDirector`, `Api.Duty.Director:GetFieldOperationTodoCount`, `Api.Duty.Director:GetFieldOperationTodo`.

```lua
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
end
```

### Queue for a duty and answer the ready check

Functions that set the Duty Finder options, queue duties or a roulette, register with Duty Support, and press Commence, Wait or Withdraw.

Changes game state. Uses `Api.Duty.ContentsFinder:SetSettings`, `Api.Duty.QueueInfo:QueueDuties`, `Api.Duty.QueueInfo:QueueRoulette`, `Api.Duty.QueueInfo:CancelQueue`, `Duty.RegisterDutySupport`, `Duty.ConfirmCommence`, `Duty.ConfirmWait`, `Duty.ConfirmWithdraw`.

```lua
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
end
```

### Read Eureka and Bozja progress and use a lost action

Two functions: one tells the elemental experience and magia board, or the mettle and holster; the other uses a lost action the holster holds.

Changes game state. Uses `Api.Duty.Eureka:GetElements`, `Api.Duty.Bozja:GetHolster`, `Api.Duty.Bozja:UseHolsterAction`.

```lua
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
end
```

### Read a deep dungeon floor

Floor, set, cairns and gear levels, carried pomanders, stones, the room map, party rooms, chests and the floor's effects.

Read-only; needs a deep dungeon. Uses `Api.Duty.DeepDungeon:GetItem`, `Api.Duty.DeepDungeon:GetStone`, `Api.Duty.DeepDungeon:GetRoomFlags`, `Api.Duty.DeepDungeon:GetPartyMember`, `Api.Duty.DeepDungeon:GetChest`, `Duty.GetPomanderSlot`, `Duty.GetDeepDungeonStoneRow`, `Duty.GetDeepDungeonFloorMessages`.

```lua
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
    tostring(myRoom), tostring(chestType), tostring(chestRoom), tostring(status), tostring(ban), tostring(danger)))
```

### Read the Duty Finder queue

The Duty Finder settings, the queue state, the queued and popped entries by name and the roles found.

Read-only; needs a character in game. Uses `Api.Duty.QueueInfo:GetQueuedEntry`, `Api.Duty.QueueInfo:GetPoppedQueueEntry`, `Duty.GetQueueEntryName`.

```lua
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
end
```

### Read the duty's objectives and script state

The content director's title, objectives with counts, time left, script bytes and bits, scene flags, event objects, map effects and the last text it showed.

Read-only; needs a duty. Uses `Duty.GetContentDirector`, `Api.Duty.Director:GetTodo`, `Api.Duty.Director:GetUnionData`, `Duty.HasDataBit`, `Api.Duty.Director:GetSceneFlags`, `Api.Duty.Director:GetEventObject`, `Api.Duty.Director:GetMapEffect`, `Api.Duty.Director:GetInstanceContentText`, `Api.Duty.Director:GetLastInstanceContentText`.

```lua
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
log("Last text: " .. tostring(rowId and director:GetInstanceContentText(rowId)))
```

### Tell which duty you are in

The current content's IDs, type and name, whether it can be left or is cleared, and a running countdown.

Read-only; needs a character in game. Uses `Duty.GetCurrentContentFinderConditionId`, `Duty.GetCurrentContentId`, `Duty.GetCurrentContentType`, `Duty.GetCurrentContentName`, `Duty.CanLeaveCurrentContent`, `Duty.IsCleared`, `Duty.GetCountdown`.

```lua
local finderId = Duty.GetCurrentContentFinderConditionId() -- 0 outside duties
local _, countdown = Duty.GetCountdown()
log(string.format("Content: %s (finder %s, content %s, type %s), can leave %s, cleared %s, countdown %s",
    Duty.GetCurrentContentName() or "none", tostring(finderId), tostring(Duty.GetCurrentContentId()),
    tostring(Duty.GetCurrentContentType()), tostring(Duty.CanLeaveCurrentContent()), tostring(Duty.IsCleared()),
    countdown and string.format("%.0f s", countdown) or "none"))
```

## Shown in recipes

- `Api.Duty.ContentsFinder:SetSettings(settings)`: Changes the settings of the Duty Finder window; the game reads them when a queue starts, so a running queue keeps its own. See recipe "Queue for a duty and answer the ready check".
- `Api.Duty.QueueInfo:GetQueuedEntry(index)`: One of the five queued entries. See recipe "Read the Duty Finder queue".
- `Api.Duty.QueueInfo:GetPoppedQueueEntry()`: The popped entry. See recipe "Read the Duty Finder queue".
- `Api.Duty.QueueInfo:QueueDuties(...)`: Queue for one to five duties. See recipe "Queue for a duty and answer the ready check".
- `Api.Duty.QueueInfo:QueueRoulette(contentRouletteId)`: See recipe "Queue for a duty and answer the ready check".
- `Api.Duty.QueueInfo:CancelQueue()`: See recipe "Queue for a duty and answer the ready check".
- `Api.Duty.Director:GetSceneFlags()`: Advanced: raw EventHandler.SceneFlags bits; their meaning depends on the content. See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetUnionData(index)`: One of the duty script's 12 variable bytes (Director.UnionData), set by the server. See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetTodo(index)`: One DirectorTodo objective. See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetFieldOperationTodoCount(set)`: Objectives of a field operation (Eureka, Bozja, Occult Crescent) beyond GetTodo. See recipe "List every director and the HUD objective".
- `Api.Duty.Director:GetFieldOperationTodo(set, index)`: One field operation objective; same values as GetTodo. See recipe "List every director and the HUD objective".
- `Api.Duty.Director:GetEventObject(index)`: See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetMapEffect(index)`: Content directors only. See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetInstanceContentText(rowId)`: The loaded InstanceContentTextData row, including runtime overrides. See recipe "Read the duty's objectives and script state".
- `Api.Duty.Director:GetLastInstanceContentText()`: The last InstanceContentTextData row the game resolved for this content director: an objective of its to-do list or a line it showed, so a script can tell how far the duty got. See recipe "Read the duty's objectives and script state".
- `Api.Duty.DeepDungeon:GetItem(slot)`: See recipe "Read a deep dungeon floor".
- `Api.Duty.DeepDungeon:GetStone(slot)`: See recipe "Read a deep dungeon floor".
- `Api.Duty.DeepDungeon:GetRoomFlags(room)`: See recipe "Read a deep dungeon floor".
- `Api.Duty.DeepDungeon:GetPartyMember(index)`: See recipe "Read a deep dungeon floor".
- `Api.Duty.DeepDungeon:GetChest(index)`: See recipe "Read a deep dungeon floor".
- `Api.Duty.DeepDungeon:UsePomander(slot)`: The game checks the animation lock and the pomander. See recipe "Enter a deep dungeon and use pomanders".
- `Api.Duty.DeepDungeon:UseStone(slot)`: See recipe "Enter a deep dungeon and use pomanders".
- `Api.Duty.OccultCrescent:GetSupportJob(supportJob)`: See recipe "Change the Occult Crescent support job".
- `Api.Duty.OccultCrescent:ChangeSupportJob(supportJob)`: The game checks the job lock and the player state and shows its own errors. See recipe "Change the Occult Crescent support job".
- `Api.Duty.Eureka:GetElements()`: The magia board's elements. See recipe "Read Eureka and Bozja progress and use a lost action".
- `Api.Duty.Bozja:GetHolster()`: The lost actions in the holster as a new table, one entry per carried copy. See recipe "Read Eureka and Bozja progress and use a lost action".
- `Api.Duty.Bozja:UseHolsterAction(actionId, slot)`: Uses a lost action from the holster, as its window does: an action goes into the duty action slot, an item is used at once. See recipe "Read Eureka and Bozja progress and use a lost action".
- `Api.Duty.DynamicEvents:GetEvent(index)`: One event slot; nothing for an empty slot. See recipe "List critical engagements and support jobs".
- `Api.Duty.InstanceContent.GetPenaltyRemainingInMinutes(index)`: Penalty 0 or 1. See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.IsRouletteIncomplete(contentRouletteId)`: Roulette bonus still available today. See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.IsLimitedTimeBonusActive()`: See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId()`: See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.GetSpectatorId(index)`: Spectator 1 to 8. See recipe "Check whether a duty can be entered".
- `Duty.GetCurrentContentId()`: See recipe "Tell which duty you are in".
- `Duty.GetCurrentContentType()`: See recipe "Tell which duty you are in".
- `Duty.GetCurrentContentFinderConditionId()`: See recipe "Tell which duty you are in".
- `Duty.CanLeaveCurrentContent()`: Whether the game allows leaving the current duty now; nil when it cannot be read. See recipe "Tell which duty you are in".
- `Duty.GetCountdown()`: The pull countdown (/countdown) from the game's AgentCountDownSettingDialog. See recipe "Tell which duty you are in".
- `Duty.LeaveCurrentContent()`: The game checks whether the content can be left. See recipe "Answer the windows around a duty".
- `Duty.AnswerSealedArea(move, index)`: Answers the SelectYesno "Move immediately to sealed area?", asked in a duty when the others went on through a sealed passage. See recipe "Answer the windows around a duty".
- `Duty.GetVote(index)`: The vote the VoteKickDialogue window asks the other members about. See recipe "Answer the windows around a duty".
- `Duty.AnswerVote(yes, index)`: Answers a Vote Dismiss or Vote Abandon in the VoteKickDialogue window. See recipe "Answer the windows around a duty".
- `Duty.GetCommendCount()`: How many players the open Player Commendation window can commend, in either layout (VoteMvp list or BannerMIP portraits). See recipe "Answer the windows around a duty".
- `Duty.Commend(position)`: Commends a player in the open Player Commendation window and closes it. See recipe "Answer the windows around a duty".
- `Duty.ConfirmCommence(index)`: Presses Commence in the ContentsFinderConfirm window shown when a queued duty is ready. See recipe "Queue for a duty and answer the ready check".
- `Duty.ConfirmWithdraw(index)`: Presses Withdraw in the ContentsFinderConfirm window. See recipe "Queue for a duty and answer the ready check".
- `Duty.RegisterKeyboundBrawler(index)`: Presses Register in the KTGEnterDialogue window that the Keybound Registrar opens (Keybound Brawler). See recipe "Answer the windows around a duty".
- `Duty.CloseKeyboundResult(index)`: Presses OK in the KTGResult window shown when a Keybound Brawler round ends. See recipe "Answer the windows around a duty".
- `Duty.ProceedQuestBattle(difficulty, index)`: Presses Proceed in the DifficultySelectYesNo window that a solo quest battle shows before it starts. See recipe "Answer the windows around a duty".
- `Duty.ConfirmWait(index)`: Presses Wait in the ContentsFinderConfirm window. See recipe "Queue for a duty and answer the ready check".
- `Duty.GetContentDirector()`: The active content director (instance, public or other content), or nil. See recipe "Read the duty's objectives and script state".
- `Duty.IterateDirectors()`: Use directly in a for loop: for index, director in Duty.IterateDirectors() do ... end Every director in DirectorModule, including quest battles, leves and FATEs. See recipe "List every director and the HUD objective".
- `Duty.GetDirector(index)`: See recipe "List every director and the HUD objective".
- `Duty.GetQueueEntryName(contentType, id)`: Name of a queued or popped Duty Finder entry. See recipe "Read the Duty Finder queue".
- `Duty.IsCleared()`: Whether the server cleared the duty you are in (the content director's IsCleared); true until you leave. See recipe "Tell which duty you are in".
- `Duty.HasDataBit(index, bitIndex)`: Whether one bit of the duty script's variable byte (Director:GetUnionData) is set. See recipe "Read the duty's objectives and script state".
- `Duty.GetCurrentContentName()`: ContentFinderCondition name of the current duty, or nil outside duties. See recipe "Tell which duty you are in".
- `Duty.GetDutyAvailability(contentFinderConditionId, classJobId)`: Whether the character meets a duty's requirements with a job: the expansion, the unlock, the job category, the level and the average item level. See recipe "Check whether a duty can be entered".
- `Duty.RegisterDutySupport(contentFinderConditionId)`: Registers for a duty with Duty Support the way the player does: opens the Duty Support window, chooses the duty's expansion and the duty, and presses Register, which takes the party the window shows. See recipe "Queue for a duty and answer the ready check".
- `Duty.EnterDeepDungeon(index)`: Presses Enter in a deep dungeon's menu (DeepDungeonMenu); its save slots open next. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseDeepDungeonMenu(index)`: Closes a deep dungeon's menu (DeepDungeonMenu) and ends the NPC's event. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseDeepDungeonSaves(index)`: Closes a deep dungeon's save slots (DeepDungeonSaveData) without choosing one; its menu shows again. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.ExitDeepDungeonResult(index)`: Presses Exit in a deep dungeon's results, shown when a run ended; the game also leaves by itself when their timer runs out. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.AppraiseHoard(index)`: Picks the first sack in a bishop's Lockbox list (ItemInspectionList). See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseHoardList(index)`: Closes a bishop's Lockbox list. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.NextHoardResult(index)`: Presses Next in an appraisal's result (ItemInspectionResult). See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseHoardResult(index)`: Presses Close in an appraisal's result. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.SelectDeepDungeonSave(slot)`: Chooses a deep dungeon save slot like the player. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.GetDeepDungeonSaves()`: The save slots of the open deep dungeon save window. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.GetPomanderSlot(deepDungeonItemId)`: Pomander slot (0-15) holding a DeepDungeonItem in the current deep dungeon, for Duty.DeepDungeon:UsePomander. See recipe "Read a deep dungeon floor".
- `Duty.GetDeepDungeonStoneRow(slot)`: Static row of a stone slot: DeepDungeonMagicStone for type 1, DeepDungeonDemiclone for type 2. See recipe "Read a deep dungeon floor".
- `Duty.GetDeepDungeonFloorMessages()`: LogMessage text of the current floor's status, ban and danger effects. See recipe "Read a deep dungeon floor".
- `Duty.FindDynamicEvent(dynamicEventId)`: Critical-engagement slot (1-16) listing a DynamicEvent, or nil. See recipe "List critical engagements and support jobs".
- `Duty.IterateDynamicEvents()`: Iterate listed critical engagements, skipping empty slots. See recipe "List critical engagements and support jobs".
- `Duty.GetDynamicEventEnemyTypeName(dynamicEventId)`: Enemy type name of a DynamicEvent (joins DynamicEventEnemyType). See recipe "List critical engagements and support jobs".
