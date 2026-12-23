-- Game settings.

-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local configTypeMembers = {}
for _, item in ipairs({
    { "Unused", "No value.", 0 },
    { "Category", "A group heading, not a numeric value.", 1 },
    { "UInt", "Unsigned whole number.", 2 },
    { "Float", "Floating-point number.", 3 },
    { "String", "Text value.", 4 },
}) do
    local name, summary, expected = item[1], item[2], item[3]
    local value = ConfigType[name]
    assert(value == expected, "ConfigType." .. name .. " does not match the reviewed native enum")
    configTypeMembers[#configTypeMembers + 1] = {
        id = "ConfigType." .. name, name = name, kind = "integer constant",
        signature = "ConfigType." .. name .. ": integer",
        summary = summary,
        displayValue = tostring(value),
    }
end

local group = {
    id = "System",
    icon = Icons.Gear or Icons.Cog or Icons.Info,
    source = "FFXIVMinion.d.lua / System",
    summary = "Read and change game settings.",
    members = {
        {
            id = "ConfigEntry", name = "ConfigEntry", kind = "handle",
            signature = "Api.ConfigEntry",
            summary = "A game setting.",
            children = {
                {
                    id = "ConfigEntry.Index", name = "Index", kind = "integer property",
                    signature = "entry.Index: integer",
                    summary = "Setting position, starting at 1, as used by Get, Set and Iterate.",
                },
                {
                    id = "ConfigEntry.Name", name = "Name", kind = "string property",
                    signature = "entry.Name: string?",
                    summary = "Name used to find this setting; nil when the entry is gone.",
                },
                {
                    id = "ConfigEntry.Type", name = "Type", kind = "integer property",
                    signature = "entry.Type: integer?",
                    summary = "One of the ConfigType values; nil when the entry is gone.",
                },
                {
                    id = "ConfigEntry.GetLimits", name = "GetLimits", kind = "function", action = "entryLimits",
                    signature = "entry:GetLimits(): number?, number?, number?",
                    summary = "Get a setting's default and range.",
                    returns = {
                        { name = "default", type = "number?", description = "Default or nil." },
                        { name = "minimum", type = "number?", description = "Minimum or nil." },
                        { name = "maximum", type = "number?", description = "Maximum or nil." },
                    },
                },
            },
        },
        {
            id = "ConfigType", name = "ConfigType", kind = "table",
            signature = "ConfigType: Api.ConfigType",
            summary = "Setting types.",
            children = configTypeMembers,
        },
        {
            id = "System.Config", name = "Config", kind = "read-only table",
            signature = "System.Config: Api.System.Config",
            summary = "Read or change a setting by name or position.",
            children = {
                {
                    id = "System.Config.Get", name = "Get", kind = "function", action = "get",
                    signature = "System.Config.Get(key: string|integer): number|string|nil",
                    summary = "Read a setting.",
                    parameters = { { name = "key", type = "string|integer", description = "Name, or position starting at 1." } },
                    returns = { { name = "value", type = "number|string|nil", description = "Value or nil." } },
                },
                {
                    id = "System.Config.GetEntry", name = "GetEntry", kind = "function", action = "getEntry",
                    signature = "System.Config.GetEntry(key: string|integer): Api.ConfigEntry?",
                    summary = "Get a setting entry.",
                    parameters = { { name = "key", type = "string|integer", description = "Name, or position starting at 1." } },
                    returns = { { name = "entry", type = "Api.ConfigEntry?", description = "Entry or nil." } },
                },
                {
                    id = "System.Config.Iterate", name = "Iterate", kind = "function", action = "iterate", liveKey = "systemEntryCount",
                    sideEffect = "Lists every setting with its value.",
                    signature = "for index, entry in System.Config.Iterate() do ... end",
                    summary = "Loop through settings.", returnsLabel = "Yields",
                    returns = {
                        { name = "index", type = "integer", description = "Setting position, starting at 1." },
                        { name = "entry", type = "Api.ConfigEntry", description = "Setting." },
                    },
                },
                {
                    id = "System.Config.Set", name = "Set", kind = "function", action = "set", command = true,
                    signature = "System.Config.Set(key: string|integer, value: number|boolean): boolean, string",
                    summary = "Change a setting through the game's own setter, which checks its limits and notifies the game. Not available to community addons.",
                    parameters = {
                        { name = "key", type = "string|integer", description = "Name, or position starting at 1." },
                        { name = "value", type = "number|boolean", description = "Number; true and false become 1 and 0." },
                    },
                    returns = {
                        { name = "submitted", type = "boolean", description = "True if set." },
                        { name = "status", type = "string", description = "Submitted, Rejected (outside the limits or not a number setting), Unavailable or NativeFault." },
                    },
                    failure = "Raises for a value that is not a number or boolean.",
                },
            },
        },
    },
}
ApiExplorerRegistry.Register(group)

local SystemApiExplorer = {}

local typeNames = {}
for name, value in pairs(ConfigType) do
    typeNames[value] = name
end

local function named(value, names)
    return names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

-- A whole number is a position, any other text a setting name.
local function selectedKey(state)
    local value = tonumber(state.keyText)
    if value then
        if value >= 1 and value <= 4096 and value % 1 == 0 then
            return value
        end
        return nil
    end
    return state.keyText ~= "" and state.keyText or nil
end

local function selectedValue(text, entry)
    if entry.Type == ConfigType.UInt then
        if text == "true" then return true end
        if text == "false" then return false end
        local value = tonumber(text)
        if value and value >= 0 and value <= 4294967295 and value % 1 == 0 then return value end
    elseif entry.Type == ConfigType.Float then
        local value = tonumber(text)
        if value and value == value and value > -math.huge and value < math.huge then return value end
    end
    return nil
end

function SystemApiExplorer.Create(app, state)
    state.keyText = ""
    state.valueText = ""
    state.lastResult = ""
end

function SystemApiExplorer.Apply(app, state, pending)
    if pending.keyText ~= nil then state.keyText = pending.keyText end
    if pending.valueText ~= nil then state.valueText = pending.valueText end
end

function SystemApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "System" then
        return
    end
    local ok, count = app:CheckedCall("System", "System.Config.Iterate", function()
        local entries = 0
        for _ in System.Config.Iterate() do entries = entries + 1 end
        return entries
    end)
    app.live.systemEntryCount = ok and (tostring(count) .. " settings") or "Unavailable"
end

function SystemApiExplorer.Execute(app, state, action)
    if action == "iterate" then
        local result = App.TableResult({ "Index", "Name", "Type", "value" })
        result.empty = "No entries available."
        local ok, failure = app:CheckedCall("System", "System.Config.Iterate", function()
            for _, entry in System.Config.Iterate() do
                App.AddRow(result, entry.Index, entry.Name, named(entry.Type, typeNames), System.Config.Get(entry.Index))
            end
        end)
        state.lastResult = ok and result or App.FormatResult(failure)
        return
    end

    local key = selectedKey(state)
    if key == nil then
        state.lastResult = "Enter a setting name or a position from 1 to 4096."
        return
    end

    if action == "get" then
        local ok, value = app:CheckedCall("System", "System.Config.Get", System.Config.Get, key)
        state.lastResult = ok and app:ReturnsResult("System", action, value) or App.FormatResult(value)
        return
    end

    local ok, entry = app:CheckedCall("System", "System.Config.GetEntry", System.Config.GetEntry, key)
    if not ok then
        state.lastResult = App.FormatResult(entry)
        return
    end
    if not entry then
        state.lastResult = action == "getEntry" and app:ReturnsResult("System", action, nil) or "No entry for this key."
        return
    end

    if action == "getEntry" then
        local result = App.TableResult({ "Field", "Value" })
        local readOk, failure = app:CheckedCall("System", "System.Config.GetEntry", function()
            App.AddRow(result, "entry.Index", entry.Index)
            App.AddRow(result, "entry.Name", entry.Name)
            App.AddRow(result, "entry.Type", named(entry.Type, typeNames))
            App.AddRow(result, "System.Config.Get(entry.Index)", System.Config.Get(entry.Index))
        end)
        state.lastResult = readOk and result or App.FormatResult(failure)
    elseif action == "entryLimits" then
        local readOk, default, minimum, maximum = app:CheckedCall("System", "ConfigEntry.GetLimits", entry.GetLimits, entry)
        state.lastResult = readOk and app:ReturnsResult("System", action, default, minimum, maximum) or App.FormatResult(default)
    elseif action == "set" then
        local value = selectedValue(state.valueText, entry)
        if value == nil then
            state.lastResult = "Enter a number, or true or false for a whole-number setting."
            return
        end
        local setOk, submitted, status = app:CheckedCall("System", "System.Config.Set", System.Config.Set, key, value)
        state.lastResult = setOk and app:ReturnsResult("System", action, submitted, status) or App.FormatResult(submitted)
    end
end

local keyInput = { key = "keyText", label = "key", type = "text", hint = "Name or position",
    tooltip = "A setting name, or a whole number for its position starting at 1" }
group.inputs = {
    get = { keyInput },
    getEntry = { keyInput },
    entryLimits = { keyInput },
    set = { keyInput, { key = "valueText", label = "value", type = "text", hint = "Number, true or false" } },
}

group.create = SystemApiExplorer.Create
group.apply = SystemApiExplorer.Apply
group.refresh = SystemApiExplorer.Refresh
group.execute = SystemApiExplorer.Execute
end
