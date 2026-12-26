# Shop

Shop finds where to buy, sell, exchange and repair (vendors, menders, market boards and
summoning bells, from static data and the travel graph) and drives the open shop windows:
gil shops, currency and gear exchanges, and a mender's repair. Most tasks start with
`Shop.FindNearestVendor`, `Shop.GetGilShop` with `Shop.Buy` and `Shop.ConfirmPurchase`, and
`Shop.SellItem`. Searches by distance need the travel graph Ready (`Travel.PrepareRoutes`);
window commands need the window open after talking to the NPC (`Target.Interact`).

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Buy an item at the open gil shop

With the NPC's gil shop open, buy a quantity and answer the game's question; one step per update.

Changes game state. Uses `Shop.GetGilShop`, `Shop.FindGilShopOffer`, `Shop.Buy`, `Shop.ConfirmPurchase`.

```lua
-- Returns nil while working, true once bought, false with the reason.
local asked = false
local function BuyStep(itemId, quantity)
    local shop = Shop.GetGilShop()
    if not shop then
        return false, "no gil shop open"
    end
    if asked then
        local submitted, status = Shop.ConfirmPurchase(true)
        if status == "Pending" then
            return nil -- the question is not shown yet
        end
        asked = false
        return submitted, status
    end
    if shop.IsBusy then
        return nil
    end
    local offer = Shop.FindGilShopOffer(itemId)
    if not offer then
        return false, "this shop does not sell it"
    end
    local submitted, status = Shop.Buy(itemId, quantity)
    if not submitted then
        return false, status -- NotEnoughGil, Rejected (unique and owned, stack too large) ...
    end
    asked = true
    return nil
end
```

### Exchange currency for an item

In an open currency shop or gear vendor exchange, the call finds the item's tab itself (Selecting), then the game asks to confirm; close the window when done.

Changes game state. Uses `Shop.Exchange`, `Shop.ConfirmPurchase`, `Shop.CloseExchange`, `Shop.SelectExchangeTab`, `Shop.SelectInclusionTab`, `Shop.SelectInclusionSeries`.

```lua
-- Returns nil while working, true when exchanged, false with the reason.
local confirming = false
local function ExchangeStep(itemId, quantity)
    if confirming then
        local submitted, status = Shop.ConfirmPurchase(true)
        if status == "Pending" then
            return nil
        end
        confirming = false
        Shop.CloseExchange() -- ends the NPC's event
        return submitted, status
    end
    local submitted, status = Shop.Exchange(itemId, quantity)
    if status == "Selecting" or status == "Pending" then
        return nil -- another tab or series is being shown; call again
    end
    if not submitted then
        return false, status -- NotListed, NotEnoughCurrency, Rejected ...
    end
    confirming = true
    return nil
end

-- Showing a tab by hand, for a window you read yourself:
local function ShowTabs()
    Shop.SelectExchangeTab(1)      -- currency shop, first tab
    Shop.SelectInclusionTab(1)     -- gear vendor, first tab
    Shop.SelectInclusionSeries(1)  -- and its first series
end
```

### Find the nearest market board and summoning bell

Where the player goes to trade: the boards and bells of this zone, and the nearest of each by travel time.

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `Shop.FindNearestMarketBoard`, `Shop.FindNearestSummoningBell`, `Shop.FindMarketBoards`, `Shop.FindSummoningBells`, `Shop.FindGilShops`.

```lua
local zone = World.GetContext()
local territoryId = zone and zone.TerritoryTypeId
local board, boardSeconds, boardStatus = Shop.FindNearestMarketBoard()
local bell, _, bellStatus = Shop.FindNearestSummoningBell()
log(string.format("Market board: %s; summoning bell: %s", board and string.format("%.0f, %.0f (%s, %d s)",
    board.X, board.Z, boardStatus, math.floor(boardSeconds or 0)) or boardStatus,
    bell and string.format("%.0f, %.0f (%s)", bell.X, bell.Z, bellStatus) or bellStatus))
if territoryId then
    log(string.format("In this zone: %d boards, %d bells, %d gil shop NPCs", #Shop.FindMarketBoards(territoryId),
        #Shop.FindSummoningBells(territoryId), #Shop.FindGilShops(territoryId)))
end
```

### Find the nearest vendor that sells an item

The nearest vendor by travel time, every vendor that sells the item, and the menu texts that lead to its shop.

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `Shop.FindNearestVendor`, `Shop.FindVendors`, `Shop.GetMenuTexts`.

```lua
-- Item 5111: a gil shop in Limsa Lominsa sells it. FindVendors covers gil shops only, so an
-- item none sells (the Fire Shard, Item 2) has no vendor.
local itemId = 5111
local vendor, seconds, status = Shop.FindNearestVendor(itemId)
if not vendor then
    -- NotReady: the travel graph is still building; NoVendor: no gil shop sells it.
    log("Vendor: none (" .. status .. ")")
    return
end
log(string.format("Vendor: NPC %d in %s, %s; %d vendors sell it in all", vendor.NpcBaseId,
    World.GetTerritoryName(vendor.TerritoryId) or vendor.TerritoryId,
    status == "Here" and "in this zone" or string.format("about %d s away", math.floor(seconds or 0)),
    #Shop.FindVendors(itemId)))
-- The options to pick in the NPC's menu on the way to the shop, in the client language.
log("Menu: " .. table.concat(Shop.GetMenuTexts(vendor.ShopId), " > "))
```

### Find where an item is exchanged

Exchange shop and Grand Company seal offers of an item, what they cost, and the NPCs of the first shop; here for the first bag item an exchange hands out.

Read-only; needs a character in game. Uses `Shop.FindExchangeOffers`, `Shop.FindGrandCompanyOffers`, `Shop.FindShopVendors`, `Shop.IsVendorAbsent`.

```lua
-- Many items have no exchange offer; take the first bag item that has one.
local itemId, offers = nil, nil
for _, slot in Inventory.Iterate(InventoryGroup.PlayerBags) do
    local found = Shop.FindExchangeOffers(Inventory.NormalizeItemId(slot.ItemId)) -- nil in regions without the lookup
    if found and #found > 0 then
        itemId, offers = Inventory.NormalizeItemId(slot.ItemId), found
        break
    end
end
if not itemId then
    log("Exchange: no bag item is handed out by an exchange")
    return
end
local seals = Shop.FindGrandCompanyOffers(itemId)
local first = offers[1]
local costs = {}
for _, cost in ipairs(first.Costs) do
    costs[#costs + 1] = string.format("%d x %s", cost.Amount, Items.GetItemName(cost.ItemId or 0) or "a currency")
end
local vendors = Shop.FindShopVendors(first.ShopId, nil, 4)
local vendor = vendors[1]
log(string.format("Exchange: %d offers, %d seal offers for %s; %s costs %s, NPC %s%s", #offers, #seals,
    Items.GetItemName(itemId) or itemId, first.ShopName or "a shop", table.concat(costs, " + "), tostring(vendor and vendor.NpcBaseId),
    vendor and Shop.IsVendorAbsent(vendor) and " (marked absent)" or ""))
```

### Pick the best vendor gear for the current job

Gear gil shops sell up to the player's level, best score per slot, and the market's gear search that runs in the background.

Read-only; needs a character in game. Uses `Shop.FindVendorGear`, `Shop.GetGearScore`, `Shop.FindMarketGear`.

```lua
local player = Entities.GetPlayer()
local jobId, level = player.ClassJobId, player.Level
local best = {}
for _, gear in ipairs(Shop.FindVendorGear(jobId, level)) do
    if not best[gear.Slot] or gear.Score > best[gear.Slot].Score then
        best[gear.Slot] = gear
    end
end
local count, lines = 0, {}
for slot, gear in pairs(best) do
    count = count + 1
    if #lines < 3 then
        lines[#lines + 1] = string.format("slot %d %s (score %d, %d gil)", slot,
            Items.GetItemName(gear.ItemId) or gear.ItemId, Shop.GetGearScore(gear.ItemId, jobId), gear.Price)
    end
end
log(string.format("Vendor gear: %d pieces for job %d level %d: %s", count, jobId, level, table.concat(lines, ", ")))
-- The market search runs in the background: nil and "Pending" until found, so ask again later.
local marketGear, status = Shop.FindMarketGear(jobId, level)
log("Market gear: " .. (marketGear and (#marketGear .. " pieces") or tostring(status)))
```

### Read the open shop's offers

What the open gil shop, currency shop, gear exchange or free shop shows, position by position.

Read-only. Uses `Shop.GetGilShop`, `Shop.GetExchangeShop`, `Shop.GetInclusionShop`, `Shop.GetFreeShop`, `Api.GilShop:GetOffer`, `Api.ExchangeShop:GetOffer`, `Api.ExchangeShopOffer:GetReceive`, `Api.ExchangeShopOffer:GetCost`.

```lua
local gil = Shop.GetGilShop()
local exchange = Shop.GetExchangeShop()
local inclusion = Shop.GetInclusionShop()
local free = Shop.GetFreeShop()
if gil then
    local offer = gil:GetOffer(1)
    log(string.format("Shop: gil shop, %d offers; first %s for %s gil", gil.OfferCount or 0,
        Items.GetItemName(offer and offer.ItemId or 0) or "-", tostring(offer and offer.UnitPrice)))
elseif exchange then
    local offer = exchange:GetOffer(1)
    local receiveId = offer and offer:GetReceive(1)
    local costId, _, costAmount = nil, nil, nil
    if offer then
        costId, _, costAmount = offer:GetCost(1)
    end
    log(string.format("Shop: exchange, tab %s, %d offers; first gives %s for %s x %s", tostring(exchange.CurrentTab),
        exchange.OfferCount or 0, Items.GetItemName(receiveId or 0) or "-", tostring(costAmount),
        Items.GetItemName(costId or 0) or "-"))
elseif inclusion then
    log(string.format("Shop: gear exchange, tab %d of %d, series %d, %d rows", inclusion.CurrentTab,
        inclusion.TabCount, inclusion.CurrentSeries, inclusion.RowCount))
elseif free then
    local item = free.Items[1]
    log(string.format("Shop: free shop, %d items; first %s%s", #free.Items,
        Items.GetItemName(item and item.ItemId or 0) or "-", item and item.IsLocked and " (locked)" or ""))
else
    log("Shop: no shop window open")
end
```

### Repair the worn gear at a mender

Find the nearest mender, pick its repair option, then repair everything for gil while its window is open.

Changes game state. Uses `Shop.FindNearestMender`, `Shop.FindMenders`, `Shop.RepairAll`.

```lua
local function NearestMender()
    local mender, seconds, status = Shop.FindNearestMender()
    if not mender then
        return nil, status
    end
    -- All menders of that zone, for a fallback when the first is not standing there.
    local others = Shop.FindMenders(mender.TerritoryId)
    return mender, seconds, #others
end

-- Call after the mender's repair window opened (its menu option, Shop.GetMenuTexts(mender.ShopId)).
local function RepairEverything()
    local submitted, status = Shop.RepairAll()
    if status == "Done" then
        return true -- nothing needed repair
    end
    return submitted, status -- NotEnoughGil, Unavailable (window not open)
end
```

### Sell stacks at the open gil shop

Sell the bag stacks of chosen items one per update while the shop is idle; any gil shop buys.

Changes game state. Uses `Shop.IsSellable`, `Shop.SellItem`, `Shop.GetGilShop`, `Shop.FindNearestGilShop`.

```lua
-- items: item IDs the player chose to sell. Returns true while there is more to sell.
local function SellStep(items)
    local shop = Shop.GetGilShop()
    if not shop then
        local nearest, _, status = Shop.FindNearestGilShop()
        log("Open a gil shop first; nearest: " .. tostring(nearest and nearest.NpcBaseId) .. " (" .. status .. ")")
        return false
    end
    if shop.IsBusy then
        return true -- a sale or its question is still open
    end
    for _, slot in Inventory.Iterate(InventoryGroup.PlayerBags) do
        if items[slot.ItemId] and Shop.IsSellable(slot.ItemId) and not slot.IsInGearset then
            local submitted, status = Shop.SellItem(slot)
            if not submitted then
                log("Not sold: " .. status)
                return false
            end
            return true
        end
    end
    return false
end
```

## Functions

### `Shop.MarkVendorAbsent(vendor)`

Marks a vendor as unusable: not standing at its place (an NPC that stands there only in some phase of the story), out of reach, or its menu has no option for the shop.

Notes: Needs API-Lib.

```lua
-- Call when the vendor was not found at its place, so the next search skips it.
local function SkipVendor(vendor, itemId)
    Shop.MarkVendorAbsent(vendor)
    return Shop.FindNearestVendor(itemId) -- the next nearest
end
```

### `Shop.SellItem(slot)`

Sell a whole inventory stack to the open gil shop; the game may ask to confirm.

```lua
-- With a gil shop open; call for an item the player chose to sell.
local function SellFirstStack(itemId)
    for _, slot in Inventory.Iterate() do
        if slot.ItemId == itemId then
            return Shop.SellItem(slot)
        end
    end
    return false, "not in the bags"
end
```

## Shown in recipes

- `Api.GilShop:GetOffer(index)`: Returns the reused offer handle of a window position, or nil past OfferCount. See recipe "Read the open shop's offers".
- `Api.ExchangeShop:GetOffer(index)`: Returns the reused offer handle of a window position, or nil past OfferCount. See recipe "Read the open shop's offers".
- `Api.ExchangeShopOffer:GetReceive(index)`: An item the offer gives. See recipe "Read the open shop's offers".
- `Api.ExchangeShopOffer:GetCost(index)`: An item the offer costs. See recipe "Read the open shop's offers".
- `Shop.GetGilShop()`: See recipe "Buy an item at the open gil shop".
- `Shop.GetExchangeShop()`: See recipe "Read the open shop's offers".
- `Shop.GetInclusionShop()`: The open gear vendor exchange window, or nil while it is closed. See recipe "Read the open shop's offers".
- `Shop.GetFreeShop()`: The open free shop, or nil while it is closed. See recipe "Read the open shop's offers".
- `Shop.FindGilShopOffer(itemId, isHQ)`: Return the gil shop offer of an item. See recipe "Buy an item at the open gil shop".
- `Shop.Buy(itemId, quantity, isHQ)`: Buy an item from the open gil shop after the window's own rules: the shop is idle, the quantity fits the stack, a unique item is not owned, the total price fits and the character carries that much gil. See recipe "Buy an item at the open gil shop".
- `Shop.ConfirmPurchase(yes)`: Answer the question the game asks after Shop.Buy ("Purchase 2 Potion for 56 gil?") or Shop.Exchange ("Exchange 910 MGC for the following item?", or a gear vendor's ShopExchangeItemDialog). See recipe "Buy an item at the open gil shop".
- `Shop.Exchange(itemId, quantity)`: Exchange currency for an item in the open currency shop (the ShopExchangeCurrency window, ExchangeShop.IsCurrencyShop) after the window's own rules: the shop is idle, the quantity fits the offer's InputLimit, a unique item is not owned and the character holds the currency. See recipe "Exchange currency for an item".
- `Shop.SelectExchangeTab(tab, index)`: Shows a tab of the open currency shop's exchange window. See recipe "Exchange currency for an item".
- `Shop.SelectInclusionTab(tab, index)`: Shows a tab of the open gear or scrip vendor's exchange window (InclusionShop); its series list goes back to the placeholder. See recipe "Exchange currency for an item".
- `Shop.SelectInclusionSeries(series, index)`: Shows a series of the shown tab of a gear or scrip vendor's exchange window (InclusionShop). See recipe "Exchange currency for an item".
- `Shop.CloseExchange(index)`: Closes the open exchange window, a currency shop's, a gear vendor's (InclusionShop) or a free shop's (FreeShop), which ends the NPC's event. See recipe "Exchange currency for an item".
- `Shop.GetMenuTexts(handlerId)`: The menu texts that lead to a shop or an NPC service, in the client language: its own option text (GilShop or SpecialShop Name, CustomTalk MainOption such as "Repair Gear"), then those of the submenus and tabbed exchanges that open it (InclusionShop ShopName, such as "Scrip Exchange"). See recipe "Find the nearest vendor that sells an item".
- `Shop.FindMenders(territoryId)`: Where menders stand: NPCs that repair gear for gil, without those marked with Shop.MarkVendorAbsent. See recipe "Repair the worn gear at a mender".
- `Shop.FindNearestMender(options)`: The mender nearest to the player, ranked like Shop.FindNearestVendor. See recipe "Repair the worn gear at a mender".
- `Shop.FindNearestVendor(itemId, options)`: The vendor that sells an item nearest to the player: in the player's zone the nearest by distance, else the first of the zone the player reaches soonest (Travel.GetZoneCosts). See recipe "Find the nearest vendor that sells an item".
- `Shop.FindNearestGilShop(options)`: The gil shop NPC nearest to the player, ranked like Shop.FindNearestVendor; any gil shop also buys items. See recipe "Sell stacks at the open gil shop".
- `Shop.IsVendorAbsent(vendor)`: Whether Shop.MarkVendorAbsent marked a vendor this Lua session, for searches over Shop.FindShopVendors. See recipe "Find where an item is exchanged".
- `Shop.IsSellable(itemId)`: Whether a gil shop takes an item: a selling price (Item.PriceLow) and not unique; untradable items sell too. See recipe "Sell stacks at the open gil shop".
- `Shop.FindMarketBoards(territoryId)`: Where market boards stand: the "market board" event objects (EObjName) at their layout placements, read once. See recipe "Find the nearest market board and summoning bell".
- `Shop.FindNearestMarketBoard(options)`: The market board nearest to the player: in the player's zone the nearest by distance, else by travel route, ranked as Shop.FindNearestVendor. See recipe "Find the nearest market board and summoning bell".
- `Shop.FindSummoningBells(territoryId)`: Where public summoning bells stand: the "summoning bell" event objects (EObjName) at their layout placements, read once, such as those in the city markets. See recipe "Find the nearest market board and summoning bell".
- `Shop.FindNearestSummoningBell(options)`: The summoning bell nearest to the player: in the player's zone the nearest by distance, else by travel route, ranked as Shop.FindNearestVendor. See recipe "Find the nearest market board and summoning bell".
- `Shop.FindGilShops(territoryId)`: Where gil shop NPCs stand: NPCs that open any gil shop, which also buys items. See recipe "Find the nearest market board and summoning bell".
- `Shop.RepairAll()`: Repair every equipped item at a mender for gil, in the mender's open repair window (choose the repair option first, Shop.GetMenuTexts). See recipe "Repair the worn gear at a mender".
- `Shop.FindShopVendors(shopId, territoryId, limit)`: Where the NPCs of a shop stand: NPCs that open it directly or through a menu, a quest gate, an exchange tab or a talk script (its Script arguments, or its SpecialLinks window: 3866626 gives the collectable appraisers). See recipe "Find where an item is exchanged".
- `Shop.FindVendors(itemId, territoryId)`: Vendors that sell an item for gil, with where they stand (see Shop.FindShopVendors). See recipe "Find the nearest vendor that sells an item".
- `Shop.FindVendorGear(classJobId, level)`: Return gear a job can wear up to a level that a gil shop sells, scored by the stats the job uses (Shop.GetGearScore); items without them (costumes) are left out for gatherers and crafters, and for combat jobs gear of another main attribute or with crafting or gathering stats; gear of one race or sex is left out. See recipe "Pick the best vendor gear for the current job".
- `Shop.FindMarketGear(classJobId, level)`: Return gear a job can wear up to a level that can be listed on the market board (an ItemSearchCategory, not untradable): of each EquipSlotCategory the 10 pieces of the highest item level, without pieces that also block another slot (a two-handed weapon's off hand excepted), without gear of one race or sex and without pieces whose main attribute (Strength, Dexterity, Intelligence, Mind) is not the job's ClassJob.PrimaryStat. See recipe "Pick the best vendor gear for the current job".
- `Shop.GetGearScore(itemId, classJobId)`: Return an item's gear score for a job: the sum of the job's stats (Disciples of the Land Gathering, Perception, GP; of the Hand Craftsmanship, Control, CP), else the item level for other jobs, 0 for gear of another main attribute, with crafting or gathering stats or of one race or sex. See recipe "Pick the best vendor gear for the current job".
- `Shop.FindExchangeOffers(itemId)`: Exchange shop entries that hand out an item, for scrips, tomestones, other currencies or items. See recipe "Find where an item is exchanged".
- `Shop.FindGrandCompanyOffers(itemId)`: Grand Company seal exchange entries of an item. See recipe "Find where an item is exchanged".
