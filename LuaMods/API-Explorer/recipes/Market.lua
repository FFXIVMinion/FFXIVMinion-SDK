-- Market recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Purchases and listings are functions you call.
do
ApiExplorerRegistry.AddRecipes("Market", [[
Market reads and drives the market board (search results, purchases), the retainer market
(listings and their prices), the price book every character on this PC shares, Universalis
prices and the sale history. Most tasks start with `Market.GetKnownPrice`, `Market.Search`
with `Market.FindCheapestListing` and `Market.Purchase`, and `Market.ListItem`. A search
needs no board nearby; buy at an open board (`Shop.FindNearestMarketBoard`, then
`Target.Interact`). Retainer listings need the retainer's sell list open at a summoning bell.]], {
    {
        id = "PriceBook",
        title = "Look up a price in the price book",
        summary = "The price the Profile Manager shows for an item on the home world, and the character's latest sales.",
        uses = { "Market.GetKnownPrice", "Market.GetSaleRecords" },
        safe = true,
        needs = "character",
        expect = "^Price book: ",
        example = [[
local itemId = 5106 -- Copper Ore: a stable Item ID
local price = Market.GetKnownPrice(itemId)
if price and price.UnitPrice > 0 then
    log(string.format("Price book: %s %d gil (listing %d, sold %.0f, %s a day)", Items.GetItemName(itemId) or itemId,
        price.UnitPrice, price.Listing, price.Sold, tostring(price.SalesPerDay)))
else
    -- Nothing known, or older than 14 days: ask Universalis (recipe "Ask Universalis for prices").
    log("Price book: no recent price for item " .. itemId)
end
local records = Market.GetSaleRecords(3)
for _, record in ipairs(records) do
    log(string.format("%s: %d x %s for %d gil", record.Kind, record.Quantity,
        Items.GetItemName(record.ItemId) or record.ItemId, record.Gil))
end]],
    },
    {
        id = "Universalis",
        title = "Ask Universalis for prices",
        summary = "Request prices for a batch of items, read the answer on a later update, and keep it in the price book.",
        uses = { "Market.RequestPrices", "Market.PollPrices", "Market.SetKnownPrice" },
        example = [[
local requestId = nil

-- itemIds: up to 100 Item IDs. About 25 requests a second are allowed: batch them.
local function AskPrices(itemIds)
    local reason
    requestId, reason = Market.RequestPrices(itemIds)
    return requestId ~= nil, reason -- NoWorld, Busy (8 pending) ...
end

-- Call from OnUpdate: nil while pending, true once stored, false on failure.
local function ReadPrices(worldId)
    if not requestId then
        return false
    end
    local state, prices, reason = Market.PollPrices(requestId)
    if state == "pending" then
        return nil
    end
    requestId = nil
    if state ~= "done" then
        log("Universalis: " .. state .. " " .. tostring(reason)) -- such as HTTP 429
        return false
    end
    for itemId, price in pairs(prices) do
        Market.SetKnownPrice(itemId, false, worldId, { Listing = price.MinPriceNQ, Sold = price.AveragePriceNQ,
            SalesPerDay = price.SalesPerDay, SeenAt = price.UploadedAt })
    end
    return true
end]],
    },
    {
        id = "BuyCheapest",
        title = "Buy the cheapest listing at the market board",
        summary = "Search with the board open, wait for the results, pick the cheapest listing for the units still needed and buy it by its ID.",
        uses = { "Market.Search", "Market.GetItemSearch", "Market.FindCheapestListing", "Market.Purchase",
            "Market.GetLastPurchase" },
        example = [[
local searched = nil

-- Call from OnUpdate with the market board open. Returns nil while working.
local function BuyStep(itemId, need, maxUnitPrice)
    if searched ~= itemId then
        local submitted, status = Market.Search(itemId)
        if not submitted then
            return false, status -- Unavailable: no character is loaded
        end
        searched = itemId
        return nil
    end
    local listing, status = Market.FindCheapestListing(itemId, { need = need, maxUnitPrice = maxUnitPrice })
    if status == "Searching" then
        return nil
    end
    if not listing then
        return false, status -- NoListing: nothing at that price
    end
    local search = Market.GetItemSearch()
    log(string.format("Buying %d of %d listings: %d x %d gil", listing.Index, search and search.ListingCount or 0,
        listing.Quantity, listing.UnitPrice))
    local submitted, buyStatus = Market.Purchase(listing.Index, listing.ListingId)
    if buyStatus == "Stale" then
        return nil -- new results arrived; pick again
    end
    searched = nil
    local staged = Market.GetLastPurchase() -- what the game staged, until it confirms
    return submitted, staged and staged.ItemId
end]],
    },
    {
        id = "LivePrice",
        title = "Check an item's live price anywhere",
        summary = "Search the board without standing at one, wait for the answer and read the cheapest listing.",
        uses = { "Market.Search", "Market.FindCheapestListing" },
        example = [[
local asked = nil

-- Sends the search once; no market board needs to be near.
local function AskLivePrice(itemId)
    local submitted, status = Market.Search(itemId)
    if not submitted then
        return false, status -- Unavailable: no character is loaded
    end
    asked = { itemId = itemId, at = MonotonicNow() }
    return true
end

-- Call from OnUpdate: nil while waiting, then the cheapest unit price, or false.
local function ReadLivePrice()
    if not asked then
        return false
    end
    local waited = MonotonicNow() - asked.at
    if waited < 1500 then
        return nil -- the last item's listings can still show for a moment
    end
    local listing, status = Market.FindCheapestListing(asked.itemId)
    if not listing and waited < 5000 then
        return nil -- the answer is not here yet
    end
    log(string.format("Live price: item %d, %s", asked.itemId, listing and (listing.UnitPrice .. " gil") or status))
    asked = nil
    return listing and listing.UnitPrice or false
end]],
    },
    {
        id = "SearchResults",
        title = "Read the market board results",
        summary = "The listings of the current search page with their sellers and materia, and the player's own retainer listings among them.",
        uses = { "Market.GetItemSearch", "Api.MarketItemSearch:GetListing", "Api.MarketItemSearch:GetRetainerListing",
            "Api.MarketListing:GetMateriaId" },
        safe = true,
        expect = "^Market search: ",
        example = [[
local search = Market.GetItemSearch()
if not search or not search.ItemId then
    log("Market search: none (search an item first)")
    return
end
log(string.format("Market search: %s, %d of %d listings loaded", Items.GetItemName(search.ItemId) or search.ItemId,
    search.ListingCount or 0, search.ListingTotal or 0))
for index = 1, math.min(search.ListingCount or 0, 3) do
    local listing = search:GetListing(index)
    if listing then
        local materia = listing.MateriaCount and listing.MateriaCount > 0 and listing:GetMateriaId(1)
        log(string.format("%d x %d gil from %s%s", listing.Quantity, listing.UnitPrice, tostring(listing.CharacterName),
            materia and (", materia " .. materia) or ""))
    end
end
local own = search:GetRetainerListing(1)
if own then
    log("Your retainer lists it at " .. tostring(own.UnitPrice))
end]],
    },
    {
        id = "RetainerListings",
        title = "Check and withdraw retainer listings",
        summary = "With a retainer's sell list open: read each market slot's price and take back a listing that sits above the market.",
        uses = { "Market.GetRetainerMarketPrice", "Market.WithdrawListing", "Market.ListItem" },
        example = [[
-- Call with the retainer's sell list open. Slots count from 1 to 20.
local function WithdrawOverpriced(marketPrice)
    for slot = 1, 20 do
        local price = Market.GetRetainerMarketPrice(slot)
        if price and price > marketPrice * 1.5 then
            -- 99 takes the whole listing back to the retainer; true sends it to the player's bags.
            return Market.WithdrawListing(slot, 99, false)
        end
    end
    return false, "nothing overpriced"
end

-- List again at the market price: at most 99 units per listing (9999 crystals).
local function Relist(bagSlot, quantity, unitPrice)
    return Market.ListItem(bagSlot, 1, math.min(quantity, 99), unitPrice)
end]],
    },
})

end
