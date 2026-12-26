-- Glamour recipes, for the Recipes sections and the generated api-examples files.
-- Moving items is a function you call.
do
ApiExplorerRegistry.AddRecipes("Glamour", [[
Glamour is the glamour dresser, the glamour plates and the armoire. The armoire's content can be asked
for from anywhere, the plates' too, but once per zone; the dresser's loads when its window opens. Dresser
and plates are gone after a zone change. Items move only while the dresser's or the armoire's window is open, both stand in every inn
room. A command returns Submitted when the request was sent, or Rejected with the reason.]], {
    {
        id = "ArmoireContent",
        title = "List what the armoire holds",
        summary = "Asks for the armoire's content and lists the stored items once it is loaded.",
        uses = { "Glamour.RequestArmoire", "Glamour.GetArmoire", "Items.GetItemName" },
        safe = true,
        expect = "^Armoire: ",
        example = [[
Glamour.RequestArmoire() -- sent once; later calls send nothing
local stored = Glamour.GetArmoire()
if not stored then
    log("Armoire: loading, read again in a second")
else
    local names = {}
    for index = 1, math.min(5, #stored) do
        names[index] = Items.GetItemName(stored[index])
    end
    log(string.format("Armoire: %d items %s", #stored, table.concat(names, ", ")))
end]],
    },
    {
        id = "FillArmoire",
        title = "Store gear in the armoire",
        summary = "A function that stores one carried item the armoire takes per call and closes the window when none is left.",
        uses = { "Inventory.Iterate", "Glamour.StoreInArmoire", "GameGUI.CloseArmoire" },
        example = [[
-- Call it about twice a second with the armoire's window open (its menu's first
-- option). keep: item IDs to leave. Returns the item it stored, or nil.
local function StoreNext(keep)
    for slot in Inventory.Iterate(InventoryGroup.Armoury) do
        if slot.ItemId ~= 0 and not slot.IsInGearset and not keep[slot.ItemId] then
            local submitted, status = Glamour.StoreInArmoire(slot.ItemId % 500000)
            if submitted then
                return slot.ItemId
            end
            if status == "Unavailable" then
                return nil -- The window is closed.
            end
        end
    end
    GameGUI.CloseArmoire()
    return nil
end]],
    },
    {
        id = "FillPlate",
        title = "Fill a glamour plate",
        summary = "A function that saves stored items to a glamour plate and links the plate to the worn gearset.",
        uses = { "Glamour.SavePlate", "Gearsets.GetCurrent", "Gearsets.SetGlamourPlate" },
        example = [[
-- Call it with the dresser open. items: { Head = 13258, Legs = false }, item row
-- IDs the dresser or the armoire holds; false empties a slot.
local function FillPlate(plate, items)
    local submitted, status, reason = Glamour.SavePlate(plate, items)
    if not submitted then
        return false, reason or status
    end
    local gearset = Gearsets.GetCurrent()
    if gearset then
        Gearsets.SetGlamourPlate(gearset.Index, plate) -- Gearsets.Equip then applies it
    end
    return true
end]],
    },
    {
        id = "DresserContent",
        title = "Read the glamour dresser and the plates",
        summary = "Counts the dresser's items and outfits and names each filled plate's body piece.",
        uses = { "Glamour.RequestPlates", "Glamour.GetDresser", "Glamour.GetPlates" },
        safe = true,
        expect = "^Dresser: ",
        example = [[
Glamour.RequestPlates() -- sent once per zone
local dresser, plates = Glamour.GetDresser(), Glamour.GetPlates()
local outfits = 0
for _, item in ipairs(dresser and dresser.Items or {}) do
    if item.Pieces then
        outfits = outfits + 1
    end
end
local bodies = {}
for number, plate in ipairs(plates or {}) do
    for _, item in ipairs(plate) do
        if item.Slot == "Body" then
            bodies[#bodies + 1] = number .. " " .. tostring(Items.GetItemName(item.ItemId))
        end
    end
end
log(string.format("Dresser: %s, %d outfits, %s free; plates: %s", dresser and #dresser.Items .. " entries" or "not opened here",
    outfits, dresser and dresser.FreeSlots or "?", plates and table.concat(bodies, ", ") or "not loaded"))]],
    },
})
end
