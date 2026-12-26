-- Physical bag selection, filtered lookup, live slots, and explicit commands.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
InventoryApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Inventory",
    icon = Icons.Suitcase or Icons.Cube,
    source = "FFXIVMinion.d.lua / Inventory, InventorySlot, InventoryQuery",
    summary = "Physical containers, live item slots, and filtered lookup.",
    tabs = {
        { id = "inventory", label = "Inventory" },
        { id = "query", label = "Query" },
        { id = "item", label = "Item" },
        { id = "commands", label = "Commands" },
        { id = "transmutation", label = "Transmutation" },
    },
    members = {},
}
local function add(tab, id, kind, signature, summary, parameters, returns, action, liveKey, staticData)
    local member = {
        tab = tab, id = id, name = id:match("[^.]+$") or id,
        kind = kind, signature = signature, summary = summary,
        parameters = parameters, returns = returns, action = action,
        liveKey = liveKey, staticData = staticData,
    }
    group.members[#group.members + 1] = member
    return member
end

local families = {
    { "Bags", "Inventory1 Inventory2 Inventory3 Inventory4" },
    { "Equipped", "EquippedItems" },
    { "Special", [[Currency Crystals MailEdit Mail KeyItems HandIn BlockedItems Examine Reclaim
HousingExteriorAppearanceEdit HousingInteriorAppearanceEdit ReconstructionBuyback]] },
    { "Armoury", [[ArmoryOffHand ArmoryHead ArmoryBody ArmoryHands ArmoryWaist ArmoryLegs ArmoryFeet
ArmoryEar ArmoryNeck ArmoryWrist ArmoryRings ArmorySoulCrystal ArmoryMainHand]] },
    { "Saddlebags", "SaddleBag1 SaddleBag2 PremiumSaddleBag1 PremiumSaddleBag2" },
    { "Cosmic", "Cosmopouch1 Cosmopouch2" },
    { "Retainer", [[RetainerPage1 RetainerPage2 RetainerPage3 RetainerPage4 RetainerPage5 RetainerPage6
RetainerPage7 RetainerEquippedItems RetainerGil RetainerCrystals RetainerMarket]] },
    { "Company", [[FreeCompanyPage1 FreeCompanyPage2 FreeCompanyPage3 FreeCompanyPage4 FreeCompanyPage5
FreeCompanyGil FreeCompanyCrystals]] },
    { "Housing", [[HousingExteriorAppearance HousingExteriorPlacedItems HousingInteriorAppearance
HousingInteriorPlacedItems1 HousingInteriorPlacedItems2 HousingInteriorPlacedItems3 HousingInteriorPlacedItems4
HousingInteriorPlacedItems5 HousingInteriorPlacedItems6 HousingInteriorPlacedItems7 HousingInteriorPlacedItems8
HousingInteriorPlacedItems9 HousingInteriorPlacedItems10 HousingInteriorPlacedItems11 HousingInteriorPlacedItems12
HousingExteriorPlacedItems2 HousingExteriorStoreroom HousingInteriorStoreroom1 HousingInteriorStoreroom2
HousingInteriorStoreroom3 HousingInteriorStoreroom4 HousingInteriorStoreroom5 HousingInteriorStoreroom6
HousingInteriorStoreroom7 HousingInteriorStoreroom8 HousingInteriorStoreroom9 HousingInteriorStoreroom10
HousingInteriorStoreroom11 HousingExteriorStoreroom2]] },
}
local enumNames = {}
local familyLabels = {}
local typeNames = {}
for familyIndex, family in ipairs(families) do
    familyLabels[familyIndex] = family[1]
    family.ids = {}
    family.labels = {}
    for name in family[2]:gmatch("%S+") do
        local id = InventoryType[name]
        if type(id) == "number" then
            family.ids[#family.ids + 1] = id
            enumNames[#enumNames + 1] = name
            local label = name:gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2")
            family.labels[#family.labels + 1] = label
            typeNames[id] = name
        end
    end
end

InventoryApiExplorer.EnumNames = table.concat(enumNames, " ")
local scopeLabels = {}
local scopeValues = {}
for _, scope in ipairs({
    { "Player bags", InventoryGroup.PlayerBags },
    { "Armoury", InventoryGroup.Armoury },
    { "Saddlebags", InventoryGroup.Saddlebags },
    { "Premium saddlebags", InventoryGroup.PremiumSaddlebags },
    { "Equipped", InventoryGroup.Equipped },
}) do
    if type(scope[2]) == "number" then
        scopeLabels[#scopeLabels + 1] = scope[1]
        scopeValues[#scopeValues + 1] = scope[2]
    end
end
scopeLabels[#scopeLabels + 1] = "Selected container"

-- Rows Inventory.Iterate lists before it stops.
local MAX_RESULTS = 200

local containerParameter = row("containerType", "integer", "InventoryType physical container ID.")
local slotParameter = row("slot", "integer", "Native slot number, starting at 0.")
local scopeParameter = row("selection", "integer", "InventoryGroup or InventoryType value.")
local itemIdParameter = row("itemId", "integer", "Base, HQ, or collectable Item ID.")
local slotResult = { row("slot", "Api.InventorySlot?", "Physical slot handle or nil.") }

add("inventory", "Inventory.GetContainerSize", "function",
    "Inventory.GetContainerSize(containerType: integer): integer?", "Physical slot count.",
    { containerParameter }, { row("size", "integer?", "Slot count, or nil when not loaded.") }, nil, "inventory.size")
add("inventory", "Inventory.GetFreeSlots", "function",
    "Inventory.GetFreeSlots(selection?: integer): integer, boolean", "Free slots in a selected group or container.",
    { scopeParameter }, { row("count", "integer", "Free slot count."),
      row("complete", "boolean", "All selected containers were loaded.") }, "freeSlots")
add("inventory", "Inventory.GetItemCount", "function",
    "Inventory.GetItemCount(itemId: integer, selection?: integer, hq?: boolean, collectable?: boolean): integer, boolean",
    "Count matching items in a selected group or container.",
    { itemIdParameter, scopeParameter, row("hq", "boolean?", "Quality filter; nil does not filter."),
      row("collectable", "boolean?", "Collectable filter; nil does not filter.") },
    { row("count", "integer", "Matching quantity."),
      row("complete", "boolean", "All selected containers were loaded.") }, "itemCount")
add("inventory", "Inventory.GetEquippedItemCount", "function",
    "Inventory.GetEquippedItemCount(itemId: integer, hq?: boolean, collectable?: boolean): integer, boolean",
    "Count an item the character carries: bags, crystals, key items, armoury chest and equipped gear.",
    { itemIdParameter, row("hq", "boolean?", "Quality filter; nil does not filter."),
      row("collectable", "boolean?", "Collectable filter; nil does not filter.") },
    { row("count", "integer", "Matching quantity."),
      row("complete", "boolean", "All carried containers were loaded.") }, "carriedCount")
add("inventory", "Inventory.GetSlot", "function",
    "Inventory.GetSlot(containerType: integer, slot: integer): Api.InventorySlot?",
    "Get a physical slot handle.", { containerParameter, slotParameter }, slotResult, "getSlot")
add("inventory", "Inventory.GetSortedSlot", "function",
    "Inventory.GetSortedSlot(containerType: integer, displayPosition: integer): Api.InventorySlot?",
    "Get the physical slot at a displayed position.",
    { containerParameter, row("displayPosition", "integer", "Displayed position, starting at 1.") },
    slotResult, "sortedSlot").sideEffect = "Lists every display position of the container that holds an item."
add("inventory", "Inventory.GetSortState", "function",
    "Inventory.GetSortState(containerType: integer): boolean?, integer?", "Selected container sort state.",
    { containerParameter }, { row("sorting", "boolean?", "Sort is running."),
      row("percent", "integer?", "Sort progress percentage.") }, "sortState")
add("inventory", "Inventory.NormalizeItemId", "function",
    "Inventory.NormalizeItemId(itemId: integer): integer", "Strip HQ or collectable ID encoding.",
    { itemIdParameter }, { row("baseId", "integer", "Base Item ID.") }, "normalize")
add("inventory", "Inventory.IsItemObtained", "function",
    "Inventory.IsItemObtained(itemId: integer): boolean?",
    "Obtained mark of an unlock item: its minion, mount, orchestrion roll, card, emote or hairstyle, barding, fashion accessory or facewear is learned.",
    { row("itemId", "integer", "Item ID, 1 to 999999.") },
    { row("obtained", "boolean?", "Nil for an item that unlocks none of these, a framer's kit, or before login.") }, "obtained")
add("inventory", "Inventory.GetItemIdBySpecialId", "function",
    "Inventory.GetItemIdBySpecialId(specialId: integer): integer?",
    "Currency item of a special currency ID, as scrip costs and collectable rewards name them.",
    { row("specialId", "integer", "Special currency ID, 0 to 255.") },
    { row("itemId", "integer?", "Item ID; nil for 0, an unknown ID, or before login.") }, "specialCurrency")

-- The query calls are shown with examples; Iterate runs a fixed example query.
local queryExample = [[
local query = Inventory.CreateQuery()
query:SetContainer(InventoryGroup.PlayerBags)
query:Add(InventoryValue.IsHQ, ValueCompare.Equal, true)
for _, slot in Inventory.Iterate(query) do
    log(slot.ItemId, slot.Quantity)
end]]
add("query", "Inventory.CreateQuery", "function",
    "Inventory.CreateQuery(): Api.InventoryQuery", "Create a reusable AND query.", nil,
    { row("query", "Api.InventoryQuery", "New query.") }).example = queryExample
local iterate = add("query", "Inventory.Iterate", "function",
    "for cursor, slot in Inventory.Iterate(queryOrSelection) do ... end",
    "Iterate matching physical slots; defaults to player bags.",
    { row("queryOrSelection", "Api.InventoryQuery|integer?", "Query, group, or physical container.") },
    { row("cursor", "number", "Opaque iterator cursor."),
      row("slot", "Api.InventorySlot", "Matching physical slot.") }, "iterate")
iterate.returnsLabel = "Yields"
iterate.sideEffect = "Runs the chosen example query and lists its slots."
iterate.example = queryExample
add("query", "InventoryQuery.SetContainer", "function",
    "query:SetContainer(selection: integer)", "Replace query scope with one group or container.",
    { scopeParameter }, nil).example = "query:SetContainer(InventoryGroup.Armoury)"
add("query", "InventoryQuery.SetContainers", "function",
    "query:SetContainers(selection1: integer, selection2: integer, ...)",
    "Replace query scope with a union of groups or containers.",
    { scopeParameter, row("selection2", "integer", "Additional group or container.") },
    nil).example = "query:SetContainers(InventoryGroup.PlayerBags,\n    InventoryGroup.Saddlebags)"
add("query", "InventoryQuery.GetContainer", "function",
    "query:GetContainer(): integer?", "Single selected scope; nil after multi-selection.", nil,
    { row("selection", "integer?", "InventoryGroup or InventoryType value.") }).example =
    "local selection = query:GetContainer()"
add("query", "InventoryQuery.GetConditionCount", "function",
    "query:GetConditionCount(): integer", "Number of AND conditions (0 to 32).", nil,
    { row("count", "integer", "Condition count.") }).example = "local count = query:GetConditionCount()"
add("query", "InventoryQuery.Add", "function",
    "query:Add(field: integer, comparison: integer, value: number|boolean)",
    "Add a filter condition (up to 32).",
    { row("field", "integer", "InventoryValue constant."),
      row("comparison", "integer", "ValueCompare constant."),
      row("value", "number|boolean", "Boolean fields accept only Equal or NotEqual.") },
    nil).example = "query:Add(InventoryValue.Condition,\n    ValueCompare.Less, 0.5)"
add("query", "InventoryQuery.Remove", "function",
    "query:Remove(field: integer)", "Remove conditions for one field.",
    { row("field", "integer", "InventoryValue constant.") }, nil).example = "query:Remove(InventoryValue.Condition)"
add("query", "InventoryQuery.Clear", "function",
    "query:Clear()", "Remove all conditions.", nil, nil).example = "query:Clear()"

local slotFields = {
    { "ContainerType", "integer", "InventoryType physical container ID." },
    { "Slot", "integer", "Native slot number." },
    { "ItemId", "integer?", "Encoded item ID; zero when empty." },
    { "Quantity", "integer?", "Stack quantity." },
    { "IsEmpty", "boolean?", "Slot has no item." },
    { "IsHQ", "boolean?", "High-quality item." },
    { "IsCollectable", "boolean?", "Collectable item." },
    { "Collectability", "integer?", "Collectability value." },
    { "Flags", "integer?", "Item flag bits." },
    { "IsRelic", "boolean?", "Relic flag." },
    { "IsCompanyCrest", "boolean?", "Company crest flag." },
    { "Condition", "number?", "Condition from 0 to 1." },
    { "ConditionRaw", "integer?", "Native condition value." },
    { "Spiritbond", "number?", "Spiritbond from 0 to 1." },
    { "SpiritbondRaw", "integer?", "Native spiritbond value." },
    { "GlamourId", "integer?", "Glamour Item ID." },
    { "Stain1", "integer?", "First dye ID." },
    { "Stain2", "integer?", "Second dye ID." },
    { "IsInGearset", "boolean?", "Item is registered in a gearset." },
    { "IsMarketable", "boolean?", "Physical item can be sold on the market." },
}
-- Slot fields are live values; IsInGearset and IsMarketable are read on Run.
for _, spec in ipairs(slotFields) do
    local member = add("item", "InventorySlot." .. spec[1], "property",
        "slot." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) })
    if spec[1] == "IsInGearset" or spec[1] == "IsMarketable" then
        member.action = "read." .. spec[1]
    else
        member.liveKey = "inventory.slot." .. spec[1]
    end
end
local function materiaReturns(valueType)
    local returns = {}
    for index = 1, 5 do
        returns[#returns + 1] = row("materia" .. tostring(index), valueType, "Materia socket " .. tostring(index) .. ".")
    end
    return returns
end
add("item", "InventorySlot.GetMateriaIds", "function",
    "slot:GetMateriaIds(): integer?, integer?, integer?, integer?, integer?",
    "Materia row IDs in socket order; nothing while stale.", nil, materiaReturns("integer?"), "slot.materiaIds")
add("item", "InventorySlot.GetMateriaGrades", "function",
    "slot:GetMateriaGrades(): integer?, integer?, integer?, integer?, integer?",
    "Materia grades in socket order; nothing while stale.", nil, materiaReturns("integer?"), "slot.materiaGrades")
local slotCommandResult = { row("submitted", "boolean", "Request submitted."),
    row("status", "string", "Submitted, Rejected, Stale or NativeFault.") }
for _, spec in ipairs({
    { "Repair", "slot:Repair(useDarkMatter: boolean): boolean, string", "Repair this item.",
      { row("useDarkMatter", "boolean", "Use dark matter when true.") },
      { row("submitted", "boolean", "Request submitted."),
        row("status", "string", "Submitted, Rejected, Stale, Unavailable or NativeFault.") } },
    { "RetrieveMateria", "slot:RetrieveMateria(): boolean, string", "Retrieve materia.", nil, slotCommandResult },
    { "Desynthesize", "slot:Desynthesize(): boolean, string", "Desynthesize this item.", nil, slotCommandResult },
    { "Reduce", "slot:Reduce(): boolean, string", "Aetherial reduction.", nil, slotCommandResult },
    { "ExtractMateria", "slot:ExtractMateria(): boolean, string, integer?", "Extract materia.", nil,
      { slotCommandResult[1], slotCommandResult[2], row("result", "integer?", "Native result code.") } },
    { "OpenMelding", "slot:OpenMelding(): boolean, string", "Open melding for this item.", nil, slotCommandResult },
    { "MeldMateria", "slot:MeldMateria(materia: Api.InventorySlot): boolean, string", "Meld a materia into this item.",
      { row("materia", "Api.InventorySlot", "Materia slot in the bags; the open melding window must list it.") },
      { row("submitted", "boolean", "Request submitted."),
        row("status", "string", "Submitted, Pending (melding begun; run again), Unavailable, Rejected, Stale or NativeFault.") } },
    { "LowerQuality", "slot:LowerQuality(): boolean, string", "Convert HQ item to normal quality.", nil, slotCommandResult },
}) do
    local member = add("item", "InventorySlot." .. spec[1], "function", spec[2], spec[3],
        spec[4], spec[5], "slot." .. spec[1])
    member.sideEffect = spec[3]
    member.command = true
end

local moveResult = {
    row("submitted", "boolean", "Game accepted request."),
    row("status", "string", "Submitted, Rejected, Stale, Unavailable (a saddlebag, retainer or company chest while its window is closed) or NativeFault."),
    row("result", "integer?", "Native result code; nil when the game was not called."),
}
local commands = {
    { "RepairAll", "Inventory.RepairAll(containerType: integer, useDarkMatter: boolean): boolean, string",
      "Repair all items in the selected container.",
      { containerParameter, row("useDarkMatter", "boolean", "Use dark matter when true.") },
      { row("submitted", "boolean", "Request submitted."),
        row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") } },
    { "Sort", "Inventory.Sort(containerType: integer): boolean, string", "Sort the selected container.",
      { containerParameter }, { row("submitted", "boolean", "Request submitted."),
        row("status", "string", "Submitted, Unavailable or NativeFault.") } },
    { "MoveItem", "Inventory.MoveItem(sourceType: integer, sourceSlot: integer, destinationType: integer, destinationSlot: integer, quantity?: integer): boolean, string, integer?",
      "Move the selected slot to a destination.",
      { row("sourceType", "integer", "Selected container."), row("sourceSlot", "integer", "Selected native slot."),
        row("destinationType", "integer", "Destination InventoryType."),
        row("destinationSlot", "integer", "Destination native slot."),
        row("quantity", "integer?", "Free Company chest only: part of the stack; this page moves the whole stack.") }, moveResult },
    { "OpenSaddlebags", "Inventory.OpenSaddlebags(): boolean, string",
      "Open the saddlebag window as the Chocobo Saddlebag main command does.", nil,
      { row("submitted", "boolean", "True also while it is open."), row("status", "string", "Submitted, Unavailable or NativeFault.") } },
    { "SplitItem", "Inventory.SplitItem(containerType: integer, slot: integer, quantity: integer): boolean, string, integer?",
      "Split a stack in the selected slot.",
      { containerParameter, slotParameter, row("quantity", "integer", "Amount to split.") }, moveResult },
    { "DiscardItem", "Inventory.DiscardItem(containerType: integer, slot: integer): boolean, string, integer?",
      "Discard the selected item.", { containerParameter, slotParameter }, moveResult },
}
for _, spec in ipairs(commands) do
    local member = add("commands", "Inventory." .. spec[1], "function", spec[2], spec[3],
        spec[4], spec[5], spec[1])
    member.sideEffect = spec[3]
    member.command = true
end

add("commands", "Inventory.GetWeeklyTomestones", "function", "Inventory.GetWeeklyTomestones(): { ItemId: integer, Acquired: integer, Limit: integer }?",
    "The tomestone with a weekly limit: what was got since the weekly reset, and the limit.", nil,
    { row("tomestones", "{ ItemId, Acquired, Limit }?", "New table; nil without a character.") }, "GetWeeklyTomestones")
add("commands", "Inventory.GetRememberedStorages", "function", "Inventory.GetRememberedStorages(): Api.Inventory.RememberedStorage[]?",
    "The saddlebags, glamour dresser and retainers with their items, without opening them.", nil,
    { row("storages", "Api.Inventory.RememberedStorage[]?", "Kind, RetainerId, IsCurrent, Items and Worn of each; nil without a character.") },
    "GetRememberedStorages")
add("commands", "Inventory.FindRemembered", "function", "Inventory.FindRemembered(itemId: integer, hq?: boolean): Api.Inventory.RememberedPlace[], integer",
    "Which of the remembered storages hold an item. API-Lib.",
    { row("itemId", "integer", "Base Item ID."), row("hq", "boolean?", "Filter by HQ state; nil does not filter.") },
    { row("places", "Api.Inventory.RememberedPlace[]", "Kind, RetainerId, IsCurrent and Quantity of each storage that has it."), row("total", "integer", "Units in all of them.") },
    "FindRemembered")
add("commands", "Inventory.GetFreeCompanyChest", "function", "Inventory.GetFreeCompanyChest(): Api.Inventory.FreeCompanyChest?",
    "The Free Company chest: your access to each part, whether it is loaded, and its gil.", nil,
    { row("chest", "Api.Inventory.FreeCompanyChest?", "Containers (Type, Access, IsLoaded), Gil and IsBusy; nil while the chest window is closed.") },
    "GetFreeCompanyChest")
add("commands", "Inventory.GetFreeCompanyChestHistory", "function", "Inventory.GetFreeCompanyChestHistory(): Api.Inventory.FreeCompanyChestEntry[]?",
    "What members put into and took out of the Free Company chest, newest first.", nil,
    { row("entries", "Api.Inventory.FreeCompanyChestEntry[]?", "Container, ItemId (1 is gil), Quantity, IsHQ, IsDeposit, Name and Date; nil while the history window is closed.") },
    "GetFreeCompanyChestHistory")
for _, spec in ipairs({
    { "DepositFreeCompanyChestGil", "Put gil into the Free Company chest." },
    { "WithdrawFreeCompanyChestGil", "Take gil out of the Free Company chest." },
}) do
    local member = add("commands", "Inventory." .. spec[1], "function", "Inventory." .. spec[1] .. "(gil: integer): boolean, string", spec[2],
        { row("gil", "integer", "At least 1.") },
        { row("submitted", "boolean", "Request submitted."), row("status", "string", "Submitted, Unavailable or NativeFault.") }, spec[1])
    member.sideEffect = spec[2]
    member.command = true
end

-- Bag room: the Profile Manager's Inventory settings decide each carried stack.
local itemChoices = { "Keep", "Use", "Vendor", "Market", "nil" }
local oncePlaces = { "Vendor", "Market" }
add("commands", "Inventory.GetDisposals", "function", "Inventory.GetDisposals(): Api.Inventory.Disposal[]?",
    "Stacks in the bags and the armoury chest the profile's Inventory settings sell.", nil,
    { row("disposals", "Api.Inventory.Disposal[]?", "Sell, ContainerType, Slot, ItemId, Quantity, IsHQ, UnitPrice, Rule, MarketPrice, ForMarket, Store, Once; nil while nothing can be read or the game's market check is not ready (a moment after a zone change).") },
    "GetDisposals")
add("commands", "Inventory.FindDisposal", "function", "Inventory.FindDisposal(reserved?: table<integer, boolean>, container?: integer): Api.InventorySlot?, Api.Inventory.Disposal?",
    "The next carried stack the Inventory settings sell. API-Lib.",
    { row("reserved", "table<integer, boolean>?", "Item IDs to leave alone."), row("container", "integer?", "InventoryGroup.PlayerBags or one InventoryType; nil any.") },
    { row("slot", "Api.InventorySlot?", "Nil when none is left."), row("disposal", "Api.Inventory.Disposal?", "Its record.") },
    "FindDisposal")
add("commands", "Inventory.FindItemToUse", "function", "Inventory.FindItemToUse(skip?: table<integer, boolean>, keepFree?: integer, always?: table<integer, boolean>): Api.InventorySlot?, string?",
    "The next stack in the bags worth using: an item of `always`, an unlock not learned yet (a minion, mount, orchestrion roll, card, emote or hairstyle, barding, fashion accessory, facewear, master recipe book or framer's kit), a gear set to unpack, a random-prize coffer, job quest armor or a quest gear coffer (Level N Weapon Coffer, White Oak to Ra'Kaznar) on a job it holds gear for from its level. Other coffers whose gear depends on the job are left alone. API-Lib.",
    { row("skip", "table<integer, boolean>?", "Item IDs to leave out."), row("keepFree", "integer?", "Bag slots listed items, gear sets and coffers leave free. Default 0."), row("always", "table<integer, boolean>?", "Item IDs to use whatever they do.") },
    { row("slot", "Api.InventorySlot?", "Nil when none is carried."), row("kind", "string?", "Listed, Minion, Mount, OrchestrionRoll, Card, Unlock, Barding, FashionAccessory, FramersKit, Facewear, RecipeBook, GearSet or Coffer.") },
    "FindItemToUse")
add("commands", "Inventory.FindFood", "function", "Inventory.FindFood(classJobId: integer, keep?: table<integer, boolean>): Api.InventorySlot?, number",
    "The food in the bags that helps a job most (gatherers GP, Gathering, Perception; crafters CP, Craftsmanship, Control), else the cheapest. API-Lib.",
    { row("classJobId", "integer", "ClassJob row ID; this page uses the player's."), row("keep", "table<integer, boolean>?", "Item IDs never to eat.") },
    { row("slot", "Api.InventorySlot?", "Nil without food."), row("score", "number", "The job's stats from it.") },
    "FindFood")
add("commands", "Inventory.FindPotion", "function", "Inventory.FindPotion(classJobId: integer, keep?: table<integer, boolean>): Api.InventorySlot?, number",
    "The medicine in the bags that raises a combat job's main attribute most (a tincture or gemdraught; Medicated, status 49). API-Lib.",
    { row("classJobId", "integer", "ClassJob row ID; this page uses the player's."), row("keep", "table<integer, boolean>?", "Item IDs never to use.") },
    { row("slot", "Api.InventorySlot?", "Nil without one."), row("score", "number", "The attribute cap of its bonus.") },
    "FindPotion")
add("commands", "Inventory.IsCraftingMaterial", "function", "Inventory.IsCraftingMaterial(itemId: integer): boolean",
    "Whether an item is a recipe's ingredient and not gear.",
    { row("itemId", "integer", "Item row ID.") },
    { row("material", "boolean", "False also while the game data cannot be read.") }, "IsCraftingMaterial")
add("commands", "Inventory.GetItemChoice", "function", "Inventory.GetItemChoice(itemId: integer): \"Keep\"|\"Use\"|\"Vendor\"|\"Market\"|nil",
    "The player's choice for an item in the shared item lists.",
    { row("itemId", "integer", "Item row ID.") },
    { row("choice", "string?", "Keep, Use, Vendor or Market; nil when the filters decide.") }, "GetItemChoice")
local setItemChoice = add("commands", "Inventory.SetItemChoice", "function", "Inventory.SetItemChoice(itemId: integer, choice?: \"Keep\"|\"Use\"|\"Vendor\"|\"Market\"): boolean",
    "Set the player's choice for an item, replacing the old one.",
    { row("itemId", "integer", "Item row ID."), row("choice", "string?", "Keep, Use, Vendor or Market; nil lets the filters decide.") },
    { row("saved", "boolean", "False when the profile cannot save it.") }, "SetItemChoice")
setItemChoice.sideEffect = "Changes the shared item lists."
setItemChoice.command = true
add("commands", "Inventory.GetOnceOrders", "function", "Inventory.GetOnceOrders(): Api.Inventory.OnceOrder[]",
    "The logged-in character's once-orders, oldest first.", nil,
    { row("orders", "Api.Inventory.OnceOrder[]", "ItemId, IsHQ, Quantity and Place (Vendor or Market) each; empty while no character is loaded.") }, "GetOnceOrders")
local setOnceOrder = add("commands", "Inventory.SetOnceOrder", "function", "Inventory.SetOnceOrder(itemId: integer, hq?: boolean, quantity: integer, place?: \"Vendor\"|\"Market\"): boolean",
    "Sell up to `quantity` units of an item once, at the next sale, whatever the item choices and filters say; a gear set's item stays. Quantity 0 removes the order.",
    { row("itemId", "integer", "Item row ID."), row("hq", "boolean?", "Default false; this page uses NQ."), row("quantity", "integer", "0 to 999999."),
      row("place", "string?", "Vendor or Market; required unless quantity is 0.") },
    { row("saved", "boolean", "False without a character or past 100 orders.") }, "SetOnceOrder")
setOnceOrder.sideEffect = "Changes the character's once-orders."
setOnceOrder.command = true

local transmutationFields = {
    { "IsActive", "boolean", "Transmutation UI is active." },
    { "HasHandler", "boolean", "Game handler is ready." },
    { "ShowErrorMessages", "boolean", "Game error messages are enabled." },
    { "InputNumericAddonId", "integer", "Quantity window ID." },
    { "SelectYesnoAddonId", "integer", "Confirmation window ID." },
    { "PendingAdd", "integer", "Pending add state." },
    { "MaxQuantity", "integer", "Maximum selectable quantity." },
    { "RemainingQuantity", "integer", "Quantity still available." },
    { "InventoryFilterIndex", "integer", "Game inventory filter index." },
    { "PendingItem", "Api.Inventory.TransmutationItem?", "Item awaiting confirmation." },
}
local transmutation = add("transmutation", "Inventory.Transmutation.GetData", "function",
    "Inventory.Transmutation.GetData(): Api.Inventory.TransmutationData?",
    "Current transmutation state.", nil,
    { row("data", "Api.Inventory.TransmutationData?", "Copied state or nil.") },
    "transmutation.getData", "inventory.transmutation.state")
transmutation.children = {}
for _, spec in ipairs(transmutationFields) do
    transmutation.children[#transmutation.children + 1] = {
        id = "TransmutationData." .. spec[1], name = spec[1],
        kind = spec[2] .. " property", signature = "data." .. spec[1] .. ": " .. spec[2],
        summary = spec[3], returns = { row("value", spec[2], spec[3]) },
        liveKey = "inventory.transmutation." .. spec[1],
    }
end
local transmutationSlot = add("transmutation", "TransmutationData.GetSlot", "function",
    "data:GetSlot(index: integer): Api.Inventory.TransmutationItem?",
    "Selected transmutation item at position 1 to 5.",
    { row("index", "integer", "Transmutation position, 1 to 5.") },
    { row("item", "Api.Inventory.TransmutationItem?", "Copied item reference or nil.") },
    "transmutation.getSlot", "inventory.transmutation.slot")
transmutationSlot.children = {}
for _, spec in ipairs({
    { "ContainerType", "integer", "Physical InventoryType." },
    { "Slot", "integer", "Native slot number." },
    { "ItemId", "integer", "Item ID." },
    { "Quantity", "integer", "Item quantity." },
}) do
    transmutationSlot.children[#transmutationSlot.children + 1] = {
        id = "TransmutationItemData." .. spec[1], name = spec[1],
        kind = spec[2] .. " property", signature = "data:GetSlot(index)." .. spec[1] .. ": " .. spec[2],
        summary = spec[3], returns = { row("value", spec[2], spec[3]) },
        liveKey = "inventory.transmutation.slot." .. spec[1],
    }
end
for _, spec in ipairs({
    { "Add", "Inventory.Transmutation.Add(slot: Api.InventorySlot): boolean, string", "Add the selected item." },
    { "Remove", "Inventory.Transmutation.Remove(index: integer): boolean, string", "Remove one selected item." },
    { "Confirm", "Inventory.Transmutation.Confirm(): boolean, string", "Confirm the transmutation." },
}) do
    local parameters = spec[1] == "Add" and { row("slot", "Api.InventorySlot", "Selected physical slot.") } or
        (spec[1] == "Remove" and { row("index", "integer", "Transmutation position, 1 to 5.") } or nil)
    local member = add("transmutation", "Inventory.Transmutation." .. spec[1], "function",
        spec[2], spec[3], parameters, slotCommandResult, "transmutation." .. spec[1])
    member.sideEffect = spec[3]
    member.command = true
end
-- The "commands" section puts its members into Commands; these only read.
for _, member in ipairs(group.members) do
    if member.tab == "commands" and not member.command then
        member.role = "functions"
    end
end
ApiExplorerRegistry.Register(group)

-- The example queries of Inventory.Iterate: their containers and conditions.
local queryPresets = {
    { label = "Player bags", containers = { InventoryGroup.PlayerBags }, conditions = {} },
    { label = "HQ items in the bags", containers = { InventoryGroup.PlayerBags },
        conditions = { { "IsHQ", "Equal", true } } },
    { label = "Stacks of 99 or more in the bags", containers = { InventoryGroup.PlayerBags },
        conditions = { { "Quantity", "GreaterOrEqual", 99 } } },
    { label = "Collectables in the bags", containers = { InventoryGroup.PlayerBags },
        conditions = { { "IsCollectable", "Equal", true } } },
    { label = "Armoury gear below half condition", containers = { InventoryGroup.Armoury },
        conditions = { { "Condition", "Less", 0.5 } } },
    { label = "Equipped gear fully spiritbonded", containers = { InventoryGroup.Equipped },
        conditions = { { "Spiritbond", "GreaterOrEqual", 1 } } },
    { label = "Bags and saddlebags", containers = { InventoryGroup.PlayerBags, InventoryGroup.Saddlebags },
        conditions = {} },
}
local queryPresetLabels = {}
for index, preset in ipairs(queryPresets) do
    queryPresetLabels[index] = preset.label
end

-- Disposal fields beyond the slot's own ContainerType, Slot, ItemId and Quantity.
local disposalFields = { "IsHQ", "Sell", "Store", "Once", "ForMarket", "MarketPrice", "UnitPrice", "Rule" }

local function readField(object, name)
    return object[name]
end
local function currentType(state)
    local family = families[state.familyIndex + 1]
    return family and family.ids[state.containerIndex + 1] or 0
end
local function currentScope(state)
    return scopeValues[state.scopeIndex + 1] or currentType(state)
end
-- An InventoryType with its enum name: "0 (Inventory1)".
local function namedType(typeId)
    local name = typeNames[typeId]
    return name and (tostring(typeId) .. " (" .. name .. ")") or typeId
end
-- An item ID with its name: "5111 (Iron Ore)"; the ID alone when no name is known.
local function namedItem(app, itemId)
    if type(itemId) ~= "number" or itemId == 0 or not GameData.IsInitialized() then
        return itemId
    end
    local ok, name = app:CheckedCall("Items", "Items.GetItemName", Items.GetItemName, itemId)
    if ok and type(name) == "string" and name ~= "" then
        return tostring(itemId) .. " (" .. name .. ")"
    end
    return itemId
end
local function selectedSlot(app, state)
    local ok, slot = app:CheckedCall("Inventory", "Inventory.GetSlot",
        Inventory.GetSlot, currentType(state), state.slot)
    if not ok then
        return nil, App.FormatResult(slot)
    end
    if not slot then
        return nil, "No loaded slot."
    end
    return slot
end
-- What identifies a slot handle; the handle itself is valid only during this update.
local function addSlotRows(app, result, prefix, slot)
    App.AddRow(result, prefix .. ".ContainerType", namedType(slot.ContainerType))
    App.AddRow(result, prefix .. ".Slot", slot.Slot)
    App.AddRow(result, prefix .. ".ItemId", namedItem(app, slot.ItemId))
    App.AddRow(result, prefix .. ".Quantity", slot.Quantity)
end
-- A found slot as rows, then its second return; without a slot both returns as they are.
local function foundResult(app, action, slot, secondName, second)
    if not slot then
        return app:ReturnsResult("Inventory", action, slot, second)
    end
    local result = App.TableResult({ "Return", "Value" })
    addSlotRows(app, result, "slot", slot)
    if secondName then
        App.AddRow(result, secondName, second)
    end
    return result
end
-- One line about an item: name, item level and UI category. Also returns the name.
local function describeItem(app, slot)
    local itemId = slot and slot.ItemId or 0
    if itemId == 0 or not GameData.IsInitialized() then
        return "", nil
    end
    local nameOk, name = app:CheckedCall("Items", "Items.GetItemName", Items.GetItemName, itemId)
    local levelOk, level = app:CheckedCall("Items", "Items.GetItemLevel", Items.GetItemLevel, itemId)
    local categoryOk, category = app:CheckedCall("Items", "Items.GetItemUICategoryName",
        Items.GetItemUICategoryName, itemId)
    name = nameOk and type(name) == "string" and name ~= "" and name or nil
    local parts = { name or tostring(itemId) }
    if levelOk and type(level) == "number" and level > 0 then
        parts[#parts + 1] = "iLv " .. tostring(level)
    end
    if categoryOk and category and category ~= "" then
        parts[#parts + 1] = category
    end
    return table.concat(parts, "  ·  "), name
end
local function optionalFlag(index)
    if index == 1 then
        return true
    end
    if index == 2 then
        return false
    end
    return nil
end

function InventoryApiExplorer.Create(app, state)
    state.familyIndex = 0
    state.containerIndex = 0
    state.containerLabels = families[1].labels
    state.slot = 0
    state.scopeIndex = 0
    state.queryPreset = 0
    state.countItemId = 0
    state.specialId = 2
    state.qualityIndex = 0
    state.collectableIndex = 0
    state.destinationType = InventoryType.Inventory1
    state.destinationSlot = 0
    state.quantity = 1
    state.gil = 1
    state.useDarkMatter = true
    state.transmutationIndex = 1
    state.choiceItemId = 5111
    state.itemChoiceIndex = 0
    state.oncePlaceIndex = 0
    state.lastResult = ""
    state.nextRefreshAt = 0
    state.refreshedTab = ""
    state.itemSummary = ""
    state.subjectText = ""
    local ok, query = app:CheckedCall("Inventory", "Inventory.CreateQuery", Inventory.CreateQuery)
    state.query = ok and query or nil
end

function InventoryApiExplorer.Apply(app, state, pending)
    if pending.familyIndex ~= nil then
        state.familyIndex = math.max(0, math.min(#families - 1, pending.familyIndex))
        state.containerLabels = families[state.familyIndex + 1].labels
        state.containerIndex = 0
        state.slot = 0
        state.nextRefreshAt = 0
    end
    if pending.containerIndex ~= nil then
        local family = families[state.familyIndex + 1]
        state.containerIndex = math.max(0, math.min(#family.ids - 1, pending.containerIndex))
        state.slot = 0
        state.nextRefreshAt = 0
    end
    if pending.slot ~= nil then
        state.slot = math.max(0, math.min(511, pending.slot))
        state.nextRefreshAt = 0
    end
    if pending.scopeIndex ~= nil then
        state.scopeIndex = math.max(0, math.min(#scopeLabels - 1, pending.scopeIndex))
    end
    if pending.queryPreset ~= nil then
        state.queryPreset = math.max(0, math.min(#queryPresets - 1, pending.queryPreset))
    end
    if pending.countItemId ~= nil then
        state.countItemId = math.max(0, math.min(1999999, pending.countItemId))
    end
    if pending.specialId ~= nil then
        state.specialId = math.max(0, math.min(255, pending.specialId))
    end
    if pending.qualityIndex ~= nil then
        state.qualityIndex = math.max(0, math.min(2, pending.qualityIndex))
    end
    if pending.collectableIndex ~= nil then
        state.collectableIndex = math.max(0, math.min(2, pending.collectableIndex))
    end
    if pending.destinationType ~= nil then
        state.destinationType = math.max(0, pending.destinationType)
    end
    if pending.destinationSlot ~= nil then
        state.destinationSlot = math.max(0, math.min(511, pending.destinationSlot))
    end
    if pending.quantity ~= nil then
        state.quantity = math.max(1, pending.quantity)
    end
    if pending.useDarkMatter ~= nil then
        state.useDarkMatter = pending.useDarkMatter
    end
    if pending.transmutationIndex ~= nil then
        state.transmutationIndex = math.max(1, math.min(5, pending.transmutationIndex))
        state.nextRefreshAt = 0
    end
    if pending.choiceItemId ~= nil then
        state.choiceItemId = math.max(0, math.min(1999999, pending.choiceItemId))
    end
    if pending.itemChoiceIndex ~= nil then
        state.itemChoiceIndex = math.max(0, math.min(4, pending.itemChoiceIndex))
    end
    if pending.oncePlaceIndex ~= nil then
        state.oncePlaceIndex = math.max(0, math.min(1, pending.oncePlaceIndex))
    end
end

local function refreshItem(app, state)
    local slot = selectedSlot(app, state)
    local summary, name = describeItem(app, slot)
    state.itemSummary = summary
    for _, spec in ipairs(slotFields) do
        if spec[1] ~= "IsInGearset" and spec[1] ~= "IsMarketable" then
            local key = "inventory.slot." .. spec[1]
            if slot then
                local ok, value = app:CheckedCall("Inventory", "InventorySlot." .. spec[1],
                    readField, slot, spec[1])
                if ok and spec[1] == "ItemId" and name then
                    value = tostring(value) .. " (" .. name .. ")"
                elseif ok and spec[1] == "ContainerType" then
                    value = namedType(value)
                end
                app.live[key] = ok and App.Display(value) or "Unavailable"
            else
                app.live[key] = "Unavailable"
            end
        end
    end
end

local function formatTransmutationItem(item)
    if not item then
        return "nil"
    end
    return tostring(item.ContainerType) .. "/" .. tostring(item.Slot) ..
        " · " .. tostring(item.ItemId) .. " x" .. tostring(item.Quantity)
end
local function refreshTransmutation(app, state)
    local ok, data = app:CheckedCall("Inventory", "Inventory.Transmutation.GetData",
        Inventory.Transmutation.GetData)
    app.live["inventory.transmutation.state"] = ok and (data and "Available" or "nil") or "Unavailable"
    for _, spec in ipairs(transmutationFields) do
        local key = "inventory.transmutation." .. spec[1]
        if ok and data then
            local readOk, value = app:CheckedCall("Inventory", "TransmutationData." .. spec[1],
                readField, data, spec[1])
            if spec[1] == "PendingItem" and readOk then
                app.live[key] = formatTransmutationItem(value)
            else
                app.live[key] = readOk and App.Display(value) or "Unavailable"
            end
        else
            app.live[key] = "Unavailable"
        end
    end
    local slot
    if ok and data then
        local slotOk, value = app:CheckedCall("Inventory", "TransmutationData.GetSlot",
            data.GetSlot, data, state.transmutationIndex)
        if slotOk then
            slot = value
        end
    end
    app.live["inventory.transmutation.slot"] = formatTransmutationItem(slot)
    for _, child in ipairs(transmutationSlot.children) do
        local field = child.name
        local key = "inventory.transmutation.slot." .. field
        if slot then
            local readOk, value = app:CheckedCall("Inventory", child.id, readField, slot, field)
            app.live[key] = readOk and App.Display(value) or "Unavailable"
        else
            app.live[key] = "Unavailable"
        end
    end
end

function InventoryApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Inventory" then
        return
    end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then
        return
    end
    state.nextRefreshAt = now + 500
    local tab = app.selectedTabId
    if tab == "query" then
        return
    end
    -- Every other section describes the selected container.
    local typeId = currentType(state)
    local sizeOk, size = app:CheckedCall("Inventory", "Inventory.GetContainerSize",
        Inventory.GetContainerSize, typeId)
    app.live["inventory.size"] = sizeOk and App.Display(size) or "Unavailable"
    local sizeText = sizeOk and type(size) == "number" and Theme.Count(size, "slot") or "not loaded"
    state.subjectText = "InventoryType " .. tostring(typeId) .. "  ·  " .. sizeText
    if tab == "item" then
        refreshItem(app, state)
        if state.itemSummary ~= "" then
            state.subjectText = state.itemSummary
        end
    elseif tab == "transmutation" then
        refreshTransmutation(app, state)
    end
end

-- The container's items as the game shows them: bags and the armoury in display
-- order (a bag page mixes items of all four bags), other containers in slot order.
local function listContents(app, typeId)
    local sizeOk, size = app:CheckedCall("Inventory", "Inventory.GetContainerSize",
        Inventory.GetContainerSize, typeId)
    if not sizeOk then
        return App.FormatResult(size)
    end
    if type(size) ~= "number" then
        return "The container is not loaded."
    end
    local result = App.TableResult({ "displayPosition", "ContainerType", "Slot", "ItemId", "Quantity", "IsHQ" })
    result.empty = "No items."
    local ok, failure = app:CheckedCall("Inventory", "Inventory.GetSortedSlot", function()
        local sorted = false
        for position = 1, size do
            local slot = Inventory.GetSortedSlot(typeId, position)
            if slot then
                sorted = true
                if (slot.ItemId or 0) ~= 0 then
                    App.AddRow(result, position, slot.ContainerType, slot.Slot,
                        namedItem(app, slot.ItemId), slot.Quantity, slot.IsHQ)
                end
            end
        end
        if not sorted then
            result.note = "No display order for this container: Inventory.GetSlot in slot order."
            for index = 0, size - 1 do
                local slot = Inventory.GetSlot(typeId, index)
                if slot and (slot.ItemId or 0) ~= 0 then
                    App.AddRow(result, "", slot.ContainerType, slot.Slot,
                        namedItem(app, slot.ItemId), slot.Quantity, slot.IsHQ)
                end
            end
        end
    end)
    if not ok then
        return App.FormatResult(failure)
    end
    return result
end

-- Runs the chosen example query and lists its slots.
local function runQuery(app, state)
    if not state.query then
        return "No query is available."
    end
    local preset = queryPresets[state.queryPreset + 1]
    local result = App.TableResult({ "ContainerType", "Slot", "ItemId", "Quantity", "IsHQ" })
    result.empty = "No slot matches."
    local truncated = false
    -- The iterator is used only inside this protected call; a failure discards the rows.
    local ok, failure = app:CheckedCall("Inventory", "Inventory.Iterate", function()
        local query = state.query
        query:Clear()
        query:SetContainers(unpack(preset.containers))
        for _, condition in ipairs(preset.conditions) do
            query:Add(InventoryValue[condition[1]], ValueCompare[condition[2]], condition[3])
        end
        for _, slot in Inventory.Iterate(query) do
            if #result.rows >= MAX_RESULTS then
                truncated = true
                break
            end
            App.AddRow(result, slot.ContainerType, slot.Slot, namedItem(app, slot.ItemId), slot.Quantity, slot.IsHQ)
        end
    end)
    if not ok then
        return "Iteration failed; discarded partial results: " .. App.FormatResult(failure)
    end
    result.note = preset.label .. ": " .. Theme.Count(#result.rows, "slot") ..
        (truncated and (", the first " .. tostring(MAX_RESULTS) .. " shown") or "")
    return result
end

local disposalColumns = { "ContainerType", "Slot", "ItemId", "Quantity", "Sell", "Store", "ForMarket", "MarketPrice" }

function InventoryApiExplorer.Execute(app, state, action)
    local typeId = currentType(state)
    -- A call's documented return values, each named as its contract names it; a
    -- failed call shows its error.
    local function returns(memberId, fn, ...)
        local ok, a, b, c = app:CheckedCall("Inventory", memberId, fn, ...)
        if not ok then
            state.lastResult = App.FormatResult(a)
            return
        end
        local member = app.memberById[group.actionMemberIds[action] or ""]
        local count = member and member.returns and #member.returns or 1
        state.lastResult = app:ReturnsResult("Inventory", action, unpack({ a, b, c }, 1, count))
    end
    -- A result built inside one protected call.
    local function list(memberId, build)
        local ok, result = app:CheckedCall("Inventory", memberId, build)
        state.lastResult = ok and result or App.FormatResult(result)
    end

    if action == "getSlot" then
        list("Inventory.GetSlot", function()
            local slot = Inventory.GetSlot(typeId, state.slot)
            if not slot then
                return app:ReturnsResult("Inventory", action, nil)
            end
            return foundResult(app, action, slot)
        end)
    elseif action == "sortedSlot" then
        state.lastResult = listContents(app, typeId)
    elseif action == "freeSlots" then
        returns("Inventory.GetFreeSlots", Inventory.GetFreeSlots, currentScope(state))
    elseif action == "itemCount" then
        returns("Inventory.GetItemCount", Inventory.GetItemCount, state.countItemId, currentScope(state),
            optionalFlag(state.qualityIndex), optionalFlag(state.collectableIndex))
    elseif action == "carriedCount" then
        returns("Inventory.GetEquippedItemCount", Inventory.GetEquippedItemCount, state.countItemId,
            optionalFlag(state.qualityIndex), optionalFlag(state.collectableIndex))
    elseif action == "sortState" then
        returns("Inventory.GetSortState", Inventory.GetSortState, typeId)
    elseif action == "normalize" then
        list("Inventory.NormalizeItemId", function()
            return app:ReturnsResult("Inventory", action, namedItem(app, Inventory.NormalizeItemId(state.countItemId)))
        end)
    elseif action == "obtained" then
        returns("Inventory.IsItemObtained", Inventory.IsItemObtained, state.countItemId)
    elseif action == "specialCurrency" then
        list("Inventory.GetItemIdBySpecialId", function()
            return app:ReturnsResult("Inventory", action, namedItem(app, Inventory.GetItemIdBySpecialId(state.specialId)))
        end)
    elseif action == "iterate" then
        state.lastResult = runQuery(app, state)
    elseif action:sub(1, 5) == "read." then
        local slot, failure = selectedSlot(app, state)
        if not slot then
            state.lastResult = failure
            return
        end
        local name = action:sub(6)
        returns("InventorySlot." .. name, readField, slot, name)
    elseif action:sub(1, 5) == "slot." then
        local slot, failure = selectedSlot(app, state)
        if not slot then
            state.lastResult = failure
            return
        end
        local name = action:sub(6)
        if name == "materiaIds" or name == "materiaGrades" then
            local memberId = name == "materiaIds" and "InventorySlot.GetMateriaIds" or "InventorySlot.GetMateriaGrades"
            local ok, a, b, c, d, e = app:CheckedCall("Inventory", memberId,
                name == "materiaIds" and slot.GetMateriaIds or slot.GetMateriaGrades, slot)
            state.lastResult = ok and app:ReturnsResult("Inventory", action, a, b, c, d, e) or App.FormatResult(a)
            return
        end
        local method = slot[name]
        local memberId = "InventorySlot." .. name
        if name == "Repair" then
            returns(memberId, method, slot, state.useDarkMatter)
        elseif name == "MeldMateria" then
            local found, materia = app:CheckedCall("Inventory", "Inventory.GetSlot",
                Inventory.GetSlot, state.destinationType, state.destinationSlot)
            if not found or not materia then
                state.lastResult = found and "No loaded materia slot." or App.FormatResult(materia)
                return
            end
            returns(memberId, method, slot, materia)
        else
            returns(memberId, method, slot)
        end
        state.nextRefreshAt = 0
    elseif action == "GetDisposals" then
        list("Inventory.GetDisposals", function()
            local disposals = Inventory.GetDisposals()
            if not disposals then
                local result = app:ReturnsResult("Inventory", action, nil)
                result.note = "Nothing can be read, or the game's market check is not ready."
                return result
            end
            local result = App.TableResult(disposalColumns)
            result.empty = "Nothing to sell."
            for _, entry in ipairs(disposals) do
                App.AddRow(result, entry.ContainerType, entry.Slot, namedItem(app, entry.ItemId), entry.Quantity,
                    entry.Sell, entry.Store, entry.ForMarket, entry.MarketPrice)
            end
            return result
        end)
    elseif action == "FindDisposal" then
        list("Inventory.FindDisposal", function()
            local slot, disposal = Inventory.FindDisposal()
            local result = foundResult(app, action, slot, nil, disposal)
            if slot and disposal then
                for _, field in ipairs(disposalFields) do
                    App.AddRow(result, "disposal." .. field, disposal[field])
                end
            end
            return result
        end)
    elseif action == "FindItemToUse" then
        list("Inventory.FindItemToUse", function()
            local slot, kind = Inventory.FindItemToUse()
            return foundResult(app, action, slot, "kind", kind)
        end)
    elseif action == "FindFood" then
        list("Inventory.FindFood", function()
            local player = Entities.GetPlayer()
            local slot, score = Inventory.FindFood(player and player.ClassJobId or 0)
            return foundResult(app, action, slot, "score", score)
        end)
    elseif action == "FindPotion" then
        list("Inventory.FindPotion", function()
            local player = Entities.GetPlayer()
            local slot, score = Inventory.FindPotion(player and player.ClassJobId or 0)
            return foundResult(app, action, slot, "score", score)
        end)
    elseif action == "IsCraftingMaterial" then
        returns("Inventory.IsCraftingMaterial", Inventory.IsCraftingMaterial, state.choiceItemId)
    elseif action == "GetItemChoice" then
        returns("Inventory.GetItemChoice", Inventory.GetItemChoice, state.choiceItemId)
    elseif action == "GetOnceOrders" then
        list("Inventory.GetOnceOrders", function()
            local result = App.TableResult({ "ItemId", "IsHQ", "Quantity", "Place", "Stored" })
            result.empty = "No once-order."
            for _, order in ipairs(Inventory.GetOnceOrders()) do
                App.AddRow(result, namedItem(app, order.ItemId), order.IsHQ, order.Quantity, order.Place, order.Stored)
            end
            return result
        end)
    elseif action == "GetWeeklyTomestones" then
        list("Inventory.GetWeeklyTomestones", function()
            local tomestones = Inventory.GetWeeklyTomestones()
            if not tomestones then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "ItemId", "Acquired", "Limit" })
            App.AddRow(result, tostring(tomestones.ItemId) .. " (" .. tostring(Items.GetItemName(tomestones.ItemId)) .. ")", tomestones.Acquired, tomestones.Limit)
            return result
        end)
    elseif action == "GetRememberedStorages" then
        list("Inventory.GetRememberedStorages", function()
            local storages = Inventory.GetRememberedStorages()
            if not storages then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "Kind", "RetainerId", "IsCurrent", "Items", "Worn" })
            for _, storage in ipairs(storages) do
                App.AddRow(result, storage.Kind, storage.RetainerId, storage.IsCurrent, #storage.Items, storage.Worn and #storage.Worn)
            end
            return result
        end)
    elseif action == "FindRemembered" then
        list("Inventory.FindRemembered", function()
            local places, total = Inventory.FindRemembered(state.choiceItemId, optionalFlag(state.qualityIndex))
            local result = App.TableResult({ "Kind", "RetainerId", "IsCurrent", "Quantity" })
            for _, place in ipairs(places) do
                App.AddRow(result, place.Kind, place.RetainerId, place.IsCurrent, place.Quantity)
            end
            App.AddRow(result, "total", "", "", total)
            return result
        end)
    elseif action == "GetFreeCompanyChest" then
        list("Inventory.GetFreeCompanyChest", function()
            local chest = Inventory.GetFreeCompanyChest()
            if not chest then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "Type", "Access", "IsLoaded" })
            for _, container in ipairs(chest.Containers) do
                App.AddRow(result, container.Type, container.Access, container.IsLoaded)
            end
            App.AddRow(result, "Gil", tostring(chest.Gil), "IsBusy " .. tostring(chest.IsBusy))
            return result
        end)
    elseif action == "GetFreeCompanyChestHistory" then
        list("Inventory.GetFreeCompanyChestHistory", function()
            local entries = Inventory.GetFreeCompanyChestHistory()
            if not entries then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "Container", "ItemId", "Quantity", "IsHQ", "IsDeposit", "Name", "Date" })
            for _, entry in ipairs(entries) do
                App.AddRow(result, entry.Container, entry.ItemId, entry.Quantity, entry.IsHQ, entry.IsDeposit, entry.Name, entry.Date)
            end
            return result
        end)
    elseif action == "DepositFreeCompanyChestGil" or action == "WithdrawFreeCompanyChestGil" then
        returns("Inventory." .. action, Inventory[action], state.gil)
    elseif action == "SetOnceOrder" then
        returns("Inventory.SetOnceOrder", Inventory.SetOnceOrder, state.choiceItemId, false,
            state.quantity, oncePlaces[state.oncePlaceIndex + 1])
    elseif action == "SetItemChoice" then
        local choice = state.itemChoiceIndex < 4 and itemChoices[state.itemChoiceIndex + 1] or nil
        returns("Inventory.SetItemChoice", Inventory.SetItemChoice, state.choiceItemId, choice)
    elseif action == "OpenSaddlebags" then
        returns("Inventory.OpenSaddlebags", Inventory.OpenSaddlebags)
    elseif action == "RepairAll" or action == "Sort" or action == "MoveItem" or
        action == "SplitItem" or action == "DiscardItem" then
        if action == "RepairAll" then
            returns("Inventory.RepairAll", Inventory.RepairAll, typeId, state.useDarkMatter)
        elseif action == "Sort" then
            returns("Inventory.Sort", Inventory.Sort, typeId)
        elseif action == "MoveItem" then
            returns("Inventory.MoveItem", Inventory.MoveItem, typeId, state.slot,
                state.destinationType, state.destinationSlot)
        elseif action == "SplitItem" then
            returns("Inventory.SplitItem", Inventory.SplitItem, typeId, state.slot, state.quantity)
        else
            returns("Inventory.DiscardItem", Inventory.DiscardItem, typeId, state.slot)
        end
        state.nextRefreshAt = 0
    elseif action == "transmutation.getData" then
        list("Inventory.Transmutation.GetData", function()
            local data = Inventory.Transmutation.GetData()
            if not data then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "Return", "Value" })
            for _, spec in ipairs(transmutationFields) do
                local value = data[spec[1]]
                if spec[1] == "PendingItem" then
                    value = formatTransmutationItem(value)
                end
                App.AddRow(result, "data." .. spec[1], value)
            end
            return result
        end)
    elseif action == "transmutation.getSlot" then
        list("TransmutationData.GetSlot", function()
            local data = Inventory.Transmutation.GetData()
            if not data then
                return "No transmutation state: Inventory.Transmutation.GetData() is nil."
            end
            local item = data:GetSlot(state.transmutationIndex)
            if not item then
                return app:ReturnsResult("Inventory", action, nil)
            end
            local result = App.TableResult({ "Return", "Value" })
            App.AddRow(result, "item.ContainerType", namedType(item.ContainerType))
            App.AddRow(result, "item.Slot", item.Slot)
            App.AddRow(result, "item.ItemId", namedItem(app, item.ItemId))
            App.AddRow(result, "item.Quantity", item.Quantity)
            return result
        end)
    elseif action:sub(1, 14) == "transmutation." then
        local name = action:sub(15)
        local method = Inventory.Transmutation[name]
        if name == "Add" then
            local slot, failure = selectedSlot(app, state)
            if not slot then
                state.lastResult = failure
                return
            end
            returns("Inventory.Transmutation.Add", method, slot)
        elseif name == "Remove" then
            returns("Inventory.Transmutation.Remove", method, state.transmutationIndex)
        else
            returns("Inventory.Transmutation.Confirm", method)
        end
        state.nextRefreshAt = 0
    end
end

-- What the rows of a section describe: a container, and for items its slot.
local familyInput = { key = "familyIndex", label = "Kind", type = "choice", options = familyLabels,
    tooltip = "Kind of container: bags, armoury, saddlebags, retainer and so on" }
local containerInput = { key = "containerIndex", label = "Container", type = "choice", optionsKey = "containerLabels" }
local slotInput = { key = "slot", label = "Slot", type = "int", tooltip = "Native slot in the container, from 0" }
group.subjects = {
    inventory = { familyInput, containerInput },
    item = { familyInput, containerInput, slotInput },
    commands = { familyInput, containerInput, slotInput },
    transmutation = { familyInput, containerInput, slotInput,
        { key = "transmutationIndex", label = "Position", type = "int",
            tooltip = "Transmutation position, 1 to 5; GetSlot and Remove use it" } },
}
group.subjectNote = "subjectText"

-- The inputs of each call.
local qualityLabels = { "nil: any quality", "true: HQ", "false: normal quality" }
local collectableLabels = { "nil: any", "true: collectable", "false: not collectable" }
local countItemInput = { key = "countItemId", label = "itemId", type = "int", tooltip = "Item ID; HQ and collectable IDs count apart" }
local scopeInput = { key = "scopeIndex", label = "selection", type = "choice", options = scopeLabels,
    tooltip = "InventoryGroup, or the container chosen above" }
local qualityInput = { key = "qualityIndex", label = "hq", type = "choice", options = qualityLabels }
local collectableInput = { key = "collectableIndex", label = "collectable", type = "choice", options = collectableLabels }
local choiceItemInput = { key = "choiceItemId", label = "itemId", type = "int", tooltip = "Item row ID" }
local darkMatterInput = { key = "useDarkMatter", label = "useDarkMatter", type = "bool" }
local quantityInput = { key = "quantity", label = "quantity", type = "int" }
local gilInput = { key = "gil", label = "gil", type = "int" }
group.inputs = {
    getSlot = { { key = "slot", label = "slot", type = "int", tooltip = "Native slot, from 0; the Item section uses the same slot" } },
    freeSlots = { scopeInput },
    itemCount = { countItemInput, scopeInput, qualityInput, collectableInput },
    carriedCount = { countItemInput, qualityInput, collectableInput },
    normalize = { countItemInput },
    obtained = { countItemInput },
    specialCurrency = { { key = "specialId", label = "specialId", type = "int", tooltip = "0 to 255" } },
    iterate = { { key = "queryPreset", label = "queryOrSelection", type = "choice", options = queryPresetLabels,
        tooltip = "An example query; the Example above shows how to build one" } },
    ["slot.Repair"] = { darkMatterInput },
    ["slot.MeldMateria"] = {
        { key = "destinationType", label = "materia.ContainerType", type = "int", tooltip = "InventoryType of the materia's bag" },
        { key = "destinationSlot", label = "materia.Slot", type = "int", tooltip = "Native slot of the materia, from 0" },
    },
    RepairAll = { darkMatterInput },
    MoveItem = {
        { key = "destinationType", label = "destinationType", type = "int", tooltip = "InventoryType" },
        { key = "destinationSlot", label = "destinationSlot", type = "int", tooltip = "Native slot, from 0" },
    },
    SplitItem = { quantityInput },
    DepositFreeCompanyChestGil = { gilInput },
    WithdrawFreeCompanyChestGil = { gilInput },
    IsCraftingMaterial = { choiceItemInput },
    GetItemChoice = { choiceItemInput },
    FindRemembered = { choiceItemInput, qualityInput },
    SetItemChoice = { choiceItemInput, { key = "itemChoiceIndex", label = "choice", type = "choice", options = itemChoices } },
    SetOnceOrder = { choiceItemInput, quantityInput, { key = "oncePlaceIndex", label = "place", type = "choice", options = oncePlaces } },
}

group.create = InventoryApiExplorer.Create
group.apply = InventoryApiExplorer.Apply
group.refresh = InventoryApiExplorer.Refresh
group.execute = InventoryApiExplorer.Execute
end
