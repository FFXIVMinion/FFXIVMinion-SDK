-- Loot: need/greed slots and roll commands.
-- Live values refresh at the panel rate while the Live section is open;
-- rolls run only on Run.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
LootApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Loot", icon = Icons.Gift or Icons.Star or Icons.Cube,
    source = "FFXIVMinion.d.lua / Loot",
    summary = "Need/greed slots, roll rules and roll commands.",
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

local commandResult = { row("submitted", "boolean", "Request sent."),
    row("status", "string", "Submitted, Rejected, Stale, Unavailable or NativeFault.") }

-- Live ------------------------------------------------------------------------
add("live", "Loot.GetItem", "GetItem", "function",
    "Loot.GetItem(slot: integer): Api.LootItem?",
    "Slot handle; the live value lists ItemId, quantity and roll state per filled slot.",
    { row("slot", "integer", "1 to Loot.SlotCount.") },
    { row("item", "Api.LootItem?", "Nil for an empty slot.") }, "listSlots", "Loot.GetItem").sideEffect = "Lists every filled slot."
local itemProperties = {
    { "ItemId", "integer?", "Item row ID." },
    { "IsHQ", "boolean?", "High quality." },
    { "Quantity", "integer?", "Stack size." },
    { "RollState", "integer?", "Loot.RollState value." },
    { "RollResult", "integer?", "Loot.RollResult value." },
    { "RollValue", "integer?", "Rolled number." },
    { "TimeRemaining", "number?", "Seconds left to roll." },
    { "Mode", "integer?", "Loot.Mode value." },
}
for _, spec in ipairs(itemProperties) do
    add("live", "LootItem." .. spec[1], spec[1], "property",
        "item." .. spec[1] .. ": " .. spec[2], spec[3] .. " (first filled slot)", nil,
        { row("value", spec[2], spec[3]) }, nil, "LootItem." .. spec[1])
end

-- Commands --------------------------------------------------------------------
add("commands", "Loot.CanRoll", "CanRoll", "function",
    "Loot.CanRoll(slot: integer, choice: integer): boolean", "The window's roll rules. API-Lib.",
    { row("slot", "integer", "Slot."), row("choice", "integer", "Loot.RollType value.") },
    { row("allowed", "boolean", "The choice is offered.") }, "CanRoll").role = "functions"
add("commands", "Loot.Roll", "Roll", "function",
    "Loot.Roll(slot: integer, choice: integer): boolean, string", "Roll on a slot; Rejected when the window does not offer the choice. API-Lib.",
    { row("slot", "integer", "Slot."), row("choice", "integer", "Loot.RollType value.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Rejected, Stale (the slot changed), Unavailable or NativeFault.") },
    "Roll").sideEffect = "Rolls on the item."

ApiExplorerRegistry.Register(group)

local choiceNames = { "Need", "Greed", "Pass" }

-- Value names of the Loot enums, for "2 (Greed)" texts.
local function namesOf(enum)
    local names = {}
    for name, value in pairs(enum) do
        names[value] = name
    end
    return names
end
local enumNames = {
    RollState = namesOf(Loot.RollState),
    RollResult = namesOf(Loot.RollResult),
    Mode = namesOf(Loot.Mode),
}

local function named(value, names)
    return names and names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

-- A field of a slot handle as shown: enum values and the item with their names.
local function fieldValue(item, field)
    local value = item[field]
    if field == "ItemId" then
        local name = value and Items.GetItemName(value)
        return name and (tostring(value) .. " (" .. name .. ")") or value
    end
    return named(value, enumNames[field])
end

local function firstItem()
    for slot = 1, Loot.SlotCount do
        local item = Loot.GetItem(slot)
        if item then
            return item
        end
    end
    return nil
end

local function describeSlots()
    local parts = {}
    for slot = 1, Loot.SlotCount do
        local item = Loot.GetItem(slot)
        if item then
            parts[#parts + 1] = tostring(slot) .. ": " .. tostring(item.ItemId) .. (item.IsHQ and " HQ" or "") ..
                " x" .. tostring(item.Quantity) .. " state " .. tostring(item.RollState)
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or nil
end

function LootApiExplorer.Create(app, state)
    state.slot = 1
    state.choice = choiceNames[1]
    state.lastResult = ""
end

function LootApiExplorer.Apply(app, state, pending)
    if pending.slot ~= nil then
        state.slot = math.max(1, math.min(Loot.SlotCount, pending.slot))
    end
    if pending.choice ~= nil and Loot.RollType[pending.choice] then
        state.choice = pending.choice
    end
end

function LootApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Loot" or app.selectedTabId ~= "live" then
        return
    end
    state.sectionStatus = state.sectionStatus or {}
    local ok, slots = app:CheckedCall("Loot", "Loot.GetItem", describeSlots)
    app.live["Loot.GetItem"] = ok and (slots or "no loot") or "Unavailable"
    state.sectionStatus.live = ok and not slots and "no loot" or nil
    local itemOk, item = app:CheckedCall("Loot", "LootItem", firstItem)
    item = itemOk and item or nil
    for _, spec in ipairs(itemProperties) do
        app.live["LootItem." .. spec[1]] = item and App.Display(fieldValue(item, spec[1])) or "nil"
    end
end

local slotColumns = { "slot" }
for index, spec in ipairs(itemProperties) do
    slotColumns[index + 1] = spec[1]
end

function LootApiExplorer.Execute(app, state, action)
    if action == "listSlots" then
        local result = App.TableResult(slotColumns)
        result.empty = "No loot."
        local ok, failure = app:CheckedCall("Loot", "Loot.GetItem", function()
            for slot = 1, Loot.SlotCount do
                local item = Loot.GetItem(slot)
                if item then
                    local row = App.AddRow(result, slot)
                    for index, spec in ipairs(itemProperties) do
                        row[index + 1] = App.Display(fieldValue(item, spec[1]))
                    end
                end
            end
        end)
        state.lastResult = ok and result or App.FormatResult(failure)
        return
    end
    if action ~= "CanRoll" and action ~= "Roll" then
        return
    end
    local choice = Loot.RollType[state.choice]
    local ok, value, status = app:CheckedCall("Loot", "Loot." .. action, Loot[action], state.slot, choice)
    state.lastResult = ok and app:ReturnsResult("Loot", action, value, status) or App.FormatResult(value)
end

local rollInputs = {
    { key = "slot", label = "slot", type = "int", tooltip = "1 to Loot.SlotCount" },
    { key = "choice", label = "choice", type = "choice", options = choiceNames, values = choiceNames,
        tooltip = "Loot.RollType value" },
}
group.inputs = {
    CanRoll = rollInputs,
    Roll = rollInputs,
}

group.create = LootApiExplorer.Create
group.apply = LootApiExplorer.Apply
group.refresh = LootApiExplorer.Refresh
group.execute = LootApiExplorer.Execute
end
