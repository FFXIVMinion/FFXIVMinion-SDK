-- Static Item sheet helpers. The selected ID is shared by every member.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ItemsApiExplorer = {}

local group = {
    id = "Items",
    icon = Icons.Cube,
    source = "FFXIVMinion.d.lua / Items",
    summary = "Shared cached Item names, icons, levels, and categories.",
    members = {},
}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local specs = {
    { "GetItemName", "string?", "Localized item or key item name." },
    { "GetItemDescription", "string?", "Localized item description." },
    { "GetItemIconId", "integer?", "Item or key item icon ID." },
    { "GetItemLevel", "integer?", "Item level." },
    { "GetRequiredLevel", "integer?", "Level required to equip the item." },
    { "GetUseStatus", "integer?", "Status the item applies when used (manuals); nil for other items." },
    { "GetItemUICategoryName", "string?", "Inventory category name." },
    { "GetItemSearchCategoryName", "string?", "Market search category name." },
}
for _, spec in ipairs(specs) do
    local name = spec[1]
    group.members[#group.members + 1] = {
        id = "Items." .. name,
        name = name,
        kind = "function",
        signature = "Items." .. name .. "(itemId: integer): " .. spec[2],
        summary = spec[3],
        parameters = { row("itemId", "integer", (name == "GetItemName" or name == "GetItemIconId") and
            "Base, HQ, collectable or key item (2000000 and up) ID." or "Base, HQ, or collectable Item ID.") },
        returns = { row("value", spec[2], spec[3]) },
        liveKey = "items." .. name,
        staticData = true,
        action = name,
    }
end
group.members[#group.members + 1] = {
    id = "Items.GetItemRow",
    name = "GetItemRow",
    kind = "function",
    signature = "Items.GetItemRow(itemId: integer): Api.GameData.CachedRow?",
    summary = "The cached Item row; HQ and collectable IDs give the base row.",
    parameters = { row("itemId", "integer", "Base, HQ, or collectable Item ID.") },
    returns = { row("row", "Api.GameData.CachedRow?", "Shared read-only row; nil for an unknown ID.") },
    liveKey = "items.GetItemRow",
    staticData = true,
    action = "GetItemRow",
}
group.members[#group.members + 1] = {
    id = "Items.GetWays",
    name = "GetWays",
    kind = "function",
    signature = "Items.GetWays(itemId: integer): Api.Items.Ways",
    summary = "Every static way to the item: recipes, gathering points, vendors, exchange and seal offers, market tradability, observed sources.",
    parameters = { row("itemId", "integer", "Base, HQ, or collectable Item ID.") },
    returns = { row("ways", "Api.Items.Ways", "Shared record: Recipes, Points, Vendors, Exchanges, CompanyOffers, IsMarketable, Observed, PriceMid.") },
    liveKey = "items.GetWays",
    staticData = true,
    action = "GetWays",
}
group.members[#group.members + 1] = {
    id = "Items.GetItemSources",
    name = "GetItemSources",
    kind = "function",
    signature = "Items.GetItemSources(itemId: integer): Api.Items.Source[]?",
    summary = "Observed enemy drops, duty chests, coffers, desynthesis, reduction and FATE rewards.",
    parameters = { row("itemId", "integer", "Base, HQ, or collectable Item ID.") },
    returns = { row("sources", "Api.Items.Source[]?", "Shared read-only list of { Kind, SourceId }; nil without the source table.") },
    staticData = true,
    action = "GetItemSources",
}
group.members[#group.members + 1] = {
    id = "Items.FindItemsFromSource",
    name = "FindItemsFromSource",
    kind = "function",
    signature = "Items.FindItemsFromSource(kind: string, sourceId: integer): integer[]?",
    summary = "The items one source gives, such as what an enemy drops.",
    parameters = { row("kind", "string", "Drop, Instance, Loot, Desynth, Reduction or Fate."),
        row("sourceId", "integer", "Row ID in the sheet the kind names.") },
    returns = { row("itemIds", "integer[]?", "New list of Item IDs; nil without the source table.") },
    staticData = true,
    action = "FindItemsFromSource",
}
group.members[#group.members + 1] = {
    id = "Items.GetCollectableRewards",
    name = "GetCollectableRewards",
    kind = "function",
    signature = "Items.GetCollectableRewards(itemId: integer, collectability?: integer): Api.Items.CollectableReward[]",
    summary = "What collectable turn-in shops pay for an item, and the tier a collectability reaches.",
    parameters = { row("itemId", "integer", "Base or collectable Item ID."),
        row("collectability", "integer?", "Collectability to rate; 0 here leaves it out.") },
    returns = { row("rewards", "Api.Items.CollectableReward[]",
        "Kind, ItemId, Tab (the appraiser's job tab), thresholds, rewards and experience per tier, Tier and Amount; empty when no shop takes the item.") },
    staticData = true,
    action = "GetCollectableRewards",
}
group.members[#group.members + 1] = {
    id = "Items.FindCollectablesByReward",
    name = "FindCollectablesByReward",
    kind = "function",
    signature = "Items.FindCollectablesByReward(rewardItemId: integer): integer[]",
    summary = "The collectables a turn-in shop pays with an item, such as a scrip.",
    parameters = { row("rewardItemId", "integer", "Item row ID of the scrip or reward item, such as 33913 Purple Crafters' Scrip.") },
    returns = { row("itemIds", "integer[]", "New sorted list of base Item IDs; empty when no turn-in pays with it.") },
    staticData = true,
    action = "FindCollectablesByReward",
}
ApiExplorerRegistry.Register(group)

local SOURCE_KINDS = { "Drop", "Instance", "Loot", "Desynth", "Reduction", "Fate" }

local function display(value)
    if value == nil then
        return "nil"
    end
    return tostring(value)
end

-- "5111 (Iron Ore)", or the bare ID when the item has no name.
local function itemText(itemId)
    local name = itemId and Items.GetItemName(itemId)
    return name and (tostring(itemId) .. " (" .. name .. ")") or itemId
end

-- One row per Item ID of a list.
local function idListResult(ids, empty)
    local result = App.TableResult({ "index", "itemId" })
    result.empty = empty
    for index, id in ipairs(ids) do
        App.AddRow(result, index, itemText(id))
    end
    return result
end

function ItemsApiExplorer.Create(app, state)
    state.itemId = 0
    state.itemNote = ""
    state.collectability = 0
    state.sourceKind = SOURCE_KINDS[1]
    state.sourceId = 0
    state.rewardItemId = 33913
    state.lastResult = ""
    state.nextRefreshAt = 0
    state.iconId = 0
    state.iconTexture = nil
    state.nextIconRetryAt = 0
end

function ItemsApiExplorer.Apply(app, state, pending)
    if pending.itemId ~= nil then
        state.itemId = math.max(0, math.min(1999999, pending.itemId))
        state.nextRefreshAt = 0
    end
    if pending.sourceKind ~= nil then
        for _, kind in ipairs(SOURCE_KINDS) do
            if kind == pending.sourceKind then
                state.sourceKind = kind
            end
        end
    end
    if pending.sourceId ~= nil then
        state.sourceId = math.max(0, math.min(4294967295, pending.sourceId))
    end
    if pending.rewardItemId ~= nil then
        state.rewardItemId = math.max(0, math.min(1999999, pending.rewardItemId))
    end
    if pending.collectability ~= nil then
        state.collectability = math.max(0, math.min(10000, pending.collectability))
    end
end

function ItemsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Items" then
        return
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then
        return
    end
    state.nextRefreshAt = now + 500
    if not GameData.IsInitialized() or state.itemId == 0 then
        for _, spec in ipairs(specs) do
            app.live["items." .. spec[1]] = "Waiting"
        end
        app.live["items.GetItemRow"] = "Waiting"
        app.live["items.GetWays"] = "Waiting"
        state.itemNote = state.itemId == 0 and "Enter an Item ID." or "Game data is loading."
        state.iconTexture = nil
        return
    end
    local rowOk, itemRow = app:CheckedCall("Items", "Items.GetItemRow", Items.GetItemRow, state.itemId)
    app.live["items.GetItemRow"] = rowOk and (itemRow and ("Row " .. tostring(itemRow.RowId)) or "nil") or "Unavailable"
    state.itemNote = rowOk and itemRow and tostring(itemRow.Name) or "No Item row with this ID."
    for _, spec in ipairs(specs) do
        local name = spec[1]
        local ok, value = app:CheckedCall("Items", "Items." .. name, Items[name], state.itemId)
        app.live["items." .. name] = ok and display(value) or "Unavailable"
        if name == "GetItemIconId" then
            local iconId = ok and type(value) == "number" and value or 0
            if iconId ~= state.iconId then
                state.iconId = iconId
                state.iconTexture = nil
                state.nextIconRetryAt = 0
            end
        end
    end
    local waysOk, ways = app:CheckedCall("Items", "Items.GetWays", Items.GetWays, state.itemId)
    app.live["items.GetWays"] = waysOk and string.format("%d recipes, %d points, %d vendors, %d exchanges",
        #ways.Recipes, #ways.Points, #ways.Vendors, #ways.Exchanges) or "Unavailable"
    if state.iconId > 0 and not state.iconTexture and now >= state.nextIconRetryAt then
        local ok, texture = app:CheckedCall("Items", "Items.GetItemIconId",
            GUI.GetIconTexture, state.iconId, false)
        if ok then
            state.iconTexture = texture
        end
        state.nextIconRetryAt = now + 5000
    end
end

local function waysResult(ways)
    local result = App.TableResult({ "Field", "Value" })
    App.AddRow(result, "ItemId", itemText(ways.ItemId))
    App.AddRow(result, "Name", ways.Name)
    App.AddRow(result, "PriceMid", ways.PriceMid)
    App.AddRow(result, "IsMarketable", ways.IsMarketable)
    for _, field in ipairs({ "Recipes", "Points", "Vendors", "Exchanges", "CompanyOffers", "Observed" }) do
        App.AddRow(result, field, tostring(#ways[field]) .. " entries")
    end
    return result
end

local function rowResult(itemRow)
    local fields = App.CopyReadOnlyView(itemRow)
    if type(fields) ~= "table" then
        return nil
    end
    local names = {}
    for name in pairs(fields) do
        names[#names + 1] = name
    end
    table.sort(names, function(left, right) return tostring(left) < tostring(right) end)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        local value = fields[name]
        App.AddRow(result, name, type(value) == "table" and (tostring(#value) .. " entries") or value)
    end
    return result
end

local rewardColumns = { "ShopId", "ShopName", "Kind", "ItemId", "SpecialId", "Tab", "LevelMin", "LevelMax",
    "LowCollectability", "MidCollectability", "HighCollectability", "LowReward", "MidReward", "HighReward",
    "LowExp", "MidExp", "HighExp", "Tier", "Amount" }

local function rewardsResult(rewards)
    local result = App.TableResult(rewardColumns)
    result.empty = "No turn-in shop takes the item."
    for _, reward in ipairs(rewards) do
        local row = App.AddRow(result)
        for index, field in ipairs(rewardColumns) do
            local value = reward[field]
            row[index] = App.Display(field == "ItemId" and itemText(value) or value)
        end
    end
    return result
end

function ItemsApiExplorer.Execute(app, state, action)
    local method = Items[action]
    if not method then
        return
    end
    local ok, value
    if action == "FindItemsFromSource" then
        ok, value = app:CheckedCall("Items", "Items.FindItemsFromSource", method, state.sourceKind, state.sourceId)
    elseif action == "FindCollectablesByReward" then
        ok, value = app:CheckedCall("Items", "Items.FindCollectablesByReward", method, state.rewardItemId)
    elseif action == "GetCollectableRewards" then
        local collectability = state.collectability > 0 and state.collectability or nil
        ok, value = app:CheckedCall("Items", "Items.GetCollectableRewards", method, state.itemId, collectability)
    else
        ok, value = app:CheckedCall("Items", "Items." .. action, method, state.itemId)
    end
    if not ok then
        state.lastResult = App.FormatResult(value)
        return
    end
    local result
    if value == nil then
        result = app:ReturnsResult("Items", action, nil)
    elseif action == "GetWays" then
        result = waysResult(value)
    elseif action == "GetItemRow" then
        result = rowResult(value)
    elseif action == "GetCollectableRewards" then
        result = rewardsResult(value)
    elseif action == "GetItemSources" then
        result = App.TableResult({ "index", "Kind", "SourceId" })
        result.empty = "No source is known."
        for index, source in ipairs(value) do
            App.AddRow(result, index, source.Kind, source.SourceId)
        end
    elseif action == "FindItemsFromSource" then
        result = idListResult(value, "The source gives no item.")
    elseif action == "FindCollectablesByReward" then
        result = idListResult(value, "No turn-in pays with this item.")
    end
    state.lastResult = result or app:ReturnsResult("Items", action, value)
end

-- The item icon: an image cannot be an input row.
function ItemsApiExplorer.DrawTabPanel(app, state)
    if not state.iconTexture then
        return
    end
    GUI.Image(state.iconTexture, 36, 36)
    if GUI.IsItemHovered() then
        GUI.SetTooltip("Icon " .. tostring(state.iconId))
    end
    GUI.Separator()
end

-- The item every itemId row describes, and the inputs of the other calls.
group.subjects = {
    ["*"] = { { key = "itemId", label = "itemId", type = "int", tooltip = "Base, HQ, or collectable Item ID" } },
}
group.subjectNote = "itemNote"
group.inputs = {
    FindItemsFromSource = {
        { key = "sourceKind", label = "kind", type = "choice", options = SOURCE_KINDS, values = SOURCE_KINDS },
        { key = "sourceId", label = "sourceId", type = "int", tooltip = "Row ID in the sheet the kind names" },
    },
    FindCollectablesByReward = { { key = "rewardItemId", label = "rewardItemId", type = "int", tooltip = "Such as 33913 Purple Crafters' Scrip" } },
    GetCollectableRewards = { { key = "collectability", label = "collectability", type = "int", tooltip = "0 leaves it out" } },
}

group.create = ItemsApiExplorer.Create
group.apply = ItemsApiExplorer.Apply
group.refresh = ItemsApiExplorer.Refresh
group.execute = ItemsApiExplorer.Execute
group.drawTabPanel = ItemsApiExplorer.DrawTabPanel
end
