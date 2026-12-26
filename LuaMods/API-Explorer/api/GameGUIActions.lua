-- GameGUI actions: functions that click a game window control, published on
-- their owning tables (Agent.Lobby.Start, GameGUI.AcceptQuest). Each row shows the window and the
-- values used in this game region, so a changed number is easy to compare.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GameGuiActionsApiExplorer = {}

local group = {
    id = "GameGUIActions",
    icon = Icons.Hand or Icons.Cube,
    source = "FFXIVMinion.d.lua / GameGUI.GetActions",
    summary = "Window clicks by name; the callback values and events live in API-Lib/api/GameGUIActions.",
    members = {},
}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description or "" }
end

local windowActionReturns = { row("submitted", "boolean", "Values sent to the window."),
    row("status", "string", "Submitted, Unavailable or NativeFault.") }

-- The island actions send a command, so no window has to be open.
local islandFailure = "Unavailable away from the island; otherwise the reason the game's button would refuse."

-- Hand-written contracts; `call` runs the action with the panel's inputs.
local actionSpecs = {
    {
        name = "Agent.Lobby.Start",
        signature = "Agent.Lobby.Start(index?: integer): boolean, string",
        summary = "Press Start in the title menu to go to character selection.",
        sideEffect = "Leaves the title menu.",
        call = function(state) return Agent.Lobby.Start(state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.OpenDataCenterSelect",
        signature = "Agent.Lobby.OpenDataCenterSelect(index?: integer): boolean, string",
        summary = "Press Data Center in the title menu.",
        sideEffect = "Opens the data center selection.",
        call = function(state) return Agent.Lobby.OpenDataCenterSelect(state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.SelectDataCenter",
        signature = "Agent.Lobby.SelectDataCenter(dataCenterId: integer, index?: integer): boolean, string",
        summary = "Choose a data center; the game then continues to character selection.",
        parameters = { row("dataCenterId", "integer", "WorldDCGroupType row ID, such as 5 Primal or 6 Chaos.") },
        sideEffect = "Connects to the chosen data center.",
        input = "dataCenterId",
        call = function(state) return Agent.Lobby.SelectDataCenter(state.dataCenterId, state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.SelectCharacter",
        signature = "Agent.Lobby.SelectCharacter(position: integer, index?: integer): boolean, string",
        summary = "Choose a character of the selected world; the game then asks whether to log in.",
        parameters = { row("position", "integer", "Position from 1 in the selected world's character list.") },
        sideEffect = "Opens the login question; answer it with GameGUI.AnswerYesNo.",
        input = "position",
        call = function(state) return Agent.Lobby.SelectCharacter(state.position, state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.OpenWorldSelect",
        signature = "Agent.Lobby.OpenWorldSelect(index?: integer): boolean, string",
        summary = "Open the world list in character selection.",
        sideEffect = "Opens the world list.",
        call = function(state) return Agent.Lobby.OpenWorldSelect(state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.SelectWorld",
        signature = "Agent.Lobby.SelectWorld(position: integer, index?: integer): boolean, string",
        summary = "Choose a world by its position in the world list as the game shows it.",
        parameters = { row("position", "integer", "Position from 1 in the shown world list, not a World row ID.") },
        sideEffect = "Shows that world's characters.",
        input = "position",
        call = function(state) return Agent.Lobby.SelectWorld(state.position, state.windowIndex) end,
    },
    {
        name = "Agent.Lobby.CloseWorldSelect",
        signature = "Agent.Lobby.CloseWorldSelect(index?: integer): boolean, string",
        summary = "Close the world list.",
        sideEffect = "Closes the world list.",
        call = function(state) return Agent.Lobby.CloseWorldSelect(state.windowIndex) end,
    },
    {
        name = "GameGUI.AcceptQuest",
        signature = "GameGUI.AcceptQuest(questId: integer, index?: integer): boolean, string",
        summary = "Accept the quest the JournalAccept window offers.",
        parameters = { row("questId", "integer", "Quest row ID or 16-bit ID of the offered quest; the game refuses another.") },
        sideEffect = "Accepts the quest.",
        input = "questId",
        call = function(state) return GameGUI.AcceptQuest(state.questId, state.windowIndex) end,
    },
    {
        name = "GameGUI.DeclineQuest",
        signature = "GameGUI.DeclineQuest(index?: integer): boolean, string",
        summary = "Press Decline in the JournalAccept window.",
        sideEffect = "Closes the quest offer without accepting it.",
        call = function(state) return GameGUI.DeclineQuest(state.windowIndex) end,
    },
    {
        name = "GameGUI.CompleteQuest",
        signature = "GameGUI.CompleteQuest(rewardItemId?: integer, index?: integer): boolean, string",
        summary = "Complete the quest in the JournalResult window; without an item the first offered reward is taken.",
        parameters = { row("rewardItemId", "integer?", "Item row ID of the chosen optional reward; 0 or nil takes the first offered one.") },
        sideEffect = "Completes the quest and takes the reward.",
        input = "rewardItemId",
        call = function(state) return GameGUI.CompleteQuest(state.rewardItemId, state.windowIndex) end,
    },
    {
        name = "GameGUI.HandOverRequest",
        signature = "GameGUI.HandOverRequest(index?: integer): boolean, string",
        summary = "Press Hand Over in the Request window once the items are on its rows (Agent.NpcTrade.StageRequestedItems).",
        sideEffect = "Hands the staged items over.",
        call = function(state) return GameGUI.HandOverRequest(state.windowIndex) end,
    },
    {
        name = "GameGUI.CancelRequest",
        signature = "GameGUI.CancelRequest(index?: integer): boolean, string",
        summary = "Press Cancel in the Request window, leaving the items in the bags.",
        sideEffect = "Closes the request.",
        call = function(state) return GameGUI.CancelRequest(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseShop",
        signature = "GameGUI.CloseShop(index?: integer): boolean, string",
        summary = "Close a vendor's Shop window; open, it keeps the player occupied.",
        sideEffect = "Closes the shop.",
        call = function(state) return GameGUI.CloseShop(state.windowIndex) end,
    },
    {
        name = "GameGUI.TravelToWard",
        signature = "GameGUI.TravelToWard(index?: integer): boolean, string",
        summary = "Travel to the ward shown in a residential district's ward list.",
        sideEffect = "The game asks to confirm the travel.",
        call = function(state) return GameGUI.TravelToWard(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectWard",
        signature = "GameGUI.SelectWard(ward: integer, index?: integer): boolean, string",
        summary = "Show a ward in a residential district's ward list; World.GetSelectedWard reads its free plots.",
        parameters = { row("ward", "integer", "1 to 30.") },
        input = "position",
        sideEffect = "Shows the ward.",
        call = function(state) return GameGUI.SelectWard(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseSharedFates",
        signature = "GameGUI.CloseSharedFates(index?: integer): boolean, string",
        summary = "Close the Shared FATE window.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseSharedFates(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseWardList",
        signature = "GameGUI.CloseWardList(index?: integer): boolean, string",
        summary = "Close a residential district's ward list; open, it blocks teleports.",
        sideEffect = "Closes the list.",
        call = function(state) return GameGUI.CloseWardList(state.windowIndex) end,
    },
    {
        name = "GameGUI.ClosePlacard",
        signature = "GameGUI.ClosePlacard(index?: integer): boolean, string",
        summary = "Close a plot's placard (HousingSignBoard); World.GetPlacard reads it.",
        sideEffect = "Closes the placard.",
        call = function(state) return GameGUI.ClosePlacard(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseHowToNotice",
        signature = "GameGUI.CloseHowToNotice(index?: integer): boolean, string",
        summary = "Close the HowToNotice tutorial window.",
        sideEffect = "Closes the notice.",
        call = function(state) return GameGUI.CloseHowToNotice(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseContentsTutorial",
        signature = "GameGUI.CloseContentsTutorial(index?: integer): boolean, string",
        summary = "Close the ContentsTutorial guide of a newly unlocked content: each press turns one page, the last page's press closes it.",
        returns = { row("submitted", "boolean", "True once Close was pressed."),
            row("status", "string", "Submitted, Paging, Unavailable or NativeFault.") },
        sideEffect = "Turns a page or closes the guide.",
        call = function(state) return GameGUI.CloseContentsTutorial(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseEventTutorial",
        signature = "GameGUI.CloseEventTutorial(index?: integer): boolean, string",
        summary = "Close the EventTutorial guide a quest opens in its event: each press turns one page, the last page's press closes it.",
        returns = { row("submitted", "boolean", "True once Close was pressed."),
            row("status", "string", "Submitted, Paging, Unavailable or NativeFault.") },
        sideEffect = "Turns a page or closes the guide.",
        call = function(state) return GameGUI.CloseEventTutorial(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseCraftingLog",
        signature = "GameGUI.CloseCraftingLog(index?: integer): boolean, string",
        summary = "Close the crafting log; open, it keeps the player from talking to NPCs.",
        sideEffect = "Closes the crafting log.",
        call = function(state) return GameGUI.CloseCraftingLog(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseMarketBoard",
        signature = "GameGUI.CloseMarketBoard(index?: integer): boolean, string",
        summary = "Close the market board window.",
        sideEffect = "Closes the market board.",
        call = function(state) return GameGUI.CloseMarketBoard(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectRetainer",
        signature = "GameGUI.SelectRetainer(row: integer, index?: integer): boolean, string",
        summary = "Summon a retainer from the summoning bell's list by its row; it greets, then shows its menu.",
        parameters = { row("row", "integer", "Row from 1, 1 to 10.") },
        sideEffect = "Summons the retainer.",
        input = "position",
        call = function(state) return GameGUI.SelectRetainer(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseRetainerList",
        signature = "GameGUI.CloseRetainerList(index?: integer): boolean, string",
        summary = "Close the summoning bell's retainer list.",
        sideEffect = "Closes the retainer list.",
        call = function(state) return GameGUI.CloseRetainerList(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseRetainerSellList",
        signature = "GameGUI.CloseRetainerSellList(index?: integer): boolean, string",
        summary = "Close a retainer's market list; the retainer's menu returns.",
        sideEffect = "Closes the market list.",
        call = function(state) return GameGUI.CloseRetainerSellList(state.windowIndex) end,
    },
    {
        name = "GameGUI.OpenRetainerListingMenu",
        signature = "GameGUI.OpenRetainerListingMenu(row: integer, index?: integer): boolean, string",
        summary = "Open the context menu of a row of a retainer's market list.",
        parameters = { row("row", "integer", "1 to 20, a Row of GameGUI.GetRetainerListings; not the market slot.") },
        sideEffect = "Opens the listing's context menu.",
        input = "position",
        call = function(state) return GameGUI.OpenRetainerListingMenu(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.ChooseAdjustPrice",
        signature = "GameGUI.ChooseAdjustPrice(index?: integer): boolean, string",
        summary = "Choose Adjust Price, the first entry of a market listing's context menu.",
        sideEffect = "Opens the price window (RetainerSell).",
        call = function(state) return GameGUI.ChooseAdjustPrice(state.windowIndex) end,
    },
    {
        name = "GameGUI.CompareRetainerPrices",
        signature = "GameGUI.CompareRetainerPrices(index?: integer): boolean, string",
        summary = "Press Compare Prices in the price window; the item's listings arrive in Market.GetItemSearch.",
        sideEffect = "Opens ItemSearchResult and searches the market.",
        call = function(state) return GameGUI.CompareRetainerPrices(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseItemSearchResult",
        signature = "GameGUI.CloseItemSearchResult(index?: integer): boolean, string",
        summary = "Close an item's market listings (ItemSearchResult).",
        sideEffect = "Closes the listings.",
        call = function(state) return GameGUI.CloseItemSearchResult(state.windowIndex) end,
    },
    {
        name = "GameGUI.SetRetainerSellPrice",
        signature = "GameGUI.SetRetainerSellPrice(price: integer, index?: integer): boolean, string",
        summary = "Set the asking price per item in the price window.",
        parameters = { row("price", "integer", "1 to 999999999 gil.") },
        sideEffect = "Changes the shown price; nothing changes before Confirm.",
        input = "amount",
        call = function(state) return GameGUI.SetRetainerSellPrice(state.amount, state.windowIndex) end,
    },
    {
        name = "GameGUI.ConfirmRetainerSell",
        signature = "GameGUI.ConfirmRetainerSell(index?: integer): boolean, string",
        summary = "Press Confirm in the price window.",
        sideEffect = "The listing takes the shown price; the window closes.",
        call = function(state) return GameGUI.ConfirmRetainerSell(state.windowIndex) end,
    },
    {
        name = "GameGUI.SetRetainerGil",
        signature = "GameGUI.SetRetainerGil(amount: integer, index?: integer): boolean, string",
        summary = "Set the amount in a retainer's gil window (Bank); it opens in withdraw mode.",
        parameters = { row("amount", "integer", "0 to 999999999 gil, at most what the giving side holds.") },
        sideEffect = "Changes the amount; nothing moves before Proceed.",
        input = "amount",
        call = function(state) return GameGUI.SetRetainerGil(state.amount, state.windowIndex) end,
    },
    {
        name = "GameGUI.SwitchRetainerGilMode",
        signature = "GameGUI.SwitchRetainerGilMode(index?: integer): boolean, string",
        summary = "Switch a retainer's gil window between withdraw and entrust; the amount becomes 0.",
        sideEffect = "Switches the mode.",
        call = function(state) return GameGUI.SwitchRetainerGilMode(state.windowIndex) end,
    },
    {
        name = "GameGUI.ConfirmRetainerGil",
        signature = "GameGUI.ConfirmRetainerGil(index?: integer): boolean, string",
        summary = "Press Proceed in a retainer's gil window.",
        sideEffect = "Moves the gil and closes the window.",
        call = function(state) return GameGUI.ConfirmRetainerGil(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseSaddlebags",
        signature = "GameGUI.CloseSaddlebags(index?: integer): boolean, string",
        summary = "Close the saddlebag window (InventoryBuddy).",
        sideEffect = "Closes the saddlebags.",
        call = function(state) return GameGUI.CloseSaddlebags(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseRetainerInventory",
        signature = "GameGUI.CloseRetainerInventory(index?: integer): boolean, string",
        summary = "Close a retainer's inventory window (InventoryRetainer, or InventoryRetainerLarge when Expanded); its menu returns.",
        sideEffect = "Closes the retainer's inventory.",
        call = function(state) return GameGUI.CloseRetainerInventory(state.windowIndex) end,
    },
    {
        name = "GameGUI.OpenEntrustDuplicates",
        signature = "GameGUI.OpenEntrustDuplicates(index?: integer): boolean, string",
        summary = "Press Entrust Duplicates in a retainer's inventory window; GameGUI.GetEntrustDuplicates reads the list.",
        sideEffect = "Opens the list.",
        call = function(state) return GameGUI.OpenEntrustDuplicates(state.windowIndex) end,
    },
    {
        name = "GameGUI.ToggleEntrustItem",
        signature = "GameGUI.ToggleEntrustItem(row: integer, index?: integer): boolean, string",
        summary = "Tick or untick an item of the Entrust Duplicates list; unticked items stay in the bags.",
        parameters = { row("row", "integer", "Row of GameGUI.GetEntrustDuplicates, from 1.") },
        input = "position",
        sideEffect = "Changes what Confirm moves.",
        call = function(state) return GameGUI.ToggleEntrustItem(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.ConfirmEntrustDuplicates",
        signature = "GameGUI.ConfirmEntrustDuplicates(index?: integer): boolean, string",
        summary = "Press Confirm in the Entrust Duplicates list; GameGUI.GetEntrustProgress follows the items.",
        sideEffect = "Moves the ticked items to the retainer.",
        call = function(state) return GameGUI.ConfirmEntrustDuplicates(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseEntrustDuplicates",
        signature = "GameGUI.CloseEntrustDuplicates(index?: integer): boolean, string",
        summary = "Cancel the Entrust Duplicates list; nothing moves.",
        sideEffect = "Closes the list.",
        call = function(state) return GameGUI.CloseEntrustDuplicates(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseEntrustProgress",
        signature = "GameGUI.CloseEntrustProgress(index?: integer): boolean, string",
        summary = "Close the entrusting window after its items have moved.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseEntrustProgress(state.windowIndex) end,
    },
    {
        name = "GameGUI.AssignVenture",
        signature = "GameGUI.AssignVenture(index?: integer): boolean, string",
        summary = "Press Assign in the venture window (RetainerTaskAsk).",
        sideEffect = "Sends the retainer on the venture and spends venture tokens.",
        call = function(state) return GameGUI.AssignVenture(state.windowIndex) end,
    },
    {
        name = "GameGUI.DeclineVenture",
        signature = "GameGUI.DeclineVenture(index?: integer): boolean, string",
        summary = "Press Return in the venture window (RetainerTaskAsk).",
        sideEffect = "Closes the window; nothing is assigned.",
        call = function(state) return GameGUI.DeclineVenture(state.windowIndex) end,
    },
    {
        name = "GameGUI.CollectVenture",
        signature = "GameGUI.CollectVenture(index?: integer): boolean, string",
        summary = "Press Confirm in a finished venture's report (RetainerTaskResult).",
        sideEffect = "The rewards go to the bags; the report closes.",
        call = function(state) return GameGUI.CollectVenture(state.windowIndex) end,
    },
    {
        name = "GameGUI.ReassignVenture",
        signature = "GameGUI.ReassignVenture(index?: integer): boolean, string",
        summary = "Press Reassign in a finished venture's report (RetainerTaskResult).",
        sideEffect = "The rewards go to the bags; the venture window offers the same venture again.",
        call = function(state) return GameGUI.ReassignVenture(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectWorkshopMap",
        signature = "GameGUI.SelectWorkshopMap(mapId: integer, index?: integer): boolean, string",
        summary = "Choose a map in the submarine map selection (SubmarineExplorationMapSelect).",
        parameters = { row("mapId", "integer", "SubmarineMap row ID, 1 to 255.") },
        sideEffect = "Opens the map's voyage planner.",
        input = "position",
        call = function(state) return GameGUI.SelectWorkshopMap(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectWorkshopSectors",
        signature = "GameGUI.SelectWorkshopSectors(rows: integer[]): boolean, string",
        summary = "Select the voyage planner's sectors in voyage order; the last row is the one clicked. One catalog entry per count, (one) to (five).",
        parameters = { row("rows", "integer[]", "1 to 5 planner rows from 1; the panel sends the Position row alone.") },
        sideEffect = "Selects the sector in the planner.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return GameGUI.SelectWorkshopSectors({ state.position }) end,
    },
    {
        name = "GameGUI.PreviewWorkshopVoyage",
        signature = "GameGUI.PreviewWorkshopVoyage(rows: integer[]): boolean, string",
        summary = "Open the preview of the planner's selected sectors (AirShipExplorationDetail). One catalog entry per count, (one) to (five). Not checked in the game yet.",
        parameters = { row("rows", "integer[]", "1 to 5 planner rows from 1 in voyage order; the panel sends the Position row alone.") },
        sideEffect = "Opens the voyage preview.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return GameGUI.PreviewWorkshopVoyage({ state.position }) end,
    },
    {
        name = "GameGUI.DeployWorkshopVoyage",
        signature = "GameGUI.DeployWorkshopVoyage(index?: integer): boolean, string",
        summary = "Deploy the previewed voyage (AirShipExplorationDetail). Not checked in the game yet.",
        sideEffect = "The submarine leaves and the ceruleum tanks are used.",
        call = function(state) return GameGUI.DeployWorkshopVoyage(state.windowIndex) end,
    },
    {
        name = "GameGUI.FinalizeWorkshopVoyage",
        signature = "GameGUI.FinalizeWorkshopVoyage(index?: integer): boolean, string",
        summary = "Finalize a returned voyage's report (AirShipExplorationResult). Not checked in the game yet.",
        sideEffect = "The rewards go to the bags; the report closes.",
        call = function(state) return GameGUI.FinalizeWorkshopVoyage(state.windowIndex) end,
    },
    {
        name = "GameGUI.RepairWorkshopPart",
        signature = "GameGUI.RepairWorkshopPart(part: integer): boolean, string",
        summary = "Repair a part of a submarine's parts window in repair mode; the game asks to confirm (GameGUI.GetWorkshopQuestion \"repair\"). Not checked in the game yet.",
        parameters = { row("part", "integer", "1 to 4, the window's part order.") },
        sideEffect = "Opens the repair question; Yes uses magitek repair materials.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return GameGUI.RepairWorkshopPart(state.position) end,
    },
    {
        name = "GameGUI.CloseWorkshopParts",
        signature = "GameGUI.CloseWorkshopParts(index?: integer): boolean, string",
        summary = "Close a submarine's parts window (CompanyCraftSupply).",
        sideEffect = "Closes the parts window.",
        call = function(state) return GameGUI.CloseWorkshopParts(state.windowIndex) end,
    },
    {
        name = "GameGUI.BuyCompanyCreditItem",
        signature = "GameGUI.BuyCompanyCreditItem(row: integer, quantity: integer): boolean, string",
        summary = "Buy items of a company credit shop row (FreeCompanyCreditShop); the game asks to confirm (\"buyCredit\"). Not checked in the game yet.",
        parameters = { row("row", "integer", "1 to 20."), row("quantity", "integer", "1 to 99.") },
        sideEffect = "Opens the purchase question; Yes spends company credits.",
        input = "exchange",
        noWindowIndex = true,
        call = function(state) return GameGUI.BuyCompanyCreditItem(state.position, state.amount) end,
    },
    {
        name = "GameGUI.CloseCompanyCreditShop",
        signature = "GameGUI.CloseCompanyCreditShop(index?: integer): boolean, string",
        summary = "Close the company credit shop (FreeCompanyCreditShop).",
        sideEffect = "Closes the shop.",
        call = function(state) return GameGUI.CloseCompanyCreditShop(state.windowIndex) end,
    },
    {
        name = "GameGUI.ContributeProjectMaterial",
        signature = "GameGUI.ContributeProjectMaterial(row: integer, index?: integer): boolean, string",
        summary = "Hand a material row of the workshop project over (SubmarinePartsMenu); the item request window opens, then the game asks to confirm (\"contribute\"). Not checked in the game yet.",
        parameters = { row("row", "integer", "1 to 12, as GameGUI.GetCompanyProject lists them.") },
        sideEffect = "Opens the item request; the materials handed over go to the company.",
        input = "position",
        call = function(state) return GameGUI.ContributeProjectMaterial(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseCompanyProject",
        signature = "GameGUI.CloseCompanyProject(index?: integer): boolean, string",
        summary = "Close the workshop project window (SubmarinePartsMenu).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseCompanyProject(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectFreeCompanyChestCompartment",
        signature = "GameGUI.SelectFreeCompanyChestCompartment(compartment: integer, index?: integer): boolean, string",
        summary = "Select an item compartment of the Free Company chest (FreeCompanyChest); its content loads within 3 s, one part at a time.",
        parameters = { row("compartment", "integer", "1 to 5.") },
        sideEffect = "Switches the window's compartment.",
        input = "position",
        call = function(state) return GameGUI.SelectFreeCompanyChestCompartment(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectFreeCompanyChestCrystals",
        signature = "GameGUI.SelectFreeCompanyChestCrystals(index?: integer): boolean, string",
        summary = "Select the crystals of the Free Company chest; they load within 3 s.",
        sideEffect = "Switches the window to the crystals.",
        call = function(state) return GameGUI.SelectFreeCompanyChestCrystals(state.windowIndex) end,
    },
    {
        name = "GameGUI.OpenFreeCompanyChestHistory",
        signature = "GameGUI.OpenFreeCompanyChestHistory(index?: integer): boolean, string",
        summary = "Open the history of the Free Company chest (FreeCompanyChestLog); Inventory.GetFreeCompanyChestHistory reads it.",
        sideEffect = "Opens the history window.",
        call = function(state) return GameGUI.OpenFreeCompanyChestHistory(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseFreeCompanyChestHistory",
        signature = "GameGUI.CloseFreeCompanyChestHistory(index?: integer): boolean, string",
        summary = "Close the history of the Free Company chest.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseFreeCompanyChestHistory(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseFreeCompanyChest",
        signature = "GameGUI.CloseFreeCompanyChest(index?: integer): boolean, string",
        summary = "Close the Free Company chest (FreeCompanyChest).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseFreeCompanyChest(state.windowIndex) end,
    },
    {
        name = "GameGUI.OpenPlantingItems",
        signature = "GameGUI.OpenPlantingItems(kind: \"soil\"|\"seed\", index?: integer): boolean, string",
        summary = "Open the menu of the soils or seeds in your bags in the planting window (HousingGardening). Position 1 is soil, 2 seed.",
        parameters = { row("kind", "\"soil\"|\"seed\"", "Which slot to fill.") },
        sideEffect = "Opens the item menu.",
        input = "position",
        call = function(state) return GameGUI.OpenPlantingItems(state.position == 2 and "seed" or "soil", state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectPlantingItem",
        signature = "GameGUI.SelectPlantingItem(itemId: integer): boolean, string",
        summary = "Choose an item of the open soil or seed menu.",
        parameters = { row("itemId", "integer", "Item row ID of a soil or seed; World.GetPlanting lists the offered ones.") },
        returns = { row("submitted", "boolean", "Values sent to the menu."),
            row("status", "string", "Submitted, NotOffered (the open menu does not hold the item), Unavailable or NativeFault.") },
        sideEffect = "Fills the slot and closes the menu.",
        input = "rewardItemId",
        call = function(state) return GameGUI.SelectPlantingItem(state.rewardItemId) end,
    },
    {
        name = "GameGUI.ConfirmPlanting",
        signature = "GameGUI.ConfirmPlanting(index?: integer): boolean, string",
        summary = "Press Confirm in the planting window once soil and seed are chosen; GameGUI.GetWorkshopQuestion then says \"plant\".",
        sideEffect = "Opens the question that plants the seed.",
        call = function(state) return GameGUI.ConfirmPlanting(state.windowIndex) end,
    },
    {
        name = "GameGUI.ClosePlanting",
        signature = "GameGUI.ClosePlanting(index?: integer): boolean, string",
        summary = "Close the planting window (HousingGardening) without planting.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.ClosePlanting(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseArmoire",
        signature = "GameGUI.CloseArmoire(index?: integer): boolean, string",
        summary = "Close the armoire's window (Cabinet to store, CabinetWithdraw to take out).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseArmoire(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseGlamourDresser",
        signature = "GameGUI.CloseGlamourDresser(index?: integer): boolean, string",
        summary = "Close the glamour dresser (MiragePrismPrismBox).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseGlamourDresser(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseMail",
        signature = "GameGUI.CloseMail(index?: integer): boolean, string",
        summary = "Close the mailbox (LetterList).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseMail(state.windowIndex) end,
    },
    {
        name = "GameGUI.ClosePartyFinder",
        signature = "GameGUI.ClosePartyFinder(index?: integer): boolean, string",
        summary = "Close the Party Finder (LookingForGroup).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.ClosePartyFinder(state.windowIndex) end,
    },
    {
        name = "GameGUI.ClosePartyFinderListing",
        signature = "GameGUI.ClosePartyFinderListing(index?: integer): boolean, string",
        summary = "Close the details of a recruitment (LookingForGroupDetail).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.ClosePartyFinderListing(state.windowIndex) end,
    },
    {
        name = "Shop.SelectExchangeTab",
        signature = "Shop.SelectExchangeTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a tab of a currency shop's exchange window (ShopExchangeCurrency).",
        parameters = { row("tab", "integer", "Position from 1, as ExchangeShop.CurrentTab counts it.") },
        sideEffect = "Switches the window's tab.",
        input = "position",
        call = function(state) return Shop.SelectExchangeTab(state.position, state.windowIndex) end,
    },
    {
        name = "Shop.CloseExchange",
        signature = "Shop.CloseExchange(index?: integer): boolean, string",
        summary = "Close the open exchange window: a currency shop's (ShopExchangeCurrency), a gear vendor's (InclusionShop) or a free shop's (FreeShop).",
        sideEffect = "Closes the window and ends the NPC's event.",
        call = function(state) return Shop.CloseExchange(state.windowIndex) end,
    },
    {
        name = "Shop.Exchange",
        signature = "Shop.Exchange(itemId: integer, quantity?: integer): boolean, string",
        summary = "Exchange currency for an item in the open currency shop or gear vendor window (InclusionShop) after the window's rules, or take one from a free shop (FreeShop). An item on another tab or series is looked for one step per call; call it once per update until it returns true.",
        parameters = { row("itemId", "integer", "Item row ID."), row("quantity", "integer?", "Default 1, at most the offer's InputLimit (a gear vendor: what its window allows, at most 99).") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Selecting (another tab or series is shown), Pending, NotListed, Rejected, NotEnoughCurrency, Unavailable or NativeFault.") },
        sideEffect = "The game asks to confirm; Shop.ConfirmPurchase answers it and spends the currency.",
        failure = "NotListed when no tab offers the item; Rejected over the offer's limit, for an owned unique item or a free shop's locked or owned item; Pending at a gear vendor until the last exchange arrived (3 s at most); Unavailable while no exchange window is open.",
        noWindowIndex = true,
        input = "exchangeItem",
        call = function(state) return Shop.Exchange(state.itemId, state.amount) end,
    },
    {
        name = "Shop.SelectInclusionTab",
        signature = "Shop.SelectInclusionTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a tab of a gear or scrip vendor's exchange window (InclusionShop); its series list goes back to the placeholder.",
        parameters = { row("tab", "integer", "Position from 1, as Shop.GetInclusionShop().CurrentTab counts it.") },
        sideEffect = "Switches the window's tab.",
        input = "position",
        call = function(state) return Shop.SelectInclusionTab(state.position, state.windowIndex) end,
    },
    {
        name = "Shop.SelectInclusionSeries",
        signature = "Shop.SelectInclusionSeries(series: integer, index?: integer): boolean, string",
        summary = "Show a series of the shown tab of a gear or scrip vendor's exchange window (InclusionShop).",
        parameters = { row("series", "integer", "List position from 1, the placeholder not counted.") },
        sideEffect = "Lists the series' rows.",
        input = "position",
        call = function(state) return Shop.SelectInclusionSeries(state.position, state.windowIndex) end,
    },
    {
        name = "Shop.ConfirmPurchase",
        signature = "Shop.ConfirmPurchase(yes?: boolean): boolean, string",
        summary = "Answer the shop's question after Shop.Buy or Shop.Exchange; at a gear or scrip vendor its ShopExchangeItemDialog. The catalog lists Shop.ConfirmPurchase(inclusion) and (inclusionCancel).",
        parameters = { row("yes", "boolean?", "Default true; false cancels the purchase.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Pending (no question yet), Unavailable (no purchase pending) or NativeFault.") },
        sideEffect = "Yes spends the gil or currency.",
        failure = "Unavailable while no purchase is pending.",
        noWindowIndex = true,
        input = "yes",
        call = function(state) return Shop.ConfirmPurchase(state.yes) end,
    },
    {
        name = "GameGUI.SelectCollectablesTab",
        signature = "GameGUI.SelectCollectablesTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a job tab of the Collectable Appraiser window (CollectablesShop): 1 Carpenter to 11 Fisher.",
        parameters = { row("tab", "integer", "Items.GetCollectableRewards Tab, 1 to 11.") },
        sideEffect = "Switches the window's tab.",
        input = "position",
        call = function(state) return GameGUI.SelectCollectablesTab(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectCollectableItem",
        signature = "GameGUI.SelectCollectableItem(itemIndex: integer, index?: integer): boolean, string",
        summary = "Choose a collectable of the shown tab by its row's Index (GameGUI.GetCollectablesShop); the window lists the carried pieces.",
        parameters = { row("itemIndex", "integer", "The row's Index, from 1; not its position in the list.") },
        sideEffect = "Shows the carried pieces of the item.",
        input = "position",
        call = function(state) return GameGUI.SelectCollectableItem(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.TradeCollectable",
        signature = "GameGUI.TradeCollectable(index?: integer): boolean, string",
        summary = "Press Trade in the Collectable Appraiser window: hand in the first carried piece of the chosen collectable.",
        sideEffect = "Hands in the piece for its reward; above the scrip cap the game asks first.",
        call = function(state) return GameGUI.TradeCollectable(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseCollectablesShop",
        signature = "GameGUI.CloseCollectablesShop(index?: integer): boolean, string",
        summary = "Close the Collectable Appraiser window.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseCollectablesShop(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseOceanFishingResult",
        signature = "GameGUI.CloseOceanFishingResult(index?: integer): boolean, string",
        summary = "Close the result window of an ocean fishing voyage (IKDResult).",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseOceanFishingResult(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectFirmamentSupplyTab",
        signature = "GameGUI.SelectFirmamentSupplyTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a job tab of the Firmament's Collectable Appraiser window (HWDSupply): 1 Carpenter to 8 Culinarian.",
        parameters = { row("tab", "integer", "1 Carpenter to 8 Culinarian.") },
        sideEffect = "Switches the window's tab.",
        input = "position",
        call = function(state) return GameGUI.SelectFirmamentSupplyTab(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectFirmamentSupplyItem",
        signature = "GameGUI.SelectFirmamentSupplyItem(itemIndex: integer, index?: integer): boolean, string",
        summary = "Choose a skybuilders' collectable by its row's Index (GameGUI.GetFirmamentSupply); with a piece carried the Request window opens.",
        parameters = { row("itemIndex", "integer", "The row's Index; not its position in the list.") },
        sideEffect = "Opens the Request window for one carried piece.",
        input = "position",
        call = function(state) return GameGUI.SelectFirmamentSupplyItem(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseFirmamentSupply",
        signature = "GameGUI.CloseFirmamentSupply(index?: integer): boolean, string",
        summary = "Close the Firmament's Collectable Appraiser window.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseFirmamentSupply(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectGathererInspectionTab",
        signature = "GameGUI.SelectGathererInspectionTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a job tab of the Firmament's gatherer inspection window (HWDGathereInspect): 1 Miner, 2 Botanist, 3 Fisher.",
        parameters = { row("tab", "integer", "1 Miner, 2 Botanist, 3 Fisher.") },
        sideEffect = "Switches the window's tab.",
        input = "position",
        call = function(state) return GameGUI.SelectGathererInspectionTab(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.FillGathererInspection",
        signature = "GameGUI.FillGathererInspection(index?: integer): boolean, string",
        summary = "Fill the gatherer inspection window's empty slots with carried Diadem materials of the shown tab.",
        sideEffect = "Puts carried materials into the window's slots.",
        call = function(state) return GameGUI.FillGathererInspection(state.windowIndex) end,
    },
    {
        name = "GameGUI.RequestGathererInspection",
        signature = "GameGUI.RequestGathererInspection(index?: integer): boolean, string",
        summary = "Hand in the materials in the gatherer inspection window's slots.",
        sideEffect = "Hands in the materials for approved items, scrips and experience; above the scrip cap the game asks first.",
        call = function(state) return GameGUI.RequestGathererInspection(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseGathererInspection",
        signature = "GameGUI.CloseGathererInspection(index?: integer): boolean, string",
        summary = "Close the gatherer inspection window.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseGathererInspection(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseQuickSynthesis",
        signature = "GameGUI.CloseQuickSynthesis(index?: integer): boolean, string",
        summary = "Close a finished quick synthesis window; open, it keeps the character in crafting state.",
        sideEffect = "Closes the quick synthesis window.",
        call = function(state) return GameGUI.CloseQuickSynthesis(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectSupplyTab",
        signature = "GameGUI.SelectSupplyTab(tab: integer, index?: integer): boolean, string",
        summary = "Show a tab of the Grand Company supply list.",
        parameters = { row("tab", "integer", "0 Supply, 1 Provisioning, 2 Expert Delivery.") },
        sideEffect = "Switches the list's tab.",
        input = "tab",
        call = function(state) return GameGUI.SelectSupplyTab(state.tab, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectSupplyMission",
        signature = "GameGUI.SelectSupplyMission(row: integer, index?: integer): boolean, string",
        summary = "Choose a row of the shown supply tab; the game opens the Request window for its items.",
        parameters = { row("row", "integer", "Row from 1 in the shown tab.") },
        sideEffect = "Opens the Request window.",
        input = "position",
        call = function(state) return GameGUI.SelectSupplyMission(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.DeliverSupply",
        signature = "GameGUI.DeliverSupply(index?: integer): boolean, string",
        summary = "Press Deliver in the Grand Company reward window that follows the hand-over; over the seal cap the game asks first.",
        sideEffect = "Delivers the mission's items.",
        call = function(state) return GameGUI.DeliverSupply(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseSupplyList",
        signature = "GameGUI.CloseSupplyList(index?: integer): boolean, string",
        summary = "Close the Grand Company supply list.",
        sideEffect = "Closes the list.",
        call = function(state) return GameGUI.CloseSupplyList(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectCustomDelivery",
        signature = "GameGUI.SelectCustomDelivery(row: integer, index?: integer): boolean, string",
        summary = "Choose a Custom Delivery request; the game opens the Request window for its collectable.",
        parameters = { row("row", "integer", "1 crafting, 2 gathering, 3 fishing.") },
        sideEffect = "Opens the Request window.",
        input = "position",
        call = function(state) return GameGUI.SelectCustomDelivery(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseCustomDelivery",
        signature = "GameGUI.CloseCustomDelivery(index?: integer): boolean, string",
        summary = "Close the Custom Delivery window.",
        sideEffect = "Closes the window.",
        call = function(state) return GameGUI.CloseCustomDelivery(state.windowIndex) end,
    },
    {
        name = "GameGUI.AcceptCustomDeliveryRank",
        signature = "GameGUI.AcceptCustomDeliveryRank(index?: integer): boolean, string",
        summary = "Accept the rewards of a Custom Delivery client's new rank.",
        sideEffect = "Takes the rewards and closes the window.",
        call = function(state) return GameGUI.AcceptCustomDeliveryRank(state.windowIndex) end,
    },
    {
        name = "GameGUI.ConfirmPromotion",
        signature = "GameGUI.ConfirmPromotion(index?: integer): boolean, string",
        summary = "Press Confirm in the Grand Company promotion window.",
        sideEffect = "Spends the seals and promotes.",
        call = function(state) return GameGUI.ConfirmPromotion(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectExchangeTier",
        signature = "GameGUI.SelectExchangeTier(tier: integer, index?: integer): boolean, string",
        summary = "Show a rank tier of the Grand Company seal exchange.",
        parameters = { row("tier", "integer", "1 to 3.") },
        sideEffect = "Switches the exchange's tier.",
        input = "tier",
        call = function(state) return GameGUI.SelectExchangeTier(state.tier, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectExchangeCategory",
        signature = "GameGUI.SelectExchangeCategory(category: integer, index?: integer): boolean, string",
        summary = "Show an item category of the Grand Company seal exchange: 1 Materiel.",
        parameters = { row("category", "integer", "1 to 4, the offer's SubCategory.") },
        sideEffect = "Switches the exchange's category.",
        input = "category",
        call = function(state) return GameGUI.SelectExchangeCategory(state.category, state.windowIndex) end,
    },
    {
        name = "GameGUI.ExchangeCompanyItem",
        signature = "GameGUI.ExchangeCompanyItem(row: integer, quantity: integer, index?: integer): boolean, string",
        summary = "Exchange seals for a row of the seal exchange; the game asks to confirm (GameGUI.AnswerYesNo).",
        parameters = { row("row", "integer", "Row from 1 in the shown list."), row("quantity", "integer", "1 to 999.") },
        sideEffect = "Opens the exchange question; Yes spends the seals.",
        input = "exchange",
        call = function(state) return GameGUI.ExchangeCompanyItem(state.position, state.amount, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseCompanyExchange",
        signature = "GameGUI.CloseCompanyExchange(index?: integer): boolean, string",
        summary = "Close the Grand Company seal exchange.",
        sideEffect = "Closes the exchange.",
        call = function(state) return GameGUI.CloseCompanyExchange(state.windowIndex) end,
    },
    {
        name = "GameGUI.AdvanceTalk",
        signature = "GameGUI.AdvanceTalk(index?: integer): boolean, string",
        summary = "Advance the visible Talk window to its next line.",
        sideEffect = "Advances the dialogue.",
        call = function(state) return GameGUI.AdvanceTalk(state.windowIndex) end,
    },
    {
        name = "GameGUI.ChoosePoint",
        signature = "GameGUI.ChoosePoint(point: integer, index?: integer): boolean, string",
        summary = "Look at a point of the PointMenu window, such as a stone pillar of a quest's scene.",
        parameters = { row("point", "integer", "1 to GameGUI.GetPointCount, in the window's button order.") },
        sideEffect = "The event talks about the point and shows the menu again.",
        input = "position",
        call = function(state) return GameGUI.ChoosePoint(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.RevealMiniCactpotSpot",
        signature = "GameGUI.RevealMiniCactpotSpot(spot: integer, index?: integer): boolean, string",
        summary = "Uncover a spot of the Mini Cactpot ticket.",
        parameters = { row("spot", "integer", "1 to 9, row by row from the top left.") },
        sideEffect = "Shows the spot's number.",
        input = "position",
        call = function(state) return GameGUI.RevealMiniCactpotSpot(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.ChooseMiniCactpotLine",
        signature = "GameGUI.ChooseMiniCactpotLine(line: integer, index?: integer): boolean, string",
        summary = "Choose the Mini Cactpot line to add up.",
        parameters = { row("line", "integer", "1 the diagonal from the top left, 2 to 4 the columns, 5 the diagonal from the top right, 6 to 8 the rows.") },
        sideEffect = "Ends the ticket; the game pays the line's MGP.",
        input = "position",
        call = function(state) return GameGUI.ChooseMiniCactpotLine(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseMiniCactpot",
        signature = "GameGUI.CloseMiniCactpot(index?: integer): boolean, string",
        summary = "Close the Mini Cactpot ticket.",
        sideEffect = "Closes the ticket; the broker offers the next one.",
        call = function(state) return GameGUI.CloseMiniCactpot(state.windowIndex) end,
    },
    {
        name = "GameGUI.BuyJumboCactpotTicket",
        signature = "GameGUI.BuyJumboCactpotTicket(number: integer, index?: integer): boolean, string",
        summary = "Enter a Jumbo Cactpot ticket number; the game asks to confirm the price (GameGUI.AnswerYesNo).",
        parameters = { row("number", "integer", "0 to 9999.") },
        sideEffect = "Opens the price question; Yes spends the MGP.",
        input = "ticketNumber",
        call = function(state) return GameGUI.BuyJumboCactpotTicket(state.ticketNumber, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseJumboCactpotResults",
        signature = "GameGUI.CloseJumboCactpotResults(index?: integer): boolean, string",
        summary = "Close the Jumbo Cactpot ticket list with its prizes.",
        sideEffect = "Closes the list.",
        call = function(state) return GameGUI.CloseJumboCactpotResults(state.windowIndex) end,
    },
    {
        name = "GameGUI.OpenFashionReport",
        signature = "GameGUI.OpenFashionReport(): boolean, string",
        summary = "Ask the server for the Fashion Report, as the Timers window's button does.",
        sideEffect = "Opens the Fashion Report window, or closes an open one, and fills Quest.GetFashionReport.",
        noWindowIndex = true,
        call = function() return GameGUI.OpenFashionReport() end,
    },
    {
        name = "Duty.IslandSanctuary.RequestSchedule",
        signature = "Duty.IslandSanctuary.RequestSchedule(cycle: integer): boolean, string",
        summary = "Ask the server for the workshops' crafts of a cycle.",
        parameters = { row("cycle", "integer", "0 to 6 this season, 7 to 13 the next.") },
        sideEffect = "Fills Duty.IslandSanctuary.GetSchedule.",
        failure = islandFailure,
        input = "island1",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.RequestSchedule(state.island1) end,
    },
    {
        name = "Quest.AcceptHuntBill",
        signature = "Quest.AcceptHuntBill(typeId: integer): boolean, string",
        summary = "Take the hunt bill a board offers for one kind.",
        parameters = { row("typeId", "integer", "MobHuntOrderType row ID, from 0; see Quest.GetHuntBills.") },
        sideEffect = "Replaces an unfinished bill of the kind without asking.",
        failure = "Locked, NotOffered, AlreadyCarried, NotFound or Unavailable.",
        input = "huntType",
        noWindowIndex = true,
        call = function(state) return Quest.AcceptHuntBill(state.huntType) end,
    },
    {
        name = "Quest.AbandonHuntBill",
        signature = "Quest.AbandonHuntBill(typeId: integer): boolean, string",
        summary = "Discard the carried hunt bill of one kind.",
        parameters = { row("typeId", "integer", "MobHuntOrderType row ID, from 0; see Quest.GetHuntBills.") },
        sideEffect = "The bill's kills are lost.",
        failure = "NotCarried, NotFound or Unavailable.",
        input = "huntType",
        noWindowIndex = true,
        call = function(state) return Quest.AbandonHuntBill(state.huntType) end,
    },
    {
        name = "Duty.AddLogosMneme",
        signature = "Duty.AddLogosMneme(mnemeId: integer): boolean, string",
        summary = "Put a mneme into the Logos Manipulator.",
        parameters = { row("mnemeId", "integer", "EurekaMagiciteItem row ID; see Duty.Eureka:GetLogos.") },
        sideEffect = "Adds it to the chosen array, or to the other one when that is full.",
        failure = "Busy, Full, NotFound or Unavailable.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Duty.AddLogosMneme(state.position) end,
    },
    {
        name = "Duty.ClearLogosMnemes",
        signature = "Duty.ClearLogosMnemes(): boolean, string",
        summary = "Take every mneme out of the Logos Manipulator again.",
        sideEffect = "Empties both arrays; nothing is used up.",
        failure = "Busy or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.ClearLogosMnemes() end,
    },
    {
        name = "Duty.MixLogosMnemes",
        signature = "Duty.MixLogosMnemes(): boolean, string",
        summary = "Mix the mnemes in the Logos Manipulator.",
        sideEffect = "Uses the mnemes up.",
        failure = "Busy, Empty or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.MixLogosMnemes() end,
    },
    {
        name = "Duty.StoreLogosActions",
        signature = "Duty.StoreLogosActions(): boolean, string",
        summary = "Keep the mixed logos actions.",
        sideEffect = "Stores them in a free slot, or asks for the slot to replace.",
        failure = "NotReady or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.StoreLogosActions() end,
    },
    {
        name = "Duty.ReplaceLogosActions",
        signature = "Duty.ReplaceLogosActions(slot: integer): boolean, string",
        summary = "Choose the held logos actions the mixed ones replace.",
        parameters = { row("slot", "integer", "Position in Duty.Eureka:GetLogos().Slots, from 1.") },
        sideEffect = "The game asks to confirm (GameGUI.AnswerYesNo); Yes loses the held ones.",
        failure = "NotReady, NotFound or Unavailable.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Duty.ReplaceLogosActions(state.position) end,
    },
    {
        name = "Duty.DiscardLogosResult",
        signature = "Duty.DiscardLogosResult(): boolean, string",
        summary = "Throw the mixed logos actions away.",
        sideEffect = "The game asks to confirm (GameGUI.AnswerYesNo); Yes loses them.",
        failure = "NotReady or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.DiscardLogosResult() end,
    },
    {
        name = "Duty.ContinueLogosMixing",
        signature = "Duty.ContinueLogosMixing(): boolean, string",
        summary = "Empty the Logos Manipulator for the next mix after one that left nothing to store.",
        sideEffect = "Shows the empty arrays again.",
        failure = "NotReady or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.ContinueLogosMixing() end,
    },
    {
        name = "Duty.CloseLogosManipulator",
        signature = "Duty.CloseLogosManipulator(): boolean, string",
        summary = "Close the Logos Manipulator.",
        sideEffect = "Closes the window.",
        failure = "Busy or Unavailable.",
        noWindowIndex = true,
        call = function() return Duty.CloseLogosManipulator() end,
    },
    {
        name = "Duty.IslandSanctuary.EntrustPlot",
        signature = "Duty.IslandSanctuary.EntrustPlot(plot: integer, seedItemId: integer): boolean, string",
        summary = "Entrust a plot of the cropland to the caretaker.",
        parameters = { row("plot", "integer", "1 to 20."), row("seedItemId", "integer", "Item row ID of island seeds.") },
        sideEffect = "Costs cowries every day.",
        failure = islandFailure,
        input = "island2",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.EntrustPlot(state.island1, state.island2) end,
    },
    {
        name = "Duty.IslandSanctuary.DismissPlotCare",
        signature = "Duty.IslandSanctuary.DismissPlotCare(plot: integer): boolean, string",
        summary = "End the caretaker's work on a plot.",
        parameters = { row("plot", "integer", "1 to 20.") },
        sideEffect = "Ends the care.",
        failure = islandFailure,
        input = "island1",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.DismissPlotCare(state.island1) end,
    },
    {
        name = "Duty.IslandSanctuary.CollectCrops",
        signature = "Duty.IslandSanctuary.CollectCrops(plot: integer, dismissCare: boolean): boolean, string",
        summary = "Collect the crops the caretaker gathered on a plot.",
        parameters = { row("plot", "integer", "1 to 20."), row("dismissCare", "boolean", "Also end the caretaker's work on it.") },
        sideEffect = "Moves the crops to the isleventory.",
        failure = islandFailure,
        input = "plotDismiss",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.CollectCrops(state.island1, state.yes) end,
    },
    {
        name = "Duty.IslandSanctuary.EntrustAnimal",
        signature = "Duty.IslandSanctuary.EntrustAnimal(entityId: integer, feedItemId: integer): boolean, string",
        summary = "Entrust an animal to the caretaker.",
        parameters = { row("entityId", "integer", "EntityId from GetAnimals."), row("feedItemId", "integer", "37612 to 37614.") },
        sideEffect = "Costs cowries every day.",
        failure = islandFailure,
        input = "island2",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.EntrustAnimal(state.island1, state.island2) end,
    },
    {
        name = "Duty.IslandSanctuary.DismissAnimalCare",
        signature = "Duty.IslandSanctuary.DismissAnimalCare(entityId: integer): boolean, string",
        summary = "End the caretaker's work on an animal.",
        parameters = { row("entityId", "integer", "EntityId from GetAnimals.") },
        sideEffect = "Ends the care.",
        failure = islandFailure,
        input = "island1",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.DismissAnimalCare(state.island1) end,
    },
    {
        name = "Duty.IslandSanctuary.CollectLeavings",
        signature = "Duty.IslandSanctuary.CollectLeavings(entityId: integer): boolean, string",
        summary = "Collect the leavings the caretaker gathered from an animal.",
        parameters = { row("entityId", "integer", "EntityId from GetAnimals.") },
        sideEffect = "Moves the leavings to the isleventory.",
        failure = islandFailure,
        input = "island1",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.CollectLeavings(state.island1) end,
    },
    {
        name = "Duty.IslandSanctuary.CollectGranary",
        signature = "Duty.IslandSanctuary.CollectGranary(granary: integer): boolean, string",
        summary = "Collect what a granary's expedition brought.",
        parameters = { row("granary", "integer", "1 or 2.") },
        sideEffect = "Moves the materials to the isleventory.",
        failure = islandFailure,
        input = "island1",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.CollectGranary(state.island1) end,
    },
    {
        name = "Duty.IslandSanctuary.SendExpedition",
        signature = "Duty.IslandSanctuary.SendExpedition(granary: integer, areaId: integer, days: integer): boolean, string",
        summary = "Send a granary's expedition.",
        parameters = { row("granary", "integer", "1 or 2."), row("areaId", "integer", "MJIStockyardManagementArea row ID, from 0."), row("days", "integer", "1 to 7.") },
        sideEffect = "Costs cowries per day.",
        failure = islandFailure,
        input = "island3",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.SendExpedition(state.island1, state.island2, state.island3) end,
    },
    {
        name = "Duty.IslandSanctuary.ScheduleCraft",
        signature = "Duty.IslandSanctuary.ScheduleCraft(workshop: integer, cycle: integer, hour: integer, craftObjectId: integer): boolean, string",
        summary = "Put a craft on a workshop's agenda.",
        parameters = { row("workshop", "integer", "1 to 4."), row("cycle", "integer", "0 to 6 this season, 7 to 13 the next."), row("hour", "integer", "0 to 23."), row("craftObjectId", "integer", "MJICraftworksObject row ID.") },
        sideEffect = "Changes the agenda.",
        failure = islandFailure,
        input = "island4",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.ScheduleCraft(state.island1, state.island2, state.island3, state.island4) end,
    },
    {
        name = "Duty.IslandSanctuary.CancelCraft",
        signature = "Duty.IslandSanctuary.CancelCraft(workshop: integer, cycle: integer, hour: integer, craftObjectId: integer): boolean, string",
        summary = "Take a craft off a workshop's agenda.",
        parameters = { row("workshop", "integer", "1 to 4."), row("cycle", "integer", "0 to 6 this season, 7 to 13 the next."), row("hour", "integer", "0 to 23."), row("craftObjectId", "integer", "MJICraftworksObject row ID.") },
        sideEffect = "Changes the agenda.",
        failure = islandFailure,
        input = "island4",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.CancelCraft(state.island1, state.island2, state.island3, state.island4) end,
    },
    {
        name = "Duty.IslandSanctuary.SetRestCycles",
        signature = "Duty.IslandSanctuary.SetRestCycles(first: integer, second: integer, nextFirst: integer, nextSecond: integer): boolean, string",
        summary = "Set the workshops' rest cycles of this season and the next.",
        parameters = { row("first", "integer", "0 to 6."), row("second", "integer", "0 to 6."), row("nextFirst", "integer", "7 to 13."), row("nextSecond", "integer", "7 to 13.") },
        sideEffect = "Changes the rest cycles.",
        failure = islandFailure,
        input = "island4",
        noWindowIndex = true,
        call = function(state) return Duty.IslandSanctuary.SetRestCycles(state.island1, state.island2, state.island3, state.island4) end,
    },
    {
        name = "Duty.IslandSanctuary.SelectBuilding",
        signature = "Duty.IslandSanctuary.SelectBuilding(position: integer, index?: integer): boolean, string",
        summary = "Select a facility or landmark in the construction window.",
        parameters = { row("position", "integer", "From 1.") },
        sideEffect = "Changes the selection.",
        input = "island1",
        call = function(state) return Duty.IslandSanctuary.SelectBuilding(state.island1, state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.ConfirmBuilding",
        signature = "Duty.IslandSanctuary.ConfirmBuilding(index?: integer): boolean, string",
        summary = "Press the construction window's button.",
        sideEffect = "Uses the materials; the game may ask first.",
        call = function(state) return Duty.IslandSanctuary.ConfirmBuilding(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.SelectExportTab",
        signature = "Duty.IslandSanctuary.SelectExportTab(tab: integer, index?: integer): boolean, string",
        summary = "Select a tab of the export window.",
        parameters = { row("tab", "integer", "1 to 4.") },
        sideEffect = "Changes the shown list.",
        input = "island1",
        call = function(state) return Duty.IslandSanctuary.SelectExportTab(state.island1, state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.SelectExportItem",
        signature = "Duty.IslandSanctuary.SelectExportItem(position: integer, index?: integer): boolean, string",
        summary = "Open the export quantity of a row of the shown tab.",
        parameters = { row("position", "integer", "From 1.") },
        sideEffect = "Opens the quantity window.",
        input = "island1",
        call = function(state) return Duty.IslandSanctuary.SelectExportItem(state.island1, state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.ConfirmExport",
        signature = "Duty.IslandSanctuary.ConfirmExport(quantity: integer, index?: integer): boolean, string",
        summary = "Export that many of the chosen item.",
        parameters = { row("quantity", "integer", "1 to 999.") },
        sideEffect = "Trades the items for cowries; the game may ask first.",
        input = "island1",
        call = function(state) return Duty.IslandSanctuary.ConfirmExport(state.island1, state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.SelectBulkExport",
        signature = "Duty.IslandSanctuary.SelectBulkExport(keep: integer, index?: integer): boolean, string",
        summary = "Open the bulk export of the shown tab.",
        parameters = { row("keep", "integer", "How many of each item stay, 0 to 999.") },
        sideEffect = "Opens the bulk export window.",
        input = "island1",
        call = function(state) return Duty.IslandSanctuary.SelectBulkExport(state.island1, state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.ConfirmBulkExport",
        signature = "Duty.IslandSanctuary.ConfirmBulkExport(index?: integer): boolean, string",
        summary = "Export what the bulk export window lists.",
        sideEffect = "Trades the items for cowries.",
        call = function(state) return Duty.IslandSanctuary.ConfirmBulkExport(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.CloseBuilding",
        signature = "Duty.IslandSanctuary.CloseBuilding(index?: integer): boolean, string",
        summary = "Close the construction window without building.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.IslandSanctuary.CloseBuilding(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.CloseSchedule",
        signature = "Duty.IslandSanctuary.CloseSchedule(index?: integer): boolean, string",
        summary = "Close the workshops' agenda window.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.IslandSanctuary.CloseSchedule(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.CloseExport",
        signature = "Duty.IslandSanctuary.CloseExport(index?: integer): boolean, string",
        summary = "Close the export window.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.IslandSanctuary.CloseExport(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.CancelExport",
        signature = "Duty.IslandSanctuary.CancelExport(index?: integer): boolean, string",
        summary = "Close the export quantity without exporting.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.IslandSanctuary.CancelExport(state.windowIndex) end,
    },
    {
        name = "Duty.IslandSanctuary.CancelBulkExport",
        signature = "Duty.IslandSanctuary.CancelBulkExport(index?: integer): boolean, string",
        summary = "Close the bulk export without exporting.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.IslandSanctuary.CancelBulkExport(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectGuildLeveCategory",
        signature = "GameGUI.SelectGuildLeveCategory(category: integer, index?: integer): boolean, string",
        summary = "Choose one of the levemete list's three category buttons, from 1.",
        parameters = { row("category", "integer", "1 to 3.") },
        sideEffect = "Changes the shown list.",
        input = "category",
        call = function(state) return GameGUI.SelectGuildLeveCategory(state.category, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectGuildLeveClass",
        signature = "GameGUI.SelectGuildLeveClass(tab: integer, index?: integer): boolean, string",
        summary = "Choose the levemete list's class tab; for tradecraft tab = ClassJob - 7 (1 Carpenter to 8 Culinarian).",
        parameters = { row("tab", "integer", "1 to 8.") },
        sideEffect = "Changes the shown list.",
        input = "leveClass",
        call = function(state) return GameGUI.SelectGuildLeveClass(state.leveClass, state.windowIndex) end,
    },
    {
        name = "GameGUI.ShowGuildLeve",
        signature = "GameGUI.ShowGuildLeve(leveId: integer, index?: integer): boolean, string",
        summary = "Show a leve the levemete's list offers in its detail pane; Unavailable for another leve.",
        parameters = { row("leveId", "integer", "Leve row ID.") },
        sideEffect = "Changes the detail pane.",
        input = "leveId",
        call = function(state) return GameGUI.ShowGuildLeve(state.leveId, state.windowIndex) end,
    },
    {
        name = "GameGUI.AcceptLeve",
        signature = "GameGUI.AcceptLeve(leveId: integer, index?: integer): boolean, string",
        summary = "Accept the leve the levemete's list shows.",
        parameters = { row("leveId", "integer", "Leve row ID of the shown leve.") },
        sideEffect = "Accepts the leve and spends its leve allowances.",
        input = "leveId",
        call = function(state) return GameGUI.AcceptLeve(state.leveId, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseGuildLeve",
        signature = "GameGUI.CloseGuildLeve(index?: integer): boolean, string",
        summary = "Close the levemete's list of leves, back to the levemete's menu.",
        sideEffect = "Closes the list.",
        call = function(state) return GameGUI.CloseGuildLeve(state.windowIndex) end,
    },
    {
        name = "CosmicExploration.OpenMissions",
        signature = "CosmicExploration.OpenMissions(): boolean, string",
        summary = "Press the Cosmic Exploration HUD's mission button: the mission list, or the current mission's window during one.",
        sideEffect = "Opens a window; the first opening asks about the Exploration Guide.",
        call = function() return CosmicExploration.OpenMissions() end,
    },
    {
        name = "CosmicExploration.ChooseMission",
        signature = "CosmicExploration.ChooseMission(missionUnitId: integer): boolean, string",
        summary = "Choose a listed Stellar Mission; the game asks with SelectYesno before it starts.",
        parameters = { row("missionUnitId", "integer", "WKSMissionUnit row, 1 to 65535.") },
        sideEffect = "Asks to start the mission.",
        input = "missionUnitId",
        call = function(state) return CosmicExploration.ChooseMission(state.missionUnitId) end,
    },
    {
        name = "CosmicExploration.CloseMissions",
        signature = "CosmicExploration.CloseMissions(): boolean, string",
        summary = "Close the Stellar Mission list.",
        sideEffect = "Closes the list.",
        call = function() return CosmicExploration.CloseMissions() end,
    },
    {
        name = "CosmicExploration.ReportMission",
        signature = "CosmicExploration.ReportMission(): boolean, string",
        summary = "Press Report in the current Stellar Mission's window.",
        sideEffect = "Ends the mission with its rating.",
        call = function() return CosmicExploration.ReportMission() end,
    },
    {
        name = "CosmicExploration.AbandonMission",
        signature = "CosmicExploration.AbandonMission(): boolean, string",
        summary = "Press Abandon in the current Stellar Mission's window; the game asks with SelectYesno.",
        sideEffect = "Asks to abandon the mission.",
        call = function() return CosmicExploration.AbandonMission() end,
    },
    {
        name = "CosmicExploration.CloseMission",
        signature = "CosmicExploration.CloseMission(): boolean, string",
        summary = "Close the current Stellar Mission's window.",
        sideEffect = "Closes the window.",
        call = function() return CosmicExploration.CloseMission() end,
    },
    {
        name = "CosmicExploration.ChoosePlanet",
        signature = "CosmicExploration.ChoosePlanet(position: integer): boolean, string",
        summary = "Choose a planet in Drivingway's planet window (WKSPlanetSelect); the game asks to confirm. Not checked in the game yet.",
        parameters = { row("position", "integer", "Position from 1 in CosmicExploration.GetPlanetList.") },
        sideEffect = "Opens the travel question.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return CosmicExploration.ChoosePlanet(state.position) end,
    },
    {
        name = "CosmicExploration.ClosePlanets",
        signature = "CosmicExploration.ClosePlanets(): boolean, string",
        summary = "Close Drivingway's planet window (WKSPlanetSelect). Not checked in the game yet.",
        sideEffect = "Closes the window.",
        noWindowIndex = true,
        call = function() return CosmicExploration.ClosePlanets() end,
    },
    {
        name = "GameGUI.SelectJournalLeve",
        signature = "GameGUI.SelectJournalLeve(leveId: integer, index?: integer): boolean, string",
        summary = "Select an accepted leve in the open journal; Quest.InitiateLeve starts only the selected leve.",
        parameters = { row("leveId", "integer", "Leve row ID of an accepted leve.") },
        sideEffect = "Selects the leve in the journal.",
        input = "leveId",
        call = function(state) return GameGUI.SelectJournalLeve(state.leveId, state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseJournalDetail",
        signature = "GameGUI.CloseJournalDetail(index?: integer): boolean, string",
        summary = "Close the JournalDetail window.",
        sideEffect = "Closes the detail.",
        call = function(state) return GameGUI.CloseJournalDetail(state.windowIndex) end,
    },
    {
        name = "GameGUI.CloseHowTo",
        signature = "GameGUI.CloseHowTo(index?: integer): boolean, string",
        summary = "Close the HowTo tutorial pages.",
        sideEffect = "Closes the pages.",
        call = function(state) return GameGUI.CloseHowTo(state.windowIndex) end,
    },
    {
        name = "Crafting.SelectRecipe",
        signature = "Crafting.SelectRecipe(index: integer): boolean, string",
        summary = "Select a row of the open notebook: an agent event in the Cosmic Exploration notebook; the crafting log opens the recipe instead.",
        parameters = { row("index", "integer", "List position from 1.") },
        sideEffect = "Selects the recipe.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Crafting.SelectRecipe(state.position) end,
    },
    {
        name = "Crafting.Start",
        signature = "Crafting.Start(): boolean, string",
        summary = "Press Synthesize for the selected recipe: the crafting log's or the Cosmic Exploration notebook's event.",
        sideEffect = "Starts a synthesis.",
        noWindowIndex = true,
        call = function() return Crafting.Start() end,
    },
    {
        name = "Crafting.StartTrial",
        signature = "Crafting.StartTrial(): boolean, string",
        summary = "Press Trial Synthesis in the crafting log.",
        sideEffect = "Starts a trial synthesis.",
        noWindowIndex = true,
        call = function() return Crafting.StartTrial() end,
    },
    {
        name = "Crafting.StartQuickSynthesis",
        signature = "Crafting.StartQuickSynthesis(quantity: integer, useHQ?: boolean): boolean, string",
        summary = "Start a quick synthesis of the selected crafting log recipe.",
        parameters = { row("quantity", "integer", "How many, within Crafting.GetMaxQuickSynthesisCount."), row("useHQ", "boolean?", "Use HQ materials.") },
        sideEffect = "Starts a quick synthesis.",
        input = "quick",
        noWindowIndex = true,
        call = function(state) return Crafting.StartQuickSynthesis(state.amount, state.yes) end,
    },
    {
        name = "Crafting.CancelSynthesis",
        signature = "Crafting.CancelSynthesis(): boolean, string",
        summary = "Press Quit in a running synthesis; the game may ask to confirm.",
        sideEffect = "Ends the synthesis.",
        noWindowIndex = true,
        call = function() return Crafting.CancelSynthesis() end,
    },
    {
        name = "Crafting.CancelQuickSynthesis",
        signature = "Crafting.CancelQuickSynthesis(): boolean, string",
        summary = "Press Quit in a running quick synthesis; it stops after the current item.",
        sideEffect = "Stops the quick synthesis.",
        noWindowIndex = true,
        call = function() return Crafting.CancelQuickSynthesis() end,
    },
    {
        name = "Gathering.GatherSlot",
        signature = "Gathering.GatherSlot(index: integer): boolean, string",
        summary = "Gather a slot of the open node, like clicking it.",
        parameters = { row("index", "integer", "Slot position from 1.") },
        sideEffect = "Uses one gathering attempt.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Gathering.GatherSlot(state.position) end,
    },
    {
        name = "Gathering.CloseNode",
        signature = "Gathering.CloseNode(): boolean, string",
        summary = "Leave the node; it keeps its remaining attempts.",
        sideEffect = "Closes the Gathering window.",
        noWindowIndex = true,
        call = function() return Gathering.CloseNode() end,
    },
    {
        name = "Gathering.Collect",
        signature = "Gathering.Collect(): boolean, string",
        summary = "Press Collect in the collectable window.",
        sideEffect = "Collects the collectable.",
        noWindowIndex = true,
        call = function() return Gathering.Collect() end,
    },
    {
        name = "Gathering.ReturnToList",
        signature = "Gathering.ReturnToList(): boolean, string",
        summary = "Leave the collectable window for the node's item list.",
        sideEffect = "Closes the collectable window.",
        noWindowIndex = true,
        call = function() return Gathering.ReturnToList() end,
    },
    {
        name = "Fishing.ExitSpearfishing",
        signature = "Fishing.ExitSpearfishing(): boolean, string",
        summary = "Leave spearfishing through the SpearFishing window's exit control.",
        sideEffect = "Ends spearfishing.",
        noWindowIndex = true,
        call = function() return Fishing.ExitSpearfishing() end,
    },
    {
        name = "Travel.SelectWorldTravelCategory",
        signature = "Travel.SelectWorldTravelCategory(position: integer): boolean, string",
        summary = "Select a data center category in the world visit window.",
        parameters = { row("position", "integer", "Category position in Agent.WorldTravel.GetState().Categories.") },
        sideEffect = "Shows that category's worlds.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Travel.SelectWorldTravelCategory(state.position) end,
    },
    {
        name = "Travel.SelectWorldTravelWorld",
        signature = "Travel.SelectWorldTravelWorld(position: integer): boolean, string",
        summary = "Select a world in the world visit window; the game then asks to confirm.",
        parameters = { row("position", "integer", "World position in Agent.WorldTravel.GetState().Worlds.") },
        sideEffect = "Opens the world visit confirmation.",
        input = "position",
        noWindowIndex = true,
        call = function(state) return Travel.SelectWorldTravelWorld(state.position) end,
    },
    {
        name = "Travel.CancelWorldTravel",
        signature = "Travel.CancelWorldTravel(): boolean, string",
        summary = "Decline the pending world visit confirmation.",
        sideEffect = "Cancels the world visit.",
        noWindowIndex = true,
        call = function() return Travel.CancelWorldTravel() end,
    },
    {
        name = "GameGUI.SelectMenuOption",
        signature = "GameGUI.SelectMenuOption(position: integer, index?: integer): boolean, string",
        summary = "Choose a SelectString option by its position; GameGUI.ChooseMenuOption goes by its text.",
        parameters = { row("position", "integer", "Position from 1 as the menu lists the options.") },
        sideEffect = "Chooses the option.",
        input = "position",
        call = function(state) return GameGUI.SelectMenuOption(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.ChooseItemMenuEntry",
        signature = "GameGUI.ChooseItemMenuEntry(texts: string|string[]): boolean, string, string?, integer?",
        summary = "Choose an entry of the open item menu (GameGUI.OpenItemMenu) by its text; here by its position in GameGUI.GetItemMenu.",
        parameters = { row("texts", "string|string[]", "Entry text, or several candidates; exact before contained.") },
        returns = { row("submitted", "boolean", "Choice sent."),
            row("status", "string", "Submitted, NotFound, Disabled (greyed out), Unavailable or NativeFault."),
            row("chosen", "string?", "The candidate text that matched."), row("position", "integer?", "The entry's position from 1.") },
        sideEffect = "Does what the entry does in the game, Discard included.",
        input = "position",
        noWindowIndex = true,
        call = function(state)
            local menu = GameGUI.GetItemMenu()
            local entry = menu and menu.Entries[state.position]
            if not entry then
                return false, menu and "NotFound" or "Unavailable"
            end
            return GameGUI.ChooseItemMenuEntry(entry.Text)
        end,
    },
    {
        name = "GameGUI.CloseItemMenu",
        signature = "GameGUI.CloseItemMenu(index?: integer): boolean, string",
        summary = "Close the open item menu (ContextMenu) without choosing.",
        sideEffect = "Closes the menu.",
        call = function(state) return GameGUI.CloseItemMenu(state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectIconMenuOption",
        signature = "GameGUI.SelectIconMenuOption(position: integer, index?: integer): boolean, string",
        summary = "Choose a SelectIconString option (ferries, lifts) by its position.",
        parameters = { row("position", "integer", "Position from 1 as the menu lists the options.") },
        sideEffect = "Chooses the option.",
        input = "position",
        call = function(state) return GameGUI.SelectIconMenuOption(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.SelectCutsceneOption",
        signature = "GameGUI.SelectCutsceneOption(position: integer, index?: integer): boolean, string",
        summary = "Choose a response in a cutscene's CutSceneSelectString menu by its position.",
        parameters = { row("position", "integer", "Position from 1 as the menu lists the responses.") },
        sideEffect = "Chooses the response; the cutscene goes on.",
        input = "position",
        call = function(state) return GameGUI.SelectCutsceneOption(state.position, state.windowIndex) end,
    },
    {
        name = "GameGUI.AnswerYesNo",
        signature = "GameGUI.AnswerYesNo(yes: boolean, index?: integer): boolean, string",
        summary = "Answer the SelectYesno prompt; the Log Out and Exit Game questions are left to the player. The catalog lists GameGUI.AnswerYesNo(true) and (false).",
        parameters = { row("yes", "boolean", "Yes or No.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no prompt, or the Log Out or Exit Game question) or NativeFault.") },
        sideEffect = "Answers the prompt.",
        input = "yes",
        call = function(state) return GameGUI.AnswerYesNo(state.yes, state.windowIndex) end,
    },
    {
        name = "GameGUI.AnswerSkipCutscene",
        signature = "GameGUI.AnswerSkipCutscene(yes: boolean, index?: integer): boolean, string",
        summary = "Answer the \"Skip cutscene?\" prompt or \"Skip?\" question (Escape during a cutscene). The catalog lists GameGUI.AnswerSkipCutscene(true) and (false).",
        parameters = { row("yes", "boolean", "Yes skips the cutscene.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no skip prompt shown) or NativeFault.") },
        sideEffect = "Yes ends the cutscene.",
        input = "yes",
        call = function(state) return GameGUI.AnswerSkipCutscene(state.yes, state.windowIndex) end,
    },
    {
        name = "GameGUI.ChooseSystemMenuCommand",
        signature = "GameGUI.ChooseSystemMenuCommand(mainCommandId: integer, index?: integer): boolean, string",
        summary = "Choose an entry of the open System menu (Escape menu) by its MainCommand row, in any client language.",
        parameters = { row("mainCommandId", "integer", "MainCommand row ID, such as 23 Log Out or 24 Exit Game.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, NotFound (no such entry), Unavailable (menu not open) or NativeFault.") },
        sideEffect = "Runs the entry; Log Out and Exit Game ask a SelectYesno first.",
        input = "mainCommandId",
        call = function(state) return GameGUI.ChooseSystemMenuCommand(state.mainCommandId, state.windowIndex) end,
    },
    {
        name = "GameGUI.LogOut",
        signature = "GameGUI.LogOut(): boolean, string",
        summary = "Log out to the title screen like the player: opens the System menu, chooses Log Out and answers Yes. Each call does the next step; call it once per update until it returns true.",
        returns = { row("submitted", "boolean", "True once Yes was answered."),
            row("status", "string", "Submitted, Opening (the System menu opens), Choosing (the question follows), NotFound, Unavailable or NativeFault.") },
        sideEffect = "Each press does one step; after Submitted the game logs out after its countdown.",
        failure = "Unavailable outside the game or without a key for the System menu.",
        noWindowIndex = true,
        call = function() return GameGUI.LogOut() end,
    },
    {
        name = "GameGUI.ConfirmDialogue",
        signature = "GameGUI.ConfirmDialogue(index?: integer): boolean, string",
        summary = "Press OK in the Dialogue window that shows a game error; read the error with GameGUI.GetDialogueError.",
        sideEffect = "After 90002 the game returns to the title screen; after 2002 it closes.",
        call = function(state) return GameGUI.ConfirmDialogue(state.windowIndex) end,
    },
    {
        name = "GameGUI.ConfirmOk",
        signature = "GameGUI.ConfirmOk(index?: integer): boolean, string",
        summary = "Press OK in the SelectOk notice.",
        sideEffect = "Closes the notice.",
        call = function(state) return GameGUI.ConfirmOk(state.windowIndex) end,
    },
    {
        name = "GameGUI.EnterNumber",
        signature = "GameGUI.EnterNumber(amount: integer, index?: integer): boolean, string",
        summary = "Enter an amount in the InputNumeric window and press OK; an amount outside its range is not sent.",
        parameters = { row("amount", "integer", "0 to 2147483647, within GameGUI.GetNumberRange().") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Rejected (outside the range), Unavailable or NativeFault.") },
        sideEffect = "Confirms the amount.",
        input = "amount",
        call = function(state) return GameGUI.EnterNumber(state.amount, state.windowIndex) end,
    },
    {
        name = "GameGUI.SubmitInputString",
        signature = "GameGUI.SubmitInputString(text: string, index?: integer): boolean, string",
        summary = "Enter a text in the InputString window, such as the chocobo's name, and press OK; the game then asks to confirm it.",
        parameters = { row("text", "string", "1 to 64 bytes; the window states its own limits, such as 2 to 20 letters for a chocobo.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable or NativeFault.") },
        sideEffect = "Confirms the text.",
        input = "text",
        call = function(state) return GameGUI.SubmitInputString(state.text, state.windowIndex) end,
    },
    {
        name = "GameGUI.CancelNumber",
        signature = "GameGUI.CancelNumber(index?: integer): boolean, string",
        summary = "Press Cancel in the InputNumeric window.",
        sideEffect = "Closes the window without an amount.",
        call = function(state) return GameGUI.CancelNumber(state.windowIndex) end,
    },
    {
        name = "Duty.ConfirmCommence",
        signature = "Duty.ConfirmCommence(index?: integer): boolean, string",
        summary = "Press Commence when the queued duty is ready.",
        sideEffect = "Enters the duty.",
        call = function(state) return Duty.ConfirmCommence(state.windowIndex) end,
    },
    {
        name = "Duty.ConfirmWithdraw",
        signature = "Duty.ConfirmWithdraw(index?: integer): boolean, string",
        summary = "Press Withdraw when the queued duty is ready.",
        sideEffect = "The game asks in a SelectYesno; withdrawing counts toward a daily registration penalty.",
        call = function(state) return Duty.ConfirmWithdraw(state.windowIndex) end,
    },
    {
        name = "Duty.ConfirmWait",
        signature = "Duty.ConfirmWait(index?: integer): boolean, string",
        summary = "Press Wait when the queued duty is ready.",
        sideEffect = "Answers the ready check with Wait.",
        call = function(state) return Duty.ConfirmWait(state.windowIndex) end,
    },
    {
        name = "Duty.RegisterKeyboundBrawler",
        signature = "Duty.RegisterKeyboundBrawler(index?: integer): boolean, string",
        summary = "Press Register in the Keybound Registrar's window.",
        sideEffect = "Registers for Keybound Brawler; the ready check follows.",
        call = function(state) return Duty.RegisterKeyboundBrawler(state.windowIndex) end,
    },
    {
        name = "Duty.CloseKeyboundResult",
        signature = "Duty.CloseKeyboundResult(index?: integer): boolean, string",
        summary = "Press OK in the Keybound Brawler result window.",
        sideEffect = "Closes the result window.",
        call = function(state) return Duty.CloseKeyboundResult(state.windowIndex) end,
    },
    {
        name = "Duty.ProceedQuestBattle",
        signature = "Duty.ProceedQuestBattle(difficulty: integer, index?: integer): boolean, string",
        summary = "Press Proceed at Very Easy difficulty in a solo quest battle's prompt.",
        parameters = { row("difficulty", "integer", "0 Normal, 1 Easy, 2 Very Easy.") },
        sideEffect = "Starts the quest battle.",
        call = function(state) return Duty.ProceedQuestBattle(2, state.windowIndex) end,
    },
    {
        name = "Duty.EnterDeepDungeon",
        signature = "Duty.EnterDeepDungeon(index?: integer): boolean, string",
        summary = "Press Enter in a deep dungeon's menu; its save slots open next.",
        sideEffect = "Opens the save slots.",
        call = function(state) return Duty.EnterDeepDungeon(state.windowIndex) end,
    },
    {
        name = "Duty.CloseDeepDungeonMenu",
        signature = "Duty.CloseDeepDungeonMenu(index?: integer): boolean, string",
        summary = "Close a deep dungeon's menu.",
        sideEffect = "Closes the window and ends the NPC's event.",
        call = function(state) return Duty.CloseDeepDungeonMenu(state.windowIndex) end,
    },
    {
        name = "Duty.CloseDeepDungeonSaves",
        signature = "Duty.CloseDeepDungeonSaves(index?: integer): boolean, string",
        summary = "Close a deep dungeon's save slots without choosing one.",
        sideEffect = "Closes the window; the dungeon's menu shows again.",
        call = function(state) return Duty.CloseDeepDungeonSaves(state.windowIndex) end,
    },
    {
        name = "Duty.AppraiseHoard",
        signature = "Duty.AppraiseHoard(index?: integer): boolean, string",
        summary = "Pick the first sack in a bishop's Lockbox list; the game then asks to confirm.",
        sideEffect = "Opens every sack of that kind once confirmed.",
        call = function(state) return Duty.AppraiseHoard(state.windowIndex) end,
    },
    {
        name = "Duty.CloseHoardList",
        signature = "Duty.CloseHoardList(index?: integer): boolean, string",
        summary = "Close a bishop's Lockbox list.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.CloseHoardList(state.windowIndex) end,
    },
    {
        name = "Duty.NextHoardResult",
        signature = "Duty.NextHoardResult(index?: integer): boolean, string",
        summary = "Press Next in an appraisal's result.",
        sideEffect = "Shows the next opened sack.",
        call = function(state) return Duty.NextHoardResult(state.windowIndex) end,
    },
    {
        name = "Duty.CloseHoardResult",
        signature = "Duty.CloseHoardResult(index?: integer): boolean, string",
        summary = "Press Close in an appraisal's result.",
        sideEffect = "Closes the window.",
        call = function(state) return Duty.CloseHoardResult(state.windowIndex) end,
    },
    {
        name = "Duty.ExitDeepDungeonResult",
        signature = "Duty.ExitDeepDungeonResult(index?: integer): boolean, string",
        summary = "Press Exit in a deep dungeon's results.",
        sideEffect = "Leaves the deep dungeon.",
        call = function(state) return Duty.ExitDeepDungeonResult(state.windowIndex) end,
    },
    {
        name = "Duty.SelectDeepDungeonSave",
        signature = "Duty.SelectDeepDungeonSave(slot: integer): boolean, string",
        summary = "Choose a deep dungeon save slot like the player.",
        parameters = { row("slot", "integer", "1 or 2.") },
        returns = { row("submitted", "boolean", "True once the slot was chosen."),
            row("status", "string", "Submitted, Unavailable, Rejected or NativeFault.") },
        sideEffect = "Chooses save slot 1 and closes the window.",
        failure = "Unavailable while the save window is closed.",
        noWindowIndex = true,
        call = function() return Duty.SelectDeepDungeonSave(1) end,
    },
    {
        name = "Duty.RegisterDutySupport",
        signature = "Duty.RegisterDutySupport(contentFinderConditionId: integer): boolean, string",
        summary = "Register for a duty with Duty Support like the player: opens the Duty Support window, chooses the duty's expansion tab and the duty, and presses Register. Each call does the next step; call it once per update until it returns true.",
        parameters = { row("contentFinderConditionId", "integer", "ContentFinderCondition row ID, such as 4 for Sastasha.") },
        returns = { row("submitted", "boolean", "True once Register was pressed."),
            row("status", "string", "Submitted, Opening, Selecting, NotListed, NotSupported, InParty, Unavailable or NativeFault.") },
        sideEffect = "Each press does one step; after Submitted the game shows the ready check for the duty.",
        failure = "NotListed when Duty Support does not offer the duty; InParty in a party (Duty Support runs only without one); Unavailable while the window cannot open.",
        noWindowIndex = true,
        input = "dutyId",
        call = function(state) return Duty.RegisterDutySupport(state.dutyId) end,
    },
    {
        name = "Party.AnswerPromote",
        signature = "Party.AnswerPromote(yes: boolean, index?: integer): boolean, string",
        summary = "Answer \"Promote <name> to party leader?\", which Party.Promote opens. The catalog lists Party.AnswerPromote(true) and (false).",
        parameters = { row("yes", "boolean", "Yes promotes the member.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no promote question shown) or NativeFault.") },
        sideEffect = "Yes makes the member party leader.",
        input = "yes",
        call = function(state) return Party.AnswerPromote(state.yes, state.windowIndex) end,
    },
    {
        name = "Party.AnswerKick",
        signature = "Party.AnswerKick(yes: boolean, index?: integer): boolean, string",
        summary = "Answer \"Kick <name> from party?\", which Party.Kick opens. The catalog lists Party.AnswerKick(true) and (false).",
        parameters = { row("yes", "boolean", "Yes removes the member.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no kick question shown) or NativeFault.") },
        sideEffect = "Yes removes the member from the party.",
        input = "yes",
        call = function(state) return Party.AnswerKick(state.yes, state.windowIndex) end,
    },
    {
        name = "Party.AnswerTeleportOffer",
        signature = "Party.AnswerTeleportOffer(yes: boolean, index?: integer): boolean, string",
        summary = "Answer another player's \"Accept Teleport to <aetheryte>?\" offer. The catalog lists Party.AnswerTeleportOffer(true) and (false).",
        parameters = { row("yes", "boolean", "Yes accepts the teleport.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no teleport offer shown) or NativeFault.") },
        sideEffect = "Yes teleports to the player who offered it.",
        input = "yes",
        call = function(state) return Party.AnswerTeleportOffer(state.yes, state.windowIndex) end,
    },
    {
        name = "Party.CloseReadyCheck",
        signature = "Party.CloseReadyCheck(index?: integer): boolean, string",
        summary = "Press Close in the ready-check result window, which stays open for the player who started the check.",
        sideEffect = "Closes the window.",
        call = function(state) return Party.CloseReadyCheck(state.windowIndex) end,
    },
    {
        name = "Player.AnswerReturnHome",
        signature = "Player.AnswerReturnHome(returnHome: boolean, index?: integer): boolean, string",
        summary = "Answer \"Return to <home point>?\" after death: OK or Wait. The catalog lists Player.AnswerReturnHome(true) and (false).",
        parameters = { row("returnHome", "boolean", "Yes presses OK, No presses Wait.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no return question shown) or NativeFault.") },
        sideEffect = "OK returns to the home point.",
        input = "yes",
        call = function(state) return Player.AnswerReturnHome(state.yes, state.windowIndex) end,
    },
    {
        name = "Duty.AnswerSealedArea",
        signature = "Duty.AnswerSealedArea(move: boolean, index?: integer): boolean, string",
        summary = "Answer \"Move immediately to sealed area?\" in a duty. The catalog lists Duty.AnswerSealedArea(true) and (false).",
        parameters = { row("move", "boolean", "Yes moves you to the others.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (another question or none) or NativeFault.") },
        sideEffect = "Yes moves you to the others.",
        input = "yes",
        call = function(state) return Duty.AnswerSealedArea(state.yes, state.windowIndex) end,
    },
    {
        name = "Duty.AnswerVote",
        signature = "Duty.AnswerVote(yes: boolean, index?: integer): boolean, string",
        summary = "Answer a Vote Dismiss or Vote Abandon. Duty.GetVote(index?) tells which: \"Dismiss\", \"Abandon\" or nil. The catalog lists Duty.AnswerVote(true) and (false).",
        parameters = { row("yes", "boolean", "Your vote.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no vote shown) or NativeFault.") },
        sideEffect = "Casts your vote and closes the window.",
        input = "yes",
        call = function(state) return Duty.AnswerVote(state.yes, state.windowIndex) end,
    },
    {
        name = "Duty.Commend",
        signature = "Duty.Commend(position: integer): boolean, string",
        summary = "Commend a player in the Player Commendation window, list or portraits. Duty.GetCommendCount() gives the number of players, nil while the window is closed.",
        parameters = { row("position", "integer", "Player from 1.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable or NativeFault.") },
        sideEffect = "Commends the first player and closes the window.",
        failure = "Unavailable while no commendation window is open.",
        noWindowIndex = true,
        call = function() return Duty.Commend(1) end,
    },
    {
        name = "Player.AnswerRaise",
        signature = "Player.AnswerRaise(accept: boolean, index?: integer): boolean, string",
        summary = "Accept or decline a raise. The catalog lists Player.AnswerRaise(true) and (false).",
        parameters = { row("accept", "boolean", "Yes accepts the raise.") },
        returns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable (no raise question shown) or NativeFault.") },
        sideEffect = "Yes revives you where you are.",
        input = "yes",
        call = function(state) return Player.AnswerRaise(state.yes, state.windowIndex) end,
    },
}

-- Every action takes the window occurrence as its last argument.
local indexParameter = row("index", "integer?", "Window occurrence, from 1; default 1.")
local windowIndexInput = { key = "windowIndex", label = "index", type = "int",
    tooltip = "Window occurrence, from 1, for windows the game shows more than once" }

-- The state keys a spec's `input` fills, in parameter order; one key named like
-- the input otherwise. `yes` is a checkbox and `text` a text field.
local inputKeys = {
    -- The numbers of an Island Sanctuary action, in its argument order.
    island1 = { "island1" },
    island2 = { "island1", "island2" },
    island3 = { "island1", "island2", "island3" },
    island4 = { "island1", "island2", "island3", "island4" },
    plotDismiss = { "island1", "yes" },
    quick = { "amount", "yes" },
    exchange = { "position", "amount" },
    exchangeItem = { "itemId", "amount" },
}

-- The inputs of an action, labelled with its parameter names.
local function actionInputs(spec)
    local inputs = {}
    if spec.input then
        for index, key in ipairs(inputKeys[spec.input] or { spec.input }) do
            local parameter = spec.parameters and spec.parameters[index]
            local inputType = "int"
            if key == "yes" then
                inputType = "bool"
            elseif key == "text" then
                inputType = "text"
            end
            inputs[#inputs + 1] = {
                key = key,
                label = parameter and parameter.name or key,
                type = inputType,
                tooltip = parameter and parameter.description,
            }
        end
    end
    if not spec.noWindowIndex then
        inputs[#inputs + 1] = windowIndexInput
    end
    return #inputs > 0 and inputs or nil
end

local specByAction = {}
for _, spec in ipairs(actionSpecs) do
    local id = "GameGUIActions." .. spec.name
    spec.action = spec.name
    specByAction[spec.name] = spec
    local parameters = {}
    for _, parameter in ipairs(spec.parameters or {}) do
        parameters[#parameters + 1] = parameter
    end
    if not spec.noWindowIndex then
        parameters[#parameters + 1] = indexParameter
    end
    group.members[#group.members + 1] = {
        id = id, name = spec.name, kind = "function",
        signature = spec.signature, summary = spec.summary,
        parameters = parameters, returns = spec.returns or windowActionReturns,
        sideEffect = spec.sideEffect,
        failure = spec.failure or "Unavailable while the window is not visible.",
        liveKey = id, action = spec.name,
        command = true,
        inputs = actionInputs(spec),
    }
end

group.members[#group.members + 1] = {
    id = "GameGUIActions.GetActions", name = "GameGUI.GetActions", kind = "function",
    signature = "GameGUI.GetActions(): Api.GameGUI.Action[]",
    summary = "Every action with its window and values for this region.",
    returns = { row("actions", "Api.GameGUI.Action[]", "Name, Window, Values, Close and Description.") },
    sideEffect = "Lists every action with its window and values.",
    liveKey = "GameGUIActions.GetActions",
    action = "listActions",
}

ApiExplorerRegistry.Register(group)

-- Per action name: "window  values  close", built when the list is read.
local function describe(entry)
    return entry.Window .. "  " .. entry.Values .. (entry.Close and "  close" or "")
end

function GameGuiActionsApiExplorer.Create(app, state)
    state.dataCenterId = 5
    state.position = 1
    state.tab = 0
    state.tier = 1
    state.leveClass = 1
    state.category = 1
    state.questId = 0
    state.rewardItemId = 0
    state.itemId = 0
    state.yes = true
    state.amount = 1
    state.text = "Choco"
    state.mainCommandId = 23
    state.dutyId = 4
    state.ticketNumber = 0
    state.leveId = 0
    state.missionUnitId = 1
    for index = 1, 4 do
        state["island" .. index] = 1
    end
    state.windowIndex = 1
    state.lastResult = ""
    state.listed = false
end

function GameGuiActionsApiExplorer.Apply(app, state, pending)
    if pending.dataCenterId ~= nil then
        state.dataCenterId = math.max(1, math.min(255, pending.dataCenterId))
    end
    if pending.position ~= nil then
        state.position = math.max(1, math.min(255, pending.position))
    end
    if pending.tab ~= nil then
        state.tab = math.max(0, math.min(2, pending.tab))
    end
    if pending.tier ~= nil then
        state.tier = math.max(1, math.min(3, pending.tier))
    end
    if pending.category ~= nil then
        state.category = math.max(1, math.min(4, pending.category))
    end
    if pending.leveClass ~= nil then
        state.leveClass = math.max(1, math.min(8, pending.leveClass))
    end
    if pending.questId ~= nil then
        state.questId = math.max(0, math.min(131071, pending.questId))
    end
    if pending.rewardItemId ~= nil then
        state.rewardItemId = math.max(0, pending.rewardItemId)
    end
    if pending.itemId ~= nil then
        state.itemId = math.max(0, pending.itemId)
    end
    if pending.ticketNumber ~= nil then
        state.ticketNumber = math.max(0, math.min(9999, pending.ticketNumber))
    end
    if pending.leveId ~= nil then
        state.leveId = math.max(0, math.min(65535, pending.leveId))
    end
    if pending.missionUnitId ~= nil then
        state.missionUnitId = math.max(1, math.min(65535, pending.missionUnitId))
    end
    for index = 1, 4 do
        local key = "island" .. index
        if pending[key] ~= nil then
            state[key] = math.max(0, pending[key])
        end
    end
    if pending.yes ~= nil then
        state.yes = pending.yes == true
    end
    if pending.amount ~= nil then
        state.amount = math.max(0, pending.amount)
    end
    if type(pending.text) == "string" then
        state.text = pending.text:sub(1, 64)
    end
    if pending.mainCommandId ~= nil then
        state.mainCommandId = math.max(1, pending.mainCommandId)
    end
    if pending.dutyId ~= nil then
        state.dutyId = math.max(1, pending.dutyId)
    end
    if pending.windowIndex ~= nil then
        state.windowIndex = math.max(1, math.min(16, pending.windowIndex))
    end
end

-- The action list and the region never change while the addon runs.
function GameGuiActionsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "GameGUIActions" or state.listed then
        return
    end
    state.listed = true
    local ok, actions = app:CheckedCall("GameGUIActions", "GameGUIActions.GetActions", GameGUI.GetActions)
    if not ok or not actions then
        app.live["GameGUIActions.GetActions"] = "Unavailable"
        return
    end
    app.live["GameGUIActions.GetActions"] = tostring(#actions) .. " actions"
    for _, entry in ipairs(actions) do
        app.live["GameGUIActions." .. entry.Name] = describe(entry)
    end
    -- The yes/no answers are listed once per answer.
    for _, name in ipairs({ "GameGUI.AnswerYesNo", "GameGUI.AnswerSkipCutscene", "Party.AnswerPromote", "Party.AnswerKick", "Party.AnswerTeleportOffer",
        "Player.AnswerReturnHome", "Player.AnswerRaise", "Duty.AnswerSealedArea", "Duty.AnswerVote" }) do
        local yes = app.live["GameGUIActions." .. name .. "(true)"]
        local no = app.live["GameGUIActions." .. name .. "(false)"]
        if yes and no then
            app.live["GameGUIActions." .. name] = "yes " .. yes .. " / no " .. no
        end
    end
    app.live["GameGUIActions.Duty.SelectDeepDungeonSave"] = app.live["GameGUIActions.Duty.SelectDeepDungeonSave(slot)"]
    local commendList = app.live["GameGUIActions.Duty.Commend(list)"]
    local commendPortraits = app.live["GameGUIActions.Duty.Commend(portraits)"]
    if commendList and commendPortraits then
        app.live["GameGUIActions.Duty.Commend"] = "list " .. commendList .. " / portraits " .. commendPortraits
    end
    -- One function with a crafting log and a Cosmic Exploration variant.
    local log = app.live["GameGUIActions.Crafting.Start(log)"]
    local cosmic = app.live["GameGUIActions.Crafting.Start(cosmic)"]
    if log and cosmic then
        app.live["GameGUIActions.Crafting.Start"] = "log " .. log .. " / cosmic " .. cosmic
    end
    local cosmicSelect = app.live["GameGUIActions.Crafting.SelectRecipe(cosmic)"]
    if cosmicSelect then
        app.live["GameGUIActions.Crafting.SelectRecipe"] = "cosmic " .. cosmicSelect .. " / log Crafting.OpenRecipe"
    end
    local exchangeOffer = app.live["GameGUIActions.Shop.Exchange(offer)"]
    local inclusionRow = app.live["GameGUIActions.Shop.Exchange(inclusionRow)"]
    if exchangeOffer then
        app.live["GameGUIActions.Shop.Exchange"] = "offer " .. exchangeOffer .. " / tabs Shop.SelectExchangeTab" ..
            (inclusionRow and (" / gear vendor row " .. inclusionRow) or "")
    end
    local confirmInclusion = app.live["GameGUIActions.Shop.ConfirmPurchase(inclusion)"]
    local cancelInclusion = app.live["GameGUIActions.Shop.ConfirmPurchase(inclusionCancel)"]
    if confirmInclusion and cancelInclusion then
        app.live["GameGUIActions.Shop.ConfirmPurchase"] = "gear vendor yes " .. confirmInclusion .. " / no " .. cancelInclusion .. " / else GameGUI.AnswerYesNo"
    end
    local closeCurrency = app.live["GameGUIActions.Shop.CloseExchange(currency)"]
    local closeInclusion = app.live["GameGUIActions.Shop.CloseExchange(inclusion)"]
    if closeCurrency and closeInclusion then
        app.live["GameGUIActions.Shop.CloseExchange"] = "currency " .. closeCurrency .. " / gear vendor " .. closeInclusion
    end
    -- Duty Support registration: its three window steps.
    local supportTab = app.live["GameGUIActions.Duty.RegisterDutySupport(tab)"]
    local supportSelect = app.live["GameGUIActions.Duty.RegisterDutySupport(select)"]
    local supportRegister = app.live["GameGUIActions.Duty.RegisterDutySupport(register)"]
    if supportTab and supportSelect and supportRegister then
        app.live["GameGUIActions.Duty.RegisterDutySupport"] = "tab " .. supportTab .. " / select " .. supportSelect .. " / register " .. supportRegister
    end
    -- Workshop planner: one catalog entry per sector count; the panel shows the single-row one.
    for _, name in ipairs({ "GameGUI.SelectWorkshopSectors", "GameGUI.PreviewWorkshopVoyage" }) do
        app.live["GameGUIActions." .. name] = app.live["GameGUIActions." .. name .. "(one)"]
    end
end

function GameGuiActionsApiExplorer.Execute(app, state, action)
    if action == "listActions" then
        local ok, result = app:CheckedCall("GameGUIActions", "GameGUIActions.GetActions", function()
            local list = App.TableResult({ "Name", "Window", "Values", "Close", "Description" })
            list.empty = "No actions."
            for _, entry in ipairs(GameGUI.GetActions()) do
                App.AddRow(list, entry.Name, entry.Window, entry.Values, entry.Close, entry.Description)
            end
            return list
        end)
        state.lastResult = ok and result or App.FormatResult(result)
        return
    end
    local spec = specByAction[action]
    if not spec then
        state.lastResult = "Unknown GameGUI action."
        return
    end
    local ok, submitted, status = app:CheckedCall("GameGUIActions", "GameGUIActions." .. spec.name, spec.call, state)
    if not ok then
        state.lastResult = App.FormatResult(submitted)
    else
        state.lastResult = app:ReturnsResult("GameGUIActions", action, submitted, status)
    end
end

group.create = GameGuiActionsApiExplorer.Create
group.apply = GameGuiActionsApiExplorer.Apply
group.refresh = GameGuiActionsApiExplorer.Refresh
group.execute = GameGuiActionsApiExplorer.Execute
end
