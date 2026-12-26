-- Hotbars and Macros: what the character's hotbar slots and macros hold, and their changes.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
HotbarsApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Hotbars", icon = Icons.Table or Icons.Cube,
    source = "FFXIVMinion.d.lua / Hotbars, Macros",
    summary = "Hotbar slots and macros of the character.",
    tabs = {
        { id = "hotbars", label = "Hotbars" },
        { id = "macros", label = "Macros" },
    },
    members = {},
}

local submitted = row("submitted", "boolean", "The game took the change.")
local slotStatus = row("status", "string", "Submitted, Unavailable or NativeFault.")
local slotInputs = { row("hotbar", "integer", "1 to 10 the hotbars, 11 to 18 the cross hotbars."), row("slot", "integer", "1 to 16; a normal hotbar shows 12.") }
local macroInputs = { row("number", "integer", "0 to 99, as the macro window counts."), row("shared", "boolean?", "A macro of the Shared tab. Default: false.") }

local function add(tab, name, arguments, returnType, summary, parameters, returns, sideEffect)
    group.members[#group.members + 1] = {
        tab = tab, id = name, name = name:match("%.(.+)$"), kind = "function", signature = name .. "(" .. arguments .. "): " .. returnType, summary = summary,
        parameters = parameters, returns = returns, sideEffect = sideEffect, command = sideEffect and true or nil, action = name,
    }
end

add("hotbars", "Hotbars.Get", "hotbar: integer", "table<integer, Api.HotbarSlot>?", "The filled slots of a hotbar.", { slotInputs[1] },
    { row("slots", "table<integer, Api.HotbarSlot>?", "[slot] = { Type, Id }; nil until the game loaded the hotbars.") })
add("hotbars", "Hotbars.GetSlot", "hotbar: integer, slot: integer", "integer?, integer?", "What one slot holds, without a table.", slotInputs,
    { row("type", "integer?", "HotbarSlotType; Empty for an empty slot."), row("id", "integer?", "Row ID or index of that type.") })
add("hotbars", "Hotbars.Set", "hotbar: integer, slot: integer, type: integer, id: integer", "boolean, string", "Fill a slot and save it.",
    { slotInputs[1], slotInputs[2], row("type", "integer", "HotbarSlotType."), row("id", "integer", "Row ID or index of that type.") }, { submitted, slotStatus }, "Changes the hotbar.")
add("hotbars", "Hotbars.Clear", "hotbar: integer, slot: integer", "boolean, string", "Empty a slot and save it.", slotInputs, { submitted, slotStatus }, "Changes the hotbar.")
add("hotbars", "Hotbars.Use", "hotbar: integer, slot: integer", "boolean, string", "Use a slot as its key would.", slotInputs,
    { row("submitted", "boolean", "The game took the key press; the action itself may still be refused."), slotStatus }, "Does what the slot holds.")

add("macros", "Macros.Get", "number: integer, shared?: boolean", "Api.Macro?", "One macro.", macroInputs, { row("macro", "Api.Macro?", "Name, IconId and Lines; nil for an empty place.") })
add("macros", "Macros.Set", "number: integer, macro: Api.Macro, shared?: boolean", "boolean, string", "Write a macro and save it. This page writes one line.",
    { macroInputs[1], row("macro", "Api.Macro", "Name of 1 to 20 characters, up to Macros.LineCount Lines of 180 characters, optional IconId."), macroInputs[2] },
    { submitted, slotStatus }, "Replaces the macro at that number.")
add("macros", "Macros.Clear", "number: integer, shared?: boolean", "boolean, string", "Delete a macro.", macroInputs, { submitted, slotStatus }, "Deletes the macro at that number.")
add("macros", "Macros.Run", "number: integer, shared?: boolean", "boolean, string", "Run a macro, in place of a running one.", macroInputs,
    { submitted, row("status", "string", "Submitted, Unavailable (empty, or a running macro is locked) or NativeFault.") }, "Runs the macro's commands.")
add("macros", "Macros.Stop", "", "boolean, string", "Stop the running macro.", nil, { submitted, row("status", "string", "Submitted, Unavailable without a running macro, or NativeFault.") },
    "Stops the macro.")
add("macros", "Macros.IsRunning", "", "boolean", "Whether a macro runs.", nil, { row("running", "boolean", "") })

ApiExplorerRegistry.Register(group)

local typeNames, typeValues = {}, {}
for value, name in pairs(HotbarSlotTypeNames) do
    if value ~= HotbarSlotType.Empty then
        typeValues[#typeValues + 1] = value
    end
end
table.sort(typeValues)
for index, value in ipairs(typeValues) do
    typeNames[index] = HotbarSlotTypeNames[value]
end

function HotbarsApiExplorer.Create(app, state)
    state.hotbar = 1
    state.slot = 1
    state.type = HotbarSlotType.Action
    state.id = 0
    state.number = 99
    state.shared = false
    state.macroName = "Test"
    state.macroLine = "/echo Hello"
    state.lastResult = ""
end

local limits = { hotbar = { 1, 18 }, slot = { 1, 16 }, id = { 0, 0xFFFFFFFF }, number = { 0, 99 } }

function HotbarsApiExplorer.Apply(app, state, pending)
    for key, limit in pairs(limits) do
        if pending[key] ~= nil then
            state[key] = math.max(limit[1], math.min(limit[2], pending[key]))
        end
    end
    for _, key in ipairs({ "type", "shared", "macroName", "macroLine" }) do
        if pending[key] ~= nil then
            state[key] = pending[key]
        end
    end
end

local arguments = {
    ["Hotbars.Get"] = function(state) return state.hotbar end,
    ["Hotbars.GetSlot"] = function(state) return state.hotbar, state.slot end,
    ["Hotbars.Set"] = function(state) return state.hotbar, state.slot, state.type, state.id end,
    ["Hotbars.Clear"] = function(state) return state.hotbar, state.slot end,
    ["Hotbars.Use"] = function(state) return state.hotbar, state.slot end,
    ["Macros.Get"] = function(state) return state.number, state.shared end,
    ["Macros.Set"] = function(state) return state.number, { Name = state.macroName, Lines = { state.macroLine } }, state.shared end,
    ["Macros.Clear"] = function(state) return state.number, state.shared end,
    ["Macros.Run"] = function(state) return state.number, state.shared end,
    ["Macros.Stop"] = function() end,
    ["Macros.IsRunning"] = function() end,
}

local function hotbarResult(slots)
    local result = App.TableResult({ "Slot", "Type", "Id" })
    result.empty = "Empty hotbar."
    for slot = 1, Hotbars.SlotCount do
        if slots[slot] then
            App.AddRow(result, slot, HotbarSlotTypeNames[slots[slot].Type] or slots[slot].Type, slots[slot].Id)
        end
    end
    return result
end

local function macroResult(macro)
    local result = App.TableResult({ "Field", "Value" })
    App.AddRow(result, "Name", macro.Name)
    App.AddRow(result, "IconId", macro.IconId)
    for index, line in ipairs(macro.Lines) do
        App.AddRow(result, "Line " .. index, line)
    end
    return result
end

local results = { ["Hotbars.Get"] = hotbarResult, ["Macros.Get"] = macroResult }
local tables = { Hotbars = Hotbars, Macros = Macros }

function HotbarsApiExplorer.Execute(app, state, action)
    if not arguments[action] then
        return
    end
    local owner, name = action:match("^(%a+)%.(%a+)$")
    local ok, value, status = app:CheckedCall("Hotbars", action, tables[owner][name], arguments[action](state))
    if not ok then
        state.lastResult = App.FormatResult(value)
    elseif results[action] and value then
        state.lastResult = results[action](value)
    else
        state.lastResult = app:ReturnsResult("Hotbars", action, value, status)
    end
end

local inputs = {
    hotbar = { key = "hotbar", label = "hotbar", type = "int", tooltip = "1 to 18" },
    slot = { key = "slot", label = "slot", type = "int", tooltip = "1 to 16" },
    type = { key = "type", label = "type", type = "choice", options = typeNames, values = typeValues },
    id = { key = "id", label = "id", type = "int", tooltip = "Row ID or index of the type" },
    number = { key = "number", label = "number", type = "int", tooltip = "0 to 99" },
    shared = { key = "shared", label = "shared", type = "bool" },
    name = { key = "macroName", label = "Name", type = "text" },
    line = { key = "macroLine", label = "Lines[1]", type = "text" },
}
local slotFields, macroFields = { inputs.hotbar, inputs.slot }, { inputs.number, inputs.shared }
group.inputs = {
    ["Hotbars.Get"] = { inputs.hotbar },
    ["Hotbars.GetSlot"] = slotFields,
    ["Hotbars.Set"] = { inputs.hotbar, inputs.slot, inputs.type, inputs.id },
    ["Hotbars.Clear"] = slotFields,
    ["Hotbars.Use"] = slotFields,
    ["Macros.Get"] = macroFields,
    ["Macros.Set"] = { inputs.number, inputs.shared, inputs.name, inputs.line },
    ["Macros.Clear"] = macroFields,
    ["Macros.Run"] = macroFields,
}

group.create = HotbarsApiExplorer.Create
group.apply = HotbarsApiExplorer.Apply
group.execute = HotbarsApiExplorer.Execute
end
