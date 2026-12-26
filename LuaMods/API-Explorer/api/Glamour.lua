-- Glamour: the glamour dresser, the glamour plates and the armoire. The commands
-- need the dresser's or the armoire's window open.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GlamourApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Glamour", icon = Icons.Tshirt or Icons.Cube,
    source = "FFXIVMinion.d.lua / Glamour",
    summary = "Glamour dresser, glamour plates and armoire.",
    tabs = {
        { id = "dresser", label = "Dresser" },
        { id = "plates", label = "Plates" },
        { id = "armoire", label = "Armoire" },
    },
    members = {},
}

local submitted = row("submitted", "boolean", "The request was sent.")
local reason = row("reason", "Api.Glamour.Reason?", "Why it was Rejected: not_allowed, has_materia, damaged, already_stored, equipped, unique_owned, no_room or missing.")

local function add(tab, name, signature, summary, parameters, returns, sideEffect)
    group.members[#group.members + 1] = {
        tab = tab, id = "Glamour." .. name, name = name, kind = "function", signature = "Glamour." .. signature, summary = summary,
        parameters = parameters, returns = returns, sideEffect = sideEffect, command = sideEffect and true or nil, action = name,
    }
end

add("dresser", "GetDresser", "GetDresser(): Api.Glamour.Dresser?", "The glamour dresser's items and outfits.", nil,
    { row("dresser", "Api.Glamour.Dresser?", "Items (Index, ItemId, IsHQ, Stains or Pieces and MissingPieces), FreeSlots, IsBusy; nil until the dresser was opened in this zone.") })
add("dresser", "StoreItem", "StoreItem(containerType: integer, slot: integer): boolean, string, string?", "Store one item in the dresser for one Glamour Prism.",
    { row("containerType", "integer", "InventoryType: a bag or an armoury chest container."), row("slot", "integer", "Zero-based slot.") },
    { submitted, row("status", "string", "Submitted, Rejected, Unavailable (dresser closed, busy or full, or no prism) or NativeFault."), reason },
    "Uses a Glamour Prism; the item loses its spiritbond and signature.")
add("dresser", "StoreOutfit", "StoreOutfit(outfitId: integer, pieces: Api.InventorySlot[]): boolean, string, string?",
    "Store pieces of an outfit as one entry for one Glamour Prism each. This page stores the slot above as the only piece.",
    { row("outfitId", "integer", "MirageStoreSetItem row ID."), row("pieces", "Api.InventorySlot[]", "1 to 9 slots, or tables with ContainerType and Slot, in any order.") },
    { submitted, row("status", "string", "As StoreItem."), reason }, "Uses a Glamour Prism for every piece.")
add("dresser", "RestoreItem", "RestoreItem(index: integer, pieces?: integer[]): boolean, string, string?", "Put an entry of the dresser back into the bags.",
    { row("index", "integer", "DresserItem.Index, 1 to 800."), row("pieces", "integer[]?", "Item IDs of the pieces to take out of an outfit. Default: all.") },
    { submitted, row("status", "string", "Submitted, Rejected, Unavailable (dresser closed, empty entry, no room or a unique item you carry) or NativeFault."), reason },
    "Takes the item out of the dresser.")
add("plates", "GetPlates", "GetPlates(): Api.Glamour.PlateItem[][]?", "The 20 glamour plates.", nil,
    { row("plates", "Api.Glamour.PlateItem[][]?", "Per plate its filled slots (Slot, ItemId, IsHQ, Stains); nil until the game loaded them in this zone.") })
add("plates", "RequestPlates", "RequestPlates(): boolean, string", "Ask the server for the glamour plates, once per zone.", nil,
    { submitted, row("status", "string", "Submitted, also when they are loaded already; Unavailable or NativeFault.") })
add("plates", "SavePlate", "SavePlate(plate: integer, items: table<string, integer|false>): boolean, string, string?",
    "Change slots of a glamour plate and save it. This page changes the slot above; item 0 empties it.",
    { row("plate", "integer", "1 to 20."), row("items", "table<string, integer|false>", "[PlateItem.Slot] = Item row ID of a stored item, or false to empty the slot. Other slots stay.") },
    { submitted, row("status", "string", "Submitted, Rejected, Unavailable (dresser closed or busy, or plates not loaded) or NativeFault."),
        row("reason", "Api.Glamour.Reason?", "not_allowed when the item does not fit the slot, missing when neither dresser nor armoire holds it.") }, "Changes the saved plate.")
add("plates", "ApplyPlate", "ApplyPlate(plate: integer): boolean, string", "Apply a glamour plate to the worn gear.",
    { row("plate", "integer", "1 to 20.") },
    { submitted, row("status", "string", "Submitted, Unavailable (not in this place, or a plate is being applied) or NativeFault.") }, "Changes how the worn gear looks.")
add("armoire", "RequestArmoire", "RequestArmoire(): boolean, string", "Ask the server for the armoire's content, from anywhere.", nil,
    { submitted, row("status", "string", "Submitted, also when it is loaded already; Unavailable or NativeFault.") })
add("armoire", "GetArmoire", "GetArmoire(): integer[]?", "The items in the armoire.", nil,
    { row("itemIds", "integer[]?", "Item row IDs in ascending order; nil until the game loaded them.") })
local armoireStatus = row("status", "string", "Submitted, Rejected, Unavailable (armoire closed or not loaded) or NativeFault.")
add("armoire", "StoreInArmoire", "StoreInArmoire(itemId: integer): boolean, string, string?", "Store an item from the bags or the armoury chest in the armoire.",
    { row("itemId", "integer", "Item row ID.") }, { submitted, armoireStatus, reason }, "Moves the item into the armoire.")
add("armoire", "TakeFromArmoire", "TakeFromArmoire(itemId: integer): boolean, string, string?", "Take an item out of the armoire.",
    { row("itemId", "integer", "Item row ID.") }, { submitted, armoireStatus, reason }, "Moves the item out of the armoire.")

ApiExplorerRegistry.Register(group)

function GlamourApiExplorer.Create(app, state)
    state.containerType = 0
    state.slot = 0
    state.outfitId = 0
    state.index = 1
    state.plate = 1
    state.itemId = 0
    state.plateSlot = "Head"
    state.lastResult = ""
end

local limits = {
    containerType = { 0, 65535 }, slot = { 0, 255 }, outfitId = { 0, 499999 }, index = { 1, 800 }, plate = { 1, 20 }, itemId = { 0, 499999 },
}

function GlamourApiExplorer.Apply(app, state, pending)
    for key, limit in pairs(limits) do
        if pending[key] ~= nil then
            state[key] = math.max(limit[1], math.min(limit[2], pending[key]))
        end
    end
    if pending.plateSlot ~= nil then
        state.plateSlot = pending.plateSlot
    end
end

-- "17752 (Antiquated Brutal Visor)", one per entry.
local function itemText(itemIds)
    local parts = {}
    for index, itemId in ipairs(type(itemIds) == "table" and itemIds or { itemIds }) do
        parts[index] = tostring(itemId) .. " (" .. tostring(Items.GetItemName(itemId)) .. ")"
    end
    return table.concat(parts, ", ")
end

local function dresserResult(dresser)
    local result = App.TableResult({ "Index", "ItemId", "IsHQ", "Stains", "Pieces", "MissingPieces" })
    result.empty = "Empty dresser."
    for _, item in ipairs(dresser.Items) do
        App.AddRow(result, item.Index, itemText(item.ItemId), item.IsHQ, item.Stains and table.concat(item.Stains, ", "),
            item.Pieces and itemText(item.Pieces), item.MissingPieces and itemText(item.MissingPieces))
    end
    App.AddRow(result, "FreeSlots " .. dresser.FreeSlots, "IsBusy " .. tostring(dresser.IsBusy))
    return result
end

local function platesResult(plates)
    local result = App.TableResult({ "Plate", "Slot", "ItemId", "IsHQ", "Stains" })
    result.empty = "No plate is filled."
    for plate, items in ipairs(plates) do
        for _, item in ipairs(items) do
            App.AddRow(result, plate, item.Slot, itemText(item.ItemId), item.IsHQ, table.concat(item.Stains, ", "))
        end
    end
    return result
end

local function armoireResult(itemIds)
    local result = App.TableResult({ "ItemId" })
    result.empty = "Empty armoire."
    for _, itemId in ipairs(itemIds) do
        App.AddRow(result, itemText(itemId))
    end
    return result
end

local arguments = {
    StoreItem = function(state) return state.containerType, state.slot end,
    StoreOutfit = function(state) return state.outfitId, { { ContainerType = state.containerType, Slot = state.slot } } end,
    RestoreItem = function(state) return state.index end,
    ApplyPlate = function(state) return state.plate end,
    SavePlate = function(state) return state.plate, { [state.plateSlot] = state.itemId ~= 0 and state.itemId or false } end,
    StoreInArmoire = function(state) return state.itemId end,
    TakeFromArmoire = function(state) return state.itemId end,
}
local results = { GetDresser = dresserResult, GetPlates = platesResult, GetArmoire = armoireResult }

function GlamourApiExplorer.Execute(app, state, action)
    local call = Glamour[action]
    if not call then
        return
    end
    local ok, value, status, why
    if arguments[action] then
        ok, value, status, why = app:CheckedCall("Glamour", "Glamour." .. action, call, arguments[action](state))
    else
        ok, value, status, why = app:CheckedCall("Glamour", "Glamour." .. action, call)
    end
    if not ok then
        state.lastResult = App.FormatResult(value)
    elseif results[action] and value then
        state.lastResult = results[action](value)
    else
        state.lastResult = app:ReturnsResult("Glamour", action, value, status, why)
    end
end

local plateSlots = { "MainHand", "OffHand", "Head", "Body", "Hands", "Legs", "Feet", "Earrings", "Necklace", "Bracelets", "RingRight", "RingLeft" }
local inputs = {
    container = { key = "containerType", label = "containerType", type = "int", tooltip = "InventoryType" },
    slot = { key = "slot", label = "slot", type = "int", tooltip = "Zero-based slot" },
    outfit = { key = "outfitId", label = "outfitId", type = "int", tooltip = "MirageStoreSetItem row ID" },
    index = { key = "index", label = "index", type = "int", tooltip = "DresserItem.Index, 1 to 800" },
    plate = { key = "plate", label = "plate", type = "int", tooltip = "1 to 20" },
    item = { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" },
    plateSlot = { key = "plateSlot", label = "Slot", type = "choice", options = plateSlots, values = plateSlots },
}
group.inputs = {
    StoreItem = { inputs.container, inputs.slot },
    StoreOutfit = { inputs.outfit, inputs.container, inputs.slot },
    RestoreItem = { inputs.index },
    ApplyPlate = { inputs.plate },
    SavePlate = { inputs.plate, inputs.plateSlot, inputs.item },
    StoreInArmoire = { inputs.item },
    TakeFromArmoire = { inputs.item },
}

group.create = GlamourApiExplorer.Create
group.apply = GlamourApiExplorer.Apply
group.execute = GlamourApiExplorer.Execute
end
