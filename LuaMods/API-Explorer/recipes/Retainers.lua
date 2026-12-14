-- Retainers recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file.
do
ApiExplorerRegistry.AddRecipes("Retainers", [[
Retainers reads the hired retainers (name, class, level, gil, venture) and what their
inventories held when last summoned. Most tasks start with `Retainers.Iterate` and
`Retainers.GetInventories`. The roster arrives from the server only at a summoning bell,
so an empty list away from one does not mean no retainers; a retainer's own pages are
readable only while it is summoned. Ventures and selling are driven through GameGUI.]], {
    {
        id = "Roster",
        title = "List the retainers and their ventures",
        summary = "Each retainer with class, level, gil and venture end, the account's limit, and the one summoned now.",
        uses = { "Retainers.Iterate", "Retainers.GetMaxEntitlement", "Retainers.GetRetainer", "Retainers.GetLastSelected",
            "Retainers.GetSummonedObjectId" },
        safe = true,
        needs = "character",
        expect = "^Retainers: ",
        example = [[
local lines = {}
for _, retainer in Retainers.Iterate() do
    local venture = retainer.VentureId and string.format("venture %d ends at %d", retainer.VentureId,
        retainer.VentureComplete or 0) or "no venture"
    lines[#lines + 1] = string.format("%s (class %s, level %s, %s gil, %s)", tostring(retainer.Name),
        tostring(retainer.ClassJobId), tostring(retainer.Level), tostring(retainer.Gil), venture)
end
if #lines == 0 then
    -- The server sends the roster at a summoning bell (Shop.FindNearestSummoningBell).
    log("Retainers: roster not received yet; position 1 is " .. tostring(Retainers.GetRetainer(1)))
    return
end
log(string.format("Retainers: %d of %s: %s", #lines, tostring(Retainers.GetMaxEntitlement()), table.concat(lines, "; ")))
local last = Retainers.GetLastSelected()
log("Last selected: " .. tostring(last and last.Name) .. ", summoned object " .. tostring(Retainers.GetSummonedObjectId()))]],
    },
    {
        id = "RetainerStock",
        title = "Find an item in the retainers' inventories",
        summary = "Search the inventory records kept from each retainer's last summon, across sessions.",
        uses = { "Retainers.GetInventories" },
        safe = true,
        needs = "character",
        expect = "^Retainer inventories: %d+",
        example = [[
local itemId = 5106 -- Copper Ore: a stable Item ID
local inventories = Retainers.GetInventories()
local held, items = 0, 0
for _, inventory in ipairs(inventories) do
    for _, item in ipairs(inventory.Items) do
        items = items + 1
        if item.ItemId == itemId then
            held = held + item.Quantity
        end
    end
end
-- A retainer never summoned since the records began has none; crystals and listings are not in it.
log(string.format("Retainer inventories: %d recorded, %d item kinds; %d x %s", #inventories, items, held,
    Items.GetItemName(itemId) or itemId))]],
    },
})
end
