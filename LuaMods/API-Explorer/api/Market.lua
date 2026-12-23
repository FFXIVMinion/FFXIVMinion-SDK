-- Market: market board search results, retainer market prices and market commands.
-- Live values refresh at the panel rate while the Live section is open;
-- commands run only on Run.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
MarketApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Market", icon = Icons.ChartLine or Icons.ChartBar or Icons.Cube,
    source = "FFXIVMinion.d.lua / Market",
    summary = "Market board results, retainer market prices and market commands.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "commands", label = "Commands" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind,
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

-- Live ------------------------------------------------------------------------
add("live", "Market.GetItemSearch", "GetItemSearch", "function",
    "Market.GetItemSearch(): Api.MarketItemSearch?", "Current search results; the live value shows counts.",
    nil, { row("search", "Api.MarketItemSearch?", "Reused handle, or nil.") }, nil, "Market.GetItemSearch")
add("live", "MarketItemSearch.GetListing", "GetListing", "function",
    "search:GetListing(index: integer): Api.MarketListing?", "General listings in result order.",
    { row("index", "integer", "1 to ListingCount.") },
    { row("listing", "Api.MarketListing?", "Nil past the end.") }, "listings", "MarketItemSearch.GetListing").sideEffect = "Lists every loaded listing."
add("live", "Market.GetLastPurchase", "GetLastPurchase", "function",
    "Market.GetLastPurchase(): table?", "The listing the game last staged for purchase.",
    nil, { row("purchase", "table?", "New table, or nil.") }, nil, "Market.GetLastPurchase")
add("live", "Market.GetRetainerMarketPrice", "GetRetainerMarketPrice", "function",
    "Market.GetRetainerMarketPrice(slot: integer): integer?", "Asking price of each retainer market slot.",
    { row("slot", "integer", "1 to RetainerMarketSlotCount.") },
    { row("price", "integer?", "Gil; nil for an empty slot.") }, "prices", "Market.GetRetainerMarketPrice").sideEffect = "Lists every retainer market slot."

-- Commands --------------------------------------------------------------------
add("commands", "Market.Search", "Search", "function",
    "Market.Search(itemId: integer): boolean, string", "Search the market board for an item, with or without its window.",
    { row("itemId", "integer", "Item row ID.") },
    { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") }, "Search")
add("commands", "Market.Purchase", "Purchase", "function",
    "Market.Purchase(index: integer, listingId: string): boolean, string", "Buy a general listing by position.",
    { row("index", "integer", "Listing position."), row("listingId", "string", "ListingId read from that position.") },
    { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Stale, Unavailable or NativeFault.") },
    "Purchase").sideEffect = "Spends gil."
add("commands", "Market.WithdrawListing", "WithdrawListing", "function",
    "Market.WithdrawListing(slot: integer, quantity: integer, toPlayerBags?: boolean): boolean, string",
    "Move a retainer market listing back.",
    { row("slot", "integer", "Retainer market slot, 1 to RetainerMarketSlotCount."), row("quantity", "integer", "Items."),
      row("toPlayerBags", "boolean?", "Move to your bags instead of the retainer's; default false.") },
    { row("submitted", "boolean", "Accepted."), row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") },
    "WithdrawListing").sideEffect = "Removes a listing."
add("commands", "Market.ListItem", "ListItem", "function",
    "Market.ListItem(slot: Api.InventorySlot, marketSlot: integer, quantity: integer, price: integer): boolean, string",
    "List an inventory item on a retainer market slot; the game checks the request.",
    { row("slot", "Api.InventorySlot", "Inventory slot handle of the item."),
      row("marketSlot", "integer", "1 to RetainerMarketSlotCount; raises outside."),
      row("quantity", "integer", "1 to 99 (9999 from a crystal container), at most the stack."), row("price", "integer", "Gil per item.") },
    { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Rejected (above the listing cap), Unavailable or NativeFault.") })
group.members[#group.members].sideEffect = "Lists the item on the market."
group.members[#group.members].example = [[
-- With a retainer's sell list open; call for a stack the player chose to sell.
local function ListOne(containerType, slotIndex, unitPrice)
    local slot = Inventory.GetSlot(containerType, slotIndex)
    if not slot or slot.IsEmpty then
        return false, "empty slot"
    end
    -- 1: the first market slot; quantity 1, at most 99 per listing.
    return Market.ListItem(slot, 1, 1, unitPrice)
end]]

add("live", "Market.FindCheapestListing", "FindCheapestListing", "function",
    "Market.FindCheapestListing(itemId: integer, options?: Api.Market.ListingOptions): Api.Market.ListingSummary?, string",
    "The cheapest listing of the open board's results for an item, by unit price. API-Lib.",
    { row("itemId", "integer", "Item row ID; the results must be its search."), row("options", "Api.Market.ListingOptions?", "hq: HQ only; maxUnitPrice: gil per unit at most; need: units wanted, ranks by gil paid per unit needed.") },
    { row("listing", "Api.Market.ListingSummary?", "Index, ListingId, ItemId, IsHQ, UnitPrice, Quantity, TotalTax."),
      row("status", "string", "Found, NoListing, Searching, Other or NoSearch.") }, "FindCheapestListing")

add("commands", "Market.RequestPrices", "RequestPrices", "function",
    "Market.RequestPrices(itemIds: integer[], worldId?: integer): integer?, string?",
    "Ask Universalis for the market prices of up to 100 items on one world. API-Lib.",
    { row("itemIds", "integer[]", "Item row IDs, 1 to 100."), row("worldId", "integer?", "World row ID; default your home world.") },
    { row("requestId", "integer?", "For Market.PollPrices."), row("reason", "string?", "NoWorld, Busy or another refusal.") }, "RequestPrices")
add("live", "Market.PollPrices", "PollPrices", "function",
    "Market.PollPrices(requestId: integer): string, table<integer, Api.Market.Price>?, string?",
    "The answer to the last price request, polled here each refresh. API-Lib.",
    { row("requestId", "integer", "From Market.RequestPrices.") },
    { row("state", "string", "pending, done, failed or unknown."),
      row("prices", "table<integer, Api.Market.Price>?", "By item: MinPriceNQ, MinPriceHQ, AveragePriceNQ, AveragePriceHQ, SalesPerDay, UploadedAt."),
      row("reason", "string?", "Why it failed.") }, nil, "Market.PollPrices")

add("live", "Market.GetKnownPrice", "GetKnownPrice", "function",
    "Market.GetKnownPrice(itemId: integer, hq?: boolean, worldId?: integer): Api.Market.KnownPrice?",
    "A price from the price book the Profile Manager's Inventory page shows; here for the Item ID above, home world.",
    { row("itemId", "integer", "Item row ID."), row("hq", "boolean?", "Default false."), row("worldId", "integer?", "Default the home world.") },
    { row("price", "Api.Market.KnownPrice?", "Listing, Sold, SalesPerDay, SeenAt, AskedAt, UnitPrice; nil when none is known.") }, nil, "Market.GetKnownPrice")
add("commands", "Market.SetKnownPrice", "SetKnownPrice", "function",
    "Market.SetKnownPrice(itemId: integer, hq: boolean, worldId: integer, price: table): boolean",
    "Store a price in the price book: here the board's cheapest listing of the Item ID above on the current world.",
    { row("itemId", "integer", "Item row ID."), row("hq", "boolean", "Quality."), row("worldId", "integer", "World row ID."),
      row("price", "table", "Listing, Sold, SalesPerDay?, SeenAt, AskedAt?.") },
    { row("stored", "boolean", "False while the book is unavailable or full.") }, "SetKnownPrice").sideEffect = "Replaces the stored price."
add("commands", "Market.AddSaleRecord", "AddSaleRecord", "function",
    "Market.AddSaleRecord(record: table): boolean",
    "Add a record to the logged-in character's sale history; bot modes add one per sale, store and listing.",
    { row("record", "table", "ItemId, IsHQ?, Quantity, Gil, Kind (Vendor, Saddlebags, Retainer or Stored), WorldId?.") },
    { row("added", "boolean", "False while the book is unavailable or no character is loaded.") })
group.members[#group.members].example = [[
-- Call after a vendor sale went through, with what it paid.
local function RecordVendorSale(itemId, quantity, gil)
    return Market.AddSaleRecord({
        ItemId = itemId, Quantity = quantity,
        Gil = gil, Kind = "Vendor",
    })
end]]
add("live", "Market.GetSaleRecords", "GetSaleRecords", "function",
    "Market.GetSaleRecords(limit?: integer): Api.Market.SaleRecord[]",
    "The logged-in character's sale history, newest first; the live value shows the newest three.",
    { row("limit", "integer?", "1 to 500; default all.") },
    { row("records", "Api.Market.SaleRecord[]", "Time, WorldId, ItemId, IsHQ, Quantity, Gil, Kind.") }, "saleRecords", "Market.GetSaleRecords").sideEffect =
    "Lists the records, newest first, up to the limit entered here."

ApiExplorerRegistry.Register(group)

local function display(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    return tostring(value)
end

-- "5111 (Iron Ore)", or the bare ID when the item has no name.
local function itemText(itemId)
    local name = itemId and Items.GetItemName(itemId)
    return name and (tostring(itemId) .. " (" .. name .. ")") or itemId
end

local function describeSearch()
    local search = Market.GetItemSearch()
    if not search then
        return "nil", "nil"
    end
    local summary = "item " .. display(search.ItemId) .. " listings " .. tostring(search.ListingCount) .. "/" ..
        tostring(search.ListingTotal) .. " searching " .. display(search.IsSearching)
    local parts = {}
    for index = 1, math.min(search.ListingCount or 0, 10) do
        local listing = search:GetListing(index)
        if listing then
            parts[#parts + 1] = tostring(index) .. ": " .. tostring(listing.Quantity) .. " x " .. tostring(listing.UnitPrice) ..
                "g" .. (listing.IsHQ and " HQ" or "")
        end
    end
    return summary, #parts > 0 and table.concat(parts, " | ") or "no listings"
end

local function describePrices()
    local parts = {}
    for slot = 1, Market.RetainerMarketSlotCount do
        local price = Market.GetRetainerMarketPrice(slot)
        if price then
            parts[#parts + 1] = tostring(slot) .. ": " .. tostring(price) .. "g"
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "no prices"
end

local function describeLastPurchase()
    local purchase = Market.GetLastPurchase()
    if not purchase then
        return "nil"
    end
    return tostring(purchase.ItemId) .. " x" .. tostring(purchase.Quantity) .. " at " .. tostring(purchase.UnitPrice) .. "g"
end

-- Item IDs of a text such as "5111, 5106"; the chosen item when it has none.
local function parseIds(text, fallback)
    local ids = {}
    for number in tostring(text or ""):gmatch("%d+") do
        ids[#ids + 1] = tonumber(number)
    end
    if #ids == 0 then
        ids[1] = fallback
    end
    return ids
end

function MarketApiExplorer.Create(app, state)
    state.itemId = 5111
    state.itemNote = "Enter an Item ID."
    state.index = 1
    state.slot = 1
    state.quantity = 1
    state.toPlayer = false
    state.itemIdsText = ""
    state.recordLimit = 20
    state.lastResult = ""
    state.priceRequest = nil
    state.priceText = "no request"
end

function MarketApiExplorer.Apply(app, state, pending)
    if pending.itemId ~= nil then
        state.itemId = math.max(0, math.min(4294967295, pending.itemId))
        local name = state.itemId > 0 and Items.GetItemName(state.itemId)
        state.itemNote = name or (state.itemId > 0 and "No item with this ID." or "Enter an Item ID.")
    end
    if pending.index ~= nil then state.index = math.max(1, math.min(100, pending.index)) end
    if pending.slot ~= nil then state.slot = math.max(1, math.min(Market.RetainerMarketSlotCount, pending.slot)) end
    if pending.quantity ~= nil then state.quantity = math.max(1, math.min(9999, pending.quantity)) end
    if pending.toPlayer ~= nil then state.toPlayer = pending.toPlayer == true end
    if pending.itemIdsText ~= nil then state.itemIdsText = pending.itemIdsText end
    if pending.recordLimit ~= nil then state.recordLimit = math.max(0, math.min(500, pending.recordLimit)) end
end

function MarketApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Market" or app.selectedTabId ~= "live" then return end
    local searchOk, summary, listings = app:CheckedCall("Market", "Market.GetItemSearch", describeSearch)
    app.live["Market.GetItemSearch"] = searchOk and summary or "Unavailable"
    app.live["MarketItemSearch.GetListing"] = searchOk and listings or "Unavailable"
    local purchaseOk, purchase = app:CheckedCall("Market", "Market.GetLastPurchase", describeLastPurchase)
    app.live["Market.GetLastPurchase"] = purchaseOk and purchase or "Unavailable"
    local pricesOk, prices = app:CheckedCall("Market", "Market.GetRetainerMarketPrice", describePrices)
    app.live["Market.GetRetainerMarketPrice"] = pricesOk and prices or "Unavailable"
    if state.priceRequest then
        local pollOk, answer, items, reason = app:CheckedCall("Market", "Market.PollPrices", Market.PollPrices, state.priceRequest)
        if not pollOk then
            state.priceText = "Unavailable"
            state.priceRequest = nil
        elseif answer == "done" then
            local parts = {}
            for itemId, price in pairs(items or {}) do
                local now = World.GetServerTime() or 0
                local age = price.UploadedAt > 0 and now > 0 and string.format("%d min ago", math.floor((now - price.UploadedAt) / 60)) or "never"
                parts[#parts + 1] = string.format("%d: NQ %d / HQ %d, sold avg %.0f, %.1f per day, uploaded %s", itemId, price.MinPriceNQ,
                    price.MinPriceHQ, price.AveragePriceNQ, price.SalesPerDay, age)
            end
            state.priceText = #parts > 0 and table.concat(parts, " | ") or "done, no prices"
            state.priceRequest = nil
        elseif answer ~= "pending" then
            state.priceText = tostring(answer) .. " " .. tostring(reason)
            state.priceRequest = nil
        end
    end
    app.live["Market.PollPrices"] = state.priceText
    local knownOk, known = app:CheckedCall("Market", "Market.GetKnownPrice", Market.GetKnownPrice, state.itemId)
    if not knownOk then
        app.live["Market.GetKnownPrice"] = "Unavailable"
    elseif known then
        app.live["Market.GetKnownPrice"] = string.format("listing %d, sold %.0f, unit %d, %s per day, seen %d", known.Listing, known.Sold, known.UnitPrice,
            tostring(known.SalesPerDay), known.SeenAt)
    else
        app.live["Market.GetKnownPrice"] = "nil"
    end
    local recordsOk, records = app:CheckedCall("Market", "Market.GetSaleRecords", Market.GetSaleRecords, 3)
    if recordsOk then
        local parts = {}
        for _, record in ipairs(records) do
            parts[#parts + 1] = string.format("%s %d x%d %dg", record.Kind, record.ItemId, record.Quantity, record.Gil)
        end
        app.live["Market.GetSaleRecords"] = #parts > 0 and table.concat(parts, " | ") or "none"
    else
        app.live["Market.GetSaleRecords"] = "Unavailable"
    end
end

local listingColumns = { "Index", "ItemId", "IsHQ", "Quantity", "UnitPrice", "TotalTax", "CharacterName", "TownId",
    "ContainerIndex", "Durability", "Spiritbond", "MateriaCount", "ListingId", "RetainerId", "ContentId", "ArtisanId" }
local recordColumns = { "Time", "WorldId", "ItemId", "IsHQ", "Quantity", "Gil", "Kind" }

-- The rows of a list built inside one protected call.
local function listResult(app, memberId, columns, empty, fill)
    local result = App.TableResult(columns)
    result.empty = empty
    local ok, failure = app:CheckedCall("Market", memberId, fill, result)
    return ok and result or App.FormatResult(failure)
end

-- One row with the named fields of a record, the item with its name.
local function addRecord(result, record, columns)
    local row = App.AddRow(result)
    for index, field in ipairs(columns) do
        local value = record[field]
        row[index] = App.Display(field == "ItemId" and itemText(value) or value)
    end
end

function MarketApiExplorer.Execute(app, state, action)
    if action == "listings" then
        state.lastResult = listResult(app, "MarketItemSearch.GetListing", listingColumns, "No listings loaded.", function(result)
            local search = Market.GetItemSearch()
            for index = 1, search and search.ListingCount or 0 do
                local listing = search:GetListing(index)
                if listing then
                    addRecord(result, listing, listingColumns)
                end
            end
        end)
        return
    elseif action == "prices" then
        state.lastResult = listResult(app, "Market.GetRetainerMarketPrice", { "slot", "price" }, "No retainer market slots.", function(result)
            for slot = 1, Market.RetainerMarketSlotCount do
                App.AddRow(result, slot, Market.GetRetainerMarketPrice(slot))
            end
        end)
        return
    elseif action == "saleRecords" then
        state.lastResult = listResult(app, "Market.GetSaleRecords", recordColumns, "No sale records.", function(result)
            local limit = state.recordLimit > 0 and state.recordLimit or nil
            for _, record in ipairs(Market.GetSaleRecords(limit)) do
                addRecord(result, record, recordColumns)
            end
        end)
        return
    elseif action == "FindCheapestListing" then
        local ok, listing, status = app:CheckedCall("Market", "Market.FindCheapestListing", Market.FindCheapestListing, state.itemId)
        if not ok then
            state.lastResult = App.FormatResult(listing)
            return
        end
        local result = App.TableResult({ "Return", "Value" })
        if listing then
            for _, field in ipairs({ "Index", "ListingId", "ItemId", "IsHQ", "UnitPrice", "Quantity", "TotalTax" }) do
                App.AddRow(result, "listing." .. field, field == "ItemId" and itemText(listing.ItemId) or listing[field])
            end
        else
            App.AddRow(result, "listing", nil)
        end
        App.AddRow(result, "status", status)
        state.lastResult = result
        return
    end

    local ok, value, status
    if action == "Search" then
        ok, value, status = app:CheckedCall("Market", "Market.Search", Market.Search, state.itemId)
    elseif action == "Purchase" then
        -- Buys what the position holds now, so it reads the ListingId first.
        local search = Market.GetItemSearch()
        local listing = search and search:GetListing(state.index)
        if not listing then
            state.lastResult = "No listing at " .. tostring(state.index) .. "."
            return
        end
        ok, value, status = app:CheckedCall("Market", "Market.Purchase", Market.Purchase, state.index, listing.ListingId)
    elseif action == "WithdrawListing" then
        ok, value, status = app:CheckedCall("Market", "Market.WithdrawListing", Market.WithdrawListing, state.slot, state.quantity, state.toPlayer)
    elseif action == "SetKnownPrice" then
        local search = Market.GetItemSearch()
        local listing = search and search.ItemId == state.itemId and Market.FindCheapestListing(state.itemId)
        local context = World.GetContext()
        if not (listing and context and context.CurrentWorldId) then
            state.lastResult = "Search the item on the market board first."
            return
        end
        ok, value, status = app:CheckedCall("Market", "Market.SetKnownPrice", Market.SetKnownPrice, state.itemId, listing.IsHQ, context.CurrentWorldId,
            { Listing = listing.UnitPrice, Sold = 0, SeenAt = World.GetServerTime() or 0 })
    elseif action == "RequestPrices" then
        ok, value, status = app:CheckedCall("Market", "Market.RequestPrices", Market.RequestPrices, parseIds(state.itemIdsText, state.itemId))
        if ok and value then
            state.priceRequest = value
            state.priceText = "pending"
        end
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Market", action, value, status) or App.FormatResult(value)
end

-- The item the item rows and commands use, and the inputs of the other calls.
group.subjects = {
    ["*"] = { { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" } },
}
group.subjectNote = "itemNote"
group.inputs = {
    Purchase = { { key = "index", label = "index", type = "int", tooltip = "Listing position; its ListingId is read first" } },
    WithdrawListing = {
        { key = "slot", label = "slot", type = "int", tooltip = "1 to RetainerMarketSlotCount" },
        { key = "quantity", label = "quantity", type = "int" },
        { key = "toPlayer", label = "toPlayerBags", type = "bool" },
    },
    RequestPrices = { { key = "itemIdsText", label = "itemIds", type = "text", hint = "itemId above",
        tooltip = "Item IDs such as 5111, 5106; empty asks for the item above" } },
    saleRecords = { { key = "recordLimit", label = "limit", type = "int", tooltip = "1 to 500; 0 lists all" } },
}

group.create = MarketApiExplorer.Create
group.apply = MarketApiExplorer.Apply
group.refresh = MarketApiExplorer.Refresh
group.execute = MarketApiExplorer.Execute
end
