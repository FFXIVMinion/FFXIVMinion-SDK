# Quest

Quest reads the journal: completed and accepted quests with their sequence and variables,
the tracked to-do lines and where they lead, leves, daily and allied society quests,
custom deliveries and hunting logs, plus static quest steps and the quests an NPC gives.
Most tasks start with `Quest.IsComplete`, `Quest.GetSequence`, `Quest.GetSteps` and
`Quest.IterateTrackedQuests`. Needs a character in game for journal reads (they return
nil otherwise); quest windows (accept, hand-in, rewards) are driven through GameGUI.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Abandon a quest or a leve

A function that abandons a journal entry and a check that it left the journal.

Changes game state. Uses `Quest.Abandon`, `Quest.AbandonLeve`, `Quest.IsAccepted`, `Quest.FindLeve`, `Player.GetBusyReason`.

```lua
-- Progress and the leve's allowance are lost, and nothing asks for confirmation.
local function Abandon(kind, id)
    if Player.GetBusyReason() then
        return false, "Busy" -- the game drops the request during an event
    end
    if kind == "leve" then
        return Quest.AbandonLeve(id)
    end
    return Quest.Abandon(id)
end

-- On an update about a second later.
local function IsGone(kind, id)
    if kind == "leve" then
        return Quest.FindLeve(id) == nil
    end
    return not Quest.IsAccepted(id)
end
```

### Aim and shoot in a snipe minigame

One step per update while aiming: aim at the next target not done yet and shoot when ready; a Kind 4 marker on the target means wait.

Changes game state. Uses `Quest.Snipe.GetState`, `Quest.Snipe.AimAt`, `Quest.Snipe.GetAimAt`, `Quest.Snipe.Shoot`.

```lua
-- Returns nil while working, true when the minigame ended, false outside it.
local function SnipeStep()
    local state = Quest.Snipe.GetState()
    if not state then
        return false
    end
    if state.Result ~= Quest.Snipe.Result.None then
        return true
    end
    local target, blocked = nil, false
    for _, candidate in ipairs(state.Targets) do
        if candidate.Kind == 1 and not candidate.Done and not target then
            target = candidate
        end
    end
    if not target or not state.IsAiming then
        return nil
    end
    for _, candidate in ipairs(state.Targets) do
        -- A marker standing on the target makes the shot fail; it moves away in time.
        if candidate.Kind == 4 and math.abs(candidate.X - target.X) < 1 and math.abs(candidate.Z - target.Z) < 1 then
            blocked = true
        end
    end
    local aimX, aimY = Quest.Snipe.GetAimAt(state, target.X, target.Y, target.Z)
    if math.abs(aimX - state.AimX) > 0.5 or math.abs(aimY - state.AimY) > 0.5 then
        Quest.Snipe.AimAt(target.X, target.Y, target.Z) -- takes effect next frame
    elseif state.ShotReady and not blocked then
        Quest.Snipe.Shoot()
    end
    return nil
end
```

### Check crafting and gathering log entries

Whether a recipe was ever crafted, Copper Ore ever gathered, and the first repeatable-quest flag.

Read-only; needs a character in game. Uses `Quest.IsRecipeComplete`, `Quest.IsGatheringItemGathered`, `Quest.IsQuestRepeatFlagSet`.

```lua
local COPPER_ORE = 5106 -- Item row
local recipe
for recipeId = 1, 100 do -- the first Recipe row that exists
    recipe = Crafting.GetRecipe(recipeId)
    if recipe then
        break
    end
end
local gatheringItemId
for _, baseId in ipairs(Gathering.FindBasesByItem(COPPER_ORE) or {}) do
    for _, item in ipairs(Gathering.GetBaseItems(baseId) or {}) do
        if item.ItemId == COPPER_ORE and item.SourceSheet == "GatheringItem" then
            gatheringItemId = item.SourceId
        end
    end
end
log(string.format("Recipe %d crafted %s, Copper Ore (GatheringItem %d) gathered %s, repeat flag 0 set %s", recipe.RecipeId,
    tostring(Quest.IsRecipeComplete(recipe.RecipeId)), gatheringItemId,
    tostring(Quest.IsGatheringItemGathered(gatheringItemId)), tostring(Quest.IsQuestRepeatFlagSet(0))))
```

### Check custom delivery clients

This week's deliveries left and each client's rank and allowance.

Read-only; needs a character in game. Uses `Quest.GetCustomDeliveryAllowances`, `Quest.GetCustomDeliveryClient`.

```lua
local remaining = Quest.GetCustomDeliveryAllowances()
if not remaining then
    log("Not readable now")
    return
end
log(remaining .. " deliveries left this week")
for clientId = 1, 12 do -- SatisfactionNpc rows 1 to 12
    local client = Quest.GetCustomDeliveryClient(clientId)
    if client and client.RemainingAllowances > 0 then
        log(string.format("client %d: rank %d/%d, %d left, class level %d", clientId, client.Rank,
            client.MaxRank, client.RemainingAllowances, client.Level))
    end
end
```

### Check legacy and Crystarium delivery quests

A function that tells whether a pre-2.0 legacy quest or a Crystarium delivery quest is complete.

Changes game state. Uses `Quest.IsLegacyQuestComplete`, `Quest.IsCrystariumDeliveryQuestComplete`.

```lua
-- legacyQuestId: a pre-2.0 quest number; questId: a Studium or Crystalline Mean delivery
-- (Quest row). Each answers nil while it cannot be read.
local function OldQuestDone(kind, id)
    if kind == "legacy" then
        return Quest.IsLegacyQuestComplete(id)
    end
    return Quest.IsCrystariumDeliveryQuestComplete(id)
end
```

### Check leve allowances and the running leve

Allowances left, the next refill, accepted leves and the running leve's marker.

Read-only; needs a character in game. Uses `Quest.GetLeveAllowances`, `Quest.GetNextLeveAllowancesTimestamp`, `Quest.IterateLeves`, `Quest.GetActiveLeve`, `Quest.GetActiveLeveMarker`, `Quest.IsLevequestComplete`.

```lua
local allowances = Quest.GetLeveAllowances()
if not allowances then
    log("Journal not readable now")
    return
end
local refill = Quest.GetNextLeveAllowancesTimestamp() or 0 -- Unix seconds; 0 when none is pending
log(string.format("%d allowances; next refill at %d", allowances, refill))
for slot, leve in Quest.IterateLeves() do
    if leve.LeveId then
        log(string.format("slot %d: leve %d, done before %s", slot, leve.LeveId,
            tostring(Quest.IsLevequestComplete(leve.LeveId))))
    end
end
local leveId, difficulty = Quest.GetActiveLeve()
if leveId then
    local x, y, z = Quest.GetActiveLeveMarker()
    log(string.format("Running leve %d (difficulty %d), marker %s", leveId, difficulty, tostring(x)))
end
```

### Check where a quest stands

Done, accepted at which sequence, or open; the quest's work variables while accepted.

Read-only; needs a character in game. Uses `Quest.GetQuestName`, `Quest.IsComplete`, `Quest.IsAccepted`, `Quest.GetSequence`, `Quest.FindQuest`, `Api.Quest.QuestWork:GetVariable`.

```lua
local questId = 68020 -- "In Soroban We Trust": a stable Quest row ID.
local name = Quest.GetQuestName(questId) or tostring(questId)
local complete = Quest.IsComplete(questId)
if complete == nil then
    log("Journal not readable now")
    return
end
if complete then
    log(name .. ": complete")
elseif Quest.IsAccepted(questId) then
    local work = Quest.FindQuest(questId)
    log(string.format("%s: sequence %d, first variable %s", name, Quest.GetSequence(questId),
        tostring(work and work:GetVariable(1))))
else
    log(name .. ": not accepted")
end
```

### Decipher a treasure map from the bags

A function that starts deciphering the first solo map in the bags and tells what happened.

Changes game state. Uses `Quest.GetUndecipheredMaps`, `Quest.DecipherTreasureMap`.

```lua
-- A deciphered map cannot be sold any more, so call it only when the player asked for it.
local function DecipherSoloMap()
    for _, map in ipairs(Quest.GetUndecipheredMaps()) do
        if map.MaxPartySize == 1 then
            local submitted, status = Quest.DecipherTreasureMap(map.ItemId)
            return submitted, status -- AlreadyCarried: dig up the deciphered one first
        end
    end
    return false, "NotFound"
end
```

### Find an accepted leve

The work handle of one accepted leve by ID, from the first leve slot.

Read-only; needs a character in game. Uses `Quest.FindLeve`, `Quest.GetLeve`.

```lua
local first = Quest.GetLeve(0) -- leve slots count from 0
if not first or not first.LeveId then
    log("Leves: none accepted")
    return
end
local work = Quest.FindLeve(first.LeveId)
log(string.format("Leves: leve %d at sequence %s", first.LeveId, tostring(work and work.Sequence)))
```

### Find where a treasure map's treasure is buried

A function that returns the zone and position of the carried deciphered map's treasure, opening the map first when the place is not known yet.

Changes game state. Uses `Quest.GetTreasureMap`.

```lua
local DECIPHER = 19 -- GeneralAction row; with a deciphered map it opens the map
local opened = false
-- Call it every update until it returns a place; nil without a deciphered map.
local function TreasurePlace()
    local map = Quest.GetTreasureMap()
    if not map then
        return nil
    end
    if map.SpotId == 0 and not opened then -- 0 also means "not told yet"
        opened = Actions.Use(ActionType.GeneralAction, DECIPHER)
        return nil
    end
    return map.TerritoryId, map.X, map.Y, map.Z
end
```

### Find where the tracked quests lead

Walk the To-Do list: each quest's current objective, its count and the first location to go to.

Read-only; needs a character in game. Uses `Quest.IterateTrackedQuests`, `Quest.GetTrackedQuestObjective`, `Quest.GetTrackedQuestLevel`, `Quest.GetQuestName`, `Quest.GetTrackedQuest`.

```lua
local any = false
for index, questId, sequence, objectiveCount, current in Quest.IterateTrackedQuests() do
    any = true
    local done, _, territoryId, _, levelCount, held, needed = Quest.GetTrackedQuestObjective(index, current)
    local line = string.format("%s (seq %d): objective %d of %d", Quest.GetQuestName(questId) or questId,
        sequence, current, objectiveCount)
    if needed and needed > 0 then
        line = line .. string.format(", %d/%d", held, needed)
    end
    if levelCount and levelCount > 0 then
        local _, x, y, z, radius = Quest.GetTrackedQuestLevel(index, current, 1)
        line = line .. string.format(" at %.0f, %.0f, %.0f in zone %d (radius %.0f)", x, y, z, territoryId, radius)
    end
    log("Tracked: " .. line .. (done and " - done" or ""))
end
if not any then
    -- Quest.GetTrackedQuest(index) reads one position of the To-Do list directly.
    log("Tracked: none (position 1 holds " .. tostring(Quest.GetTrackedQuest(1)) .. ")")
end
```

### List hunt bills, Wondrous Tails and the relic book

The open targets of every carried hunt bill with their zone, the Wondrous Tails duties left, and what a Zodiac relic book still needs.

Read-only; needs a character in game. Uses `Quest.GetHuntBills`, `Quest.GetHuntOrder`, `Quest.GetWondrousTails`, `Quest.GetRelicBook`.

```lua
local bills, carried = Quest.GetHuntBills() or {}, 0
local open = {}
for _, bill in ipairs(bills) do
    carried = carried + (bill.IsTaken and 1 or 0)
    for _, target in ipairs(bill.Targets) do -- empty unless the bill is carried
        if target.Killed < target.Needed then
            open[#open + 1] = string.format("%s %d/%d in %s", target.Name, target.Killed, target.Needed, tostring(target.PlaceName))
        end
    end
end
log(string.format("%d kinds of hunt bills, %d carried", #bills, carried))
for _, line in ipairs(open) do
    log(line)
end
-- What the board offers, before the bill is taken.
local offered = bills[1] and bills[1].OfferedOrderId
if offered then
    log(string.format("The first board offers bill %d with %d targets", offered, #Quest.GetHuntOrder(offered)))
end
local journal = Quest.GetWondrousTails()
if journal then
    log(string.format("Wondrous Tails: %d of 9 seals", journal.SealCount))
    for _, duty in ipairs(journal.Duties) do
        if duty.State == "Open" then
            log("Still open: " .. tostring(duty.Name))
        end
    end
end
local book = Quest.GetRelicBook()
if book then
    for _, enemy in ipairs(book.Enemies) do
        log(string.format("Relic book: %s %d/%d", tostring(enemy.Name), enemy.Killed, enemy.Needed))
    end
end
```

### List the accepted quests

Every accepted quest with its sequence, from the native work slots.

Read-only; needs a character in game. Uses `Quest.IterateQuests`, `Quest.GetQuest`.

```lua
local lines = {}
for slot, work in Quest.IterateQuests() do
    if work.QuestId then
        lines[#lines + 1] = string.format("slot %d: %s, sequence %d", slot,
            Quest.GetQuestName(work.QuestId) or work.QuestId, work.Sequence or 0)
    end
end
log(#lines .. " of " .. Quest.QuestSlotCount .. " slots used")
log(table.concat(lines, "\n"))
-- One slot directly: Quest.GetQuest(0) is the first, nil when empty.
local first = Quest.GetQuest(0)
log("Slot 0: " .. tostring(first and first.QuestId))
```

### List the quests the target NPC offers now

The target's quests it gives, without those already done or accepted.

Read-only; needs a target. Uses `Quest.GetNpcQuests`, `Quest.IsComplete`, `Quest.IsAccepted`, `Target.Get`.

```lua
local npc = Target.Get()
local baseId = npc and npc.BaseId
if not baseId then
    log("Target an NPC first")
    return
end
local open = {}
for _, quest in ipairs(Quest.GetNpcQuests(baseId)) do
    if quest.Gives and not Quest.IsComplete(quest.QuestId) and not Quest.IsAccepted(quest.QuestId) then
        open[#open + 1] = string.format("%s (level %d)", quest.Name, quest.Level)
    end
end
log("Offers: " .. (#open == 0 and "nothing new" or table.concat(open, ", ")))
```

### List today's daily quests

Accepted daily quests and whether each is done today, the free daily slots, the seed today's allied society dailies come from, and rank-ups.

Read-only; needs a character in game. Uses `Quest.IterateDailyQuests`, `Quest.GetDailyQuest`, `Quest.FindDailyQuest`, `Quest.GetDailyQuestSeed`, `Quest.IsAlliedSocietyRankedUpToday`.

```lua
-- The seed (0 to 255) picks today's allied society dailies; it changes at the daily reset.
local seed = Quest.GetDailyQuestSeed()
if not seed then
    log("Daily quests: not readable now")
    return
end
-- Slots count from 0, as the game's own work array does.
local free = 0
for slot = 0, Quest.DailyQuestSlotCount - 1 do
    local daily = Quest.GetDailyQuest(slot)
    if not (daily and daily.QuestId) then
        free = free + 1
    end
end
local lines = {}
for slot, daily in Quest.IterateDailyQuests() do
    if daily.QuestId then
        -- FindDailyQuest finds the same handle by quest ID.
        local work = Quest.FindDailyQuest(daily.QuestId)
        lines[#lines + 1] = string.format("%s (%s)", Quest.GetQuestName(daily.QuestId) or daily.QuestId,
            work and work.IsCompleted and "done" or "open")
    end
end
log(string.format("Daily quests: %d accepted, %d slots free; seed %d. %s", #lines, free, seed,
    table.concat(lines, ", ")))
for _, societyId in ipairs(Quest.GetAlliedSocietyIds()) do
    if Quest.IsAlliedSocietyRankedUpToday(societyId) then
        log("Ranked up today: society " .. societyId) -- only the new rank's dailies are offered
    end
end
```

### Read a quest's steps and where they happen

Static journal lines per sequence with their locations, and the issuer; no character needed.

Read-only. Uses `Quest.GetSteps`.

```lua
local questId = 68020 -- "In Soroban We Trust"
local quest = Quest.GetSteps(questId)
if not quest then
    log("Unknown quest " .. questId)
    return
end
if quest.Issuer then
    log(string.format("%s: from NPC %d in zone %d", quest.Name, quest.IssuerBaseId or 0, quest.Issuer.TerritoryId))
end
for _, step in ipairs(quest.Steps) do
    local place = step.Locations[1]
    log(string.format("seq %d: %s%s", step.Sequence, step.Text or "(no text)",
        place and string.format(" (zone %d, %.0f, %.0f)", place.TerritoryId, place.X, place.Z) or ""))
end
```

### Read a word a quest wants said

A row of the quest's own text sheet with its key; only journal lines and words to say or type are in the game data.

Read-only. Uses `Quest.GetScriptText`.

```lua
local questId = 68020 -- "In Soroban We Trust"
local rows, said = 0, nil
for rowId = 0, 80 do
    local text, key = Quest.GetScriptText(questId, rowId)
    if text then
        rows = rows + 1
        if not said and key and key:find("_SAY", 1, true) then
            said = key .. ": " .. text
        end
    end
end
log(string.format("Quest text: %d rows, %s", rows, said or "no words to say"))
```

### Read the hunting log of the current class

Find the log of the class the player plays (a job uses its base class's log), then its first unfinished entry with kills done and needed.

Read-only; needs a character in game. Uses `Quest.GetHuntingLog`, `Quest.GetHuntingLogRowId`, `Quest.GetHuntingLogEntry`, `Api.Quest.HuntingLog:GetCount`, `GameData.GetCachedRow`.

```lua
-- A job (Summoner) keeps the log of its base class (Arcanist): ClassJob.ClassJobParent.
local jobId = Entities.GetPlayer().ClassJobId
local job = GameData.GetCachedRow("ClassJob", jobId)
local classId = job and job.ClassJobParent or jobId
-- MonsterNote rows are class * 10000 + (rank - 1) * 10 + entry, so a log's first row names its class.
local logIndex = nil
for index = 0, Quest.HuntingLogCount - 1 do
    local rowId = Quest.GetHuntingLogRowId(index, 1, 1)
    if rowId and math.floor(rowId / 10000) == classId then
        logIndex = index
    end
end
if not logIndex then
    log("Hunting log of class " .. classId .. ": none (crafters and gatherers have no hunting log)")
    return
end
local huntingLog = Quest.GetHuntingLog(logIndex)
if not huntingLog.Rank then
    log("Hunting log of class " .. classId .. ": not readable now")
    return
end
local rank = huntingLog.Rank + 1 -- Rank counts from 0
for entryIndex = 1, 10 do
    -- Nil once the log's last rank is done.
    local entry = Quest.GetHuntingLogEntry(logIndex, entryIndex)
    if entry and not entry.IsComplete then
        local kills = {}
        for objective = 1, #entry.Targets do
            kills[objective] = string.format("%d/%d", huntingLog:GetCount(entryIndex, objective) or 0,
                entry.Targets[objective].Needed)
        end
        log(string.format("Hunting log of class %d, rank %d: %s (MonsterNote %d), kills %s", classId, rank,
            entry.Name, Quest.GetHuntingLogRowId(logIndex, rank, entryIndex), table.concat(kills, ", ")))
        return
    end
end
log(string.format("Hunting log of class %d: every entry done (rank %d)", classId, rank))
```

### Read the week's Fashion Report

A function that returns the hints per gear slot, asking the server first when it was not asked since login.

Changes game state. Uses `Quest.GetFashionReport`, `GameGUI.OpenFashionReport`.

```lua
local asked = false
-- Call it every update until it returns the hints; the Fashion Report window opens once.
local function FashionHints()
    local report = Quest.GetFashionReport()
    if not report then
        if not asked then
            asked = GameGUI.OpenFashionReport()
        end
        return nil
    end
    local hints = {}
    for _, slot in ipairs(report.Slots) do
        hints[slot.Slot] = slot.Name -- Head = "Deep Freeze"
    end
    return hints, report.Theme, report.HighScore, report.Remaining
end
```

### Show today's allied society dailies

Allowances, each unlocked society's rank and the dailies its givers offer today.

Read-only; needs a character in game. Uses `Quest.GetAlliedSocietyAllowances`, `Quest.GetAlliedSocietyIds`, `Quest.GetAlliedSociety`, `Quest.GetAlliedSocietyRank`, `Quest.GetAlliedSocietyDailies`, `Quest.IsDailyQuestCompleted`.

```lua
log("Allowances left today: " .. tostring(Quest.GetAlliedSocietyAllowances()))
for _, societyId in ipairs(Quest.GetAlliedSocietyIds()) do
    local rank, reputation, needed = Quest.GetAlliedSocietyRank(societyId)
    if rank and rank > 0 then
        local society = Quest.GetAlliedSociety(societyId)
        local open = 0
        for _, questId in ipairs(Quest.GetAlliedSocietyDailies(societyId) or {}) do
            if not Quest.IsDailyQuestCompleted(questId) then
                open = open + 1
            end
        end
        log(string.format("%s: rank %d (%d/%d), %d dailies open", society and society.Name or societyId,
            rank, reputation, needed, open))
    end
end
```

### Start the selected leve

With the journal open on the leve and the character at its start: initiate it, or retry it after a failure.

Changes game state. Uses `Quest.InitiateLeve`, `Quest.RetryLeve`.

```lua
-- Open the journal (Agent.QuestJournal.Show) and select the leve (GameGUI.SelectJournalLeve) first.
local function StartLeve(leveId, difficulty, retry)
    if retry then
        return Quest.RetryLeve(leveId)
    end
    local submitted, status, code = Quest.InitiateLeve(leveId, difficulty)
    if not submitted then
        log(string.format("Leve %d: %s (code %s; 13 = not selected)", leveId, status, tostring(code)))
    end
    return submitted, status
end
```

### Take every hunt bill on offer

A function that takes one offered bill per call and never replaces a carried one.

Changes game state. Uses `Quest.GetHuntBills`, `Quest.AcceptHuntBill`.

```lua
-- Call it again after a second until it returns nil: the server answers each bill on its own.
local function TakeNextHuntBill()
    for _, bill in ipairs(Quest.GetHuntBills() or {}) do
        if bill.IsUnlocked and bill.OfferedOrderId and not bill.IsTaken
            and bill.OfferedOrderId ~= bill.TakenOrderId then -- same ID and not carried: already done
            return bill.TypeId, Quest.AcceptHuntBill(bill.TypeId)
        end
    end
    return nil
end
```

## Functions

### `Quest.GetTrackedQuestLevel(index, objective, level)`

One objective location.

```lua
local levelId, x, y, z, radius =
    Quest.GetTrackedQuestLevel(1, 1, 1)
```

### `Quest.GetTrackedQuestObjective(index, objective)`

One objective of a tracked quest.

```lua
local checked, sequence, territoryId, mapId, levels,
    held, needed = Quest.GetTrackedQuestObjective(1, 1)
```

### `Quest.Snipe.SetAim(x, y, distance)`

Sets the aim, clamped to the game's limits.

```lua
local state = Quest.Snipe.GetState()
Quest.Snipe.SetAim(state.AimX + 2, state.AimY,
    state.AimDistance)
```

## Shown in recipes

- `Quest.IsComplete(questId)`: Whether the quest (Quest row ID) is complete; nil when quest data cannot be read. See recipe "Check where a quest stands".
- `Quest.IsAccepted(questId)`: Whether the quest (Quest row ID) is in the journal now; nil when quest data cannot be read. See recipe "Abandon a quest or a leve".
- `Quest.Abandon(questId)`: Abandons an accepted quest, as the journal does, without its question. See recipe "Abandon a quest or a leve".
- `Quest.GetSequence(questId)`: See recipe "Check where a quest stands".
- `Quest.IsDailyQuestCompleted(questId)`: See recipe "Show today's allied society dailies".
- `Quest.IsLegacyQuestComplete(legacyQuestId)`: Whether a pre-2.0 legacy quest is complete; nil when it cannot be read. See recipe "Check legacy and Crystarium delivery quests".
- `Quest.IsLevequestComplete(leveId)`: See recipe "Check leve allowances and the running leve".
- `Quest.IsQuestRepeatFlagSet(flag)`: See recipe "Check crafting and gathering log entries".
- `Quest.IsRecipeComplete(recipeId)`: Whether the recipe (Recipe row ID) was crafted at least once; nil when it cannot be read. See recipe "Check crafting and gathering log entries".
- `Quest.IsGatheringItemGathered(gatheringItemId)`: Whether the gathering log item (GatheringItem row ID) was gathered at least once; nil when it cannot be read. See recipe "Check crafting and gathering log entries".
- `Quest.GetAlliedSocietyAllowances()`: See recipe "Show today's allied society dailies".
- `Quest.GetNextLeveAllowancesTimestamp()`: See recipe "Check leve allowances and the running leve".
- `Quest.IsAlliedSocietyRankedUpToday(alliedSocietyId)`: See recipe "List today's daily quests".
- `Quest.GetAlliedSocietyRank(alliedSocietyId)`: An allied society's standing. See recipe "Show today's allied society dailies".
- `Quest.GetDailyQuestSeed()`: The number today's allied society daily quests are drawn from; it changes at the daily reset. See recipe "List today's daily quests".
- `Quest.GetAlliedSocietyDailies(alliedSocietyId)`: The daily quests an allied society's quest givers offer today, with those already accepted. See recipe "Show today's allied society dailies".
- `Quest.GetAlliedSociety(alliedSocietyId)`: See recipe "Show today's allied society dailies".
- `Quest.GetAlliedSocietyIds()`: See recipe "Show today's allied society dailies".
- `Quest.GetCustomDeliveryAllowances()`: This week's Custom Deliveries over all clients. See recipe "Check custom delivery clients".
- `Quest.GetCustomDeliveryClient(clientId)`: Reads a Custom Delivery client. See recipe "Check custom delivery clients".
- `Quest.IsCrystariumDeliveryQuestComplete(questId)`: Whether a Crystarium delivery quest is complete; nil when it cannot be read. See recipe "Check legacy and Crystarium delivery quests".
- `Quest.GetLeveAllowances()`: See recipe "Check leve allowances and the running leve".
- `Api.Quest.QuestWork:GetVariable(index)`: See recipe "Check where a quest stands".
- `Quest.GetQuest(slot)`: See recipe "List the accepted quests".
- `Quest.IterateQuests()`: Use directly in a for loop: for slot, quest in Quest.IterateQuests() do ... end The accepted quest slots; the slot is the native one GetQuest takes, starting at 0. See recipe "List the accepted quests".
- `Quest.IterateLeves()`: Use directly in a for loop: for slot, leve in Quest.IterateLeves() do ... end. See recipe "Check leve allowances and the running leve".
- `Quest.IterateDailyQuests()`: Use directly in a for loop: for slot, dailyQuest in Quest.IterateDailyQuests() do ... end. See recipe "List today's daily quests".
- `Quest.GetLeve(slot)`: See recipe "Find an accepted leve".
- `Quest.GetDailyQuest(slot)`: See recipe "List today's daily quests".
- `Quest.GetActiveLeve()`: The running leve; nothing while no leve director exists. See recipe "Check leve allowances and the running leve".
- `Quest.GetActiveLeveMarker()`: The running leve's map marker (a Guide leve's destination). See recipe "Check leve allowances and the running leve".
- `Quest.InitiateLeve(leveId, difficulty)`: Journal.InitiateLeve for the leve selected in the journal (Agent.QuestJournal). See recipe "Start the selected leve".
- `Quest.RetryLeve(leveId)`: Journal.RetryLeve for the leve selected in the journal. See recipe "Start the selected leve".
- `Quest.AbandonLeve(leveId)`: Abandons an accepted levequest, as the journal does, without its question. See recipe "Abandon a quest or a leve".
- `Api.Quest.HuntingLog:GetCount(entry, objective)`: See recipe "Read the hunting log of the current class".
- `Quest.GetHuntingLog(index)`: See recipe "Read the hunting log of the current class".
- `Quest.IterateTrackedQuests()`: Use directly in a for loop: for index, questId, sequence, objectiveCount, currentObjective in Quest.IterateTrackedQuests() do ... end Quests shown in the To-Do list (UIState.QuestTodoList), copied once per update on first use. See recipe "Find where the tracked quests lead".
- `Quest.GetTrackedQuest(index)`: See recipe "Find where the tracked quests lead".
- `Quest.Snipe.GetState()`: Returns a new table with the minigame's state, or nil outside it. See recipe "Aim and shoot in a snipe minigame".
- `Quest.Snipe.Shoot()`: Shoots at the current aim on the next frame, as a click does. See recipe "Aim and shoot in a snipe minigame".
- `Quest.Snipe.GetAimAt(state, x, y, z)`: Aim values that point at a world position. See recipe "Aim and shoot in a snipe minigame".
- `Quest.Snipe.AimAt(x, y, z)`: Aims at a world position (Quest.Snipe.GetAimAt, then SetAim). See recipe "Aim and shoot in a snipe minigame".
- `Quest.GetQuestName(questId)`: Quest name. See recipe "Check where a quest stands".
- `Quest.GetSteps(questId)`: A quest's journal lines with their sequences and locations, and its issuer, from the game's data (the Quest row's to-do list, its Level rows and the quest's text sheet). See recipe "Read a quest's steps and where they happen".
- `Quest.GetScriptText(questId, rowId)`: One row of a quest's script text (the quest's own text sheet), in the game data's language, and the row's key, such as TEXT_LUCKTA301_03952_SAYTODO_000_220 for words the quest wants said. See recipe "Read a word a quest wants said".
- `Quest.GetNpcQuests(baseId)`: The quests an NPC takes part in (its ENpcBase.ENpcData), the ones it gives first. See recipe "List the quests the target NPC offers now".
- `Quest.FindQuest(questId)`: Work handle of an accepted quest, or nil. See recipe "Check where a quest stands".
- `Quest.FindLeve(leveId)`: Work handle of an accepted leve, or nil. See recipe "Abandon a quest or a leve".
- `Quest.FindDailyQuest(questId)`: Work handle of one of today's daily quests, or nil. See recipe "List today's daily quests".
- `Quest.GetHuntingLogRowId(logIndex, rank, entry)`: MonsterNote row ID of a hunting-log entry: key * 10000 + (rank - 1) * 10 + entry, where the key is the log's ClassJob or 100/200/300 for Grand Company logs. See recipe "Read the hunting log of the current class".
- `Quest.GetHuntingLogEntry(logIndex, entry)`: Entry of a hunting log's current rank with names, targets and kill counts, as a fresh table; nil when the log is unavailable or completed. See recipe "Read the hunting log of the current class".
- `Quest.GetHuntOrder(orderId)`: Return the enemies of one hunt bill. See recipe "List hunt bills, Wondrous Tails and the relic book".
- `Quest.GetHuntBills()`: Return every kind of hunt bill with what the board offers and the kills of the carried bill. See recipe "List hunt bills, Wondrous Tails and the relic book".
- `Quest.AcceptHuntBill(typeId)`: Take the hunt bill a board offers for one kind, without its window. See recipe "Take every hunt bill on offer".
- `Quest.GetWondrousTails()`: Return the carried Wondrous Tails journal. See recipe "List hunt bills, Wondrous Tails and the relic book".
- `Quest.GetFashionReport()`: Return the week's Fashion Report as the server last told it; GameGUI.OpenFashionReport asks. See recipe "Read the week's Fashion Report".
- `Quest.GetRelicBook()`: Return the open relic book with its progress. See recipe "List hunt bills, Wondrous Tails and the relic book".
- `Quest.GetTreasureMap()`: Return the carried deciphered treasure map and where its treasure is buried. See recipe "Find where a treasure map's treasure is buried".
- `Quest.GetUndecipheredMaps()`: List the undeciphered treasure maps in the bags. See recipe "Decipher a treasure map from the bags".
- `Quest.DecipherTreasureMap(itemId)`: Decipher a treasure map from the bags without the game's windows. See recipe "Decipher a treasure map from the bags".

## No example yet

- `Quest.AbandonHuntBill(typeId)`: Discard the carried hunt bill of one kind; its kills are lost. (Needs API-Lib)
