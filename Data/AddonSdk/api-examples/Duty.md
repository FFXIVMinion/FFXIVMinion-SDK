# Duty (part 1 of 2)

Duty reads and drives instanced content: the current duty and its content director (objectives,
script bytes, map effects), the Duty Finder settings and queue, duty availability per job, and
the windows around a duty (ready check, votes, commendations, quest battle difficulty). It also
covers deep dungeons, critical engagements, Occult Crescent support jobs, Eureka, Bozja, PvP matches and the Island Sanctuary. Most tasks start with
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

### Build on the island and export materials

Answers the open construction window, and exports a whole tab above a stock you keep.

Changes game state. Uses `Api.Duty.IslandSanctuary.SelectBuilding`, `Api.Duty.IslandSanctuary.ConfirmBuilding`, `Api.Duty.IslandSanctuary.CloseBuilding`, `Api.Duty.IslandSanctuary.GetBuildingOffer`, `Api.Duty.IslandSanctuary.CloseExport`, `Api.Duty.IslandSanctuary.SelectExportTab`, `Api.Duty.IslandSanctuary.SelectExportItem`, `Api.Duty.IslandSanctuary.ConfirmExport`, `Api.Duty.IslandSanctuary.SelectBulkExport`, `Api.Duty.IslandSanctuary.ConfirmBulkExport`, `Api.Duty.IslandSanctuary.CancelExport`, `Api.Duty.IslandSanctuary.CancelBulkExport`, `Api.Duty.IslandSanctuary.GetExportItems`, `Api.Duty.IslandSanctuary.CloseSchedule`.

```lua
-- The logboard of a building site opens MJIBuilding. Select first, confirm about a second later.
local function Build(position, confirm)
    if not confirm then
        return Duty.IslandSanctuary.SelectBuilding(position)
    end
    local offer = Duty.IslandSanctuary.GetBuildingOffer()
    if not offer then
        return false, "NoWindow"
    end
    if not offer.HasMaterials then
        return Duty.IslandSanctuary.CloseBuilding()
    end
    return Duty.IslandSanctuary.ConfirmBuilding()
end

-- Call it about once a second while the export window MJIDisposeShop is open; tab: 1 to 4.
local step = 0
local function ExportTab(tab, keep)
    step = step + 1
    if step == 1 then
        return Duty.IslandSanctuary.SelectExportTab(tab)
    elseif step == 2 then
        return Duty.IslandSanctuary.SelectBulkExport(keep)
    end
    if step == 3 then
        return Duty.IslandSanctuary.ConfirmBulkExport()
    end
    step = 0
    return Duty.IslandSanctuary.CloseExport()
end

-- One item: open its row, then confirm the quantity.
local function ExportItem(itemId, quantity)
    if GameGUI.IsWindowVisible("MJIDisposeShopShipping") then
        return Duty.IslandSanctuary.ConfirmExport(quantity)
    end
    for _, item in ipairs(Duty.IslandSanctuary.GetExportItems() or {}) do
        if item.ItemId == itemId and item.Count >= quantity then
            return Duty.IslandSanctuary.SelectExportItem(item.Position)
        end
    end
    return false, "NotFound"
end

-- Close what is open without exporting.
local function LeaveExport()
    if GameGUI.IsWindowVisible("MJIDisposeShopShipping") then
        return Duty.IslandSanctuary.CancelExport()
    elseif GameGUI.IsWindowVisible("MJIDisposeShopShippingBulk") then
        return Duty.IslandSanctuary.CancelBulkExport()
    elseif GameGUI.IsWindowVisible("MJICraftSchedule") then
        return Duty.IslandSanctuary.CloseSchedule()
    end
    return Duty.IslandSanctuary.CloseExport()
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

### Change the island's mode

Switches to a mode, with the seeds to sow or the feed to give.

Changes game state. Uses `Api.Duty.IslandSanctuary.GetMode`, `Api.Duty.IslandSanctuary.SetMode`.

```lua
-- modeId: 0 Free, 1 Gather, 2 Sow, 3 Water, 4 Cull, 5 Capture, 6 Feed, 7 Pet, 8 Beckon.
-- itemId: the seeds, net or feed the mode uses, nil for the others.
local function UseIslandMode(modeId, itemId)
    if Duty.IslandSanctuary.GetMode() == modeId and not itemId then
        return true, "Already"
    end
    return Duty.IslandSanctuary.SetMode(modeId, itemId)
end
```

### Check whether a duty can be entered

Whether the current job meets Sastasha's requirements, how it can be entered, and today's roulette bonus, the role in need and the penalty.

Read-only; needs a character in game. Uses `Duty.GetDutyAvailability`, `Api.Duty.InstanceContent.IsRouletteIncomplete`, `Api.Duty.InstanceContent.GetRouletteRoleInNeed`, `Api.Duty.InstanceContent.GetPenaltyRemainingInMinutes`, `Api.Duty.InstanceContent.IsLimitedTimeBonusActive`, `Api.Duty.InstanceContent.GetRankedCrystallineConflictHostingDataCenterId`, `Api.Duty.InstanceContent.GetSpectatorId`.

```lua
local SASTASHA = 4 -- ContentFinderCondition row 4: a stable ID
local available, status, details = Duty.GetDutyAvailability(SASTASHA)
log(string.format("Sastasha: %s (%s), level %s of %d, Duty Support %s, Duty Finder %s", status, tostring(available),
    tostring(details and details.ClassJobLevel), details and details.RequiredLevel or 0,
    tostring(details and details.IsDutySupport), tostring(details and details.IsInDutyFinder)))
local LEVELING_ROULETTE = 1 -- ContentRoulette row 1
local content = Duty.InstanceContent
log(string.format("Leveling bonus open %s, role in need %s, penalty %s min, limited bonus %s, ranked host %s, spectator 1 %s",
    tostring(content.IsRouletteIncomplete(LEVELING_ROULETTE)), tostring(content.GetRouletteRoleInNeed(LEVELING_ROULETTE)), tostring(content.GetPenaltyRemainingInMinutes(0)),
    tostring(content.IsLimitedTimeBonusActive()), tostring(content.GetRankedCrystallineConflictHostingDataCenterId()),
    tostring(content.GetSpectatorId(1))))
```

### Collect from the island's caretaker and granaries

Collects the crops, leavings and expedition materials that wait, one per call, and entrusts what has no caretaker.

Changes game state. Uses `Api.Duty.IslandSanctuary.GetPlots`, `Api.Duty.IslandSanctuary.GetAnimals`, `Api.Duty.IslandSanctuary.GetExpeditions`, `Api.Duty.IslandSanctuary.CollectCrops`, `Api.Duty.IslandSanctuary.CollectLeavings`, `Api.Duty.IslandSanctuary.CollectGranary`, `Api.Duty.IslandSanctuary.EntrustPlot`, `Api.Duty.IslandSanctuary.EntrustAnimal`, `Api.Duty.IslandSanctuary.DismissPlotCare`, `Api.Duty.IslandSanctuary.DismissAnimalCare`, `Api.Duty.IslandSanctuary.SendExpedition`.

```lua
-- One command per call: call it about once a second until it returns nil.
local function CollectNext()
    local sanctuary = Duty.IslandSanctuary
    for plot, entry in ipairs(sanctuary.GetPlots() or {}) do
        if entry.CaretakerYield > 0 then
            return "crops", sanctuary.CollectCrops(plot, false)
        end
    end
    for _, animal in ipairs(sanctuary.GetAnimals() or {}) do
        if animal.CareLeavings[1].Count + animal.CareLeavings[2].Count > 0 then
            return "leavings", sanctuary.CollectLeavings(animal.EntityId)
        end
    end
    for granary, expedition in ipairs(sanctuary.GetExpeditions() or {}) do
        if #expedition.Items > 0 then
            return "granary", sanctuary.CollectGranary(granary)
        end
    end
    return nil
end

-- seedItemId: island seeds in the isleventory. The caretaker costs cowries every day.
local function EntrustNextPlot(seedItemId)
    for plot, entry in ipairs(Duty.IslandSanctuary.GetPlots() or {}) do
        if entry.SeedId == 0 and not entry.IsEntrusted then
            return Duty.IslandSanctuary.EntrustPlot(plot, seedItemId)
        end
    end
    return false, "NoFreePlot"
end

local function EntrustNextAnimal()
    for _, animal in ipairs(Duty.IslandSanctuary.GetAnimals() or {}) do
        if not animal.IsEntrusted then
            return Duty.IslandSanctuary.EntrustAnimal(animal.EntityId, 37612) -- Island Sweetfeed
        end
    end
    return false, "NoAnimal"
end

local function StopCare(plot, entityId)
    return Duty.IslandSanctuary.DismissPlotCare(plot), Duty.IslandSanctuary.DismissAnimalCare(entityId)
end

-- areaId: an MJIStockyardManagementArea row, from 0; days: 1 to 7, paid in cowries.
local function SendGranary(granary, areaId, days)
    return Duty.IslandSanctuary.SendExpedition(granary, areaId, days)
end
```

### Craft the island's next tool

Crafts the first tool of the crafting log you do not own and have the materials for, or tells what is missing.

Changes game state. Uses `Api.Duty.IslandSanctuary.GetRecipes`, `Api.Duty.IslandSanctuary.Craft`.

```lua
local function CraftNextTool()
    for _, recipe in ipairs(Duty.IslandSanctuary.GetRecipes() or {}) do
        if recipe.IsTool and not recipe.IsOwned then
            if recipe.MaxCrafts > 0 then
                return Duty.IslandSanctuary.Craft(recipe.RecipeId)
            end
            for _, material in ipairs(recipe.Materials) do
                if material.Count < material.Amount then
                    return false, "NeedsMaterial", material.ItemId, material.Amount - material.Count
                end
            end
        end
    end
    return false, "NothingToCraft"
end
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

### Follow a PvP match

One function: the score of your team against the best other team, and where to go in Crystalline Conflict or Frontline.

Changes game state. Uses `Api.Duty.PvP:GetMatch`, `Entities.GetPlayer`.

```lua
-- Returns a text and the position to go to; nil outside a running match.
local function MatchGoal()
    local match = Duty.PvP:GetMatch()
    if not match or match.State ~= "Running" or not match.Team then
        return nil
    end
    local function points(team)
        return team.Progress or team.Score or (team.Core and team.Core.Health) or 0
    end
    local own, best = points(match.Teams[match.Team]), 0
    for index, team in ipairs(match.Teams) do
        if index ~= match.Team then
            best = math.max(best, points(team))
        end
    end

    local goal = match.Crystal and match.Crystal.Position
    if match.Objectives then
        local px, _, pz = Entities.GetPlayer():GetPosition()
        local nearest
        for _, objective in ipairs(match.Objectives) do
            local distance = math.sqrt((objective.Position.x - px) ^ 2 + (objective.Position.z - pz) ^ 2)
            if not nearest or distance < nearest then
                nearest, goal = distance, objective.Position
            end
        end
    end
    return string.format("%s: %.1f against %.1f", match.Kind, own, best), goal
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

### Mix and use Eureka logos actions

Two functions: one uses the held logos actions with a given action, the other mixes three mnemes step by step at an open Logos Manipulator.

Changes game state. Uses `Api.Duty.Eureka:GetLogos`, `Api.Duty.Eureka:UseLogosActions`, `Duty.AddLogosMneme`, `Duty.MixLogosMnemes`, `Duty.StoreLogosActions`, `Duty.ContinueLogosMixing`.

```lua
-- magiaActionId: a EurekaMagiaAction row; its Action column is the action it gives.
local function UseLogosAction(magiaActionId)
    local logos = Duty.Eureka:GetLogos()
    for slot, held in ipairs(logos and logos.Slots or {}) do
        if held.First == magiaActionId or held.Second == magiaActionId then
            return Duty.Eureka:UseLogosActions(slot)
        end
    end
    return false, "not held"
end

-- mnemes: three EurekaMagiciteItem rows. Call it every half second until it returns true.
local mixed = false
local function MixStep(mnemes)
    local logos = Duty.Eureka:GetLogos()
    local mixer = logos and logos.Mixer
    if not mixer then
        return false, "open the Logos Manipulator first"
    end
    if mixer.State == 14 then -- mixed, and a slot is free
        mixed = Duty.StoreLogosActions()
        return false, "storing"
    elseif mixer.State == 8 then -- mixed, but nothing to store
        mixed = Duty.ContinueLogosMixing()
        return false, "nothing to store"
    elseif mixer.State ~= 4 then -- 13: no free slot, the player has to choose
        return false, mixer.State == 13 and "no free slot" or "waiting"
    elseif mixed then
        mixed = false
        return true
    end
    local count = #mixer.Arrays[1]
    if count == #mnemes then
        return false, select(2, Duty.MixLogosMnemes())
    end
    return false, select(2, Duty.AddLogosMneme(mnemes[count + 1]))
end
```

### Plan the island's workshops

Reads a cycle's agenda, adds or removes a craft and sets the rest cycles.

Changes game state. Uses `Api.Duty.IslandSanctuary.RequestSchedule`, `Api.Duty.IslandSanctuary.GetSchedule`, `Api.Duty.IslandSanctuary.ScheduleCraft`, `Api.Duty.IslandSanctuary.CancelCraft`, `Api.Duty.IslandSanctuary.SetRestCycles`.

```lua
-- cycle: 0 to 6 this season, 7 to 13 the next. Wait a moment before ReadCycle.
local function AskCycle(cycle)
    return Duty.IslandSanctuary.RequestSchedule(cycle)
end

local function ReadCycle()
    local lines = {}
    for _, craft in ipairs(Duty.IslandSanctuary.GetSchedule() or {}) do
        lines[#lines + 1] = string.format("Workshop %d, hour %d: item %s", craft.Workshop, craft.Hour, tostring(craft.ItemId))
    end
    return lines
end

-- hour: 0 to 23, the first of a cycle is 17; craftObjectId: an MJICraftworksObject row.
local function SetCraft(workshop, cycle, hour, craftObjectId, wanted)
    local sanctuary = Duty.IslandSanctuary
    if wanted then
        return sanctuary.ScheduleCraft(workshop, cycle, hour, craftObjectId)
    end
    return sanctuary.CancelCraft(workshop, cycle, hour, craftObjectId)
end

-- Rest on the first and the last cycle of both seasons.
local function RestAtTheEnds()
    return Duty.IslandSanctuary.SetRestCycles(0, 6, 7, 13)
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

### Read the Island Sanctuary

Rank and vision, open favors, the products in short supply, and what is unlocked.

Changes game state. Uses `Api.Duty.IslandSanctuary.GetState`, `Api.Duty.IslandSanctuary.GetMode`, `Api.Duty.IslandSanctuary.IsItemUnlocked`, `Api.Duty.IslandSanctuary.IsRecipeUnlocked`, `Api.Duty.IslandSanctuary.IsFunctionUnlocked`, `Api.Duty.IslandSanctuary.RequestDemand`, `Api.Duty.IslandSanctuary.RequestFavors`.

```lua
-- Ask first; the answers arrive a moment later and fill the state.
Duty.IslandSanctuary.RequestDemand()
Duty.IslandSanctuary.RequestFavors()

local function IslandReport()
    local sanctuary = Duty.IslandSanctuary
    local island = sanctuary.GetState()
    if not island then
        return nil -- away from the island
    end
    local lines = { string.format("Rank %d, %d/%d experience, %s", island.Rank, island.Experience, island.NeededExperience, tostring(island.Vision)) }
    for _, favor in ipairs(island.Favors or {}) do
        if favor.Delivered < favor.Needed then
            lines[#lines + 1] = string.format("Favor: item %d, %d/%d", favor.ItemId, favor.Delivered, favor.Needed)
        end
    end
    for _, product in ipairs(island.Products or {}) do
        if product.Supply == "Insufficient" or product.Supply == "Nonexistent" then
            lines[#lines + 1] = string.format("Short supply: item %d, demand %s", product.ItemId, tostring(product.DemandShift))
        end
    end
    local _, _, mode = sanctuary.GetMode()
    lines[#lines + 1] = string.format("Mode %s; first item %s, first recipe %s, first function %s", tostring(mode),
        tostring(sanctuary.IsItemUnlocked(0)), tostring(sanctuary.IsRecipeUnlocked(0)), tostring(sanctuary.IsFunctionUnlocked(1)))
    return lines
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
- `Api.Duty.Eureka:GetLogos()`: Mnemes, held logos actions and the open Logos Manipulator as a new table. See recipe "Mix and use Eureka logos actions".
- `Api.Duty.Eureka:UseLogosActions(slot)`: Uses held logos actions, as their list does: they become the duty actions and leave the slot. See recipe "Mix and use Eureka logos actions".
- `Api.Duty.Bozja:GetHolster()`: The lost actions in the holster as a new table, one entry per carried copy. See recipe "Read Eureka and Bozja progress and use a lost action".
- `Api.Duty.Bozja:UseHolsterAction(actionId, slot)`: Uses a lost action from the holster, as its window does: an action goes into the duty action slot, an item is used at once. See recipe "Read Eureka and Bozja progress and use a lost action".
- `Api.Duty.PvP:GetMatch()`: State, score and objectives of the current match as a new table. See recipe "Follow a PvP match".
- `Api.Duty.DynamicEvents:GetEvent(index)`: One event slot; nothing for an empty slot. See recipe "List critical engagements and support jobs".
- `Api.Duty.InstanceContent.GetPenaltyRemainingInMinutes(index)`: Penalty 0 or 1. See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.IsRouletteIncomplete(contentRouletteId)`: Roulette bonus still available today. See recipe "Check whether a duty can be entered".
- `Api.Duty.InstanceContent.GetRouletteRoleInNeed(contentRouletteId)`: The role the roulette gives the "Adventurer in Need" reward for now. See recipe "Check whether a duty can be entered".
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
- `Duty.AddLogosMneme(mnemeId)`: Puts a mneme into Eureka's Logos Manipulator: into the chosen array, or the other one when that is full. See recipe "Mix and use Eureka logos actions".
- `Duty.MixLogosMnemes()`: Mixes the mnemes in the Logos Manipulator. See recipe "Mix and use Eureka logos actions".
- `Duty.StoreLogosActions()`: Keeps the mixed logos actions: in a free slot (Mixer.State 14), or in the one Duty.ReplaceLogosActions chooses next (13). See recipe "Mix and use Eureka logos actions".
- `Duty.ContinueLogosMixing()`: Empties the Logos Manipulator for the next mix after one that left nothing to store (Mixer.State 8). See recipe "Mix and use Eureka logos actions".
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
- `Api.Duty.IslandSanctuary.GetState()`: See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.GetMode()`: The mode of the island's action bar. See recipe "Change the island's mode".
- `Api.Duty.IslandSanctuary.SetMode(modeId, itemId)`: Changes the mode, as the mode button does; the game follows with its next update. See recipe "Change the island's mode".
- `Api.Duty.IslandSanctuary.GetPlots()`: The plots of the cropland, by plot number. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.GetAnimals()`: The animals in the pasture. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.GetExpeditions()`: The two granaries' expeditions, by granary number. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.GetSchedule()`: The workshops' crafts of the cycle the server sent last. See recipe "Plan the island's workshops".
- `Api.Duty.IslandSanctuary.IsItemUnlocked(pouchItemId)`: Whether the isleventory shows an item. See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.IsRecipeUnlocked(recipeId)`: Whether the island's crafting log shows a recipe. See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.GetRecipes()`: Recipes the island's crafting log shows, with the materials at hand. See recipe "Craft the island's next tool".
- `Api.Duty.IslandSanctuary.Craft(recipeId, count)`: Crafts a recipe of the island's crafting log, as its button does; no window has to be open. See recipe "Craft the island's next tool".
- `Api.Duty.IslandSanctuary.IsFunctionUnlocked(functionId)`: Whether the visions and the rank reached a function of the island. See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.RequestDemand()`: Asks the server for supply and demand (State.Products), at most once per second. See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.RequestFavors()`: Asks the server for the favors (State.Favors), at most once per second. See recipe "Read the Island Sanctuary".
- `Api.Duty.IslandSanctuary.RequestSchedule(cycle)`: Asks the server for the workshops' crafts of a cycle (GetSchedule). See recipe "Plan the island's workshops".
- `Api.Duty.IslandSanctuary.EntrustPlot(plot, seedItemId)`: Entrusts a plot to the caretaker with the seeds to sow; it costs cowries every day. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.DismissPlotCare(plot)`: Ends the caretaker's work on a plot. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.CollectCrops(plot, dismissCare)`: Collects the crops the caretaker gathered on a plot. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.EntrustAnimal(entityId, feedItemId)`: Entrusts an animal to the caretaker with the feed to give it; it costs cowries every day. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.DismissAnimalCare(entityId)`: Ends the caretaker's work on an animal. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.CollectLeavings(entityId)`: Collects the leavings the caretaker gathered from an animal. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.CollectGranary(granary)`: Collects what a granary's expedition brought. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.SendExpedition(granary, areaId, days)`: Sends a granary's expedition; it costs cowries per day. See recipe "Collect from the island's caretaker and granaries".
- `Api.Duty.IslandSanctuary.ScheduleCraft(workshop, cycle, hour, craftObjectId)`: Puts a craft on a workshop's agenda. See recipe "Plan the island's workshops".
- `Api.Duty.IslandSanctuary.CancelCraft(workshop, cycle, hour, craftObjectId)`: Takes a craft off a workshop's agenda. See recipe "Plan the island's workshops".
- `Api.Duty.IslandSanctuary.SetRestCycles(first, second, nextFirst, nextSecond)`: Sets the workshops' rest cycles of this season and the next, each pair in any order. See recipe "Plan the island's workshops".
- `Api.Duty.IslandSanctuary.SelectBuilding(position, index)`: Selects a facility or landmark in the construction window (MJIBuilding), which a building site opens. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.ConfirmBuilding(index)`: Presses the construction window's button for the selected facility or landmark. See recipe "Build on the island and export materials".
