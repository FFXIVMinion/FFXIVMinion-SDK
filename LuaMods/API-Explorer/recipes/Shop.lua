-- Shop recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Buying, selling, exchanging and repairs are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Shop", [[
Shop finds where to buy, sell, exchange and repair (vendors, menders, market boards and
summoning bells, from static data and the travel graph) and drives the open shop windows:
gil shops, currency and gear exchanges, and a mender's repair. Most tasks start with
`Shop.FindNearestVendor`, `Shop.GetGilShop` with `Shop.Buy` and `Shop.ConfirmPurchase`, and
`Shop.SellItem`. Searches by distance need the travel graph Ready (`Travel.PrepareRoutes`);
window commands need the window open after talking to the NPC (`Target.Interact`).]], {
    {
        id = "NearestVendor",
        title = "Find the nearest vendor that sells an item",
        summary = "The nearest vendor by travel time, every vendor that sells the item, and the menu texts that lead to its shop.",
        uses = { "Shop.FindNearestVendor", "Shop.FindVendors", "Shop.GetMenuTexts" },
        safe = true,
        needs = "routes",
        expect = "^Vendor: ",
        example = [[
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
log("Menu: " .. table.concat(Shop.GetMenuTexts(vendor.ShopId), " > "))]],
    },
    {
        id = "BuyFromGilShop",
        title = "Buy an item at the open gil shop",
        summary = "With the NPC's gil shop open, buy a quantity and answer the game's question; one step per update.",
        uses = { "Shop.GetGilShop", "Shop.FindGilShopOffer", "Shop.Buy", "Shop.ConfirmPurchase" },
        example = [[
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
end]],
    },
    {
        id = "SellJunk",
        title = "Sell stacks at the open gil shop",
        summary = "Sell the bag stacks of chosen items one per update while the shop is idle; any gil shop buys.",
        uses = { "Shop.IsSellable", "Shop.SellItem", "Shop.GetGilShop", "Shop.FindNearestGilShop" },
        example = [[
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
end]],
    },
    {
        id = "RepairAtMender",
        title = "Repair the worn gear at a mender",
        summary = "Find the nearest mender, pick its repair option, then repair everything for gil while its window is open.",
        uses = { "Shop.FindNearestMender", "Shop.FindMenders", "Shop.RepairAll" },
        example = [[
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
end]],
    },
    {
        id = "MarketAndBell",
        title = "Find the nearest market board and summoning bell",
        summary = "Where the player goes to trade: the boards and bells of this zone, and the nearest of each by travel time.",
        uses = { "Shop.FindNearestMarketBoard", "Shop.FindNearestSummoningBell", "Shop.FindMarketBoards",
            "Shop.FindSummoningBells", "Shop.FindGilShops" },
        safe = true,
        needs = "routes",
        expect = "^Market board: ",
        example = [[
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
end]],
    },
    {
        id = "VendorGear",
        title = "Pick the best vendor gear for the current job",
        summary = "Gear gil shops sell up to the player's level, best score per slot, and the market's gear search that runs in the background.",
        uses = { "Shop.FindVendorGear", "Shop.GetGearScore", "Shop.FindMarketGear" },
        safe = true,
        needs = "character",
        expect = "^Vendor gear: %d+ pieces",
        example = [[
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
log("Market gear: " .. (marketGear and (#marketGear .. " pieces") or tostring(status)))]],
    },
    {
        id = "WhereToExchange",
        title = "Find where an item is exchanged",
        summary = "Exchange shop and Grand Company seal offers of an item, what they cost, and the NPCs of the first shop; here for the first bag item an exchange hands out.",
        uses = { "Shop.FindExchangeOffers", "Shop.FindGrandCompanyOffers", "Shop.FindShopVendors", "Shop.IsVendorAbsent" },
        safe = true,
        needs = "character",
        expect = "^Exchange: ",
        example = [[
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
    vendor and Shop.IsVendorAbsent(vendor) and " (marked absent)" or ""))]],
    },
    {
        id = "OpenShopOffers",
        title = "Read the open shop's offers",
        summary = "What the open gil shop, currency shop, gear exchange or free shop shows, position by position.",
        uses = { "Shop.GetGilShop", "Shop.GetExchangeShop", "Shop.GetInclusionShop", "Shop.GetFreeShop", "Api.GilShop:GetOffer",
            "Api.ExchangeShop:GetOffer", "Api.ExchangeShopOffer:GetReceive", "Api.ExchangeShopOffer:GetCost" },
        safe = true,
        expect = "^Shop: ",
        example = [[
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
end]],
    },
    {
        id = "ExchangeCurrency",
        title = "Exchange currency for an item",
        summary = "In an open currency shop or gear vendor exchange, the call finds the item's tab itself (Selecting), then the game asks to confirm; close the window when done.",
        uses = { "Shop.Exchange", "Shop.ConfirmPurchase", "Shop.CloseExchange", "Shop.SelectExchangeTab",
            "Shop.SelectInclusionTab", "Shop.SelectInclusionSeries" },
        example = [[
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
end]],
    },
})
end
