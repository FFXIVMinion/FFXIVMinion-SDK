-- Shop: the open gil shop and exchange shop windows, and gil shop purchases.
-- Live values refresh at the panel rate; purchases run only after Run.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ShopApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Shop", icon = Icons.House or Icons.Home or Icons.Cube,
    source = "FFXIVMinion.d.lua / Shop",
    summary = "Gil shop and exchange shop offers, gil shop purchases, which shops sell an item, NPC menus and mender repair.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "data", label = "Data" },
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

-- Data ------------------------------------------------------------------------
add("data", "Shop.FindVendors", "FindVendors", "function",
    "Shop.FindVendors(itemId: integer, territoryId?: integer): Api.Shop.Vendor[]",
    "Vendors that sell an item for gil, with where they stand. API-Lib.",
    { row("itemId", "integer", "Item row ID."), row("territoryId", "integer?", "Only this TerritoryType; default all. At most 16 records, so ask for the zone first.") },
    { row("vendors", "Api.Shop.Vendor[]", "ShopId, NpcBaseId, TerritoryId, X, Y, Z; empty when no placed vendor sells it.") }, "FindVendors")
add("data", "Shop.FindVendorGear", "FindVendorGear", "function",
    "Shop.FindVendorGear(classJobId: integer, level: integer): Api.Shop.VendorGear[]",
    "Gear a gil shop sells that a job can wear up to a level, scored by the job's stats; here your job and level. API-Lib.",
    { row("classJobId", "integer", "ClassJob row ID."), row("level", "integer", "Highest equip level.") },
    { row("gear", "Api.Shop.VendorGear[]", "ItemId, Slot, Ring, LevelEquip, LevelItem, Score, Price.") }, "FindVendorGear")
add("data", "Shop.FindMarketGear", "FindMarketGear", "function",
    "Shop.FindMarketGear(classJobId: integer, level: integer): Api.Shop.MarketGear[]?, string?, string?",
    "Gear a job can wear up to a level that can be listed on the market board: the 10 of highest item level per slot category. The first call searches off the game thread and answers Pending; here your job and level. API-Lib.",
    { row("classJobId", "integer", "ClassJob row ID."), row("level", "integer", "Highest equip level.") },
    { row("gear", "Api.Shop.MarketGear[]?", "ItemId, Slot, Ring, LevelEquip, LevelItem; nil until found."),
        row("status", "string?", "Pending, Busy, Unavailable, InvalidJob or Failed."),
        row("reason", "string?", "With Failed: what the search missed.") }, "FindMarketGear")
add("data", "Shop.GetGearScore", "GetGearScore", "function",
    "Shop.GetGearScore(itemId: integer, classJobId: integer): integer",
    "An item's gear score for a job: gatherers Gathering, Perception, GP; crafters Craftsmanship, Control, CP; others the item level, 0 for gear of another main attribute or with crafting or gathering stats. Here your job. API-Lib.",
    { row("itemId", "integer", "Item row ID."), row("classJobId", "integer", "ClassJob row ID.") },
    { row("score", "integer", "0 for an unknown item or one without the stats.") }, "GetGearScore")
add("data", "Shop.FindShopVendors", "FindShopVendors", "function",
    "Shop.FindShopVendors(shopId: integer, territoryId?: integer, limit?: integer): Api.Shop.Vendor[]",
    "Where the NPCs of a shop stand, also when a menu, quest gate, exchange tab or talk script opens it (3866626: the collectable appraisers); NPCs behind a quest not done are left out. API-Lib.",
    { row("shopId", "integer", "GilShop, SpecialShop, GCShop or CollectablesShop row ID."), row("territoryId", "integer?", "Only this TerritoryType; default all."),
        row("limit", "integer?", "At most this many, 1 to 256; default 16.") },
    { row("vendors", "Api.Shop.Vendor[]", "ShopId, NpcBaseId, TerritoryId, X, Y, Z; empty when no placed NPC opens it.") }, "FindShopVendors")
add("data", "Shop.FindExchangeOffers", "FindExchangeOffers", "function",
    "Shop.FindExchangeOffers(itemId: integer): Api.Shop.ExchangeOfferInfo[]?",
    "Exchange shop entries that hand out an item, with costs in scrips, tomestones or items. API-Lib.",
    { row("itemId", "integer", "Base item ID.") },
    { row("offers", "Api.Shop.ExchangeOfferInfo[]?", "ShopId, ShopName, Entry, Quantity, IsHQ, QuestId, AchievementId, ShopQuestId, FestivalId, DutyId, Costs; nil in the TW region.") }, "FindExchangeOffers")
add("data", "Shop.FindGrandCompanyOffers", "FindGrandCompanyOffers", "function",
    "Shop.FindGrandCompanyOffers(itemId: integer): Api.Shop.GrandCompanyOffer[]",
    "Grand Company seal exchange entries of an item. API-Lib.",
    { row("itemId", "integer", "Base item ID.") },
    { row("offers", "Api.Shop.GrandCompanyOffer[]", "GrandCompany, ShopId, Tier, SubCategory, RequiredRank, Seals, SortKey; empty when no company sells it.") },
    "FindGrandCompanyOffers")
add("data", "Shop.GetMenuTexts", "GetMenuTexts", "function",
    "Shop.GetMenuTexts(handlerId: integer): string[]",
    "The NPC menu texts that lead to a shop or service, its own first, in the client language. API-Lib.",
    { row("handlerId", "integer", "GilShop, SpecialShop, InclusionShop or CustomTalk row ID, such as a vendor's ShopId.") },
    { row("texts", "string[]", "For GameGUI.ChooseMenuOption; empty when no menu names it.") }, "GetMenuTexts")
add("data", "Shop.FindNearestVendor", "FindNearestVendor", "function",
    "Shop.FindNearestVendor(itemId: integer, options?: Api.Travel.RouteOptions): Api.Shop.Vendor?, number?, string",
    "The vendor of an item nearest to the player: the zone's by distance, others by travel route. With a walk check, a zone vendor the navmesh does not reach is left out. API-Lib.",
    { row("itemId", "integer", "Item row ID."), row("options", "Api.Travel.RouteOptions?", "Route options; Query adds the walk check in the player's zone.") },
    { row("vendor", "Api.Shop.Vendor?", "Nil without one."), row("seconds", "number?", "0 in the zone, else the route's estimate."), row("status", "string", "Here, Reachable, Unreachable, NotReady or NoVendor.") }, "FindNearestVendor")
add("data", "Shop.FindNearestGilShop", "FindNearestGilShop", "function",
    "Shop.FindNearestGilShop(options?: Api.Travel.RouteOptions): Api.Shop.Vendor?, number?, string",
    "The gil shop NPC nearest to the player, ranked like FindNearestVendor. API-Lib.",
    { row("options", "Api.Travel.RouteOptions?", "Route options for those outside the zone; default the route search's.") },
    { row("vendor", "Api.Shop.Vendor?", "Nil without one."), row("seconds", "number?", "Travel estimate."), row("status", "string", "Here, Reachable, Unreachable, NotReady or NoVendor.") }, "FindNearestGilShop")
add("data", "Shop.MarkVendorAbsent", "MarkVendorAbsent", "function",
    "Shop.MarkVendorAbsent(vendor: Api.Shop.Vendor)",
    "Mark a vendor as not standing at its place (an NPC there only in some phase of the story); the nearest-vendor searches skip it this Lua session. API-Lib.",
    { row("vendor", "Api.Shop.Vendor", "A vendor FindNearestVendor or FindNearestGilShop returned.") },
    {})
local markAbsent = group.members[#group.members]
markAbsent.sideEffect = "Leaves the vendor out of later searches until the next Lua reload."
markAbsent.role = "commands"
markAbsent.example = [[
-- Call when the vendor was not found at its place, so the next search skips it.
local function SkipVendor(vendor, itemId)
    Shop.MarkVendorAbsent(vendor)
    return Shop.FindNearestVendor(itemId) -- the next nearest
end]]
add("data", "Shop.IsVendorAbsent", "IsVendorAbsent", "function",
    "Shop.IsVendorAbsent(vendor: Api.Shop.Vendor): boolean",
    "Whether MarkVendorAbsent marked a vendor this Lua session. API-Lib.",
    { row("vendor", "Api.Shop.Vendor", "A vendor record, such as one of FindShopVendors.") },
    { row("absent", "boolean", "True once marked.") }, "IsVendorAbsent")
add("data", "Shop.IsSellable", "IsSellable", "function",
    "Shop.IsSellable(itemId: integer): boolean, string?",
    "Whether a gil shop takes an item: a price and not unique. Untradable items sell too. API-Lib.",
    { row("itemId", "integer", "Item row ID.") },
    { row("sellable", "boolean", ""), row("reason", "string?", "NoPrice, Unique or Unknown.") }, "IsSellable")
add("data", "Shop.FindGilShops", "FindGilShops", "function",
    "Shop.FindGilShops(territoryId?: integer): Api.Shop.Vendor[]",
    "Where gil shop NPCs stand; any gil shop also buys items. API-Lib.",
    { row("territoryId", "integer?", "Only this TerritoryType; default all. 0 here means the current zone.") },
    { row("vendors", "Api.Shop.Vendor[]", "At most 64.") }, "FindGilShops")
add("data", "Shop.FindMarketBoards", "FindMarketBoards", "function",
    "Shop.FindMarketBoards(territoryId?: integer): Api.Shop.MarketBoard[]",
    "Where market boards stand: the market board event objects at their layout placements. API-Lib.",
    { row("territoryId", "integer?", "Only this TerritoryType; default all. 0 here means the current zone.") },
    { row("boards", "Api.Shop.MarketBoard[]", "EObjId, TerritoryId, X, Y, Z; at most 256.") }, "FindMarketBoards")
add("data", "Shop.FindNearestMarketBoard", "FindNearestMarketBoard", "function",
    "Shop.FindNearestMarketBoard(options?: Api.Travel.RouteOptions): Api.Shop.MarketBoard?, number?, string",
    "The market board nearest to the player, ranked like FindNearestVendor. API-Lib.",
    { row("options", "Api.Travel.RouteOptions?", "Route options for those outside the zone; default the route search's.") },
    { row("board", "Api.Shop.MarketBoard?", "Nil without one."), row("seconds", "number?", "Travel estimate."), row("status", "string", "Here, Reachable, Unreachable, NotReady or NoVendor.") }, "FindNearestMarketBoard")
add("data", "Shop.FindSummoningBells", "FindSummoningBells", "function",
    "Shop.FindSummoningBells(territoryId?: integer): Api.Shop.MarketBoard[]",
    "Where public summoning bells stand: the summoning bell event objects at their layout placements. API-Lib.",
    { row("territoryId", "integer?", "Only this TerritoryType; default all. 0 here means the current zone.") },
    { row("bells", "Api.Shop.MarketBoard[]", "EObjId, TerritoryId, X, Y, Z; at most 256.") }, "FindSummoningBells")
add("data", "Shop.FindNearestSummoningBell", "FindNearestSummoningBell", "function",
    "Shop.FindNearestSummoningBell(options?: Api.Travel.RouteOptions): Api.Shop.MarketBoard?, number?, string",
    "The summoning bell nearest to the player, ranked like FindNearestVendor. API-Lib.",
    { row("options", "Api.Travel.RouteOptions?", "Route options for those outside the zone; default the route search's.") },
    { row("bell", "Api.Shop.MarketBoard?", "Nil without one."), row("seconds", "number?", "Travel estimate."), row("status", "string", "Here, Reachable, Unreachable, NotReady or NoVendor.") }, "FindNearestSummoningBell")
add("data", "Shop.FindMenders", "FindMenders", "function",
    "Shop.FindMenders(territoryId?: integer): Api.Shop.Vendor[]",
    "Where menders stand: NPCs that repair gear for gil, without those marked absent. API-Lib.",
    { row("territoryId", "integer?", "Only this TerritoryType; default all. 0 here means the current zone.") },
    { row("menders", "Api.Shop.Vendor[]", "ShopId is the repair script (a CustomTalk row ID); at most 256.") }, "FindMenders")
add("data", "Shop.FindNearestMender", "FindNearestMender", "function",
    "Shop.FindNearestMender(options?: Api.Travel.RouteOptions): Api.Shop.Vendor?, number?, string",
    "The mender nearest to the player, ranked like FindNearestVendor. API-Lib.",
    { row("options", "Api.Travel.RouteOptions?", "Route options for those outside the zone; default the route search's.") },
    { row("mender", "Api.Shop.Vendor?", "Nil without one."), row("seconds", "number?", "Travel estimate."), row("status", "string", "Here, Reachable, Unreachable, NotReady or NoVendor.") }, "FindNearestMender")

-- Live ------------------------------------------------------------------------
add("live", "Shop.GetGilShop", "GetGilShop", "function",
    "Shop.GetGilShop(): Api.GilShop?", "Open gil shop; the live value shows its state.",
    nil, { row("shop", "Api.GilShop?", "Reused handle, or nil.") }, nil, "Shop.GetGilShop")
add("live", "GilShop.GetOffer", "GetOffer", "function",
    "shop:GetOffer(index: integer): Api.GilShopOffer?", "Offers in window order.",
    { row("index", "integer", "1 to OfferCount.") },
    { row("offer", "Api.GilShopOffer?", "Nil past the end.") }, "gilOffers").sideEffect = "Lists every offer of the open gil shop."
add("live", "Shop.GetExchangeShop", "GetExchangeShop", "function",
    "Shop.GetExchangeShop(): Api.ExchangeShop?", "Open exchange shop; the live value shows its state.",
    nil, { row("shop", "Api.ExchangeShop?", "Reused handle, or nil.") }, nil, "Shop.GetExchangeShop")
add("live", "ExchangeShop.GetOffer", "GetOffer", "function",
    "shop:GetOffer(index: integer): Api.ExchangeShopOffer?", "Offers of the selected tab. ShopRow: position in the shop's whole list, every tab counted.",
    { row("index", "integer", "1 to OfferCount.") },
    { row("offer", "Api.ExchangeShopOffer?", "Nil past the end.") }, "exchangeOffers").sideEffect =
    "Lists every offer of the selected tab with its first item and first cost."
add("live", "Shop.GetInclusionShop", "GetInclusionShop", "function",
    "Shop.GetInclusionShop(): Api.InclusionShop?", "Open gear vendor exchange window (InclusionShop): tabs, series, rows and whether an exchange waits. API-Lib.",
    nil, { row("shop", "Api.InclusionShop?", "New table, or nil while the window is closed.") }, nil, "Shop.GetInclusionShop")
add("live", "Shop.GetFreeShop", "GetFreeShop", "function",
    "Shop.GetFreeShop(): Api.FreeShop?", "Open shop that hands items over without a cost (FreeShop, such as Whalaqee totems): items and what they need. API-Lib.",
    nil, { row("shop", "Api.FreeShop?", "New table, or nil while the window is closed.") }, nil, "Shop.GetFreeShop")

-- Commands --------------------------------------------------------------------
add("commands", "Shop.Buy", "Buy", "function",
    "Shop.Buy(itemId: integer, quantity?: integer, isHQ?: boolean): boolean, string",
    "Buy an item from the open gil shop, after the window's own rules. API-Lib.",
    { row("itemId", "integer", "Item row ID."), row("quantity", "integer?", "Default 1; buyback offers are bought whole."),
      row("isHQ", "boolean?", "Buy only this quality; default either.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Pending, Rejected, NotEnoughGil, Unavailable (also when the shop does not sell it) or NativeFault.") },
    "Buy").sideEffect = "The game asks to confirm; ConfirmPurchase answers it and spends the gil."
add("commands", "Shop.ConfirmPurchase", "ConfirmPurchase", "function",
    "Shop.ConfirmPurchase(yes?: boolean): boolean, string",
    "Answer the game's question after Buy or Shop.Exchange (SelectYesno, or a gear vendor's ShopExchangeItemDialog), only while the shop has a purchase pending. API-Lib.",
    { row("yes", "boolean?", "Default true; false cancels.") },
    { row("submitted", "boolean", "Answer sent."), row("status", "string", "Submitted, Pending (no question yet), Unavailable (no purchase pending) or NativeFault.") },
    "ConfirmPurchase").sideEffect = "Spends gil or the exchange currency."
add("commands", "Shop.RepairAll", "RepairAll", "function",
    "Shop.RepairAll(): boolean, string",
    "Repair every equipped item in a mender's open repair window, when the gil covers the cost. API-Lib.",
    nil,
    { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Done (nothing to repair), NotEnoughGil, Unavailable (no mender's window) or NativeFault.") },
    "RepairAll").sideEffect = "Spends gil."
add("commands", "Shop.SellItem", "SellItem", "function",
    "Shop.SellItem(slot: Api.InventorySlot): boolean, string",
    "Sell a whole inventory stack to the open gil shop; the game may ask to confirm.",
    { row("slot", "Api.InventorySlot", "Inventory slot handle, such as from Inventory.FindItem.") },
    { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") })
local sellItem = group.members[#group.members]
sellItem.sideEffect = "Sells the stack."
sellItem.example = [[
-- With a gil shop open; call for an item the player chose to sell.
local function SellFirstStack(itemId)
    for _, slot in Inventory.Iterate() do
        if slot.ItemId == itemId then
            return Shop.SellItem(slot)
        end
    end
    return false, "not in the bags"
end]]

-- The Data section holds calls, not constants; the commands change game state.
for _, member in ipairs(group.members) do
    if member.tab == "data" and not member.role then
        member.role = "functions"
    elseif member.tab == "commands" then
        member.command = true
    end
end

ApiExplorerRegistry.Register(group)

local function display(value)
    return App.Display(value)
end

-- An item ID with its name: "5111 (Iron Ore)".
local function itemName(itemId)
    local item = itemId and itemId ~= 0 and GameData.GetCachedRow("Item", itemId)
    return item and item.Name ~= "" and (tostring(itemId) .. " (" .. item.Name .. ")") or itemId
end

local function npcName(baseId)
    local npc = baseId and GameData.GetCachedRow("ENpcResident", baseId)
    return npc and npc.Singular and npc.Singular ~= "" and (tostring(baseId) .. " (" .. npc.Singular .. ")") or baseId
end

local vendorColumns = { "npcBaseId", "shopId", "territoryId", "x", "y", "z" }
local boardColumns = { "eObjId", "territoryId", "x", "y", "z" }

local function addVendor(result, vendor)
    App.AddRow(result, npcName(vendor.NpcBaseId), vendor.ShopId, vendor.TerritoryId, vendor.X, vendor.Y, vendor.Z)
end

local function addBoard(result, board)
    App.AddRow(result, board.EObjId, board.TerritoryId, board.X, board.Y, board.Z)
end

-- One record as text, for a return row.
local function vendorText(vendor)
    if not vendor then return nil end
    return string.format("%s, shop %d in %d at %.1f, %.1f, %.1f", tostring(npcName(vendor.NpcBaseId)), vendor.ShopId,
        vendor.TerritoryId, vendor.X, vendor.Y, vendor.Z)
end

local function boardText(board)
    if not board then return nil end
    return string.format("%d in %d at %.1f, %.1f, %.1f", board.EObjId, board.TerritoryId, board.X, board.Y, board.Z)
end

local function listVendors(vendors)
    local result = App.TableResult(vendorColumns)
    result.empty = "None."
    for _, vendor in ipairs(vendors) do
        addVendor(result, vendor)
    end
    return result
end

local function listBoards(boards)
    local result = App.TableResult(boardColumns)
    result.empty = "None."
    for _, board in ipairs(boards) do
        addBoard(result, board)
    end
    return result
end

local function listTexts(texts)
    local result = App.TableResult({ "index", "text" })
    result.empty = "No menu names it."
    for index, text in ipairs(texts) do
        App.AddRow(result, index, text)
    end
    return result
end

local function listExchangeOffers(offers)
    if offers == nil then
        return "nil: not available in this region."
    end
    local result = App.TableResult({ "shopId", "entry", "quantity", "isHQ", "gates", "costs", "shopName" })
    result.empty = "No exchange shop hands it out."
    for _, offer in ipairs(offers) do
        local costs = {}
        for _, cost in ipairs(offer.Costs) do
            costs[#costs + 1] = tostring(cost.Amount) .. " x " .. (cost.ItemId and tostring(itemName(cost.ItemId)) or ("special " .. tostring(cost.SpecialId))) ..
                (cost.IsHQ and " HQ" or "") .. (cost.Collectability and (" (" .. cost.Collectability .. "+)") or "")
        end
        local gates = {}
        for _, field in ipairs({ "QuestId", "ShopQuestId", "AchievementId", "FestivalId", "DutyId" }) do
            if offer[field] then
                gates[#gates + 1] = field .. " " .. tostring(offer[field])
            end
        end
        App.AddRow(result, offer.ShopId, offer.Entry, offer.Quantity, offer.IsHQ, table.concat(gates, ", "),
            table.concat(costs, ", "), offer.ShopName)
    end
    return result
end

local function listGrandCompanyOffers(offers)
    local result = App.TableResult({ "grandCompany", "shopId", "tier", "subCategory", "requiredRank", "seals" })
    result.empty = "No company sells it."
    for _, offer in ipairs(offers) do
        App.AddRow(result, offer.GrandCompany, offer.ShopId, offer.Tier, offer.SubCategory, offer.RequiredRank, offer.Seals)
    end
    return result
end

-- Data lookups that take one value: action -> state key and the result builder.
local lookups = {
    FindVendors = { key = "itemId", describe = listVendors },
    FindShopVendors = { key = "shopId", describe = listVendors },
    FindExchangeOffers = { key = "itemId", describe = listExchangeOffers },
    FindGrandCompanyOffers = { key = "itemId", describe = listGrandCompanyOffers },
    GetMenuTexts = { key = "shopId", describe = listTexts },
    FindMenders = { key = "territoryId", describe = listVendors },
    FindGilShops = { key = "territoryId", describe = listVendors },
    FindMarketBoards = { key = "territoryId", describe = listBoards },
    FindSummoningBells = { key = "territoryId", describe = listBoards },
}

-- The nearest-record searches and how their record is shown.
local nearest = {
    FindNearestVendor = vendorText,
    FindNearestGilShop = vendorText,
    FindNearestMender = vendorText,
    FindNearestMarketBoard = boardText,
    FindNearestSummoningBell = boardText,
}

-- The navigation query FindNearestVendor's walk check uses; made on first use.
local walkQuery = nil

-- A zone ID of 0 is the current zone.
local function lookupArgument(action, state)
    local key = lookups[action].key
    if key == "territoryId" and state.territoryId == 0 then
        local context = World.GetContext()
        return context and context.TerritoryTypeId
    end
    return state[key]
end

-- The current job and its level, for the gear lists.
local function currentJob()
    local player = Entities.GetPlayer()
    local job = player and player.ClassJobId or 0
    return job, Player.GetClassJobLevel(job) or 0
end

local gilShopFields = { "EventId", "IsBuyback", "IsTradingWithRetainer", "IsBusy", "IsPurchasePending", "OfferCount" }

function ShopApiExplorer.Create(app, state)
    state.itemId = 5111
    state.shopId = 262158
    state.territoryId = 0
    state.quantity = 1
    state.confirmYes = true
    state.sectionStatus = {}
    state.lastResult = ""
end

function ShopApiExplorer.Apply(app, state, pending)
    if pending.itemId ~= nil then state.itemId = math.max(0, math.min(4294967295, pending.itemId)) end
    if pending.shopId ~= nil then state.shopId = math.max(0, math.min(4294967295, pending.shopId)) end
    if pending.territoryId ~= nil then state.territoryId = math.max(0, math.min(65535, pending.territoryId)) end
    if pending.quantity ~= nil then state.quantity = math.max(1, math.min(9999, pending.quantity)) end
    if pending.confirmYes ~= nil then state.confirmYes = pending.confirmYes and true or false end
end

function ShopApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Shop" then return end
    if app.selectedTabId ~= "live" then
        state.sectionStatus.live = nil
        return
    end
    local gilOk, gilShop = app:CheckedCall("Shop", "Shop.GetGilShop", Shop.GetGilShop)
    if not gilOk then
        app.live["Shop.GetGilShop"] = "Unavailable"
    elseif not gilShop then
        app.live["Shop.GetGilShop"] = "nil"
    else
        app.live["Shop.GetGilShop"] = "event " .. display(gilShop.EventId) .. (gilShop.IsBuyback and " buyback" or "") ..
            ", busy " .. display(gilShop.IsBusy) .. ", " .. display(gilShop.OfferCount) .. " offers"
    end
    local exchangeOk, exchange = app:CheckedCall("Shop", "Shop.GetExchangeShop", Shop.GetExchangeShop)
    if not exchangeOk then
        app.live["Shop.GetExchangeShop"] = "Unavailable"
    elseif not exchange then
        app.live["Shop.GetExchangeShop"] = "nil"
    else
        app.live["Shop.GetExchangeShop"] = "event " .. display(exchange.EventId) .. ", tab " .. display(exchange.CurrentTab) .. "/" ..
            display(exchange.TabCount) .. ", loading " .. display(exchange.IsLoading) .. ", " .. display(exchange.OfferCount) .. " offers"
    end
    local inclusionOk, inclusion = app:CheckedCall("Shop", "Shop.GetInclusionShop", Shop.GetInclusionShop)
    if not inclusionOk then
        app.live["Shop.GetInclusionShop"] = "Unavailable"
    elseif not inclusion then
        app.live["Shop.GetInclusionShop"] = "nil"
    else
        app.live["Shop.GetInclusionShop"] = "tab " .. tostring(inclusion.CurrentTab) .. "/" .. tostring(inclusion.TabCount) .. ", series " ..
            tostring(inclusion.CurrentSeries) .. "/" .. tostring(inclusion.SeriesCount) .. ", " .. tostring(inclusion.RowCount) ..
            " rows, question " .. display(inclusion.IsPurchasePending) .. ", waiting " .. display(inclusion.IsTransactionPending)
    end
    local freeOk, free = app:CheckedCall("Shop", "Shop.GetFreeShop", Shop.GetFreeShop)
    if not freeOk then
        app.live["Shop.GetFreeShop"] = "Unavailable"
    elseif not free then
        app.live["Shop.GetFreeShop"] = "nil"
    else
        local open = 0
        for _, item in ipairs(free.Items) do
            open = open + (item.IsLocked and 0 or 1)
        end
        app.live["Shop.GetFreeShop"] = tostring(#free.Items) .. " items, " .. tostring(open) .. " unlocked, question " ..
            display(free.IsPurchasePending) .. ", waiting " .. display(free.IsTransactionPending)
    end
    state.sectionStatus.live = gilOk and exchangeOk and inclusionOk and freeOk and not gilShop and not exchange and not inclusion and not free and
        "no shop window open" or nil
end

local listActions = {
    gilOffers = { "GilShop.GetOffer", function()
        local shop = Shop.GetGilShop()
        if not shop then
            return "No gil shop window is open."
        end
        local result = App.TableResult({ "index", "itemId", "isHQ", "unitPrice", "owned", "quantity", "stackSize", "isUnique", "isBuyback" })
        result.empty = "No offers."
        for _, field in ipairs(gilShopFields) do
            result.note = (result.note and (result.note .. ", ") or "") .. field .. " " .. display(shop[field])
        end
        for index = 1, math.min(shop.OfferCount or 0, 60) do
            local offer = shop:GetOffer(index)
            if offer then
                App.AddRow(result, index, itemName(offer.ItemId), offer.IsHQ, offer.UnitPrice, offer.Owned, offer.Quantity,
                    offer.StackSize, offer.IsUnique, offer.IsBuyback)
            end
        end
        return result
    end },
    exchangeOffers = { "ExchangeShop.GetOffer", function()
        local shop = Shop.GetExchangeShop()
        if not shop then
            return "No exchange shop window is open."
        end
        local result = App.TableResult({ "index", "shopRow", "receive", "quantity", "cost", "costQuantity", "isRestricted", "isLoaded" })
        result.empty = "No offers."
        result.note = "Tab " .. display(shop.CurrentTab) .. "/" .. display(shop.TabCount) .. ", loading " .. display(shop.IsLoading)
        for index = 1, math.min(shop.OfferCount or 0, 256) do
            local offer = shop:GetOffer(index)
            if offer then
                local itemId, _, quantity = offer:GetReceive(1)
                local costId, _, cost = offer:GetCost(1)
                App.AddRow(result, index, offer.ShopRow, itemName(itemId), quantity, itemName(costId), cost,
                    offer.IsRestricted, offer.IsLoaded)
            end
        end
        return result
    end },
    IsVendorAbsent = { "Shop.IsVendorAbsent", function(state)
        -- The item's vendors, each with whether it was marked absent.
        local result = App.TableResult({ "npcBaseId", "territoryId", "absent" })
        result.empty = "No vendor sells this item."
        result.note = "The vendors of itemId"
        for _, vendor in ipairs(Shop.FindVendors(state.itemId) or {}) do
            App.AddRow(result, npcName(vendor.NpcBaseId), vendor.TerritoryId, Shop.IsVendorAbsent(vendor))
        end
        return result
    end },
    FindVendorGear = { "Shop.FindVendorGear", function()
        local job, level = currentJob()
        local result = App.TableResult({ "itemId", "slot", "ring", "levelEquip", "levelItem", "score", "price" })
        result.note = "classJobId " .. tostring(job) .. ", level " .. tostring(level)
        result.empty = "No gear."
        for _, gear in ipairs(Shop.FindVendorGear(job, level)) do
            App.AddRow(result, itemName(gear.ItemId), gear.Slot, gear.Ring, gear.LevelEquip, gear.LevelItem, gear.Score, gear.Price)
        end
        return result
    end },
    FindMarketGear = { "Shop.FindMarketGear", function(state, app)
        -- Pending until the search is done; run again.
        local job, level = currentJob()
        local gear, status, reason = Shop.FindMarketGear(job, level)
        if not gear then
            return app:ReturnsResult("Shop", "FindMarketGear", gear, status, reason)
        end
        local result = App.TableResult({ "itemId", "slot", "ring", "levelEquip", "levelItem" })
        result.note = "classJobId " .. tostring(job) .. ", level " .. tostring(level)
        result.empty = "No gear."
        for _, piece in ipairs(gear) do
            App.AddRow(result, itemName(piece.ItemId), piece.Slot, piece.Ring, piece.LevelEquip, piece.LevelItem)
        end
        return result
    end },
}

function ShopApiExplorer.Execute(app, state, action)
    -- A call's return values, each named as its contract names it.
    local function returns(memberId, fn, ...)
        local ok, a, b, c = app:CheckedCall("Shop", memberId, fn, ...)
        state.lastResult = ok and app:ReturnsResult("Shop", action, a, b, c) or App.FormatResult(a)
    end

    if action == "Buy" then
        returns("Shop.Buy", Shop.Buy, state.itemId, state.quantity)
    elseif action == "ConfirmPurchase" then
        returns("Shop.ConfirmPurchase", Shop.ConfirmPurchase, state.confirmYes)
    elseif action == "RepairAll" then
        returns("Shop.RepairAll", Shop.RepairAll)
    elseif action == "IsSellable" then
        returns("Shop.IsSellable", Shop.IsSellable, state.itemId)
    elseif action == "GetGearScore" then
        returns("Shop.GetGearScore", Shop.GetGearScore, state.itemId, (currentJob()))
    elseif nearest[action] then
        local ok, record, seconds, status
        if action == "FindNearestVendor" then
            -- With the walk check, as a journey plans it.
            walkQuery = walkQuery or Navigation.CreateQuery()
            ok, record, seconds, status = app:CheckedCall("Shop", "Shop.FindNearestVendor", Shop.FindNearestVendor, state.itemId, { Query = walkQuery })
        else
            ok, record, seconds, status = app:CheckedCall("Shop", "Shop." .. action, Shop[action])
        end
        state.lastResult = ok and app:ReturnsResult("Shop", action, nearest[action](record), seconds, status) or App.FormatResult(record)
    elseif listActions[action] then
        local spec = listActions[action]
        local ok, result = app:CheckedCall("Shop", spec[1], spec[2], state, app)
        state.lastResult = ok and result or App.FormatResult(result)
    elseif lookups[action] then
        local lookup = lookups[action]
        local ok, result = app:CheckedCall("Shop", "Shop." .. action, function()
            return lookup.describe(Shop[action](lookupArgument(action, state)))
        end)
        state.lastResult = ok and result or App.FormatResult(result)
    end
end

-- The inputs of each call.
local itemInput = { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" }
local zoneInput = { key = "territoryId", label = "territoryId", type = "int", tooltip = "TerritoryType row ID; 0 is the current zone" }
group.inputs = {
    FindVendors = { itemInput },
    FindExchangeOffers = { itemInput },
    FindGrandCompanyOffers = { itemInput },
    FindNearestVendor = { itemInput },
    IsSellable = { itemInput },
    IsVendorAbsent = { { key = "itemId", label = "itemId", type = "int", tooltip = "Lists the vendors of this item" } },
    GetGearScore = { { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID; classJobId is your job" } },
    FindShopVendors = { { key = "shopId", label = "shopId", type = "int", tooltip = "GilShop, SpecialShop, GCShop or CollectablesShop row ID" } },
    GetMenuTexts = { { key = "shopId", label = "handlerId", type = "int", tooltip = "GilShop, SpecialShop, InclusionShop or CustomTalk row ID" } },
    FindMenders = { zoneInput },
    FindGilShops = { zoneInput },
    FindMarketBoards = { zoneInput },
    FindSummoningBells = { zoneInput },
    Buy = { itemInput, { key = "quantity", label = "quantity", type = "int", tooltip = "1 to 9999" } },
    ConfirmPurchase = { { key = "confirmYes", label = "yes", type = "bool", tooltip = "Off cancels" } },
}

group.create = ShopApiExplorer.Create
group.apply = ShopApiExplorer.Apply
group.refresh = ShopApiExplorer.Refresh
group.execute = ShopApiExplorer.Execute
end
