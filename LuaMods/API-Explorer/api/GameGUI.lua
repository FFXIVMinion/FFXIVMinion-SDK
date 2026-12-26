-- Window handles, window callbacks and command metadata. Agent monitoring lives on the Agent page.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GameGuiApiExplorer = {}

local group = {
    id = "GameGUI", icon = Icons.WindowMaximize or Icons.Desktop or Icons.Cube,
    source = "FFXIVMinion.d.lua / GameGUI",
    summary = "Game windows, window callbacks and raw commands.",
    tabs = {
        { id = "windows", label = "Windows" },
        { id = "callbacks", label = "Callbacks" },
        { id = "commands", label = "Commands" },
        { id = "itemMenu", label = "Item menu" },
    },
    members = {},
}
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description or "" }
end
local function add(tab, id, name, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end
local boolResult = { row("value", "boolean", "True or false.") }
local commandResult = { row("submitted", "boolean", "Command sent."),
    row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") }
local indexInput = { row("index", "integer", "Occurrence index, starting at 1.") }
add("windows", "GameGUI.GetWindow", "GetWindow",
    "GameGUI.GetWindow(name: string, index?: integer): Api.GameWindow?",
    "Find a loaded window.", { row("name", "string", "Window name."), indexInput[1] },
    { row("window", "Api.GameWindow?", "Window handle or nil.") }, "getWindow")
local getWindows = add("windows", "GameGUI.GetWindows", "GetWindows",
    "for window in GameGUI.GetWindows() do ... end",
    "Iterate loaded windows.", nil, { row("window", "Api.GameWindow", "Next window handle.") },
    "scanWindows")
getWindows.returnsLabel = "Yields"
getWindows.sideEffect = "Lists every loaded window; the Window choice above is updated too."
add("windows", "GameGUI.GetWindowNodes", "GetWindowNodes",
    "GameGUI.GetWindowNodes(name: string, index?: integer): Api.GameGUI.WindowNode[]?",
    "Read the ready window's node tree.", { row("name", "string", "Window name."), indexInput[1] },
    { row("nodes", "Api.GameGUI.WindowNode[]?", "Flat node list or nil.") }, "nodes")
local windowProperties = {
    { "Name", "string", "Window name." },
    { "NameIndex", "integer", "Occurrence index, starting at 1." },
    { "IsLoaded", "boolean", "Window is loaded; IsReady adds that its setup finished." },
    { "IsReady", "boolean", "Window is ready." },
    { "IsVisible", "boolean", "Window is visible." },
    { "Id", "integer?", "Window ID." },
    { "Flags", "integer?", "Window flags." },
    { "ValueCount", "integer?", "UI value count; nil when closed or not ready." },
}
local windowMethods = {
    { "GetPos", "integer?, integer?", "Screen position." },
    { "GetSize", "integer?, integer?", "Window size." },
}
for _, spec in ipairs(windowProperties) do
    local member = add("windows", "GameWindow." .. spec[1], spec[1],
        "window." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "GameWindow." .. spec[1])
    member.kind = "property"
end
for _, spec in ipairs(windowMethods) do
    add("windows", "GameWindow." .. spec[1], spec[1],
        "window:" .. spec[1] .. "(): " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "GameWindow." .. spec[1])
end
add("windows", "GameWindow.GetValue", "GetValue",
    "window:GetValue(index: integer): boolean|number|string|nil",
    "Read a UI value; 64-bit integers are decimal strings.",
    { row("index", "integer", "Value position, starting at 1.") },
    { row("value", "boolean|number|string|nil", "Value or nil.") }, "getValue")
add("windows", "GameWindow.FireCallback", "FireCallback",
    "window:FireCallback(values: Api.GameWindow.CallbackValue[], close?: boolean): boolean, string",
    "Send values to the selected window, like clicking one of its controls.",
    { row("values", "Api.GameWindow.CallbackValue[]", "{ {type, value}, ... }; at most 32. Example: {{3, 17}, {5, 5}}."),
      row("close", "boolean?", "Let the game hide or close the window.") },
    { row("submitted", "boolean", "Callback sent."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "fireCallback").failure =
    "Raises for invalid values. Submitted does not prove the game accepted them."
add("windows", "GameWindow.ReceiveEvent", "ReceiveEvent",
    "window:ReceiveEvent(eventType: integer, eventParam: integer): boolean, string",
    "Send an event to the selected window's own handler, as using one of its controls does; for buttons without a callback.",
    { row("eventType", "integer", "AtkEventType, 0 to 255; 25 is a button click."),
      row("eventParam", "integer", "Parameter the control is registered with, 0 or more.") },
    { row("submitted", "boolean", "Event sent."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "receiveEvent").failure =
    "Raises for invalid numbers. A handler that needs the event's target node returns NativeFault."

-- Window helpers of API-Lib. They read the window selected above; text uses the
-- Text field of each member.
local nameInput = row("name", "string", "Window name; this page uses the selected window.")
local clickResult = { row("submitted", "boolean", "Click sent."),
    row("status", "string", "Submitted, NotFound, Pending, Rejected or Unavailable.") }
add("windows", "GameGUI.NormalizeText", "NormalizeText",
    "GameGUI.NormalizeText(text: string): string",
    "Lowercase text without punctuation, for comparing window text with sheet text. API-Lib.",
    { row("text", "string", "Any text.") }, { row("normalized", "string", "Comparable text.") }, "normalizeText")
add("windows", "GameGUI.IsWindowVisible", "IsWindowVisible",
    "GameGUI.IsWindowVisible(name: string, index?: integer): boolean",
    "The window is loaded, ready and visible. API-Lib.", { nameInput, indexInput[1] }, boolResult, "isWindowVisible")
add("windows", "GameGUI.GetWindowTexts", "GetWindowTexts",
    "GameGUI.GetWindowTexts(name: string, index?: integer): table[]?",
    "Visible texts of the window, top to bottom. API-Lib.", { nameInput, indexInput[1] },
    { row("texts", "{ Text, X, Y, Width, Height }[]?", "New list; nil while the window is not ready.") }, "getWindowTexts")
add("windows", "GameGUI.GetErrorText", "GetErrorText",
    "GameGUI.GetErrorText(): string?",
    "The error message shown mid-screen for a refused action, such as \"Too far away.\". API-Lib.", nil,
    { row("text", "string?", "Plain text in the client's language; nil while none is shown.") }, "getErrorText")
add("windows", "GameGUI.FindWindowText", "FindWindowText",
    "GameGUI.FindWindowText(name: string, text: string, index?: integer): table?",
    "A visible text of the window: exact match first, then containment. API-Lib.",
    { nameInput, row("text", "string", "Text to find."), indexInput[1] },
    { row("node", "{ Text, X, Y, Width, Height }?", "Text and screen box; nil when not shown.") }, "findWindowText")
add("windows", "GameGUI.ClickWindowText", "ClickWindowText",
    "GameGUI.ClickWindowText(name: string, text: string, index?: integer): boolean, string",
    "Click a visible text with the mouse, as the player would. API-Lib.",
    { nameInput, row("text", "string", "Text to click."), indexInput[1] }, clickResult, "clickWindowText").sideEffect =
    "Moves the mouse and clicks in the game."
add("windows", "GameGUI.ChooseMenuOption", "ChooseMenuOption",
    "GameGUI.ChooseMenuOption(texts: string|string[], index?: integer): boolean, string, string?, integer?",
    "Choose a SelectString or SelectIconString option by its text, through the menu's callback. API-Lib.",
    { row("texts", "string|string[]", "Option text, or one text per client language.") },
    { clickResult[1], row("status", "string", "Submitted, NotFound, Pending, Rejected, Unavailable or NativeFault."),
        row("chosen", "string?", "The candidate text that matched."), row("position", "integer?", "Chosen option from 1; nil when the menu was clicked.") },
    "chooseMenuOption").sideEffect = "Chooses the menu option."
add("windows", "GameGUI.GetQuestRewardChoices", "GetQuestRewardChoices",
    "GameGUI.GetQuestRewardChoices(index?: integer): integer[]?",
    "Optional reward items of the visible JournalResult window. API-Lib.", nil,
    { row("items", "integer[]?", "Item row IDs in order; empty without a choice; nil while the window is not open.") }, "getQuestRewardChoices")
add("windows", "GameGUI.GetSupplyMissions", "GetSupplyMissions",
    "GameGUI.GetSupplyMissions(index?: integer): Api.GameGUI.SupplyMissions?",
    "The shown tab of the Grand Company supply list and its rows. API-Lib.", indexInput,
    { row("missions", "{ Tab, Rows }?", "Tab 0 Supply, 1 Provisioning, 2 Expert Delivery; each row: Row, ItemId, Name, Count, Experience, Seals, ClassJobId. Nil while the list is not open.") },
    "getSupplyMissions")
add("windows", "GameGUI.GetCustomDelivery", "GetCustomDelivery",
    "GameGUI.GetCustomDelivery(index?: integer): Api.GameGUI.CustomDelivery?",
    "The open Custom Delivery window: its client, the job it shows and its three requests. API-Lib.", indexInput,
    { row("delivery", "{ ClientId, ClassJobId, Rank, MaxRank, Satisfaction, NeededSatisfaction, Rows }?", "Each row: Row, ItemId, Name, Carried, Collectability (three thresholds), IsBonus, CanDeliver. Nil while the window is not open.") },
    "getCustomDelivery")
add("windows", "GameGUI.GetCollectablesShop", "GetCollectablesShop",
    "GameGUI.GetCollectablesShop(index?: integer): Api.GameGUI.CollectablesShop?",
    "The open Collectable Appraiser window: its job tab and the rows the job's level reaches. API-Lib.", indexInput,
    { row("shop", "{ Tab, Rows }?", "Tab 1 Carpenter to 11 Fisher; each row: Index, ItemId, IsHeader, Name, Carried. Nil while the window is not open.") },
    "getCollectablesShop")
add("windows", "GameGUI.GetFirmamentSupply", "GetFirmamentSupply",
    "GameGUI.GetFirmamentSupply(index?: integer): Api.GameGUI.FirmamentSupply?",
    "The open Firmament appraiser window (HWDSupply): its job tab and the rows of every restoration phase. API-Lib.", indexInput,
    { row("supply", "{ Tab, Rows }?", "Tab 1 Carpenter to 8 Culinarian; each row: Index, ItemId, IsHeader, Name. Nil while the window is not open.") },
    "getFirmamentSupply")
add("windows", "GameGUI.GetCompanyExchange", "GetCompanyExchange",
    "GameGUI.GetCompanyExchange(index?: integer): Api.GameGUI.CompanyExchange?",
    "The Grand Company seal exchange's shown list and the seals carried. API-Lib.", indexInput,
    { row("exchange", "{ Seals, Rows }?", "Each row: Row, ItemId, Name, Seals, Owned, RequiredRank, Available. Nil while the exchange is not open.") },
    "getCompanyExchange")
add("windows", "GameGUI.GetMiniCactpot", "GetMiniCactpot",
    "GameGUI.GetMiniCactpot(index?: integer): integer[]?, string?",
    "The Mini Cactpot ticket's numbers and what to do next. API-Lib.", indexInput,
    { row("numbers", "integer[]?", "Number at spots 1 to 9, row by row, 0 while hidden. Nil while no ticket is ready."),
        row("phase", "string?", "uncover, line or paid.") },
    "getMiniCactpot")
add("windows", "GameGUI.GetShownLeve", "GetShownLeve",
    "GameGUI.GetShownLeve(index?: integer): integer?",
    "The leve a levemete's list shows in its detail pane. API-Lib.", indexInput,
    { row("leveId", "integer?", "Leve row ID. Nil while the list is not open or shows none.") },
    "getShownLeve")
add("windows", "GameGUI.GetPointCount", "GetPointCount",
    "GameGUI.GetPointCount(index?: integer): integer?",
    "The number of points the PointMenu window offers to look at. API-Lib.", indexInput,
    { row("count", "integer?", "Points, in the window's button order. Nil while the window is not shown.") },
    "getPointCount")
add("windows", "GameGUI.GetRetainerListings", "GetRetainerListings",
    "GameGUI.GetRetainerListings(index?: integer): Api.GameGUI.RetainerListing[]?",
    "The rows of a retainer's open market list, in the list's own order. API-Lib.", indexInput,
    { row("listings", "{ Row, MarketSlot, Name, Quantity }[]?", "MarketSlot 1 to 20, as Market.GetRetainerMarketPrice takes it. Nil while the list is not open.") },
    "getRetainerListings")
add("windows", "GameGUI.IsRetainerInventoryOpen", "IsRetainerInventoryOpen",
    "GameGUI.IsRetainerInventoryOpen(index?: integer): boolean",
    "Whether a retainer's inventory window is open: InventoryRetainer, or InventoryRetainerLarge when the Retainer Inventory Interface setting is Expanded. API-Lib.", nil,
    { row("open", "boolean", "Either layout.") }, "isRetainerInventoryOpen")
add("windows", "GameGUI.GetRetainerSell", "GetRetainerSell",
    "GameGUI.GetRetainerSell(index?: integer): Api.GameGUI.RetainerSell?",
    "The listing in the open price window (RetainerSell). API-Lib.", indexInput,
    { row("sell", "{ MarketSlot, Name, Price, Quantity }?", "Price is the shown asking price per item. Nil while the window is not open.") },
    "getRetainerSell")
-- Window readers whose result is shown field by field.
local windowReaders = {
    { "GetWorkshopMenu", "Api.GameGUI.WorkshopMenu?", "The workshop menu on screen, by its sheet texts: management, vessels (with each submarine's rank, status and time left), vessel, underway, chambers, creditShop or project.",
        "{ Kind, Window, Position, Vessels, Exit, Deploy, Repair, Workshop, Contribute, Advance, Collect }?", "Nil for any other menu or none." },
    { "GetWorkshopQuestion", "string?", "Which workshop question the SelectYesno asks, by its sheet text.",
        "string?", "enterEstate, repair, buyCredit or contribute; nil otherwise." },
    { "GetWorkshopMaps", "Api.GameGUI.WorkshopMaps?", "The submarine map selection: the vessel's rank and the maps.",
        "{ Rank, Maps }?", "Each map: MapId, Name, Rank. Nil while it is not open." },
    { "GetWorkshopPlanner", "Api.GameGUI.WorkshopPlanner?", "The voyage planner (AirShipExploration): selection totals and its sector rows.",
        "{ Fuel, FuelAvailable, Distance, Range, Exp, ReturnText, DurationText, Sectors }?", "Each sector: Row, Name, Letter, Rank, Exp, Status, Selectable, Explored. Nil while it is not open." },
    { "GetWorkshopVoyagePreview", "Api.GameGUI.WorkshopPreview?", "The voyage preview (AirShipExplorationDetail) before deploying. Not checked in the game yet.",
        "{ Fuel, FuelAvailable, Distance, Range, Exp, ReturnText, DurationText, Sectors }?", "Each sector: Name, Rank, Exp. Nil while it is not open." },
    { "GetWorkshopVoyageResult", "Api.GameGUI.WorkshopResult?", "A returned voyage's report (AirShipExplorationResult). Not checked in the game yet.",
        "{ Rating, Exp, BonusExp, Rewards }?", "Each reward: ItemId, Quantity. Nil while it is not open." },
    { "GetWorkshopParts", "Api.GameGUI.WorkshopParts?", "A submarine's parts window (CompanyCraftSupply).",
        "{ Rank, Name, Repairing, Parts }?", "Four parts: Part, ItemId, Condition (percent), Container, Slot. Nil while it is not open." },
    { "GetCompanyCreditShop", "Api.GameGUI.CompanyCreditShop?", "The company credit shop (FreeCompanyCreditShop): credits and its first row.",
        "{ Credits, CanBuy, Reason, Rows, ItemId, Owned, MaxQuantity, Cost }?", "CanBuy is false with the game's Reason when your company rank may not spend credits. Nil while it is not open." },
    { "GetCompanyProject", "Api.GameGUI.CompanyProject?", "The fabrication station's project window (SubmarinePartsMenu): the product, its phase and the phase's materials.",
        "{ ItemId, Name, Part, Phase, Phases, Quality, Materials }?", "Each material: Row, ItemId, Quantity, Owned, Delivered, Needed, Level. Nil while it is not open." },
    { "GetGardenBedMenu", "Api.GameGUI.GardenBedMenu?", "The menu of a housing garden bed, by its sheet texts: positions for GameGUI.SelectMenuOption.",
        "{ Window, Plant, Fertilize, Tend, Harvest, Remove, Exit }?", "A choice the bed does not offer now is nil. Nil for any other menu or none." },
    { "GetEntrustDuplicates", "Api.GameGUI.EntrustItem[]?", "The items the open Entrust Duplicates list offers (RetainerItemTransferList), in row order.",
        "{ ItemId, IsHq }[]?", "Nil while the list is closed." },
    { "GetEntrustProgress", "number?", "How far the confirmed items have moved to the retainer (RetainerItemTransferProgress).",
        "number?", "0 to 1; nil while the window is closed." },
    { "GetAetherialWheels", "Api.GameGUI.AetherialWheel[]?", "The slots of the open aetherial wheel stand (AetherialWheel). Not checked in the game yet.",
        "{ Slot, ItemId, Grade, Percent, Name, TimeText }[]?", "ItemId 0 is an empty slot, 100 percent a primed wheel. Nil while it is not open." },
}
local windowReaderActions = {}
for _, spec in ipairs(windowReaders) do
    windowReaderActions[spec[1]] = true
    add("windows", "GameGUI." .. spec[1], spec[1],
        "GameGUI." .. spec[1] .. "(index?: integer): " .. spec[2],
        spec[3] .. " API-Lib.", indexInput,
        { row("result", spec[4], spec[5]) }, spec[1])
end
add("windows", "GameGUI.GetMenuOptions", "GetMenuOptions",
    "GameGUI.GetMenuOptions(index?: integer): string?, string[]?",
    "The visible menu and its option texts, read from its values. API-Lib.", nil,
    { row("window", "string?", "SelectString or SelectIconString; nil while no menu is open."),
        row("options", "string[]?", "Option texts in order; nil when they cannot be read.") }, "getMenuOptions")
add("windows", "GameGUI.GetDialogueError", "GetDialogueError",
    "GameGUI.GetDialogueError(index?: integer): integer?, string?",
    "The error code and text of the visible Dialogue window, independent of the client language. API-Lib.", nil,
    { row("code", "integer?", "Error number, such as 90002 or 2002; nil while no error shows."),
        row("message", "string?", "Error text in the client language.") }, "getDialogueError")
add("windows", "GameGUI.GetNumberRange", "GetNumberRange",
    "GameGUI.GetNumberRange(index?: integer): integer?, integer?",
    "The allowed range of the visible InputNumeric window. API-Lib.", nil,
    { row("minimum", "integer?", "Nil while the window is not open."),
        row("maximum", "integer?", "Largest amount the window takes.") }, "getNumberRange")
add("windows", "GameGUI.IsSkipCutscenePrompt", "IsSkipCutscenePrompt",
    "GameGUI.IsSkipCutscenePrompt(index?: integer): boolean",
    "The \"Skip cutscene?\" prompt or \"Skip?\" question is shown, in any client language. API-Lib.", nil,
    { row("shown", "boolean", "True while the prompt is open; answer it with GameGUI.AnswerSkipCutscene.") }, "isSkipCutscenePrompt")
add("windows", "GameGUI.AnswerYesNo", "AnswerYesNo",
    "GameGUI.AnswerYesNo(yes: boolean, index?: integer): boolean, string",
    "Answer the visible Yes/No question. API-Lib.", { row("yes", "boolean", "True for Yes.") },
    { row("submitted", "boolean", "Answer sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    "answerYesNo").sideEffect = "Answers the question in the game."
add("windows", "GameGUI.AdvanceTalk", "AdvanceTalk",
    "GameGUI.AdvanceTalk(index?: integer): boolean, string", "Advance the visible Talk window through its callback. API-Lib.", nil,
    { row("submitted", "boolean", "Values sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    "advanceTalk").sideEffect = "Shows the next line of the talk."
add("itemMenu", "GameGUI.OpenItemMenu", "OpenItemMenu",
    "GameGUI.OpenItemMenu(containerType: integer, slot: integer): boolean, string",
    "Open the game's menu of a stack, as a right click does; its window may be closed.",
    { row("containerType", "integer", "InventoryType value."), row("slot", "integer", "Native slot, from 0.") },
    { row("submitted", "boolean", "The menu opened."),
        row("status", "string", "Submitted, Stale (no item in the slot), Rejected (the item has no menu), Unavailable or NativeFault.") },
    "openItemMenu").sideEffect = "Opens the item menu at the mouse cursor."
add("itemMenu", "GameGUI.GetItemMenu", "GetItemMenu",
    "GameGUI.GetItemMenu(): Api.GameGUI.ItemMenu?",
    "The open item menu: its stack and its entries in order. API-Lib.", nil,
    { row("menu", "Api.GameGUI.ItemMenu?", "ContainerType, Slot and Entries { Text, IsEnabled }; nil while none is open.") }, "getItemMenu")
add("itemMenu", "GameGUI.GetItemMenuTarget", "GetItemMenuTarget",
    "GameGUI.GetItemMenuTarget(): integer?, integer?",
    "The stack the open item menu belongs to.", nil,
    { row("containerType", "integer?", "InventoryType value; nil while no item menu is open."), row("slot", "integer?", "Native slot.") },
    "getItemMenuTarget")
add("itemMenu", "GameGUI.AddItemMenuEntry", "AddItemMenuEntry",
    "GameGUI.AddItemMenuEntry(text: string, callback?: fun(stack: Api.InventorySlot), filter?: Api.GameGUI.ItemMenuFilter): integer?",
    "Add an entry to the item context menu (right-click on a stack); choosing it calls the callback with the stack and fires Event.GameGUI.ItemMenuSelected.",
    { row("text", "string", "Label in the menu, 1 to 64 bytes. {vendor} and {market} show the stack's vendor and after-tax market gil; the entry is left out when that price does not apply, and {market} shows ? while the price is unknown."),
        row("callback", "function?", "Called with the chosen stack on the next update; not called when its slot holds another item by then."),
        row("filter", "table?", "Show the entry only on stacks that match: ItemIds (base item IDs), ItemUICategories (ItemUICategory row IDs) and IsHQ; every field given must match.") },
    { row("entryId", "integer?", "Entry ID; nil while this addon has GameGUI.ItemMenuLimits.EntriesPerAddon entries or all addons have Entries.") },
    "addItemMenuEntry").sideEffect = "Adds an \"API-Explorer\" entry until Remove is pressed or this addon unloads; choosing it shows the stack as the last result."
add("itemMenu", "GameGUI.RemoveItemMenuEntry", "RemoveItemMenuEntry",
    "GameGUI.RemoveItemMenuEntry(entryId: integer): boolean",
    "Remove an entry this addon added to the item context menu.",
    { row("entryId", "integer", "What GameGUI.AddItemMenuEntry returned.") },
    { row("removed", "boolean", "False for an unknown entry or one of another addon.") },
    "removeItemMenuEntry").sideEffect = "Removes the entry the Add button made."
add("itemMenu", "GameGUI.AddItemTooltipLine", "AddItemTooltipLine",
    "GameGUI.AddItemTooltipLine(text: string, filter?: Api.GameGUI.ItemMenuFilter): integer?",
    "Add a line below the item's description in the game's item tooltip (mouse hover on an item, in the bags and in item lists such as market listings and chat links).",
    { row("text", "string", "The line, 1 to 64 bytes without control characters. {vendor} and {market} show the hovered stack's vendor and after-tax market gil (one unit outside the bags); the line is left out when that price does not apply, {market} shows ~ before a price older than 14 days and ? while none is known."),
        row("filter", "table?", "Show the line only on items that match: ItemIds (base item IDs), ItemUICategories (ItemUICategory row IDs) and IsHQ; every field given must match.") },
    { row("lineId", "integer?", "Line ID; nil while this addon has GameGUI.ItemTooltipLimits.LinesPerAddon lines or all addons have Lines.") },
    "addItemTooltipLine").sideEffect = "Adds the line \"API-Explorer: {market} gil\" to every item tooltip until Remove is pressed or this addon unloads."
add("itemMenu", "GameGUI.RemoveItemTooltipLine", "RemoveItemTooltipLine",
    "GameGUI.RemoveItemTooltipLine(lineId: integer): boolean",
    "Remove a line this addon added to the item tooltip.",
    { row("lineId", "integer", "What GameGUI.AddItemTooltipLine returned.") },
    { row("removed", "boolean", "False for an unknown line or one of another addon.") },
    "removeItemTooltipLine").sideEffect = "Removes the line the Add button made."
add("itemMenu", "GameGUI.ItemTooltipLimits", "ItemTooltipLimits",
    "GameGUI.ItemTooltipLimits: { Lines: integer, LinesPerAddon: integer, TextBytes: integer, FilterValues: integer }",
    "Limits of GameGUI.AddItemTooltipLine.", nil,
    { row("Lines", "integer", "Lines of all addons together: 16."), row("LinesPerAddon", "integer", "Lines of one addon: 4."),
        row("TextBytes", "integer", "Bytes of one line: 64."), row("FilterValues", "integer", "Values of one filter list: 1024.") },
    "itemTooltipLimits").kind = "property"
add("itemMenu", "GameGUI.ItemMenuLimits", "ItemMenuLimits",
    "GameGUI.ItemMenuLimits: { Entries: integer, EntriesPerAddon: integer, TextBytes: integer, FilterValues: integer }",
    "Limits of GameGUI.AddItemMenuEntry.", nil,
    { row("Entries", "integer", "Entries of all addons together: 16."), row("EntriesPerAddon", "integer", "Entries of one addon: 4."),
        row("TextBytes", "integer", "Bytes of one label: 64."), row("FilterValues", "integer", "Values of one filter list: 1024.") },
    "itemMenuLimits").kind = "property"
-- These API-Lib helpers take the window occurrence as their last argument; this
-- page calls them with the default.
local windowIndexHelpers = {
    ["GameGUI.ChooseMenuOption"] = true, ["GameGUI.GetQuestRewardChoices"] = true,
    ["GameGUI.GetMenuOptions"] = true, ["GameGUI.AnswerYesNo"] = true, ["GameGUI.AdvanceTalk"] = true,
    ["GameGUI.GetDialogueError"] = true, ["GameGUI.GetNumberRange"] = true, ["GameGUI.IsSkipCutscenePrompt"] = true,
    ["GameGUI.IsRetainerInventoryOpen"] = true,
}
for _, member in ipairs(group.members) do
    if windowIndexHelpers[member.id] then
        member.parameters = member.parameters or {}
        member.parameters[#member.parameters + 1] = row("index", "integer?", "Window occurrence, from 1; default 1.")
    end
end

local setCallbacks = add("callbacks", "GameGUI.Monitor.SetCallbacks", "Monitor.SetCallbacks",
    "GameGUI.Monitor.SetCallbacks(enabled: boolean, windows?: string|string[])",
    "Record window callbacks and print replay lines in the console.",
    { row("enabled", "boolean", "Enable recording."),
      row("windows", "string|string[]?", "Record only these windows, at most 64; nil records all.") })
setCallbacks.sideEffect = "Record, All windows and Windows above set it."
setCallbacks.example = "GameGUI.Monitor.SetCallbacks(true, { \"SelectString\" })"
add("callbacks", "GameGUI.Monitor.IsMonitoringCallbacks", "Monitor.IsMonitoringCallbacks",
    "GameGUI.Monitor.IsMonitoringCallbacks(): boolean", "Callback recording is enabled.",
    nil, boolResult, nil, "GameGUI.Monitor.IsMonitoringCallbacks")
add("callbacks", "GameGUI.Monitor.GetCallbackWindows", "Monitor.GetCallbackWindows",
    "GameGUI.Monitor.GetCallbackWindows(): string[]", "Windows the monitor records; empty means all.",
    nil, { row("windows", "string[]", "Sorted window names.") }, nil, "GameGUI.Monitor.GetCallbackWindows")
add("callbacks", "GameGUI.Monitor.GetCallbackHistory", "Monitor.GetCallbackHistory",
    "GameGUI.Monitor.GetCallbackHistory(): Api.GameGUI.CallbackRecord[]",
    "Last 100 recorded callbacks, oldest first.", nil,
    { row("history", "Api.GameGUI.CallbackRecord[]", "New list.") }, "readCallbacks",
    "GameGUI.Monitor.GetCallbackHistory")
add("callbacks", "GameGUI.Monitor.ClearCallbackHistory", "Monitor.ClearCallbackHistory",
    "GameGUI.Monitor.ClearCallbackHistory()", "Remove all recorded callbacks.", nil, nil, "clearCallbacks")

add("commands", "GameGUI.GetCommandNames", "GetCommandNames",
    "GameGUI.GetCommandNames(): Api.GameGUI.CommandNames",
    "Shared sorted command names.", nil,
    { row("names", "Api.GameGUI.CommandNames", "Read-only indexed names.") },
    nil, "GameGUI.GetCommandNames")
add("commands", "GameGUI.CommandId", "CommandId",
    "GameGUI.CommandId[name]: integer?", "ID of the selected command.",
    { row("name", "string", "Command name.") },
    { row("id", "integer?", "Native command ID.") }, nil, "GameGUI.CommandId").kind = "read-only table"
add("commands", "GameGUI.CommandInfo", "CommandInfo",
    "GameGUI.CommandInfo[name]: Api.GameGUI.CommandInfo?",
    "Selected command metadata.",
    { row("name", "string", "Command name.") },
    { row("info", "Api.GameGUI.CommandInfo?", "Id, Description and Arguments.") },
    nil, "GameGUI.CommandInfo").kind = "read-only table"
local commandParams = {
    row("command", "integer", "GameGUI.CommandId value."),
    row("param1", "integer?", "Signed command parameter."),
    row("param2", "integer?", "Signed command parameter."),
    row("param3", "integer?", "Signed command parameter."),
    row("param4", "integer?", "Signed command parameter."),
}
add("commands", "GameGUI.ExecuteCommand", "ExecuteCommand",
    "GameGUI.ExecuteCommand(command: integer, param1?: integer, param2?: integer, param3?: integer, param4?: integer): boolean, string",
    "Send the selected command.", commandParams, commandResult, "executeCommand").failure =
    "Raises for invalid arguments."
local mainCommandParams = { row("mainCommandId", "integer", "MainCommand row ID, whose Name is the menu entry.") }
add("commands", "GameGUI.RunMainCommand", "RunMainCommand",
    "GameGUI.RunMainCommand(mainCommandId: integer): boolean, string",
    "Run a command of the main menu, such as opening a window.", mainCommandParams,
    { row("submitted", "boolean", "The game took it."), row("status", "string", "Submitted, Rejected (locked or refused now), Unavailable or NativeFault.") },
    "runMainCommand")
add("commands", "GameGUI.IsMainCommandUnlocked", "IsMainCommandUnlocked",
    "GameGUI.IsMainCommandUnlocked(mainCommandId: integer): boolean?", "The main menu command is available.", mainCommandParams,
    { row("unlocked", "boolean?", "Nil without a character.") }, "isMainCommandUnlocked")
local locationParams = { commandParams[1],
    row("x", "number", "World X."), row("y", "number", "World Y."),
    row("z", "number", "World Z."),
    commandParams[2], commandParams[3], commandParams[4], commandParams[5],
}
add("commands", "GameGUI.ExecuteLocationCommand", "ExecuteLocationCommand",
    "GameGUI.ExecuteLocationCommand(command: integer, x: number, y: number, z: number, param1?: integer, param2?: integer, param3?: integer, param4?: integer): boolean, string",
    "Send the selected command at a world position.", locationParams, commandResult,
    "executeLocation").failure = "Raises for invalid arguments."
add("commands", "GameGUI.Monitor.SetCommands", "Monitor.SetCommands",
    "GameGUI.Monitor.SetCommands(enabled: boolean)",
    "Log game commands in the console.",
    { row("enabled", "boolean", "Enable command logging.") }, nil, "setCommandMonitor")
add("commands", "GameGUI.Monitor.IsMonitoringCommands", "Monitor.IsMonitoringCommands",
    "GameGUI.Monitor.IsMonitoringCommands(): boolean", "Command logging is enabled.",
    nil, boolResult, nil, "GameGUI.Monitor.IsMonitoringCommands")

-- Calls that change the game or the monitor.
local commandIds = {
    ["GameWindow.FireCallback"] = true, ["GameWindow.ReceiveEvent"] = true,
    ["GameGUI.ClickWindowText"] = true, ["GameGUI.ChooseMenuOption"] = true,
    ["GameGUI.AnswerYesNo"] = true, ["GameGUI.AdvanceTalk"] = true,
    ["GameGUI.OpenItemMenu"] = true,
    ["GameGUI.AddItemMenuEntry"] = true, ["GameGUI.RemoveItemMenuEntry"] = true,
    ["GameGUI.AddItemTooltipLine"] = true, ["GameGUI.RemoveItemTooltipLine"] = true,
    ["GameGUI.Monitor.SetCallbacks"] = true, ["GameGUI.Monitor.ClearCallbackHistory"] = true,
    ["GameGUI.ExecuteCommand"] = true, ["GameGUI.ExecuteLocationCommand"] = true,
    ["GameGUI.RunMainCommand"] = true,
    ["GameGUI.Monitor.SetCommands"] = true,
}
for _, member in ipairs(group.members) do
    if commandIds[member.id] then
        member.command = true
    elseif member.tab == "commands" then
        -- The "commands" section puts its members into Commands; these are values.
        member.role = "values"
    elseif member.id == "GameGUI.ItemMenuLimits" or member.id == "GameGUI.ItemTooltipLimits" then
        member.role = "data"
    end
end

ApiExplorerRegistry.Register(group)

local MAX_SHOWN_CALLBACKS = 100
-- Rows GetWindowNodes lists before it stops.
local MAX_NODE_ROWS = 200
-- Rows of the callback history shown before it scrolls; rows in the window picker.
local VISIBLE_CALLBACK_ROWS = 10
local VISIBLE_PICKER_ROWS = 14
local sendLabel = (Icons.Play or ">") .. "##api.gui.send"
local pasteLabel = (Icons.Paste or "P") .. "##api.gui.paste"
local pickerRefreshLabel = (Icons.ArrowsRotate or "R") .. "##api.gui.monitor.refresh"
local PICKER_POPUP = "##api.gui.monitor.popup"
local COMPOSE_HINT = 'GameGUI.GetWindow("_TitleMenu"):FireCallback({{3, 4}}, true)'
local COMPOSE_TOOLTIP = "A replay line, as Copy writes it, or the short form: _TitleMenu {{3, 4}} close\n" ..
    "Value types: 3 Int, 5 UInt, 2 Bool, 7 Float, 8 String, 0 and 1 without a value."
local VALUES_TOOLTIP = "{{type, value}, ...}, such as {{3, 17}, {5, 5}}\n" ..
    "3 Int, 5 UInt, 2 Bool, 7 Float, 8 String, 0 and 1 without a value"
-- Window outlines follow moving windows closely; the full scan is heavier.
local SELECTED_OUTLINE_INTERVAL_MS = 100
local ALL_OUTLINES_INTERVAL_MS = 250
local MAX_OUTLINES = 256
-- Outline state suffixes, by IsReady and IsVisible.
local outlineStates = {
    readyVisible = { color = "good", suffix = "  ready, visible" },
    readyHidden = { color = "warn", suffix = "  ready, hidden" },
    notReadyVisible = { color = "warn", suffix = "  not ready, visible" },
    notReadyHidden = { color = "bad", suffix = "  not ready, hidden" },
}

-- Formats one {type, value} callback value as a Lua literal.
local function formatCallbackValue(entry)
    local value = entry[2]
    if value == nil then
        return "{" .. tostring(entry[1]) .. "}"
    end
    if type(value) == "string" then
        return "{" .. tostring(entry[1]) .. ", " .. string.format("%q", value) .. "}"
    end
    return "{" .. tostring(entry[1]) .. ", " .. tostring(value) .. "}"
end

local function formatCallbackValues(values)
    local parts = {}
    for index, entry in ipairs(values) do
        parts[index] = formatCallbackValue(entry)
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

-- The replay line the console monitor prints; Copy writes it, Send reads it.
local function formatCallbackLine(window, values, close)
    return 'GameGUI.GetWindow("' .. window .. '"):FireCallback(' .. formatCallbackValues(values) .. ", " ..
        tostring(close == true) .. ")"
end

-- Undoes the escapes of string.format("%q") in one pass.
local function unescape(body)
    local parts = {}
    local position = 1
    while position <= #body do
        local character = body:sub(position, position)
        if character == "\\" then
            local digits = body:match("^%d%d?%d?", position + 1)
            local nextCharacter = body:sub(position + 1, position + 1)
            if digits then
                parts[#parts + 1] = string.char(tonumber(digits) % 256)
                position = position + 1 + #digits
            else
                if nextCharacter == "n" then
                    parts[#parts + 1] = "\n"
                elseif nextCharacter == "r" then
                    parts[#parts + 1] = "\r"
                elseif nextCharacter == "t" then
                    parts[#parts + 1] = "\t"
                else
                    parts[#parts + 1] = nextCharacter
                end
                position = position + 2
            end
        else
            parts[#parts + 1] = character
            position = position + 1
        end
    end
    return table.concat(parts)
end

-- One value literal: a number, true, false or a quoted string.
local function parseLiteral(text)
    if text == "true" then
        return true
    elseif text == "false" then
        return false
    end
    local number = tonumber(text)
    if number then
        return number
    end
    local quoted = text:match('^"(.*)"$')
    if quoted then
        return unescape(quoted)
    end
    return nil, "Cannot read the value " .. text
end

-- Reads a value list in Lua form: { {3, 17}, {5, 5}, {8, "text"}, {0} }.
-- Text is only parsed, never run. FireCallback checks types and ranges.
local function parseCallbackValues(text)
    local inner = text:match("^%s*{(.*)}%s*$")
    if not inner then
        return nil, "Values look like {{3, 17}, {5, 5}}"
    end
    local leftover = inner:gsub("%b{}", ""):gsub("[%s,]", "")
    if leftover ~= "" then
        return nil, "Values look like {{3, 17}, {5, 5}}"
    end
    local values = {}
    for item in inner:gmatch("%b{}") do
        local body = item:sub(2, -2)
        local typeText, valueText = body:match("^%s*(%d+)%s*,%s*(.-)%s*$")
        if not typeText then
            typeText = body:match("^%s*(%d+)%s*$")
        end
        if not typeText then
            return nil, "Each value looks like {type, value}, such as {3, 17}"
        end
        local value = nil
        if valueText and valueText ~= "" then
            local parsed, failure = parseLiteral(valueText)
            if parsed == nil then
                return nil, failure
            end
            value = parsed
        end
        values[#values + 1] = { tonumber(typeText), value }
    end
    return values
end

-- Reads a replay line, `GameGUI.GetWindow("Name"[, index]):FireCallback({...}, close)`,
-- or the short form `Name {...} [close]`.
local function parseCallbackLine(text)
    local window, indexText = text:match('GetWindow%(%s*"([^"]+)"%s*,%s*(%d+)%s*%)')
    if not window then
        window = text:match('GetWindow%(%s*"([^"]+)"%s*%)')
    end
    local valuesText, closeText
    if window then
        valuesText, closeText = text:match(":FireCallback%(%s*(%b{})%s*,?%s*(%a*)%s*%)")
    else
        window, valuesText, closeText = text:match("^%s*([%w_]+)%s*(%b{})%s*(%a*)%s*$")
    end
    if not window or not valuesText then
        return nil, "Paste a replay line or write: WindowName {{3, 4}} close"
    end
    local values, failure = parseCallbackValues(valuesText)
    if not values then
        return nil, failure
    end
    return {
        window = window,
        index = tonumber(indexText) or 1,
        values = values,
        close = closeText == "true" or closeText == "close",
    }
end

-- Prepares the recorded callbacks, newest first. Rows are rebuilt only when the
-- history changed, and a row keeps its prepared texts while it is listed.
local function readCallbackHistory(app, state)
    local ok, history = app:CheckedCall("GameGUI", "GameGUI.Monitor.GetCallbackHistory", GameGUI.Monitor.GetCallbackHistory)
    if not ok then
        app.live["GameGUI.Monitor.GetCallbackHistory"] = "Unavailable"
        return
    end
    local newest = history[#history]
    local newestSequence = newest and newest.Sequence or 0
    if #history == state.historyCount and newestSequence == state.historyNewest then
        return
    end
    state.historyCount, state.historyNewest = #history, newestSequence
    app.live["GameGUI.Monitor.GetCallbackHistory"] = tostring(#history) .. " recorded"
    local rows, byRowSequence = {}, {}
    for index = #history, math.max(1, #history - MAX_SHOWN_CALLBACKS + 1), -1 do
        local entry = history[index]
        local historyRow = state.callbackRowBySequence[entry.Sequence]
        if not historyRow then
            local suffix = tostring(entry.Sequence)
            local valuesText = formatCallbackValues(entry.Values)
            historyRow = {
                sequence = entry.Sequence,
                sequenceText = "#" .. suffix,
                window = entry.Window,
                valuesText = valuesText .. (entry.Close and "  close" or ""),
                line = formatCallbackLine(entry.Window, entry.Values, entry.Close),
                replayable = entry.IsReplayable,
                replayLabel = (Icons.Play or ">") .. "##api.gui.replay." .. suffix,
                copyLabel = (Icons.Copy or "C") .. "##api.gui.copy." .. suffix,
                editLabel = (Icons.Edit or Icons.Pen or "E") .. "##api.gui.edit." .. suffix,
            }
        end
        rows[#rows + 1] = historyRow
        byRowSequence[entry.Sequence] = historyRow
    end
    state.callbackRows = rows
    state.callbackRowBySequence = byRowSequence
end

-- Window picker rows: recorded windows that are not loaded any more first, so
-- they stand out and can be unticked, then every loaded window.
local function prepareMonitorRows(state)
    local loadedNames, loaded = {}, {}
    for _, entry in ipairs(state.windows) do
        if not loaded[entry.name] then
            loaded[entry.name] = true
            loadedNames[#loadedNames + 1] = entry.name
        end
    end
    local missingNames = {}
    for name in pairs(state.hooked) do
        if not loaded[name] then
            missingNames[#missingNames + 1] = name
        end
    end
    table.sort(missingNames)
    table.sort(loadedNames)
    local rows = {}
    local function addRow(name)
        rows[#rows + 1] = {
            name = name,
            lowerName = name:lower(),
            loaded = loaded[name] == true,
            hooked = state.hooked[name] == true,
            checkboxLabel = name .. "##api.gui.monitor." .. name,
        }
    end
    for _, name in ipairs(missingNames) do
        addRow(name)
    end
    for _, name in ipairs(loadedNames) do
        addRow(name)
    end
    state.monitorRows = rows
end

-- Button text of the window picker: what the monitor records.
local function prepareMonitorSummary(state)
    local names = {}
    for name in pairs(state.hooked) do
        names[#names + 1] = name
    end
    table.sort(names)
    local summary
    if state.monitorAll then
        summary = "All windows"
    elseif #names == 0 then
        summary = "No window"
    elseif #names == 1 then
        summary = names[1]
    else
        summary = tostring(#names) .. " windows"
    end
    state.hookedNames = names
    state.monitorButtonLabel = (Icons.ListCheck or Icons.List or "") .. " " .. summary .. "  " ..
        (Icons.ChevronDown or "v") .. "##api.gui.monitor.windows"
    prepareMonitorRows(state)
end

-- Sends the Record and Windows choices to the native monitor. Without "All"
-- and without a ticked window nothing is recorded.
local function applyMonitor(app, state)
    prepareMonitorSummary(state)
    local names = state.hookedNames
    local enabled = state.recording and (state.monitorAll or #names > 0)
    local windows = nil
    if not state.monitorAll then
        windows = names
    end
    local ok, failure = app:CheckedCall("GameGUI", "GameGUI.Monitor.SetCallbacks",
        GameGUI.Monitor.SetCallbacks, enabled, windows)
    state.monitorError = ok and "" or App.FormatResult(failure)
end

-- Checks the Send line while it is edited, so mistakes show before sending.
local function prepareCompose(state)
    state.composeResult = ""
    if state.composeText:match("^%s*$") then
        state.composeStatus, state.composeValid = "", false
        return
    end
    local parsed, failure = parseCallbackLine(state.composeText)
    if not parsed then
        state.composeStatus, state.composeValid = failure, false
        return
    end
    state.composeStatus = "To " .. parsed.window .. (parsed.index > 1 and (" #" .. tostring(parsed.index)) or "") ..
        ", " .. tostring(#parsed.values) .. (#parsed.values == 1 and " value" or " values") ..
        (parsed.close and ", may close" or "")
    state.composeValid = true
end

local function selectCommand(state)
    local name = state.filteredCommandNames[state.commandIndex + 1]
    state.commandName = name
    local info = name and GameGUI.CommandInfo[name]
    state.commandId = name and GameGUI.CommandId[name]
    state.commandDescription = info and info.Description or ""
    state.commandArguments = info and info.Arguments or ""
end

local function filterCommands(state)
    local needle = state.commandFilter:lower()
    local filtered = {}
    for _, name in ipairs(state.allCommandNames) do
        if needle == "" or name:lower():find(needle, 1, true) then
            filtered[#filtered + 1] = name
        end
    end
    state.filteredCommandNames = filtered
    state.commandLabels = #filtered > 0 and filtered or { "No matching command" }
    state.commandIndex = 0
    selectCommand(state)
end

-- Reads the loaded windows for the Window choice and the window picker, and
-- returns them as a table result.
local function scanWindows(app, state)
    local ok, entries = app:CheckedCall("GameGUI", "GameGUI.GetWindows", function()
        local found = {}
        for window in GameGUI.GetWindows() do
            found[#found + 1] = { name = window.Name, index = window.NameIndex, ready = window.IsReady, visible = window.IsVisible }
            if #found >= 1024 then break end
        end
        table.sort(found, function(a, b)
            if a.name == b.name then return a.index < b.index end
            return a.name < b.name
        end)
        return found
    end)
    if not ok then
        return App.FormatResult(entries)
    end
    local previousName, previousIndex = state.windowName, state.windowNameIndex
    state.windows, state.windowLabels = entries, {}
    state.windowSelection = 0
    local result = App.TableResult({ "Name", "NameIndex", "IsReady", "IsVisible" })
    result.empty = "No loaded windows."
    for i, entry in ipairs(entries) do
        state.windowLabels[i] = entry.index == 1 and entry.name or
            (entry.name .. " #" .. tostring(entry.index))
        if entry.name == previousName and entry.index == previousIndex then
            state.windowSelection = i - 1
        end
        App.AddRow(result, entry.name, entry.index, entry.ready, entry.visible)
    end
    if #entries == 0 then
        state.windowLabels[1] = "No loaded windows"
    end
    local selected = entries[state.windowSelection + 1]
    state.windowName = selected and selected.name or nil
    state.windowNameIndex = selected and selected.index or 1
    state.scanned = true
    state.nextWindowReadAt = 0
    prepareMonitorRows(state)
    return result
end

function GameGuiApiExplorer.Create(app, state)
    state.windows, state.windowLabels = {}, { "No loaded windows" }
    state.windowSelection, state.windowNameIndex = 0, 1
    state.valueIndex, state.windowName = 1, nil
    state.scanned, state.nextWindowReadAt = false, 0
    state.commandFilter, state.commandIndex = "", 0
    state.allCommandNames, state.filteredCommandNames = {}, {}
    local names = GameGUI.GetCommandNames()
    for i = 1, #names do state.allCommandNames[i] = names[i] end
    filterCommands(state)
    state.param1, state.param2, state.param3, state.param4 = 0, 0, 0, 0
    state.x, state.y, state.z = 0, 0, 0
    state.commandMonitorEnabled = false
    state.helperText = ""
    state.answerYes = true
    state.callbackValuesText = "{{3, 0}}"
    state.callbackClose = false
    state.eventType, state.eventParam = 25, 0
    state.callbackRows, state.callbackRowBySequence = {}, {}
    state.historyCount, state.historyNewest = -1, -1
    state.replaySequence = nil
    state.subjectText = ""
    state.lastResult = ""
    -- Recording choices; they start from what the native monitor does now.
    state.recording = false
    state.monitorAll = true
    state.hooked = {}
    state.monitorFilter, state.monitorNeedle, state.monitorError = "", "", ""
    local monitoredOk, monitored = pcall(GameGUI.Monitor.IsMonitoringCallbacks)
    state.recording = monitoredOk and monitored == true
    if GameGUI.Monitor.GetCallbackWindows then
        local windowsOk, windows = pcall(GameGUI.Monitor.GetCallbackWindows)
        if windowsOk and #windows > 0 then
            state.monitorAll = false
            for _, name in ipairs(windows) do
                state.hooked[name] = true
            end
        end
    end
    prepareMonitorSummary(state)
    -- The Send line of the Callbacks tab.
    state.composeText, state.composeStatus, state.composeResult, state.composeValid = "", "", "", false
    -- Overlay outlines, read by Update and drawn by DrawOverlay. Entry tables are reused.
    state.outlineAll = false
    state.outlineWindow = nil
    state.selectedOutline = { shown = false, x = 0, y = 0, width = 0, height = 0, state = nil, name = nil, label = "" }
    state.allOutlines, state.allOutlineCount = {}, 0
    state.nextSelectedOutlineAt, state.nextAllOutlinesAt = 0, 0
end

function GameGuiApiExplorer.Apply(app, state, pending)
    if pending.windowSelection ~= nil then
        state.windowSelection = pending.windowSelection
        local selected = state.windows[pending.windowSelection + 1]
        state.windowName = selected and selected.name or nil
        state.windowNameIndex = selected and selected.index or 1
        state.nextWindowReadAt = 0
    end
    if pending.valueIndex ~= nil then
        state.valueIndex = math.max(1, math.min(65535, pending.valueIndex))
    end
    if pending.commandFilter ~= nil then
        state.commandFilter = pending.commandFilter
        filterCommands(state)
    end
    if pending.commandIndex ~= nil then
        state.commandIndex = pending.commandIndex
        selectCommand(state)
    end
    for _, key in ipairs({ "param1", "param2", "param3", "param4", "x", "y", "z", "commandMonitorEnabled",
        "callbackValuesText", "callbackClose", "replaySequence", "helperText", "answerYes", "eventType", "eventParam" }) do
        if pending[key] ~= nil then state[key] = pending[key] end
    end
    local monitorChanged = false
    if pending.recording ~= nil then
        state.recording = pending.recording
        monitorChanged = true
    end
    if pending.monitorAll ~= nil then
        state.monitorAll = pending.monitorAll
        monitorChanged = true
    end
    if pending.hookToggle ~= nil then
        local name = pending.hookToggle
        if state.hooked[name] then
            state.hooked[name] = nil
        else
            state.hooked[name] = true
        end
        monitorChanged = true
    end
    if monitorChanged then
        applyMonitor(app, state)
    end
    if pending.monitorFilter ~= nil then
        state.monitorFilter = pending.monitorFilter
        state.monitorNeedle = pending.monitorFilter:lower()
    end
    if pending.composeText ~= nil then
        state.composeText = pending.composeText
        prepareCompose(state)
    end
    if pending.outlineAll ~= nil then
        state.outlineAll = pending.outlineAll
        state.allOutlineCount = 0
        state.nextAllOutlinesAt = 0
    end
end

-- The selected window's screen rectangle and state. The handle resolves by name
-- and index on every access, so it stays usable while the window closes and opens.
local function readSelectedOutline(app, state)
    local outline = state.selectedOutline
    outline.shown = false
    if not state.windowName then
        return
    end
    local window = state.outlineWindow
    if not window or window.Name ~= state.windowName or window.NameIndex ~= state.windowNameIndex then
        local ok, value = app:CheckedCall("GameGUI", "GameGUI.GetWindow",
            GameGUI.GetWindow, state.windowName, state.windowNameIndex)
        window = ok and value or nil
        state.outlineWindow = window
    end
    if not window then
        return
    end
    local x, y = window:GetPos()
    local width, height = window:GetSize()
    if not x or not width or width <= 0 or height <= 0 then
        return
    end
    local ready, visible = window.IsReady, window.IsVisible
    local outlineState
    if ready and visible then
        outlineState = outlineStates.readyVisible
    elseif ready then
        outlineState = outlineStates.readyHidden
    elseif visible then
        outlineState = outlineStates.notReadyVisible
    else
        outlineState = outlineStates.notReadyHidden
    end
    local name = state.windowLabels[state.windowSelection + 1] or state.windowName
    -- The label text changes only with the window or its state.
    if outline.state ~= outlineState or outline.name ~= name then
        outline.state = outlineState
        outline.name = name
        outline.label = name .. outlineState.suffix
    end
    outline.x, outline.y, outline.width, outline.height = x, y, width, height
    outline.shown = true
end

-- Every ready and visible window with a size; hidden windows keep stale positions.
local function readAllOutlines(state)
    local count = 0
    for window in GameGUI.GetWindows() do
        if window.IsReady and window.IsVisible then
            local x, y = window:GetPos()
            local width, height = window:GetSize()
            if x and width and width > 0 and height > 0 then
                count = count + 1
                local entry = state.allOutlines[count]
                if not entry then
                    entry = {}
                    state.allOutlines[count] = entry
                end
                local name, nameIndex = window.Name, window.NameIndex
                if entry.name ~= name or entry.nameIndex ~= nameIndex then
                    entry.name, entry.nameIndex = name, nameIndex
                    entry.label = nameIndex == 1 and name or (name .. " #" .. tostring(nameIndex))
                end
                entry.x, entry.y, entry.width, entry.height = x, y, width, height
                if count >= MAX_OUTLINES then
                    break
                end
            end
        end
    end
    state.allOutlineCount = count
end

local function outlinesWanted(app)
    return app.selectedGroupId == "GameGUI" and app.selectedTabId == "windows" and IsSidebarPanelVisible(app.name)
end

-- Reads outline rectangles while the Windows tab is shown.
function GameGuiApiExplorer.Update(app, state)
    if not outlinesWanted(app) then
        return
    end
    local now = MonotonicNow()
    if now >= state.nextSelectedOutlineAt then
        state.nextSelectedOutlineAt = now + SELECTED_OUTLINE_INTERVAL_MS
        readSelectedOutline(app, state)
    end
    if state.outlineAll and now >= state.nextAllOutlinesAt then
        state.nextAllOutlinesAt = now + ALL_OUTLINES_INTERVAL_MS
        local ok = app:CheckedCall("GameGUI", "GameGUI.GetWindows", readAllOutlines, state)
        if not ok then
            state.allOutlineCount = 0
        end
    end
end

-- Text with a dark shadow, readable over any game window.
local function drawOutlineLabel(x, y, text, color)
    GUI.DrawForegroundText(x + 1, y + 1, text, 0, 0, 0, 0.9)
    GUI.DrawForegroundText(x, y, text, color[1], color[2], color[3], 1)
end

-- Draws the prepared outlines over the game. Labels need GUI.DrawForegroundText.
function GameGuiApiExplorer.DrawOverlay(app, state)
    if not outlinesWanted(app) then
        return
    end
    local hasText = GUI.DrawForegroundText ~= nil
    if state.outlineAll then
        local color = Theme.colors.accent
        for index = 1, state.allOutlineCount do
            local entry = state.allOutlines[index]
            GUI.DrawForegroundRect(entry.x, entry.y, entry.width, entry.height, color[1], color[2], color[3], 0.75, 1.0)
            if hasText then
                drawOutlineLabel(entry.x + 4, entry.y + 2, entry.label, color)
            end
        end
    end
    local outline = state.selectedOutline
    if outline.shown then
        local color = Theme.colors[outline.state.color]
        GUI.DrawForegroundRect(outline.x - 2, outline.y - 2, outline.width + 4, outline.height + 4,
            color[1], color[2], color[3], 1.0, 2.5)
        if hasText then
            -- Above the window, so it never covers the name drawn by the all-windows outline.
            local labelY = outline.y - GUI.GetTextLineHeight() - 6
            if labelY < 0 then
                labelY = outline.y + outline.height + 4
            end
            drawOutlineLabel(outline.x, labelY, outline.label, color)
        end
    end
end

local function readWindow(app, state)
    if not state.scanned then scanWindows(app, state) end
    local now = MonotonicNow()
    if now < state.nextWindowReadAt then return end
    state.nextWindowReadAt = now + 500
    local name = state.windowName
    local window
    if name then
        local ok, value = app:CheckedCall("GameGUI", "GameGUI.GetWindow",
            GameGUI.GetWindow, name, state.windowNameIndex)
        window = ok and value or nil
    end
    for _, spec in ipairs(windowProperties) do
        local id = "GameWindow." .. spec[1]
        if window then
            local ok, value = app:CheckedCall("GameGUI", id, function() return window[spec[1]] end)
            app.live[id] = ok and App.Display(value) or "Unavailable"
        else
            app.live[id] = "nil"
        end
    end
    for _, spec in ipairs(windowMethods) do
        local id = "GameWindow." .. spec[1]
        if window then
            local ok, a, b = app:CheckedCall("GameGUI", id, window[spec[1]], window)
            app.live[id] = ok and (App.Display(a) .. ", " .. App.Display(b)) or "Unavailable"
        else
            app.live[id] = "nil"
        end
    end
end

function GameGuiApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "GameGUI" then return end
    if app.selectedTabId == "windows" then
        readWindow(app, state)
        state.subjectText = #state.windows == 0 and "No loaded windows; press Refresh windows." or ""
    elseif app.selectedTabId == "callbacks" then
        state.subjectText = ""
        local ok, value = app:CheckedCall("GameGUI", "GameGUI.Monitor.IsMonitoringCallbacks", GameGUI.Monitor.IsMonitoringCallbacks)
        app.live["GameGUI.Monitor.IsMonitoringCallbacks"] = ok and App.Display(value) or "Unavailable"
        if GameGUI.Monitor.GetCallbackWindows then
            local windowsOk, windows = app:CheckedCall("GameGUI", "GameGUI.Monitor.GetCallbackWindows",
                GameGUI.Monitor.GetCallbackWindows)
            if not windowsOk then
                app.live["GameGUI.Monitor.GetCallbackWindows"] = "Unavailable"
            else
                app.live["GameGUI.Monitor.GetCallbackWindows"] = #windows == 0 and "All windows" or table.concat(windows, ", ")
            end
        else
            app.live["GameGUI.Monitor.GetCallbackWindows"] = "Needs a newer DLL"
        end
        readCallbackHistory(app, state)
    elseif app.selectedTabId == "commands" then
        state.subjectText = state.commandArguments
        app.live["GameGUI.GetCommandNames"] = tostring(#state.allCommandNames) .. " names"
        app.live["GameGUI.CommandId"] = App.Display(state.commandId)
        app.live["GameGUI.CommandInfo"] = state.commandName and
            (state.commandDescription ~= "" and state.commandDescription or "Available") or "nil"
        local ok, value = app:CheckedCall("GameGUI", "GameGUI.Monitor.IsMonitoringCommands",
            GameGUI.Monitor.IsMonitoringCommands)
        app.live["GameGUI.Monitor.IsMonitoringCommands"] = ok and App.Display(value) or "Unavailable"
    end
end

-- An ID with its sheet row's name: "5111 (Iron Ore)"; the ID alone without a row.
local function named(sheet, id)
    local row = type(id) == "number" and id ~= 0 and GameData.GetCachedRow(sheet, id)
    return row and row.Name and (tostring(id) .. " (" .. tostring(row.Name) .. ")") or id
end

-- Every value of a nested table as one row, such as "result.Rows[1].Name".
local function addFlatRows(result, path, value, depth)
    if type(value) ~= "table" or depth > 4 then
        App.AddRow(result, path, value)
        return
    end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    if #keys == 0 then
        App.AddRow(result, path, "{}")
        return
    end
    table.sort(keys, function(left, right)
        if type(left) == type(right) then
            return left < right
        end
        return type(left) == "number"
    end)
    for _, key in ipairs(keys) do
        local child = type(key) == "number" and (path .. "[" .. key .. "]") or (path .. "." .. tostring(key))
        addFlatRows(result, child, value[key], depth + 1)
    end
end

-- The given fields of a table as Return/Value rows named prefix.Field.
local function fieldsResult(prefix, value, fields)
    local result = App.TableResult({ "Return", "Value" })
    for _, field in ipairs(fields) do
        App.AddRow(result, prefix .. "." .. field, value[field])
    end
    return result
end

-- The selected window's handle, or nil and a message.
local function selectedWindow(app, state)
    if not state.windowName then
        return nil, "Select a window."
    end
    local ok, window = app:CheckedCall("GameGUI", "GameGUI.GetWindow",
        GameGUI.GetWindow, state.windowName, state.windowNameIndex)
    if not ok then
        return nil, App.FormatResult(window)
    end
    if not window then
        return nil, state.windowName .. " is not loaded."
    end
    return window
end

-- The readers of an open window: each returns a result, or the reader's nil returns.
local windowReaders = {
    getQuestRewardChoices = function(app)
        local items = GameGUI.GetQuestRewardChoices()
        if not items then
            return app:ReturnsResult("GameGUI", "getQuestRewardChoices", nil)
        end
        local result = App.TableResult({ "index", "itemId" })
        result.empty = "No choice: the quest offers no optional reward."
        for index, itemId in ipairs(items) do
            App.AddRow(result, index, named("Item", itemId))
        end
        return result
    end,
    getSupplyMissions = function(app)
        local missions = GameGUI.GetSupplyMissions()
        if not missions then
            return app:ReturnsResult("GameGUI", "getSupplyMissions", nil)
        end
        local result = App.TableResult({ "Row", "ItemId", "Name", "Count", "Experience", "Seals", "ClassJobId" })
        result.note = "Tab " .. tostring(missions.Tab)
        for _, mission in ipairs(missions.Rows) do
            App.AddRow(result, mission.Row, mission.ItemId, mission.Name, mission.Count, mission.Experience,
                mission.Seals, mission.ClassJobId)
        end
        return result
    end,
    getCustomDelivery = function(app)
        local delivery = GameGUI.GetCustomDelivery()
        if not delivery then
            return app:ReturnsResult("GameGUI", "getCustomDelivery", nil)
        end
        local result = App.TableResult({ "Row", "ItemId", "Name", "Carried", "Collectability", "IsBonus", "CanDeliver" })
        result.note = string.format("ClientId %s, ClassJobId %s, Rank %s of %s, Satisfaction %s of %s",
            tostring(delivery.ClientId), tostring(delivery.ClassJobId), tostring(delivery.Rank), tostring(delivery.MaxRank),
            tostring(delivery.Satisfaction), tostring(delivery.NeededSatisfaction))
        for _, request in ipairs(delivery.Rows) do
            App.AddRow(result, request.Row, request.ItemId, request.Name, request.Carried,
                table.concat(request.Collectability, "/"), request.IsBonus, request.CanDeliver)
        end
        return result
    end,
    getCollectablesShop = function(app)
        local shop = GameGUI.GetCollectablesShop()
        if not shop then
            return app:ReturnsResult("GameGUI", "getCollectablesShop", nil)
        end
        local result = App.TableResult({ "Index", "ItemId", "IsHeader", "Name", "Carried" })
        result.note = "Tab " .. tostring(shop.Tab)
        for _, entry in ipairs(shop.Rows) do
            App.AddRow(result, entry.Index, entry.ItemId, entry.IsHeader, entry.Name, entry.Carried)
        end
        return result
    end,
    getFirmamentSupply = function(app)
        local supply = GameGUI.GetFirmamentSupply()
        if not supply then
            return app:ReturnsResult("GameGUI", "getFirmamentSupply", nil)
        end
        local result = App.TableResult({ "Index", "ItemId", "IsHeader", "Name" })
        result.note = "Tab " .. tostring(supply.Tab)
        for _, entry in ipairs(supply.Rows) do
            App.AddRow(result, entry.Index, entry.ItemId, entry.IsHeader, entry.Name)
        end
        return result
    end,
    getCompanyExchange = function(app)
        local exchange = GameGUI.GetCompanyExchange()
        if not exchange then
            return app:ReturnsResult("GameGUI", "getCompanyExchange", nil)
        end
        local result = App.TableResult({ "Row", "ItemId", "Name", "Seals", "Owned", "RequiredRank", "Available" })
        result.note = "Seals " .. tostring(exchange.Seals)
        for _, entry in ipairs(exchange.Rows) do
            App.AddRow(result, entry.Row, entry.ItemId, entry.Name, entry.Seals, entry.Owned,
                entry.RequiredRank, entry.Available)
        end
        return result
    end,
    getMiniCactpot = function(app)
        local numbers, phase = GameGUI.GetMiniCactpot()
        if not numbers then
            return app:ReturnsResult("GameGUI", "getMiniCactpot", nil, phase)
        end
        -- The nine spots as the ticket shows them, row by row.
        local result = App.TableResult({ "row", "left", "middle", "right" })
        result.note = "phase = " .. tostring(phase)
        for line = 0, 2 do
            App.AddRow(result, line + 1, numbers[line * 3 + 1], numbers[line * 3 + 2], numbers[line * 3 + 3])
        end
        return result
    end,
    getShownLeve = function(app)
        return app:ReturnsResult("GameGUI", "getShownLeve", named("Leve", GameGUI.GetShownLeve()))
    end,
    getRetainerListings = function(app)
        local listings = GameGUI.GetRetainerListings()
        if not listings then
            return app:ReturnsResult("GameGUI", "getRetainerListings", nil)
        end
        local result = App.TableResult({ "Row", "MarketSlot", "Name", "Quantity", "market price" })
        result.empty = "No listing."
        for _, listing in ipairs(listings) do
            App.AddRow(result, listing.Row, listing.MarketSlot, listing.Name, listing.Quantity,
                Market.GetRetainerMarketPrice(listing.MarketSlot))
        end
        return result
    end,
    getRetainerSell = function(app)
        local sell = GameGUI.GetRetainerSell()
        if not sell then
            return app:ReturnsResult("GameGUI", "getRetainerSell", nil)
        end
        return fieldsResult("sell", sell, { "MarketSlot", "Name", "Price", "Quantity" })
    end,
    getMenuOptions = function(app)
        local window, options = GameGUI.GetMenuOptions()
        if not window or not options then
            return app:ReturnsResult("GameGUI", "getMenuOptions", window, options)
        end
        local result = App.TableResult({ "position", "text" })
        result.note = "window = " .. window
        for position, text in ipairs(options) do
            App.AddRow(result, position, text)
        end
        return result
    end,
    getItemMenu = function(app)
        local menu = GameGUI.GetItemMenu()
        if not menu then
            return app:ReturnsResult("GameGUI", "getItemMenu", nil)
        end
        local result = App.TableResult({ "position", "text", "enabled" })
        result.note = "container = " .. menu.ContainerType .. ", slot = " .. menu.Slot
        for position, entry in ipairs(menu.Entries) do
            App.AddRow(result, position, entry.Text, entry.IsEnabled)
        end
        return result
    end,
    itemMenuLimits = function(app)
        local limits = GameGUI.ItemMenuLimits
        return app:ReturnsResult("GameGUI", "itemMenuLimits", limits.Entries, limits.EntriesPerAddon,
            limits.TextBytes, limits.FilterValues)
    end,
    itemTooltipLimits = function(app)
        local limits = GameGUI.ItemTooltipLimits
        return app:ReturnsResult("GameGUI", "itemTooltipLimits", limits.Lines, limits.LinesPerAddon,
            limits.TextBytes, limits.FilterValues)
    end,
}

-- Readers of the selected window, each building its result in one protected call.
local selectedWindowReaders = {
    getWindow = function(app, state)
        local window = GameGUI.GetWindow(state.windowName, state.windowNameIndex)
        if not window then
            return app:ReturnsResult("GameGUI", "getWindow", nil)
        end
        -- The handle resolves by name and index; show what identifies it.
        return fieldsResult("window", window, { "Name", "NameIndex", "IsReady", "IsVisible" })
    end,
    nodes = function(app, state)
        local nodes = GameGUI.GetWindowNodes(state.windowName, state.windowNameIndex)
        if not nodes then
            return app:ReturnsResult("GameGUI", "nodes", nil)
        end
        local result = App.TableResult({ "Depth", "Id", "Kind", "Text" })
        result.empty = "No nodes."
        local count = math.min(#nodes, MAX_NODE_ROWS)
        for index = 1, count do
            local node = nodes[index]
            App.AddRow(result, node.Depth, node.Id, node.Kind, node.Text)
        end
        if count < #nodes then
            result.note = "The first " .. tostring(count) .. " of " .. tostring(#nodes) .. " nodes."
        end
        return result
    end,
    getWindowTexts = function(app, state)
        local texts = GameGUI.GetWindowTexts(state.windowName, state.windowNameIndex)
        if not texts then
            return app:ReturnsResult("GameGUI", "getWindowTexts", nil)
        end
        local result = App.TableResult({ "index", "Text", "X", "Y", "Width", "Height" })
        result.empty = "No visible text."
        for index, node in ipairs(texts) do
            App.AddRow(result, index, node.Text, node.X, node.Y, node.Width, node.Height)
        end
        return result
    end,
    findWindowText = function(app, state)
        local node = GameGUI.FindWindowText(state.windowName, state.helperText, state.windowNameIndex)
        if not node then
            return app:ReturnsResult("GameGUI", "findWindowText", nil)
        end
        return fieldsResult("node", node, { "Text", "X", "Y", "Width", "Height" })
    end,
}

function GameGuiApiExplorer.Execute(app, state, action)
    -- A call's documented return values, each named as its contract names it; a
    -- failed call shows its error.
    local function returns(memberId, fn, ...)
        local ok, a, b, c, d = app:CheckedCall("GameGUI", memberId, fn, ...)
        if not ok then
            state.lastResult = App.FormatResult(a)
            return
        end
        local member = app.memberById[group.actionMemberIds[action] or ""]
        local count = member and member.returns and #member.returns or 1
        state.lastResult = app:ReturnsResult("GameGUI", action, unpack({ a, b, c, d }, 1, count))
    end
    -- A result built inside one protected call.
    local function list(memberId, build, ...)
        local ok, result = app:CheckedCall("GameGUI", memberId, build, app, ...)
        state.lastResult = ok and result or App.FormatResult(result)
    end

    if action == "scanWindows" then
        state.lastResult = scanWindows(app, state)
    elseif action == "refreshWindows" then
        scanWindows(app, state)
    elseif action == "sendComposed" then
        local parsed, failure = parseCallbackLine(state.composeText)
        if not parsed then
            state.composeResult = failure
            return
        end
        local windowOk, window = app:CheckedCall("GameGUI", "GameGUI.GetWindow",
            GameGUI.GetWindow, parsed.window, parsed.index)
        if not windowOk or not window then
            state.composeResult = parsed.window .. " is not loaded."
            return
        end
        local ok, submitted, status = app:CheckedCall("GameGUI", "GameWindow.FireCallback",
            window.FireCallback, window, parsed.values, parsed.close)
        state.composeResult = ok and (App.Display(submitted) .. " / " .. App.Display(status)) or App.FormatResult(submitted)
    elseif action == "replayCallback" then
        -- A replay starts from the history list, so its result shows there.
        local historyOk, history = app:CheckedCall("GameGUI", "GameGUI.Monitor.GetCallbackHistory", GameGUI.Monitor.GetCallbackHistory)
        local record
        for _, entry in ipairs(historyOk and history or {}) do
            if entry.Sequence == state.replaySequence then
                record = entry
            end
        end
        if not record or not record.IsReplayable then
            state.composeResult = "Callback is no longer recorded or cannot be replayed."
            return
        end
        local windowOk, window = app:CheckedCall("GameGUI", "GameGUI.GetWindow", GameGUI.GetWindow, record.Window)
        if not windowOk or not window then
            state.composeResult = record.Window .. " is not open."
            return
        end
        local ok, submitted, status = app:CheckedCall("GameGUI", "GameWindow.FireCallback",
            window.FireCallback, window, record.Values, record.Close)
        state.composeResult = "Replay #" .. tostring(state.replaySequence) .. ": " ..
            (ok and (App.Display(submitted) .. " / " .. App.Display(status)) or App.FormatResult(submitted))
    elseif action == "readCallbacks" then
        list("GameGUI.Monitor.GetCallbackHistory", function()
            local result = App.TableResult({ "Sequence", "Window", "Values", "Close", "IsReplayable" })
            result.empty = "No recorded callbacks."
            for _, entry in ipairs(GameGUI.Monitor.GetCallbackHistory()) do
                App.AddRow(result, entry.Sequence, entry.Window, formatCallbackValues(entry.Values), entry.Close, entry.IsReplayable)
            end
            return result
        end)
    elseif action == "clearCallbacks" then
        local ok, failure = app:CheckedCall("GameGUI", "GameGUI.Monitor.ClearCallbackHistory", GameGUI.Monitor.ClearCallbackHistory)
        state.lastResult = ok and "History cleared." or App.FormatResult(failure)
    elseif action == "fireCallback" or action == "receiveEvent" or action == "getValue" then
        local window, failure = selectedWindow(app, state)
        if not window then
            state.lastResult = failure
            return
        end
        if action == "fireCallback" then
            local values, parseFailure = parseCallbackValues(state.callbackValuesText)
            if not values then
                state.lastResult = parseFailure
                return
            end
            returns("GameWindow.FireCallback", window.FireCallback, window, values, state.callbackClose)
        elseif action == "receiveEvent" then
            returns("GameWindow.ReceiveEvent", window.ReceiveEvent, window, state.eventType, state.eventParam)
        else
            returns("GameWindow.GetValue", window.GetValue, window, state.valueIndex)
        end
    elseif selectedWindowReaders[action] then
        if not state.windowName then
            state.lastResult = "Select a window."
            return
        end
        list(group.actionMemberIds[action], selectedWindowReaders[action], state)
    elseif action == "isWindowVisible" or action == "clickWindowText" then
        if not state.windowName then
            state.lastResult = "Select a window."
            return
        end
        if action == "isWindowVisible" then
            returns("GameGUI.IsWindowVisible", GameGUI.IsWindowVisible, state.windowName, state.windowNameIndex)
        else
            returns("GameGUI.ClickWindowText", GameGUI.ClickWindowText, state.windowName, state.helperText, state.windowNameIndex)
        end
    elseif windowReaders[action] then
        list(group.actionMemberIds[action], windowReaders[action])
    elseif windowReaderActions[action] then
        list("GameGUI." .. action, function()
            local value = GameGUI[action]()
            if value == nil then
                return app:ReturnsResult("GameGUI", action, nil)
            end
            local result = App.TableResult({ "Return", "Value" })
            addFlatRows(result, "result", App.CopyReadOnlyView(value), 0)
            return result
        end)
    elseif action == "normalizeText" then
        returns("GameGUI.NormalizeText", GameGUI.NormalizeText, state.helperText)
    elseif action == "chooseMenuOption" then
        returns("GameGUI.ChooseMenuOption", GameGUI.ChooseMenuOption, state.helperText)
    elseif action == "openItemMenu" then
        returns("GameGUI.OpenItemMenu", GameGUI.OpenItemMenu, state.param1, state.param2)
    elseif action == "getItemMenuTarget" then
        returns("GameGUI.GetItemMenuTarget", GameGUI.GetItemMenuTarget)
    elseif action == "getPointCount" then
        returns("GameGUI.GetPointCount", GameGUI.GetPointCount)
    elseif action == "getNumberRange" then
        returns("GameGUI.GetNumberRange", GameGUI.GetNumberRange)
    elseif action == "getDialogueError" then
        returns("GameGUI.GetDialogueError", GameGUI.GetDialogueError)
    elseif action == "isSkipCutscenePrompt" then
        returns("GameGUI.IsSkipCutscenePrompt", GameGUI.IsSkipCutscenePrompt)
    elseif action == "isRetainerInventoryOpen" then
        returns("GameGUI.IsRetainerInventoryOpen", GameGUI.IsRetainerInventoryOpen)
    elseif action == "answerYesNo" then
        returns("GameGUI.AnswerYesNo", GameGUI.AnswerYesNo, state.answerYes)
    elseif action == "advanceTalk" then
        returns("GameGUI.AdvanceTalk", GameGUI.AdvanceTalk)
    elseif action == "getErrorText" then
        returns("GameGUI.GetErrorText", GameGUI.GetErrorText)
    elseif action == "executeCommand" or action == "executeLocation" then
        if not state.commandId then
            state.lastResult = "Select a command."
            return
        end
        if action == "executeCommand" then
            returns("GameGUI.ExecuteCommand", GameGUI.ExecuteCommand, state.commandId,
                state.param1, state.param2, state.param3, state.param4)
        else
            returns("GameGUI.ExecuteLocationCommand", GameGUI.ExecuteLocationCommand, state.commandId,
                state.x, state.y, state.z, state.param1, state.param2, state.param3, state.param4)
        end
    elseif action == "runMainCommand" then
        returns("GameGUI.RunMainCommand", GameGUI.RunMainCommand, state.param1)
    elseif action == "isMainCommandUnlocked" then
        returns("GameGUI.IsMainCommandUnlocked", GameGUI.IsMainCommandUnlocked, state.param1)
    elseif action == "setCommandMonitor" then
        local ok, failure = app:CheckedCall("GameGUI", "GameGUI.Monitor.SetCommands",
            GameGUI.Monitor.SetCommands, state.commandMonitorEnabled)
        state.lastResult = ok and ("Command logging " .. (state.commandMonitorEnabled and "on." or "off.")) or
            App.FormatResult(failure)
    elseif action == "addItemMenuEntry" then
        local ok, entryId = app:CheckedCall("GameGUI", "GameGUI.AddItemMenuEntry", GameGUI.AddItemMenuEntry, "API-Explorer", function(stack)
            state.lastResult = ("Chosen: item %d x%d, container %d, slot %d"):format(Inventory.NormalizeItemId(stack.ItemId),
                stack.Quantity, stack.ContainerType, stack.Slot)
        end)
        if ok and entryId then
            state.itemMenuEntryId = entryId
        end
        state.lastResult = ok and app:ReturnsResult("GameGUI", action, entryId) or App.FormatResult(entryId)
    elseif action == "removeItemMenuEntry" then
        local ok, removed = app:CheckedCall("GameGUI", "GameGUI.RemoveItemMenuEntry", GameGUI.RemoveItemMenuEntry, state.itemMenuEntryId or 0)
        if ok and removed then
            state.itemMenuEntryId = nil
        end
        state.lastResult = ok and app:ReturnsResult("GameGUI", action, removed) or App.FormatResult(removed)
    elseif action == "addItemTooltipLine" then
        local ok, lineId = app:CheckedCall("GameGUI", "GameGUI.AddItemTooltipLine", GameGUI.AddItemTooltipLine, "API-Explorer: {market} gil")
        if ok and lineId then
            state.itemTooltipLineId = lineId
        end
        state.lastResult = ok and app:ReturnsResult("GameGUI", action, lineId) or App.FormatResult(lineId)
    elseif action == "removeItemTooltipLine" then
        local ok, removed = app:CheckedCall("GameGUI", "GameGUI.RemoveItemTooltipLine", GameGUI.RemoveItemTooltipLine, state.itemTooltipLineId or 0)
        if ok and removed then
            state.itemTooltipLineId = nil
        end
        state.lastResult = ok and app:ReturnsResult("GameGUI", action, removed) or App.FormatResult(removed)
    else
        state.lastResult = "Unknown GameGUI action."
        return
    end
    GameGuiApiExplorer.Refresh(app, state)
end

-- Runs `body` and then `close`, also when `body` fails, so an ImGui container
-- opened here is always closed before the error moves on.
local function guarded(close, body, ...)
    local ok, failure = pcall(body, ...)
    close()
    if not ok then
        error(failure, 0)
    end
end

local function tooltip(text)
    if GUI.IsItemHovered() then
        GUI.SetTooltip(text)
    end
end

local function drawPickerRows(app, state)
    if #state.monitorRows == 0 then
        GUI.TextDisabled("No loaded windows")
        return
    end
    local warn = Theme.colors.warn
    for _, pickerRow in ipairs(state.monitorRows) do
        if state.monitorNeedle == "" or pickerRow.lowerName:find(state.monitorNeedle, 1, true) then
            local _, changed = GUI.Checkbox(pickerRow.checkboxLabel, pickerRow.hooked)
            if changed then
                app:SetState("GameGUI", "hookToggle", pickerRow.name)
            end
            if not pickerRow.loaded then
                GUI.SameLine()
                GUI.TextColored(warn[1], warn[2], warn[3], warn[4], "not loaded")
                tooltip("Still recorded, but not loaded now. Untick it to stop recording it.")
            end
        end
    end
end

-- The Windows popup: ticked windows, recorded while All windows is off. Recorded
-- windows that are not loaded any more come first, marked, so they can be unticked.
local function drawWindowPicker(app, state)
    if GUI.Button(pickerRefreshLabel) then
        app:SetAction("GameGUI", "refreshWindows")
    end
    tooltip("Refresh loaded windows")
    GUI.SameLine()
    GUI.SetNextItemWidth(260)
    local filter, filterChanged = GUI.InputTextWithHint("##api.gui.monitor.filter", "Filter windows", state.monitorFilter)
    if filterChanged then
        app:SetState("GameGUI", "monitorFilter", filter)
    end
    if state.monitorAll then
        GUI.TextDisabled("All windows are recorded. Ticks apply when All windows is off.")
    end
    GUI.BeginChild("##api.gui.monitor.list", 300, VISIBLE_PICKER_ROWS * GUI.GetFrameHeightWithSpacing(), ImGuiChildFlags.None)
    guarded(GUI.EndChild, drawPickerRows, app, state)
end

local function drawHistoryRows(app, state)
    local padding = Theme.metrics.padding
    local iconButton = Theme.metrics.iconWidth + 2 * padding
    -- CalcTextSize returns width and height; the column takes the width only.
    local numberWidth = GUI.CalcTextSize("#00000")
    GUI.TableSetupColumn("#", ImGuiTableColumnFlags.WidthFixed, numberWidth)
    GUI.TableSetupColumn("Window", ImGuiTableColumnFlags.WidthStretch, 0.3)
    GUI.TableSetupColumn("Values", ImGuiTableColumnFlags.WidthStretch, 0.7)
    GUI.TableSetupColumn("##actions", ImGuiTableColumnFlags.WidthFixed, 3 * iconButton + 2 * Theme.metrics.spacing)
    GUI.TableHeadersRow()
    for _, historyRow in ipairs(state.callbackRows) do
        GUI.TableNextRow()
        GUI.TableNextColumn()
        GUI.TextDisabled(historyRow.sequenceText)
        GUI.TableNextColumn()
        GUI.Text(historyRow.window)
        GUI.TableNextColumn()
        GUI.TextWrapped(historyRow.valuesText)
        GUI.TableNextColumn()
        if historyRow.replayable then
            if GUI.SmallButton(historyRow.replayLabel) then
                app:SetState("GameGUI", "replaySequence", historyRow.sequence)
                app:SetAction("GameGUI", "replayCallback")
            end
            tooltip("Replay: send these values to the window again")
        else
            GUI.TextDisabled(Icons.Ban or "-")
            tooltip("Cannot be replayed: it holds values Lua cannot send")
        end
        GUI.SameLine()
        if GUI.SmallButton(historyRow.copyLabel) then
            GUI.SetClipboardText(historyRow.line)
        end
        tooltip("Copy as a Lua line")
        GUI.SameLine()
        if GUI.SmallButton(historyRow.editLabel) then
            app:SetState("GameGUI", "composeText", historyRow.line)
        end
        tooltip("Edit in the Send line below")
    end
end

local function drawHistoryTable(app, state)
    local flags = bit.bor(ImGuiTableFlags.BordersInnerH, ImGuiTableFlags.RowBg,
        ImGuiTableFlags.ScrollY, ImGuiTableFlags.SizingStretchProp)
    if GUI.BeginTable("##api.gui.history", 4, flags) then
        guarded(GUI.EndTable, drawHistoryRows, app, state)
    end
end

-- One line to write, paste or edit a callback, then send it.
local function drawComposer(app, state)
    GUI.AlignTextToFramePadding()
    GUI.TextDisabled("Send")
    GUI.SameLine(Theme.metrics.labelWidth)
    local buttonWidth = Theme.metrics.iconWidth + 2 * Theme.metrics.padding + Theme.metrics.spacing
    GUI.SetNextItemWidth(-2 * buttonWidth)
    local text, changed = GUI.InputTextWithHint("##api.gui.compose", COMPOSE_HINT, state.composeText)
    if changed then
        app:SetState("GameGUI", "composeText", text)
    end
    tooltip(COMPOSE_TOOLTIP)
    GUI.SameLine()
    if GUI.Button(sendLabel) then
        app:SetAction("GameGUI", "sendComposed")
    end
    tooltip("Send to the window")
    GUI.SameLine()
    if GUI.Button(pasteLabel) then
        local clipboard = GUI.GetClipboardText()
        if clipboard then
            app:SetState("GameGUI", "composeText", clipboard)
        end
    end
    tooltip("Paste a copied line")
    -- The line below shows the send result, else what the text will do.
    if state.composeResult ~= "" then
        GUI.SetCursorPosX(Theme.metrics.labelWidth)
        GUI.TextWrapped(state.composeResult)
    elseif state.composeStatus ~= "" then
        GUI.SetCursorPosX(Theme.metrics.labelWidth)
        if state.composeValid then
            GUI.TextDisabled(state.composeStatus)
        else
            local bad = Theme.colors.bad
            GUI.TextColored(bad[1], bad[2], bad[3], bad[4], state.composeStatus)
        end
    end
end

-- The callback recorder under the Record switches: the windows it records, the
-- recorded history with replay, copy and edit, and the Send line.
local function drawRecorder(app, state)
    GUI.AlignTextToFramePadding()
    GUI.TextDisabled("Windows")
    GUI.SameLine(Theme.metrics.labelWidth)
    if GUI.Button(state.monitorButtonLabel, -1, 0) then
        GUI.OpenPopup(PICKER_POPUP)
        app:SetAction("GameGUI", "refreshWindows")
    end
    tooltip("Choose the windows to record while All windows is off")
    if GUI.BeginPopup(PICKER_POPUP) then
        guarded(GUI.EndPopup, drawWindowPicker, app, state)
    end
    if state.monitorError ~= "" then
        GUI.PushStyleColor(ImGuiCol.Text, unpack(Theme.colors.bad))
        GUI.TextWrapped(state.monitorError)
        GUI.PopStyleColor()
    end
    if #state.callbackRows == 0 then
        GUI.TextWrapped("No recorded callbacks yet. Turn on Record, then use a game window.")
    else
        -- The history scrolls in its own box of up to VISIBLE_CALLBACK_ROWS rows.
        local rows = math.max(3, math.min(#state.callbackRows, VISIBLE_CALLBACK_ROWS)) + 1
        GUI.BeginChild("##api.gui.callback.history", -1, rows * GUI.GetFrameHeightWithSpacing(), ImGuiChildFlags.None)
        guarded(GUI.EndChild, drawHistoryTable, app, state)
    end
    drawComposer(app, state)
end

function GameGuiApiExplorer.DrawTabPanel(app, state, tabId)
    if tabId == "callbacks" then
        drawRecorder(app, state)
        GUI.Separator()
    end
end

-- What the rows of a section describe.
group.subjects = {
    windows = {
        { key = "windowSelection", label = "Window", type = "choice", optionsKey = "windowLabels",
            tooltip = "The window the members below read and send to" },
        { key = "refreshWindows", label = "Refresh windows", type = "button", action = "refreshWindows" },
        { key = "outlineAll", label = "Outline all", type = "bool",
            tooltip = "Outline all visible windows on screen with their names" },
    },
    callbacks = {
        { key = "recording", label = "Record", type = "bool",
            tooltip = "Record the callbacks game windows send, such as your clicks" },
        { key = "monitorAll", label = "All windows", type = "bool",
            tooltip = "Record every window; off records the windows ticked under Windows" },
        { key = "clearCallbacks", label = "Clear history", type = "button", action = "clearCallbacks" },
    },
    commands = {
        { key = "commandFilter", label = "Filter", type = "text", hint = "Filter command names" },
        { key = "commandIndex", label = "Command", type = "choice", optionsKey = "commandLabels",
            tooltip = "The command ExecuteCommand and ExecuteLocationCommand send" },
    },
}
group.subjectNote = "subjectText"

-- The inputs of each call.
local function textInput(label)
    return { { key = "helperText", label = label, type = "text" } }
end
local mainCommandInputs = { { key = "param1", label = "mainCommandId", type = "int", tooltip = "MainCommand row ID" } }
local commandInputs = {}
local locationInputs = {
    { key = "x", label = "x", type = "float" },
    { key = "y", label = "y", type = "float" },
    { key = "z", label = "z", type = "float" },
}
for index = 1, 4 do
    local input = { key = "param" .. index, label = "param" .. index, type = "int", tooltip = "Signed command parameter" }
    commandInputs[index] = input
    locationInputs[#locationInputs + 1] = input
end
group.inputs = {
    runMainCommand = mainCommandInputs,
    isMainCommandUnlocked = mainCommandInputs,
    getValue = { { key = "valueIndex", label = "index", type = "int", tooltip = "Value position, from 1" } },
    fireCallback = {
        { key = "callbackValuesText", label = "values", type = "text", hint = "{{3, 17}, {5, 5}}", tooltip = VALUES_TOOLTIP },
        { key = "callbackClose", label = "close", type = "bool", tooltip = "Let the game hide or close the window" },
    },
    receiveEvent = {
        { key = "eventType", label = "eventType", type = "int", tooltip = "AtkEventType, 0 to 255; 25 is a button click" },
        { key = "eventParam", label = "eventParam", type = "int" },
    },
    normalizeText = textInput("text"),
    findWindowText = textInput("text"),
    clickWindowText = textInput("text"),
    chooseMenuOption = textInput("texts"),
    openItemMenu = {
        { key = "param1", label = "containerType", type = "int", tooltip = "InventoryType value; 0 to 3 are the bags" },
        { key = "param2", label = "slot", type = "int", tooltip = "Native slot, from 0" },
    },
    answerYesNo = { { key = "answerYes", label = "yes", type = "bool" } },
    executeCommand = commandInputs,
    executeLocation = locationInputs,
    setCommandMonitor = { { key = "commandMonitorEnabled", label = "enabled", type = "bool" } },
}

group.create = GameGuiApiExplorer.Create
group.apply = GameGuiApiExplorer.Apply
group.refresh = GameGuiApiExplorer.Refresh
group.update = GameGuiApiExplorer.Update
group.drawOverlay = GameGuiApiExplorer.DrawOverlay
group.execute = GameGuiApiExplorer.Execute
group.drawTabPanel = GameGuiApiExplorer.DrawTabPanel
end
