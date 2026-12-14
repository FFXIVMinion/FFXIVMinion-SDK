# GameGUI (part 1 of 2)

GameGUI reads and operates the game's own windows: find a window and its texts, answer menus,
questions and number prompts, and run the named actions of retainers, the company workshop, Grand
Company supply and seals, collectables, leves and the Gold Saucer. Each action answers submitted
and a status at once; the game reacts on a later update, so read the window again there. Values
the game itself sends are recorded with `GameGUI.Monitor`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Accept, hand in and complete quests

Functions for the quest offer, the item request and the reward window.

Changes game state. Uses `GameGUI.AcceptQuest`, `GameGUI.DeclineQuest`, `Api.Agent.NpcTrade.StageRequestedItems`, `GameGUI.HandOverRequest`, `GameGUI.CancelRequest`, `GameGUI.GetQuestRewardChoices`, `GameGUI.CompleteQuest`.

```lua
local function AnswerOffer(questId, accept)
    if accept then
        return GameGUI.AcceptQuest(questId) -- refused for another quest's ID
    end
    return GameGUI.DeclineQuest()
end

local function HandIn()
    local staged, status = Agent.NpcTrade.StageRequestedItems({ preferHq = false })
    if status ~= "Submitted" then
        GameGUI.CancelRequest()
        return false, status -- Missing names the item in its third value
    end
    return GameGUI.HandOverRequest()
end

-- preferredItemId: the reward to take when there is a choice; else the first.
local function Complete(preferredItemId)
    local choices = GameGUI.GetQuestRewardChoices() or {}
    for _, itemId in ipairs(choices) do
        if itemId == preferredItemId then
            return GameGUI.CompleteQuest(itemId)
        end
    end
    return GameGUI.CompleteQuest()
end
```

### Add an entry to the item menu

An entry in the right-click menu of bag stacks that reports the stack it was chosen on.

Changes game state. Uses `GameGUI.AddItemMenuEntry`, `Event.On`, `Inventory.GetSlot`, `GameGUI.RemoveItemMenuEntry`.

```lua
local entryId, handle = nil, nil

-- Call from OnLoad; the entry is removed when the addon unloads.
local function AddEntry()
    entryId = GameGUI.AddItemMenuEntry("Show item ID")
    handle = Event.On(Event.GameGUI.ItemMenuSelected, function(chosenId, containerType, slot)
        if chosenId == entryId then
            local stack = Inventory.GetSlot(containerType, slot) -- it may have moved since
            log("Item " .. tostring(stack and stack.ItemId))
        end
    end)
end

local function RemoveEntry()
    if entryId then
        GameGUI.RemoveItemMenuEntry(entryId)
        Event.Off(handle)
        entryId, handle = nil, nil
    end
end
```

### Answer menus, talk and prompts

A step function that answers whatever common prompt is open: talk, a menu by text, numbers, text input, points, skip questions and notices.

Changes game state. Uses `GameGUI.IsWindowVisible`, `GameGUI.AdvanceTalk`, `GameGUI.ChooseMenuOption`, `GameGUI.SelectMenuOption`, `GameGUI.SelectIconMenuOption`, `GameGUI.SelectCutsceneOption`, `GameGUI.EnterNumber`, `GameGUI.CancelNumber`, `GameGUI.SubmitInputString`, `GameGUI.GetPointCount`, `GameGUI.ChoosePoint`, `GameGUI.AnswerSkipCutscene`, `GameGUI.ConfirmOk`, `GameGUI.ConfirmDialogue`, `GameGUI.ClickWindowText`.

```lua
-- answers: { menu = { "Yes, please.", ... }, number = 5, text = "Boco", point = 1 }.
-- Call once per update; returns the window it answered, or nil when none was open.
local function AnswerStep(answers)
    if GameGUI.IsWindowVisible("Talk") then
        GameGUI.AdvanceTalk()
        return "Talk"
    end
    for _, name in ipairs({ "SelectString", "SelectIconString", "CutSceneSelectString" }) do
        if GameGUI.IsWindowVisible(name) then
            local submitted = answers.menu and GameGUI.ChooseMenuOption(answers.menu)
            if not submitted and answers.position then -- by position instead of text
                if name == "SelectString" then
                    GameGUI.SelectMenuOption(answers.position)
                elseif name == "SelectIconString" then
                    GameGUI.SelectIconMenuOption(answers.position)
                else
                    GameGUI.SelectCutsceneOption(answers.position)
                end
            end
            return name
        end
    end
    if GameGUI.IsWindowVisible("InputNumeric") then
        if answers.number then
            GameGUI.EnterNumber(answers.number)
        else
            GameGUI.CancelNumber()
        end
        return "InputNumeric"
    end
    if GameGUI.IsWindowVisible("InputString") and answers.text then
        GameGUI.SubmitInputString(answers.text)
        return "InputString"
    end
    if (GameGUI.GetPointCount() or 0) > 0 then
        GameGUI.ChoosePoint(answers.point or 1)
        return "PointMenu"
    end
    if GameGUI.AnswerSkipCutscene(true) then
        return "Skip"
    end
    if GameGUI.ConfirmOk() or GameGUI.ConfirmDialogue() then
        return "Notice"
    end
    if answers.click then -- a window without actions: click its text as the player would
        GameGUI.ClickWindowText(answers.click.window, answers.click.text)
        return answers.click.window
    end
    return nil
end
```

### Close windows by name

A function that closes any of the windows GameGUI has a close action for.

Changes game state. Uses `GameGUI.CloseShop`, `GameGUI.CloseWardList`, `GameGUI.CloseHowToNotice`, `GameGUI.CloseContentsTutorial`, `GameGUI.CloseEventTutorial`, `GameGUI.CloseCraftingLog`, `GameGUI.CloseMarketBoard`, `GameGUI.CloseHowTo`, `GameGUI.CloseQuickSynthesis`, `GameGUI.CloseItemSearchResult`, `GameGUI.CloseSaddlebags`, `GameGUI.CloseJournalDetail`.

```lua
local closers = {
    shop = function() return GameGUI.CloseShop() end,
    wardList = function() return GameGUI.CloseWardList() end,
    howToNotice = function() return GameGUI.CloseHowToNotice() end,
    contentsTutorial = function() return GameGUI.CloseContentsTutorial() end,
    eventTutorial = function() return GameGUI.CloseEventTutorial() end,
    craftingLog = function() return GameGUI.CloseCraftingLog() end,
    marketBoard = function() return GameGUI.CloseMarketBoard() end,
    howTo = function() return GameGUI.CloseHowTo() end,
    quickSynthesis = function() return GameGUI.CloseQuickSynthesis() end,
    itemSearch = function() return GameGUI.CloseItemSearchResult() end,
    saddlebags = function() return GameGUI.CloseSaddlebags() end,
    journalDetail = function() return GameGUI.CloseJournalDetail() end,
}

local function CloseWindow(kind)
    local close = closers[kind]
    if not close then
        return false, "unknown window"
    end
    return close() -- Unavailable when it is not open
end
```

### Deliver supplies and exchange seals

Step functions for Grand Company supply missions, the promotion window and the seal exchange.

Changes game state. Uses `GameGUI.GetSupplyMissions`, `GameGUI.SelectSupplyTab`, `GameGUI.SelectSupplyMission`, `Api.Agent.NpcTrade.StageRequestedItems`, `GameGUI.HandOverRequest`, `GameGUI.DeliverSupply`, `GameGUI.CloseSupplyList`, `GameGUI.ConfirmPromotion`, `GameGUI.GetCompanyExchange`, `GameGUI.SelectExchangeTier`, `GameGUI.SelectExchangeCategory`, `GameGUI.ExchangeCompanyItem`, `GameGUI.CloseCompanyExchange`.

```lua
-- tab: 0 Supply, 1 Provisioning. One step per update; returns false when nothing is left.
local function SupplyStep(tab)
    if GameGUI.IsWindowVisible("GrandCompanySupplyReward") then
        return GameGUI.DeliverSupply()
    end
    if GameGUI.IsWindowVisible("Request") then
        Agent.NpcTrade.StageRequestedItems()
        return GameGUI.HandOverRequest()
    end
    local list = GameGUI.GetSupplyMissions()
    if not list then
        return false, "supply list closed"
    end
    if list.Tab ~= tab then
        return GameGUI.SelectSupplyTab(tab)
    end
    for _, mission in ipairs(list.Rows) do
        if Inventory.GetItemCount(mission.ItemId) >= mission.Count then
            return GameGUI.SelectSupplyMission(mission.Row)
        end
    end
    GameGUI.CloseSupplyList()
    return false
end

local function Promote()
    return GameGUI.ConfirmPromotion()
end

-- tier 1 to 3, category 1 to 4 (Api.Shop.GrandCompanyOffer); the game asks to confirm.
local function ExchangeStep(tier, category, itemId, quantity)
    local exchange = GameGUI.GetCompanyExchange()
    if not exchange then
        return false, "exchange closed"
    end
    GameGUI.SelectExchangeTier(tier)
    GameGUI.SelectExchangeCategory(category)
    for _, offer in ipairs(exchange.Rows) do
        if offer.ItemId == itemId and offer.Available and exchange.Seals >= offer.Seals * quantity then
            return GameGUI.ExchangeCompanyItem(offer.Row, quantity)
        end
    end
    GameGUI.CloseCompanyExchange()
    return false, "not offered or too few seals"
end
```

### Find a window and read its texts

The loaded and visible windows, the parameter bar's position, size, first value, nodes and texts.

Read-only; needs a character in game. Uses `GameGUI.GetWindows`, `GameGUI.GetWindow`, `GameGUI.IsWindowVisible`, `Api.GameWindow:GetPos`, `Api.GameWindow:GetSize`, `Api.GameWindow:GetValue`, `GameGUI.GetWindowNodes`, `GameGUI.GetWindowTexts`, `GameGUI.FindWindowText`, `GameGUI.NormalizeText`.

```lua
local loaded, visible = 0, 0
for window in GameGUI.GetWindows() do
    loaded = loaded + 1
    if window.IsVisible then
        visible = visible + 1
    end
end
local NAME = "_ParameterWidget" -- the HP and MP bars
local window = GameGUI.GetWindow(NAME)
local x, y = window:GetPos()
local width, height = window:GetSize()
local nodes = GameGUI.GetWindowNodes(NAME)
local texts = GameGUI.GetWindowTexts(NAME) or {}
local found = texts[1] and GameGUI.FindWindowText(NAME, texts[1].Text)
log(string.format("Windows: %d loaded, %d visible; %s visible %s at %s, %s size %s x %s, value 1 %s, %d nodes, %d texts%s; %q",
    loaded, visible, NAME, tostring(GameGUI.IsWindowVisible(NAME)), tostring(x), tostring(y), tostring(width),
    tostring(height), tostring(window:GetValue(1)), nodes and #nodes or 0, #texts,
    found and string.format(" (first \"%s\" at %.0f, %.0f)", found.Text, found.X, found.Y) or "",
    GameGUI.NormalizeText("Hello, World!")))
```

### Hand in at the Firmament

Step functions for the crafters' Firmament appraiser and the gatherers' inspection window.

Changes game state. Uses `GameGUI.GetFirmamentSupply`, `GameGUI.SelectFirmamentSupplyTab`, `GameGUI.SelectFirmamentSupplyItem`, `GameGUI.CloseFirmamentSupply`, `GameGUI.SelectGathererInspectionTab`, `GameGUI.FillGathererInspection`, `GameGUI.RequestGathererInspection`, `GameGUI.CloseGathererInspection`.

```lua
-- tab 1 Carpenter to 8 Culinarian; the Request window follows for a carried piece.
local function FirmamentStep(tab, itemId)
    local supply = GameGUI.GetFirmamentSupply()
    if not supply then
        return false, "appraiser closed"
    end
    if supply.Tab ~= tab then
        return GameGUI.SelectFirmamentSupplyTab(tab)
    end
    for _, row in ipairs(supply.Rows) do
        if not row.IsHeader and row.ItemId == itemId then
            return GameGUI.SelectFirmamentSupplyItem(row.Index)
        end
    end
    GameGUI.CloseFirmamentSupply()
    return false, "not on this tab"
end

-- tab 1 Miner, 2 Botanist, 3 Fisher: fill the five slots, then hand them in.
local function InspectionStep(tab, filled)
    GameGUI.SelectGathererInspectionTab(tab)
    if not filled then
        return GameGUI.FillGathererInspection()
    end
    GameGUI.RequestGathererInspection() -- above the scrip cap the game asks first
    return GameGUI.CloseGathererInspection()
end
```

### Move gil and run ventures

Functions for a retainer's gil window, its venture report and the venture window, and closing its inventory.

Changes game state. Uses `GameGUI.SwitchRetainerGilMode`, `GameGUI.SetRetainerGil`, `GameGUI.ConfirmRetainerGil`, `GameGUI.CollectVenture`, `GameGUI.ReassignVenture`, `GameGUI.AssignVenture`, `GameGUI.DeclineVenture`, `GameGUI.CloseRetainerInventory`.

```lua
-- The gil window opens in withdraw mode; entrust switches it first (the amount resets to 0).
local function MoveGil(amount, entrust)
    if entrust then
        GameGUI.SwitchRetainerGilMode()
    end
    GameGUI.SetRetainerGil(amount)
    return GameGUI.ConfirmRetainerGil()
end

-- With a finished venture's report open: take the rewards and send it out again.
local function RedoVenture(again)
    if GameGUI.IsWindowVisible("RetainerTaskAsk") then
        if again then
            return GameGUI.AssignVenture() -- spends venture tokens
        end
        return GameGUI.DeclineVenture()
    end
    if again then
        return GameGUI.ReassignVenture()
    end
    return GameGUI.CollectVenture()
end

local function CloseInventory()
    return GameGUI.CloseRetainerInventory()
end
```

### Play the Mini and Jumbo Cactpot

A Mini Cactpot step that uncovers spots and picks the line with the highest known sum, and a Jumbo Cactpot ticket purchase.

Changes game state. Uses `GameGUI.GetMiniCactpot`, `GameGUI.RevealMiniCactpotSpot`, `GameGUI.ChooseMiniCactpotLine`, `GameGUI.CloseMiniCactpot`, `GameGUI.BuyJumboCactpotTicket`, `GameGUI.CloseJumboCactpotResults`.

```lua
-- Lines in the ticket's arrow order (see GameGUI.ChooseMiniCactpotLine).
local LINES = { { 1, 5, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 3, 5, 7 }, { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 } }

local function MiniCactpotStep()
    local numbers, phase = GameGUI.GetMiniCactpot()
    if not numbers then
        return false, "no ticket"
    end
    if phase == "paid" then
        return GameGUI.CloseMiniCactpot()
    end
    if phase == "uncover" then
        for _, spot in ipairs({ 5, 1, 3, 7, 9 }) do -- centre and corners first
            if numbers[spot] == 0 then
                return GameGUI.RevealMiniCactpotSpot(spot)
            end
        end
    end
    local best, bestSum = 1, -1
    for line, spots in ipairs(LINES) do
        local first, second, third = spots[1], spots[2], spots[3]
        local sum = numbers[first] + numbers[second] + numbers[third]
        if sum > bestSum then
            best, bestSum = line, sum
        end
    end
    return GameGUI.ChooseMiniCactpotLine(best)
end

local function BuyJumboTicket(number) -- 0 to 9999; answer the price question with AnswerYesNo
    return GameGUI.BuyJumboCactpotTicket(number)
end

local function CloseJumboResults()
    return GameGUI.CloseJumboCactpotResults()
end
```

### Read the command and action catalogs

The named raw commands with their notes, the GameGUI actions of this region, and what the monitor records.

Read-only. Uses `GameGUI.GetCommandNames`, `GameGUI.GetActions`, `GameGUI.Monitor.IsMonitoringCommands`, `GameGUI.Monitor.IsMonitoringCallbacks`, `GameGUI.Monitor.GetCallbackWindows`, `GameGUI.Monitor.GetCallbackHistory`.

```lua
local names = GameGUI.GetCommandNames()
local first = names[1]
local info = GameGUI.CommandInfo[first]
local actions = GameGUI.GetActions()
local windows = GameGUI.Monitor.GetCallbackWindows()
log(string.format("Commands: %d names (first %s = %d: %s); %d GameGUI actions (first %s on %s); monitor commands %s, "
    .. "callbacks %s for %s, %d recorded", #names, first, GameGUI.CommandId[first], info and info.Description or "-", #actions,
    actions[1] and actions[1].Name or "-", actions[1] and actions[1].Window or "-",
    tostring(GameGUI.Monitor.IsMonitoringCommands()), tostring(GameGUI.Monitor.IsMonitoringCallbacks()),
    #windows > 0 and table.concat(windows, ", ") or "all windows", #GameGUI.Monitor.GetCallbackHistory()))
```

### Read the prompts on screen

The error line, an open menu, skip and dialogue prompts, a number range, quest rewards, points, the shown leve, a Mini Cactpot ticket and a workshop question; nil where none is open.

Read-only; needs a character in game. Uses `GameGUI.GetErrorText`, `GameGUI.GetMenuOptions`, `GameGUI.IsSkipCutscenePrompt`, `GameGUI.GetDialogueError`, `GameGUI.GetNumberRange`, `GameGUI.GetQuestRewardChoices`, `GameGUI.GetPointCount`, `GameGUI.GetShownLeve`, `GameGUI.GetMiniCactpot`, `GameGUI.GetWorkshopQuestion`.

```lua
local menu, options = GameGUI.GetMenuOptions()
local code, message = GameGUI.GetDialogueError()
local minimum, maximum = GameGUI.GetNumberRange()
local rewards = GameGUI.GetQuestRewardChoices()
local numbers, phase = GameGUI.GetMiniCactpot()
log(string.format("Prompts: error %s; menu %s (%s); skip %s; dialogue %s %s; number %s to %s; rewards %s; points %s; "
    .. "leve %s; cactpot %s %s; workshop %s", tostring(GameGUI.GetErrorText()), tostring(menu),
    options and table.concat(options, " | ") or "-", tostring(GameGUI.IsSkipCutscenePrompt()), tostring(code),
    tostring(message), tostring(minimum), tostring(maximum), rewards and #rewards or "-", tostring(GameGUI.GetPointCount()),
    tostring(GameGUI.GetShownLeve()), numbers and table.concat(numbers, ",") or "-", tostring(phase),
    tostring(GameGUI.GetWorkshopQuestion())))
```

### Record a window's callbacks and replay one

Functions that record what a window sends while the player clicks, and send the last recorded values again.

Changes game state. Uses `GameGUI.Monitor.SetCallbacks`, `GameGUI.Monitor.SetCommands`, `GameGUI.Monitor.ClearCallbackHistory`, `GameGUI.Monitor.GetCallbackHistory`, `GameGUI.GetWindow`, `Api.GameWindow:FireCallback`, `Api.GameWindow:ReceiveEvent`.

```lua
-- Start, let the player click in the window, then stop and replay.
local function StartRecording(windowName)
    GameGUI.Monitor.ClearCallbackHistory()
    GameGUI.Monitor.SetCommands(true) -- raw commands go to the console too
    GameGUI.Monitor.SetCallbacks(true, windowName)
end

local function StopRecording()
    GameGUI.Monitor.SetCallbacks(false)
    GameGUI.Monitor.SetCommands(false)
end

local function ReplayLast(windowName)
    local history = GameGUI.Monitor.GetCallbackHistory()
    local last = history[#history]
    local window = GameGUI.GetWindow(windowName)
    if not (last and last.IsReplayable and window and window.IsReady) then
        return false, "nothing to replay"
    end
    return window:FireCallback(last.Values, last.Close)
end

-- A button that sends no callback (Dialogue's OK): a click event (AtkEventType 25).
local function ClickButton(windowName, eventParam)
    local window = GameGUI.GetWindow(windowName)
    return window ~= nil and window:ReceiveEvent(25, eventParam)
end
```

### Repair parts and spend company credits

Functions that repair broken parts in the parts window and buy the credit shop's first item.

Changes game state. Uses `GameGUI.GetWorkshopParts`, `GameGUI.RepairWorkshopPart`, `GameGUI.GetWorkshopQuestion`, `GameGUI.AnswerYesNo`, `GameGUI.CloseWorkshopParts`, `GameGUI.GetCompanyCreditShop`, `GameGUI.BuyCompanyCreditItem`, `GameGUI.CloseCompanyCreditShop`.

```lua
-- Parts window in repair mode; one step per update.
local function RepairStep()
    if GameGUI.GetWorkshopQuestion() == "repair" then
        return GameGUI.AnswerYesNo(true)
    end
    local window = GameGUI.GetWorkshopParts()
    if not window then
        return false, "parts window closed"
    end
    for position, part in ipairs(window.Parts) do
        if part.Condition == 0 then
            return GameGUI.RepairWorkshopPart(position)
        end
    end
    return GameGUI.CloseWorkshopParts()
end

local function BuyFirstCreditItemStep(quantity)
    if GameGUI.GetWorkshopQuestion() == "buyCredit" then
        return GameGUI.AnswerYesNo(true)
    end
    local shop = GameGUI.GetCompanyCreditShop()
    if not shop or (shop.Credits or 0) < (shop.Cost or 0) * quantity then
        GameGUI.CloseCompanyCreditShop()
        return false, "not enough credits"
    end
    return GameGUI.BuyCompanyCreditItem(1, quantity)
end
```

### Reprice a retainer's market listings

Step functions that summon a retainer, open a listing's price window, compare prices and set a new price.

Changes game state. Uses `GameGUI.SelectRetainer`, `GameGUI.GetRetainerListings`, `GameGUI.OpenRetainerListingMenu`, `GameGUI.ChooseAdjustPrice`, `GameGUI.GetRetainerSell`, `GameGUI.CompareRetainerPrices`, `Market.GetItemSearch`, `Api.MarketItemSearch:GetListing`, `GameGUI.CloseItemSearchResult`, `GameGUI.SetRetainerSellPrice`, `GameGUI.ConfirmRetainerSell`, `GameGUI.CloseRetainerSellList`, `GameGUI.CloseRetainerList`.

```lua
-- At a summoning bell with the retainer list open.
local function Summon(row)
    return GameGUI.SelectRetainer(row) -- then the retainer talks and shows its menu
end

-- With the retainer's market list open: one step per update for listing row `row`.
local function RepriceStep(row, undercut)
    local sell = GameGUI.GetRetainerSell()
    if not sell then
        local listings = GameGUI.GetRetainerListings()
        if not listings or not listings[row] then
            return false, "no such listing"
        end
        if GameGUI.IsWindowVisible("ContextMenu") then
            return GameGUI.ChooseAdjustPrice()
        end
        return GameGUI.OpenRetainerListingMenu(row)
    end
    local search = Market.GetItemSearch()
    if not search or (search.ListingCount or 0) == 0 then
        return GameGUI.CompareRetainerPrices() -- the listings arrive on a later update
    end
    GameGUI.CloseItemSearchResult()
    local cheapest = search:GetListing(1) -- sorted by price
    if cheapest and cheapest.UnitPrice and cheapest.UnitPrice - undercut < sell.Price then
        GameGUI.SetRetainerSellPrice(math.max(1, cheapest.UnitPrice - undercut))
    end
    return GameGUI.ConfirmRetainerSell()
end

local function LeaveBell()
    GameGUI.CloseRetainerSellList()
    return GameGUI.CloseRetainerList()
end
```

### Send a raw game command

A function that sends a named raw command, with or without a world position.

Changes game state. Uses `GameGUI.ExecuteCommand`, `GameGUI.ExecuteLocationCommand`.

```lua
-- name: a key of GameGUI.CommandId; GameGUI.CommandInfo[name] notes its arguments
-- (community research, verify live). Submitted does not mean the server accepted it.
local function SendCommand(name, x, y, z, ...)
    local command = GameGUI.CommandId[name]
    if not command then
        return false, "unknown command"
    end
    if x then
        return GameGUI.ExecuteLocationCommand(command, x, y, z, ...)
    end
    return GameGUI.ExecuteCommand(command, ...)
end
```

### Send a submarine and collect its report

Step functions for the voyage panel: choose a map, select sectors by letter, preview and deploy; finalize a returned voyage.

Changes game state. Uses `GameGUI.GetWorkshopMenu`, `GameGUI.GetWorkshopMaps`, `GameGUI.SelectWorkshopMap`, `GameGUI.GetWorkshopPlanner`, `GameGUI.SelectWorkshopSectors`, `GameGUI.PreviewWorkshopVoyage`, `GameGUI.GetWorkshopVoyagePreview`, `GameGUI.DeployWorkshopVoyage`, `GameGUI.GetWorkshopVoyageResult`, `GameGUI.FinalizeWorkshopVoyage`.

```lua
local selected = 0

-- letters: the voyage's sectors in order, such as { "J", "O", "Z" } (Workshop.ChooseRoute).
-- Call once per update from the vessel's menu; returns true once it deployed.
local function DeployStep(mapId, letters)
    if GameGUI.GetWorkshopVoyagePreview() then
        selected = 0
        return GameGUI.DeployWorkshopVoyage()
    end
    local planner = GameGUI.GetWorkshopPlanner()
    if not planner then
        if GameGUI.GetWorkshopMaps() then
            GameGUI.SelectWorkshopMap(mapId)
        end
        return nil
    end
    local rows = {}
    for _, letter in ipairs(letters) do
        for _, sector in ipairs(planner.Sectors) do
            if sector.Letter == letter and sector.Selectable then
                rows[#rows + 1] = sector.Row
            end
        end
    end
    if #rows ~= #letters then
        return false, "a sector is not selectable"
    end
    if selected < #rows then -- one more row per call, the earlier ones already chosen
        selected = selected + 1
        GameGUI.SelectWorkshopSectors({ unpack(rows, 1, selected) })
        return nil
    end
    GameGUI.PreviewWorkshopVoyage(rows)
    return nil
end

-- From the submarine list: open a returned vessel, then finalize its report.
local function CollectStep()
    if GameGUI.GetWorkshopVoyageResult() then
        return GameGUI.FinalizeWorkshopVoyage()
    end
    local menu = GameGUI.GetWorkshopMenu()
    for _, vessel in ipairs(menu and menu.Vessels or {}) do
        if vessel.Status == "returned" then
            return GameGUI.SelectMenuOption(vessel.Position)
        end
    end
    return false, "no returned vessel"
end
```

### Take a leve from a levemete

Step functions that show a leve in the levemete's list and accept it, and select it in the journal.

Changes game state. Uses `GameGUI.SelectGuildLeveCategory`, `GameGUI.SelectGuildLeveClass`, `GameGUI.ShowGuildLeve`, `GameGUI.GetShownLeve`, `GameGUI.AcceptLeve`, `GameGUI.CloseGuildLeve`, `GameGUI.SelectJournalLeve`.

```lua
-- With the levemete's list open; tab: for Tradecraft, ClassJob - 7.
local function AcceptLeveStep(leveId, category, tab)
    if GameGUI.GetShownLeve() == leveId then
        GameGUI.AcceptLeve(leveId)
        return GameGUI.CloseGuildLeve()
    end
    GameGUI.SelectGuildLeveCategory(category)
    GameGUI.SelectGuildLeveClass(tab)
    return GameGUI.ShowGuildLeve(leveId)
end

-- With the journal open (Agent.QuestJournal.Show), before Quest.InitiateLeve.
local function SelectInJournal(leveId)
    return GameGUI.SelectJournalLeve(leveId)
end
```

### Trade collectables and serve custom deliveries

Step functions for the Collectable Appraiser and a Custom Delivery client.

Changes game state. Uses `GameGUI.GetCollectablesShop`, `GameGUI.SelectCollectablesTab`, `GameGUI.SelectCollectableItem`, `GameGUI.TradeCollectable`, `GameGUI.CloseCollectablesShop`, `GameGUI.GetCustomDelivery`, `GameGUI.SelectCustomDelivery`, `GameGUI.CloseCustomDelivery`.

```lua
-- tab 1 Carpenter to 11 Fisher. Trades one carried piece per call.
local function TradeStep(tab, itemId)
    local shop = GameGUI.GetCollectablesShop()
    if not shop then
        return false, "appraiser closed"
    end
    if shop.Tab ~= tab then
        return GameGUI.SelectCollectablesTab(tab)
    end
    for _, row in ipairs(shop.Rows) do
        if not row.IsHeader and row.ItemId == itemId then
            if row.Carried == 0 then
                GameGUI.CloseCollectablesShop()
                return false, "none carried"
            end
            GameGUI.SelectCollectableItem(row.Index)
            return GameGUI.TradeCollectable()
        end
    end
    return false, "not on this tab"
end

-- Opens the request of the first deliverable row; stage and hand over as for a quest.
local function DeliveryStep()
    local delivery = GameGUI.GetCustomDelivery()
    if not delivery then
        return false, "delivery window closed"
    end
    for position, row in ipairs(delivery.Rows) do
        if row.CanDeliver and row.Carried > 0 then
            return GameGUI.SelectCustomDelivery(position) -- 1 crafting, 2 gathering, 3 fishing
        end
    end
    GameGUI.CloseCustomDelivery()
    return false, "nothing to deliver"
end
```

### Use the System menu and the ward list

Functions that log out, exit the game and travel to the ward a residential district's list shows.

Changes game state. Uses `GameGUI.LogOut`, `GameGUI.ChooseSystemMenuCommand`, `GameGUI.AnswerYesNo`, `GameGUI.TravelToWard`.

```lua
-- Call once per update until it returns true; the game then counts down.
local function LogOutStep()
    return GameGUI.LogOut()
end

-- With the System menu open: Exit Game (MainCommand 24), then Yes.
local function ExitGameStep()
    if GameGUI.IsWindowVisible("SelectYesno") then
        return GameGUI.AnswerYesNo(true)
    end
    return GameGUI.ChooseSystemMenuCommand(24)
end

local function GoToShownWard()
    return GameGUI.TravelToWard() -- the game asks to confirm
end
```

## Functions

### `GameGUI.Monitor.SetCallbacks(enabled, windows)`

Starts or stops recording the window callbacks the game fires, including GameWindow:FireCallback calls.

```lua
GameGUI.Monitor.SetCallbacks(true, { "SelectString" })
```

## Shown in recipes

- `Api.GameWindow:GetPos()`: Top-left corner of the window in screen pixels; nil while it is closed. See recipe "Find a window and read its texts".
- `Api.GameWindow:GetSize()`: Window size in screen pixels; nil while it is closed. See recipe "Find a window and read its texts".
- `Api.GameWindow:GetValue(index)`: Reads one UI value, or nil when absent. 64-bit integers are exact decimal strings. See recipe "Find a window and read its texts".
- `Api.GameWindow:FireCallback(values, close)`: Sends values to the window's callback listener, as clicking one of its controls does. See recipe "Record a window's callbacks and replay one".
- `Api.GameWindow:ReceiveEvent(eventType, eventParam)`: Sends an event to the window's own event handler, as the game does when a control registered for that event is used, such as a button click (AtkEventType 25). See recipe "Record a window's callbacks and replay one".
- `GameGUI.GetCommandNames()`: Return a shared, sorted, immutable list of command names. See recipe "Read the command and action catalogs".
- `GameGUI.ExecuteCommand(command, param1, param2, param3, param4)`: Sends one raw command with up to four signed 32-bit integer parameters. See recipe "Send a raw game command".
- `GameGUI.ExecuteLocationCommand(command, x, y, z, param1, param2, param3, param4)`: Sends a raw command with a world position and up to four signed integer parameters. See recipe "Send a raw game command".
- `GameGUI.Monitor.SetCommands(enabled)`: Starts or stops logging the game's raw commands to the console. See recipe "Record a window's callbacks and replay one".
- `GameGUI.Monitor.IsMonitoringCommands()`: See recipe "Read the command and action catalogs".
- `GameGUI.Monitor.IsMonitoringCallbacks()`: See recipe "Read the command and action catalogs".
- `GameGUI.Monitor.GetCallbackWindows()`: Returns the window names the callback monitor records, sorted, as a new list. See recipe "Read the command and action catalogs".
- `GameGUI.Monitor.GetCallbackHistory()`: Returns the last 100 recorded callbacks, oldest first, as a new caller-owned list. See recipe "Read the command and action catalogs".
- `GameGUI.Monitor.ClearCallbackHistory()`: Removes all recorded callbacks. See recipe "Record a window's callbacks and replay one".
- `GameGUI.GetActions()`: Returns every GameGUI action with the values used in this game region (Core.GetGameRegion), sorted by name, as a shared immutable list. See recipe "Read the command and action catalogs".
- `GameGUI.GetWindow(name, index)`: Find a loaded window by name and occurrence index. See recipe "Find a window and read its texts".
- `GameGUI.GetWindows()`: Iterate currently loaded windows. See recipe "Find a window and read its texts".
- `GameGUI.GetWindowNodes(name, index)`: Read a ready window's node tree on demand. See recipe "Find a window and read its texts".
- `GameGUI.AddItemMenuEntry(text)`: Adds an entry to the top of the game's item context menu (the end when that menu has a submenu): the right-click menu of a stack in the bags, armoury chest, saddlebags or retainer bags. See recipe "Add an entry to the item menu".
- `GameGUI.RemoveItemMenuEntry(entryId)`: Removes an entry of the calling addon from the item context menu. See recipe "Add an entry to the item menu".
- `GameGUI.NormalizeText(text)`: Lowercase text without punctuation, for comparing UI text with sheet text. See recipe "Find a window and read its texts".
- `GameGUI.IsWindowVisible(name, index)`: True while the window is loaded, ready and visible. See recipe "Move a stack into the saddlebags" in `Inventory.md`.
- `GameGUI.GetWindowTexts(name, index)`: Visible text nodes of a ready window, top to bottom, as a new list. See recipe "Find a window and read its texts".
- `GameGUI.GetErrorText()`: The error message the game shows mid-screen for a refused action ("Too far away."), as plain text in the client's language. See recipe "Read the prompts on screen".
- `GameGUI.FindWindowText(name, text, index)`: A visible text in a window: exact normalized match first, then containment. See recipe "Find a window and read its texts".
- `GameGUI.ClickWindowText(name, text, index)`: Clicks the middle of a visible text with Input.ClickAt, as the player would. See recipe "Answer menus, talk and prompts".
- `GameGUI.ChooseMenuOption(texts, index)`: Chooses a SelectString, SelectIconString or CutSceneSelectString option by its text: the first of several candidate texts (one per client language) that the menu shows, exact (ignoring case and punctuation) before contained. See recipe "Answer menus, talk and prompts".
- `GameGUI.GetMenuOptions(index)`: The visible menu and its option texts, read from the window's values. See recipe "Read the prompts on screen".
- `GameGUI.AnswerYesNo(yes, index)`: Answers the visible SelectYesno prompt through its callback. See recipe "Visit another world" in `Travel.md`.
- `GameGUI.SubmitInputString(text, index)`: Enters a text in the visible InputString window, such as the chocobo's name in My Little Chocobo, and presses OK. See recipe "Answer menus, talk and prompts".
- `GameGUI.IsSkipCutscenePrompt(index)`: True while the "Skip cutscene?" prompt is shown: the SelectString menu the game opens when Escape is pressed during a cutscene, or the "Skip?" SelectYesno some scenes ask instead. See recipe "Read the prompts on screen".
- `GameGUI.AnswerSkipCutscene(yes, index)`: Answers the visible "Skip cutscene?" prompt or "Skip?" question through its callback; Yes ends the cutscene. See recipe "Answer menus, talk and prompts".
- `GameGUI.ChooseSystemMenuCommand(mainCommandId, index)`: Chooses an entry of the open System menu (Escape menu in the game) by its MainCommand row, in any client language. See recipe "Use the System menu and the ward list".
- `GameGUI.LogOut()`: Logs out to the title screen the way the player does: opens the System menu, chooses Log Out and answers Yes to the game's question. See recipe "Use the System menu and the ward list".
- `GameGUI.ConfirmDialogue(index)`: Presses OK in the visible Dialogue window, which shows game errors. See recipe "Answer menus, talk and prompts".
- `GameGUI.GetDialogueError(index)`: The error the visible Dialogue window shows, independent of the client language. See recipe "Read the prompts on screen".
- `GameGUI.ConfirmOk(index)`: Presses OK in the visible SelectOk notice, a window with only an OK button. See recipe "Answer menus, talk and prompts".
- `GameGUI.GetNumberRange(index)`: The allowed range of the visible InputNumeric window. See recipe "Read the prompts on screen".
- `GameGUI.EnterNumber(amount, index)`: Enters an amount in the visible InputNumeric window and presses OK. See recipe "Answer menus, talk and prompts".
- `GameGUI.CancelNumber(index)`: Presses Cancel in the visible InputNumeric window. See recipe "Answer menus, talk and prompts".
- `GameGUI.AcceptQuest(questId, index)`: Accepts the quest the JournalAccept window offers. See recipe "Accept, hand in and complete quests".
- `GameGUI.DeclineQuest(index)`: Presses Decline in the JournalAccept window; the quest stays unaccepted. See recipe "Accept, hand in and complete quests".
- `GameGUI.CompleteQuest(rewardItemId, index)`: Completes the quest the JournalResult window shows. See recipe "Accept, hand in and complete quests".
- `GameGUI.GetQuestRewardChoices(index)`: The optional reward items the visible JournalResult window offers, read from its values. See recipe "Accept, hand in and complete quests".
- `GameGUI.HandOverRequest(index)`: Presses Hand Over in the Request window, after the items are on its rows (Agent.NpcTrade.StageRequestedItems). See recipe "Accept, hand in and complete quests".
- `GameGUI.CancelRequest(index)`: Presses Cancel in the Request window (its close callback), leaving the items in the bags. See recipe "Accept, hand in and complete quests".
- `GameGUI.CloseShop(index)`: Closes a vendor's Shop window (its close callback). See recipe "Close windows by name".
- `GameGUI.TravelToWard(index)`: Travels to the ward shown in a residential district's ward list (HousingSelectBlock); the game then asks to confirm. See recipe "Use the System menu and the ward list".
- `GameGUI.CloseWardList(index)`: Closes a residential district's ward list. See recipe "Close windows by name".
- `GameGUI.CloseHowToNotice(index)`: Closes the HowToNotice tutorial window, such as "Quest Battles" before a solo quest battle. See recipe "Close windows by name".
- `GameGUI.CloseContentsTutorial(index)`: Closes the ContentsTutorial window that a newly unlocked content opens (Duty Overview, Hall of the Novice) the way the player does: turns its pages to the last one, then presses Close. See recipe "Close windows by name".
- `GameGUI.CloseEventTutorial(index)`: Closes the EventTutorial window a quest opens inside its event, such as Guard in You Have Selected Regicide, the way the player does: clicks Next to the last page with Input.ClickAt, then presses Close. See recipe "Close windows by name".
- `GameGUI.CloseCraftingLog(index)`: Closes the crafting log (the RecipeNote window's close callback). See recipe "Close windows by name".
- `GameGUI.CloseMarketBoard(index)`: Closes the market board (the ItemSearch window's close callback). See recipe "Close windows by name".
- `GameGUI.SelectRetainer(row, index)`: Summons a retainer from the summoning bell's list (the RetainerList window's callback) by its row; the retainer greets in a Talk window, then shows its menu. See recipe "Reprice a retainer's market listings".
- `GameGUI.CloseRetainerList(index)`: Closes the summoning bell's retainer list (RetainerList, its close callback). See recipe "Reprice a retainer's market listings".
- `GameGUI.CloseRetainerSellList(index)`: Closes a retainer's market list (RetainerSellList, its close callback); the retainer's menu returns. See recipe "Reprice a retainer's market listings".
- `GameGUI.GetRetainerListings(index)`: Reads the rows of a retainer's open market list (RetainerSellList). See recipe "Reprice a retainer's market listings".
- `GameGUI.OpenRetainerListingMenu(row, index)`: Opens the context menu of a row of a retainer's market list; its first entry is Adjust Price (GameGUI.ChooseAdjustPrice). See recipe "Reprice a retainer's market listings".
- `GameGUI.ChooseAdjustPrice(index)`: Chooses Adjust Price, the first entry of a market listing's context menu (ContextMenu); the price window (RetainerSell) opens. See recipe "Reprice a retainer's market listings".
- `GameGUI.GetRetainerSell(index)`: Reads the open price window (RetainerSell). See recipe "Reprice a retainer's market listings".
- `GameGUI.CompareRetainerPrices(index)`: Presses Compare Prices in the price window: ItemSearchResult opens and the item's market listings arrive in Market.GetItemSearch. See recipe "Reprice a retainer's market listings".
- `GameGUI.CloseItemSearchResult(index)`: Closes an item's market listings (ItemSearchResult, its close callback). See recipe "Close windows by name".
- `GameGUI.SetRetainerSellPrice(price, index)`: Sets the asking price per item in the price window; nothing changes before GameGUI.ConfirmRetainerSell. See recipe "Reprice a retainer's market listings".
- `GameGUI.ConfirmRetainerSell(index)`: Presses Confirm in the price window: the listing takes the shown price and the window closes. See recipe "Reprice a retainer's market listings".
- `GameGUI.SetRetainerGil(amount, index)`: Sets the amount in a retainer's gil window (Bank, opened by the retainer menu's "Entrust or withdraw gil"). See recipe "Move gil and run ventures".
- `GameGUI.SwitchRetainerGilMode(index)`: Switches a retainer's gil window between withdraw (as it opens) and entrust; the amount becomes 0. See recipe "Move gil and run ventures".
- `GameGUI.ConfirmRetainerGil(index)`: Presses Proceed in a retainer's gil window: the amount moves and the window closes. See recipe "Move gil and run ventures".
- `GameGUI.CloseSaddlebags(index)`: Closes the saddlebag window (InventoryBuddy, its close callback). See recipe "Close windows by name".
- `GameGUI.CloseRetainerInventory(index)`: Closes a retainer's inventory window (InventoryRetainer, its close callback), which its menu's "Entrust or withdraw items" opens; the menu returns. See recipe "Move gil and run ventures".
- `GameGUI.AssignVenture(index)`: Presses Assign in the venture window (RetainerTaskAsk), which a venture kind of the retainer menu's "Assign venture." or GameGUI.ReassignVenture opens: the retainer leaves on the venture and its venture tokens are spent. See recipe "Move gil and run ventures".
- `GameGUI.DeclineVenture(index)`: Presses Return in the venture window (RetainerTaskAsk): the window closes and nothing is assigned. See recipe "Move gil and run ventures".
- `GameGUI.CollectVenture(index)`: Presses Confirm in a finished venture's report (RetainerTaskResult, opened by the retainer menu's "View venture report. See recipe "Move gil and run ventures".
- `GameGUI.ReassignVenture(index)`: Presses Reassign in a finished venture's report (RetainerTaskResult): the rewards go to the bags and the venture window (RetainerTaskAsk) offers the same venture again; confirm it with GameGUI.AssignVenture. See recipe "Move gil and run ventures".
- `GameGUI.GetWorkshopMenu(index)`: Recognizes the Free Company workshop menu on screen by its sheet texts: the voyage panel's management menu (CustomTalk 721343/721154), the submarine list and a submarine's menu (HouFixCompanySubmarine rows), the additional chambers' menu (CmnDefHousingPersonalRoomEntrance rows 9 and 11) and the mammet's Company Credit Exchange (FccShop 2752515). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopQuestion(index)`: Which workshop question the visible SelectYesno asks, by its sheet text: "enterEstate" (Warp 131148), "repair" (Addon 6587) or "buyCredit" (Addon 3473). See recipe "Read the prompts on screen".
- `GameGUI.GetWorkshopMaps(index)`: Reads the submarine map selection (SubmarineExplorationMapSelect). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopPlanner(index)`: Reads the submarine voyage planner (AirShipExploration). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopVoyagePreview(index)`: Reads the voyage preview (AirShipExplorationDetail) before deploying. See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopVoyageResult(index)`: Reads a returned voyage's report (AirShipExplorationResult). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopParts(index)`: Reads a vessel's parts window (CompanyCraftSupply). See recipe "Repair parts and spend company credits".
- `GameGUI.GetCompanyCreditShop(index)`: Reads the company credit shop (FreeCompanyCreditShop): the credits and its first row. See recipe "Repair parts and spend company credits".
- `GameGUI.SelectWorkshopMap(mapId, index)`: Chooses a map in the submarine map selection; its planner opens. See recipe "Send a submarine and collect its report".
- `GameGUI.SelectWorkshopSectors(rows)`: Selects the planner's sectors in voyage order: the game's click on the last row with the earlier ones selected (an event to the SubmersibleExploration agent). See recipe "Send a submarine and collect its report".
- `GameGUI.PreviewWorkshopVoyage(rows)`: Opens the preview (AirShipExplorationDetail) of the selected sectors. See recipe "Send a submarine and collect its report".
- `GameGUI.DeployWorkshopVoyage(index)`: Deploys the previewed voyage: the vessel leaves and the ceruleum tanks are used. See recipe "Send a submarine and collect its report".
- `GameGUI.FinalizeWorkshopVoyage(index)`: Finalizes a returned voyage's report: the rewards go to the bags. See recipe "Send a submarine and collect its report".
- `GameGUI.RepairWorkshopPart(part)`: Repairs a part of the parts window in repair mode (an event to the SubmersibleParts agent); the game asks to confirm (GameGUI.GetWorkshopQuestion "repair"). See recipe "Repair parts and spend company credits".
- `GameGUI.CloseWorkshopParts(index)`: Closes a vessel's parts window (CompanyCraftSupply). See recipe "Repair parts and spend company credits".
- `GameGUI.BuyCompanyCreditItem(row, quantity)`: Buys items of a company credit shop row (an event to the FreeCompanyCreditShop agent); the game asks to confirm ("buyCredit"). See recipe "Repair parts and spend company credits".
- `GameGUI.CloseCompanyCreditShop(index)`: Closes the company credit shop (FreeCompanyCreditShop). See recipe "Repair parts and spend company credits".
