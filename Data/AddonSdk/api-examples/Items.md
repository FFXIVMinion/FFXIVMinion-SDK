# Items

Items answers static questions about an item from the game data: name, icon, levels,
categories, what using it applies, where it comes from and what turn-ins pay for it.
Most tasks start with `Items.GetItemName`, `Items.GetItemRow` and `Items.GetWays`.
Needs no character: the data is read from Data.bin and shared by every addon. HQ
(+1000000) and collectable IDs give the base item; key items (2000000 and up) have
names and icons only. What the character carries is in Inventory.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Describe an item

Name, levels, categories, icon and description of one item, and the status its use applies.

Read-only. Uses `Items.GetItemRow`, `Items.GetItemName`, `Items.GetItemLevel`, `Items.GetRequiredLevel`, `Items.GetItemUICategoryName`, `Items.GetItemSearchCategoryName`, `Items.GetItemIconId`, `Items.GetItemDescription`, `Items.GetUseStatus`.

```lua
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
end
```

### Find every way to get an item

Recipes, gathering points, vendors, exchanges, the market board and observed drops, from one call.

Read-only. Uses `Items.GetWays`, `Items.GetItemSources`.

```lua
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
end
```

### List what gives the items in the bags

For the first bag item with an observed source (an enemy drop, a coffer, desynthesis), every item that source gives.

Read-only; needs a character in game. Uses `Items.GetItemSources`, `Items.FindItemsFromSource`, `Inventory.Iterate`.

```lua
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
log("Sources: no bag item has an observed source")
```

### Rate a collectable at the turn-in shops

The collectables a scrip pays for, and the tier and amount one collectability earns.

Read-only. Uses `Items.FindCollectablesByReward`, `Items.GetCollectableRewards`.

```lua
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
end
```

## Shown in recipes

- `Items.GetItemRow(itemId)`: Returns one cached Item row. See recipe "Describe an item".
- `Items.GetItemName(itemId)`: Returns the localized item name; a key item ID (2000000 and up) reads its EventItem row. See recipe "List the bags with names and free slots" in `Inventory.md`.
- `Items.GetItemDescription(itemId)`: Returns the localized item description. See recipe "Describe an item".
- `Items.GetItemIconId(itemId)`: Returns the item icon ID; a key item ID (2000000 and up) reads its EventItem row. See recipe "Describe an item".
- `Items.GetItemLevel(itemId)`: Returns the item level. See recipe "Describe an item".
- `Items.GetRequiredLevel(itemId)`: Returns the level required to equip the item. See recipe "Describe an item".
- `Items.GetUseStatus(itemId)`: Return the status an item applies when used: its ItemAction applies a status (Action 816; the Grand Company and commercial gathering and crafting manuals, for one). See recipe "Describe an item".
- `Items.GetItemUICategoryName(itemId)`: Returns the item's localized UI category name. See recipe "Describe an item".
- `Items.GetItemSearchCategoryName(itemId)`: Returns the item's localized search category name. See recipe "Describe an item".
- `Items.GetItemSources(itemId)`: Where an item comes from besides shops, crafting and gathering: enemy drops, duty chests, coffers and maps, desynthesis, aetherial reduction and FATE rewards, as players observed them. See recipe "Find every way to get an item".
- `Items.FindItemsFromSource(kind, sourceId)`: The items one source gives, such as what an enemy drops. See recipe "List what gives the items in the bags".
- `Items.GetCollectableRewards(itemId, collectability)`: What collectable turn-in shops (scrip exchange and item exchanges) pay for an item, with the reward tier of a collectability. See recipe "Rate a collectable at the turn-in shops".
- `Items.FindCollectablesByReward(rewardItemId)`: The collectables a turn-in shop pays with an item: a scrip such as Purple Crafters' Scrip (33913), or an item reward. See recipe "Rate a collectable at the turn-in shops".
- `Items.GetWays(itemId)`: Every static way to an item: recipes, gathering points, vendors, exchange and company seal offers, market board tradability and the observed sources, read once per item. See recipe "Find every way to get an item".
