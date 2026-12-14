-- Items recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file.
do
ApiExplorerRegistry.AddRecipes("Items", [[
Items answers static questions about an item from the game data: name, icon, levels,
categories, what using it applies, where it comes from and what turn-ins pay for it.
Most tasks start with `Items.GetItemName`, `Items.GetItemRow` and `Items.GetWays`.
Needs no character: the data is read from Data.bin and shared by every addon. HQ
(+1000000) and collectable IDs give the base item; key items (2000000 and up) have
names and icons only. What the character carries is in Inventory.]], {
    {
        id = "DescribeItem",
        title = "Describe an item",
        summary = "Name, levels, categories, icon and description of one item, and the status its use applies.",
        uses = { "Items.GetItemRow", "Items.GetItemName", "Items.GetItemLevel", "Items.GetRequiredLevel",
            "Items.GetItemUICategoryName", "Items.GetItemSearchCategoryName", "Items.GetItemIconId",
            "Items.GetItemDescription", "Items.GetUseStatus" },
        safe = true,
        expect = "^.+ %(row 5106%)",
        example = [[
local itemId = 5106 -- Copper Ore: a stable Item row ID.
local row = Items.GetItemRow(itemId)
if not row then
    log("Unknown item " .. itemId)
    return
end
log(string.format("%s (row %d): item level %s, equip level %s, %s / %s, icon %s",
    Items.GetItemName(itemId) or "?", row.RowId,
    tostring(Items.GetItemLevel(itemId)), tostring(Items.GetRequiredLevel(itemId)),
    Items.GetItemUICategoryName(itemId) or "-", Items.GetItemSearchCategoryName(itemId) or "not on the market",
    tostring(Items.GetItemIconId(itemId))))
log(Items.GetItemDescription(itemId) or "")
-- A manual or food applies a status when used; nil for most items.
local statusId = Items.GetUseStatus(itemId)
if statusId then
    log("Using it applies status " .. statusId)
end]],
    },
    {
        id = "WaysToGetItem",
        title = "Find every way to get an item",
        summary = "Recipes, gathering points, vendors, exchanges, the market board and observed drops, from one call.",
        uses = { "Items.GetWays", "Items.GetItemSources" },
        safe = true,
        expect = ": %d+ recipes, [1-9]%d* gathering points",
        example = [[
local itemId = 5106 -- Copper Ore
local ways = Items.GetWays(itemId)
if not ways.Name then
    log("Unknown item " .. itemId)
    return
end
log(string.format("%s: %d recipes, %d gathering points, %d vendors, %d exchanges, market %s",
    ways.Name, #ways.Recipes, #ways.Points, #ways.Vendors, #ways.Exchanges,
    ways.IsMarketable and "yes" or "no"))
local vendor = ways.Vendors[1]
if vendor then
    log(string.format("Vendor NPC %d in territory %d at %.1f, %.1f, %.1f",
        vendor.NpcBaseId, vendor.TerritoryId, vendor.X, vendor.Y, vendor.Z))
end
-- Drops, chests and coffers players observed; nil without the source table.
local sources = Items.GetItemSources(itemId)
if sources then
    for _, source in ipairs(sources) do
        log(source.Kind .. " " .. source.SourceId)
    end
end]],
    },
    {
        id = "SourceContents",
        title = "List what gives the items in the bags",
        summary = "For the first bag item with an observed source (an enemy drop, a coffer, desynthesis), every item that source gives.",
        uses = { "Items.GetItemSources", "Items.FindItemsFromSource", "Inventory.Iterate" },
        safe = true,
        needs = "character",
        expect = "^Sources: ",
        example = [[
-- Observed sources are community data: many items have none, so look through the bags.
for _, slot in Inventory.Iterate(InventoryGroup.PlayerBags) do
    local sources = Items.GetItemSources(slot.ItemId)
    local source = sources and sources[1]
    if source then
        -- Kind names the sheet of SourceId: Drop is BNpcName, Loot a coffer item, Fate a Fate row.
        local items = Items.FindItemsFromSource(source.Kind, source.SourceId)
        if not items then
            log("Sources: the source table is not in Data.bin")
            return
        end
        local names = {}
        for index = 1, math.min(#items, 8) do
            names[index] = Items.GetItemName(items[index]) or tostring(items[index])
        end
        log(string.format("Sources: %s comes from %s %d, which gives: %s", Items.GetItemName(slot.ItemId) or slot.ItemId,
            source.Kind, source.SourceId, table.concat(names, ", ")))
        return
    end
end
log("Sources: no bag item has an observed source")]],
    },
    {
        id = "CollectableRewards",
        title = "Rate a collectable at the turn-in shops",
        summary = "The collectables a scrip pays for, and the tier and amount one collectability earns.",
        uses = { "Items.FindCollectablesByReward", "Items.GetCollectableRewards" },
        safe = true,
        expect = "tier %d pays %d+",
        example = [[
local PURPLE_CRAFTERS_SCRIP = 33913 -- a stable Item row ID
local collectables = Items.FindCollectablesByReward(PURPLE_CRAFTERS_SCRIP)
local itemId = collectables[1]
if not itemId then
    log("No turn-in pays with that item")
    return
end
local collectability = 500
for _, reward in ipairs(Items.GetCollectableRewards(itemId, collectability)) do
    -- Some shop rows carry the game's internal placeholder name, which starts with "●";
    -- show those as unnamed instead of printing it.
    local shopName = reward.ShopName
    if not shopName or shopName:find("●", 1, true) == 1 then
        shopName = "the collectables appraiser"
    end
    if reward.Tier then
        log(string.format("%s at %s: tier %d pays %d", Items.GetItemName(itemId) or "?",
            shopName, reward.Tier, reward.Amount))
    else
        log(string.format("Below the lowest tier (%d)", reward.LowCollectability))
    end
end]],
    },
})
end
