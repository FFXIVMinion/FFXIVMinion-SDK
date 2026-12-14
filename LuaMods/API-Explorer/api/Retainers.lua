-- Retainers: the retainer roster and the open venture list. All values are live
-- reads; Run lists a roster, inventory or venture list as a table.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
RetainersApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Retainers", icon = Icons.Users or Icons.User or Icons.Cube,
    source = "FFXIVMinion.d.lua / Retainers",
    summary = "Retainer roster and the open venture list.",
    tabs = {
        { id = "live", label = "Live" },
    },
    members = {},
}

local function add(id, name, signature, summary, parameters, returns)
    local member = {
        tab = "live", id = id, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, liveKey = id,
    }
    group.members[#group.members + 1] = member
    return member
end

-- A getter whose Run lists every entry as a table.
local function listing(member, action, sideEffect)
    member.action = action
    member.sideEffect = sideEffect
end

add("Retainers.Iterate", "Iterate", "for index, retainer in Retainers.Iterate() do ... end",
    "Hired retainers in display order; nothing until the roster arrives.",
    nil, { row("index", "integer", "Roster position, as GetRetainer takes it."), row("retainer", "Api.Retainer", "Retainer handle.") })
listing(add("Retainers.GetRetainer", "GetRetainer", "Retainers.GetRetainer(index: integer): Api.Retainer?",
    "Roster handles; the live value lists name, level and venture per retainer.",
    { row("index", "integer", "Roster position, 1 to Capacity.") }, { row("retainer", "Api.Retainer?", "Nil past the roster.") }),
    "roster", "Lists every roster position with its fields.")
add("Retainers.GetLastSelected", "GetLastSelected", "Retainers.GetLastSelected(): Api.Retainer?",
    "Retainer last selected at a summoning bell.", nil, { row("retainer", "Api.Retainer?", "Reused handle, or nil.") })
add("Retainers.GetSummonedObjectId", "GetSummonedObjectId", "Retainers.GetSummonedObjectId(): integer?",
    "Object ID of the summoned retainer.", nil, { row("objectId", "integer?", "Nil while none is summoned.") })
listing(add("Retainers.GetInventories", "GetInventories", "Retainers.GetInventories(): Api.Retainers.Inventory[]",
    "Each retainer's inventory pages as last summoned, kept across sessions.", nil,
    { row("inventories", "Api.Retainers.Inventory[]", "New list: Id, Time and Items (ItemId, IsHQ, Quantity); empty without a character.") }),
    "inventories", "Lists every recorded item of every retainer.")
listing(add("Agent.RetainerTaskSupply.GetVentures", "GetVentures", "Agent.RetainerTaskSupply.GetVentures(): table?",
    "Rows of the open venture window.", nil, { row("ventures", "table?", "New table, or nil.") }),
    "ventures", "Lists every row of the open venture window.")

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

local function describeRoster()
    local parts = {}
    for index, retainer in Retainers.Iterate() do
        parts[#parts + 1] = tostring(index) .. ": " .. tostring(retainer.Name) .. " lv" .. tostring(retainer.Level) ..
            " venture " .. display(retainer.VentureId)
    end
    return #parts > 0 and table.concat(parts, " | ") or "no retainers"
end

local function describeInventories()
    local parts = {}
    for _, inventory in ipairs(Retainers.GetInventories()) do
        parts[#parts + 1] = inventory.Id .. ": " .. tostring(#inventory.Items) .. " items"
    end
    return #parts > 0 and table.concat(parts, " | ") or "none recorded"
end

local function describeVentures()
    local list = Agent.RetainerTaskSupply.GetVentures()
    if not list then
        return "nil"
    end
    local parts = {}
    for _, venture in ipairs(list.Ventures) do
        parts[#parts + 1] = tostring(venture.Row) .. ": " .. tostring(venture.ItemId) .. " x" .. tostring(venture.Quantity)
    end
    return #parts > 0 and table.concat(parts, " | ") or "empty"
end

function RetainersApiExplorer.Create(app, state)
    state.lastResult = ""
end

function RetainersApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Retainers" then return end
    local countOk, count = app:CheckedCall("Retainers", "Retainers.Iterate", function()
        local hired = 0
        for _ in Retainers.Iterate() do hired = hired + 1 end
        return hired
    end)
    app.live["Retainers.Iterate"] = countOk and (tostring(count) .. " retainers") or "Unavailable"
    local rosterOk, roster = app:CheckedCall("Retainers", "Retainers.GetRetainer", describeRoster)
    app.live["Retainers.GetRetainer"] = rosterOk and roster or "Unavailable"
    local lastOk, last = app:CheckedCall("Retainers", "Retainers.GetLastSelected", Retainers.GetLastSelected)
    app.live["Retainers.GetLastSelected"] = lastOk and (last and tostring(last.Name) or "nil") or "Unavailable"
    local objectOk, objectId = app:CheckedCall("Retainers", "Retainers.GetSummonedObjectId", Retainers.GetSummonedObjectId)
    app.live["Retainers.GetSummonedObjectId"] = objectOk and display(objectId) or "Unavailable"
    local inventoriesOk, inventories = app:CheckedCall("Retainers", "Retainers.GetInventories", describeInventories)
    app.live["Retainers.GetInventories"] = inventoriesOk and inventories or "Unavailable"
    local venturesOk, ventures = app:CheckedCall("Retainers", "Agent.RetainerTaskSupply.GetVentures", describeVentures)
    app.live["Agent.RetainerTaskSupply.GetVentures"] = venturesOk and ventures or "Unavailable"
end

local rosterColumns = { "Index", "Name", "Level", "ClassJobId", "IsAvailable", "ItemCount", "Gil", "Town",
    "MarketItemCount", "VentureId", "VentureComplete", "Id" }

-- The rows of a list built inside one protected call.
local function listResult(app, memberId, columns, empty, fill)
    local result = App.TableResult(columns)
    result.empty = empty
    local ok, failure = app:CheckedCall("Retainers", memberId, fill, result)
    return ok and result or App.FormatResult(failure)
end

function RetainersApiExplorer.Execute(app, state, action)
    if action == "roster" then
        state.lastResult = listResult(app, "Retainers.GetRetainer", rosterColumns,
            "No retainers; the roster arrives at a summoning bell.", function(result)
                for index = 1, Retainers.Capacity do
                    local retainer = Retainers.GetRetainer(index)
                    if retainer and retainer.Id then
                        local row = App.AddRow(result)
                        for column, field in ipairs(rosterColumns) do
                            row[column] = App.Display(retainer[field])
                        end
                    end
                end
            end)
    elseif action == "inventories" then
        state.lastResult = listResult(app, "Retainers.GetInventories", { "Id", "Time", "ItemId", "IsHQ", "Quantity" },
            "No inventory recorded.", function(result)
                for _, inventory in ipairs(Retainers.GetInventories()) do
                    for _, item in ipairs(inventory.Items) do
                        App.AddRow(result, inventory.Id, inventory.Time, itemText(item.ItemId), item.IsHQ, item.Quantity)
                    end
                end
            end)
    elseif action == "ventures" then
        state.lastResult = listResult(app, "Agent.RetainerTaskSupply.GetVentures", { "Row", "ItemId", "Quantity", "Cost" },
            "The venture window is not ready.", function(result)
                local list = Agent.RetainerTaskSupply.GetVentures()
                for _, venture in ipairs(list and list.Ventures or {}) do
                    App.AddRow(result, venture.Row, itemText(venture.ItemId), venture.Quantity, venture.Cost)
                end
                result.note = list and ("LevelIndex " .. display(list.LevelIndex)) or nil
            end)
    end
end

group.create = RetainersApiExplorer.Create
group.refresh = RetainersApiExplorer.Refresh
group.execute = RetainersApiExplorer.Execute
end
