-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GameDataApiExplorer = {}

local gameDataGroup = {
    id = "GameData",
    icon = Icons.Code,
    source = "FFXIVDataManager / Data.bin",
    summary = "Read game data sheets. Unknown sheets and bad IDs raise errors.",
    members = {
        {
            id = "GameData.IsInitialized",
            name = "IsInitialized",
            kind = "function",
            signature = "GameData.IsInitialized(): boolean",
            summary = "True if game data is ready.",
            returns = {
                { name = "available", type = "boolean", description = "True if ready." },
            },
            liveKey = "gameDataAvailability",
        },
        {
            id = "GameData.GetContext",
            name = "GetContext",
            kind = "function",
            signature = "GameData.GetContext(): Api.GameData.Context",
            summary = "Get game data details.",
            returns = {
                { name = "context", type = "Api.GameData.Context", description = "Data source and status." },
            },
            action = "context",
        },
        {
            id = "GameData.Describe",
            name = "Describe",
            kind = "function",
            signature = "GameData.Describe(sheet: string): Api.GameData.Sheet",
            summary = "Get a sheet's fields and indexes.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name, for example Item." },
            },
            returns = {
                { name = "description", type = "Api.GameData.Sheet", description = "Sheet details." },
            },
            action = "describe",
        },
        {
            id = "GameData.GetRow",
            name = "GetRow",
            kind = "function",
            signature = "GameData.GetRow(sheet: string, rowId: integer, subrowId?: integer): Api.GameData.Row|nil",
            summary = "Get one sheet row.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "rowId", type = "integer", description = "Row ID." },
                { name = "subrowId", type = "integer?", description = "Subrow ID; defaults to 0." },
            },
            returns = {
                { name = "row", type = "Api.GameData.Row|nil", description = "Row or nil." },
            },
            action = "row",
        },
        {
            id = "GameData.GetCachedRow",
            name = "GetCachedRow",
            kind = "function",
            signature = "GameData.GetCachedRow(sheet: string, rowId: integer): Api.GameData.CachedRow?",
            summary = "One sheet row, read once and kept for every addon. Read-only. API-Lib.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "rowId", type = "integer", description = "Row ID." },
            },
            returns = {
                { name = "row", type = "Api.GameData.CachedRow?", description = "Read-only row or nil." },
            },
            action = "staticRow",
        },
        {
            id = "GameData.GetBatch",
            name = "GetBatch",
            kind = "function",
            signature = "GameData.GetBatch(sheet: string, rowIds: integer[], fields?: string[]): (Api.GameData.Row|false)[]",
            summary = "Get several rows. Missing rows are false. Name the fields to read only those.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "rowIds", type = "integer[]", description = "Up to 4096 row IDs." },
                { name = "fields", type = "string[]?", description = "Field names to copy, plus RowId and SubrowId; defaults to all." },
            },
            returns = {
                { name = "rows", type = "(Api.GameData.Row|false)[]", description = "One result per ID; false if missing." },
            },
            action = "batch",
            sideEffect = "Lists the rows of the IDs below.",
        },
        {
            id = "GameData.GetPage",
            name = "GetPage",
            kind = "function",
            signature = "GameData.GetPage(sheet: string, offset: integer, limit?: integer, fields?: string[]): Api.GameData.Row[]",
            summary = "Get a page of rows. Name the fields to read only those.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "offset", type = "integer", description = "Start row; 0 is the first." },
                { name = "limit", type = "integer?", description = "Rows to read; defaults to 256." },
                { name = "fields", type = "string[]?", description = "Field names to copy, plus RowId and SubrowId; defaults to all." },
            },
            returns = {
                { name = "rows", type = "Api.GameData.Row[]", description = "Rows in sheet order." },
            },
            action = "page",
            sideEffect = "Lists a page of rows of the sheet.",
        },
        {
            id = "GameData.GetSubrows",
            name = "GetSubrows",
            kind = "function",
            signature = "GameData.GetSubrows(sheet: string, rowId: integer, offset?: integer, limit?: integer): Api.GameData.Row[]",
            summary = "Get a row's subrows.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "rowId", type = "integer", description = "Row ID." },
                { name = "offset", type = "integer?", description = "Start subrow; defaults to 0." },
                { name = "limit", type = "integer?", description = "Subrows to read; defaults to 256." },
            },
            returns = {
                { name = "rows", type = "Api.GameData.Row[]", description = "Subrows." },
            },
            action = "subrows",
            sideEffect = "Lists the subrows of the row.",
        },
        {
            id = "GameData.FindRows",
            name = "FindRows",
            kind = "function",
            signature = "GameData.FindRows(sheet: string, index: string, key: string, offset?: integer, limit?: integer): Api.GameData.Row[]",
            summary = "Find rows by index and key.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "index", type = "string", description = "Index name from Describe(sheet).Indexes." },
                { name = "key", type = "string", description = "Decimal row key." },
                { name = "offset", type = "integer?", description = "Start match; defaults to 0." },
                { name = "limit", type = "integer?", description = "Rows to return." },
            },
            returns = {
                { name = "rows", type = "Api.GameData.Row[]", description = "Matching rows." },
            },
            action = "findRows",
            sideEffect = "Lists the matching rows.",
        },
        {
            id = "GameData.SearchText",
            name = "SearchText",
            kind = "function",
            signature = "GameData.SearchText(sheet: string, field: string, text: string, offset?: integer, limit?: integer): Api.GameData.Row[]",
            summary = "Find rows whose text field contains a text, such as items by name. ASCII letters match either case.",
            action = "search",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "field", type = "string", description = "A text field, such as Name." },
                { name = "text", type = "string", description = "Text to find; not empty." },
                { name = "offset", type = "integer?", description = "Matches to skip; defaults to 0." },
                { name = "limit", type = "integer?", description = "Rows to return, 1 to 4096; defaults to 50." },
            },
            returns = {
                { name = "rows", type = "Api.GameData.Row[]", description = "Matching rows in sheet order." },
            },
            sideEffect = "Lists the matching rows.",
        },
        {
            id = "GameData.GetRawString",
            name = "GetRawString",
            kind = "function",
            signature = "GameData.GetRawString(sheet: string, rowId: integer, field: string, subrowId?: integer): string|nil",
            summary = "Get the raw text of a field.",
            parameters = {
                { name = "sheet", type = "string", description = "Sheet name." },
                { name = "rowId", type = "integer", description = "Row ID." },
                { name = "field", type = "string", description = "Field name." },
                { name = "subrowId", type = "integer?", description = "Subrow ID; defaults to 0." },
            },
            returns = {
                { name = "bytes", type = "string|nil", description = "Raw string or nil." },
            },
            action = "rawString",
        },
    },
}

ApiExplorerRegistry.Register(gameDataGroup)

---Seeds the group's own state with the reviewed starting point.
function GameDataApiExplorer.Create(app, state)
    state.sheet = "Item"
    state.rowId = 1
    state.subrowId = 0
    state.field = "Name"
    state.text = "Potion"
    state.offset = 0
    state.limit = 20
    state.rowIdsText = "1, 2, 3"
    state.fieldsText = ""
    state.indexName = ""
    state.key = ""
    state.sheetNote = ""
    state.describedSheet = nil
    state.fieldNames = {}
end

---Applies values queued by the panel, including the documented ID ranges.
function GameDataApiExplorer.Apply(app, state, pending)
    if type(pending.sheet) == "string" then
        state.sheet = pending.sheet
    end
    if pending.rowId ~= nil then
        state.rowId = math.max(0, math.min(4294967295, pending.rowId))
    end
    if pending.subrowId ~= nil then
        state.subrowId = math.max(0, math.min(65535, pending.subrowId))
    end
    if pending.offset ~= nil then
        state.offset = math.max(0, pending.offset)
    end
    if pending.limit ~= nil then
        state.limit = math.max(1, math.min(4096, pending.limit))
    end
    for _, key in ipairs({ "field", "text", "rowIdsText", "fieldsText", "indexName", "key" }) do
        if type(pending[key]) == "string" then
            state[key] = pending[key]
        end
    end
end

-- The chosen sheet's field names and one line about it, read once per sheet.
-- A name being typed is no API error: the note shows why it is unknown.
local function describeSheet(app, state)
    state.describedSheet = state.sheet
    state.fieldNames = {}
    local ok, description = pcall(GameData.Describe, state.sheet)
    if not ok or type(description) ~= "table" then
        state.sheetNote = tostring(description)
        return
    end
    for _, field in ipairs(description.Fields) do
        if field.Named then
            state.fieldNames[#state.fieldNames + 1] = field.Name
        end
    end
    state.sheetNote = string.format("%s rows, IDs %s to %s, %d fields", tostring(description.RowCount),
        App.Display(description.MinRowId), App.Display(description.MaxRowId), #description.Fields) ..
        (#description.Indexes > 0 and (", indexes " .. table.concat(description.Indexes, ", ")) or "")
end

function GameDataApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "GameData" then
        return
    end
    local gameData = GameData
    if gameData == nil then
        app.live.gameDataAvailability = "Unavailable"
        return
    end

    local ok, available = app:CheckedCall("GameData", "GameData.IsInitialized", gameData.IsInitialized)
    -- IsInitialized returns a boolean, so the value column shows true or false.
    -- Only a failed read is reported as Unavailable.
    app.live.gameDataAvailability = ok and App.Display(available) or "Unavailable"
    if ok and available and state.describedSheet ~= state.sheet then
        describeSheet(app, state)
    end
end

-- Comma-separated words or numbers of a text input.
local function split(text, pattern)
    local values = {}
    for value in string.gmatch(text or "", pattern) do
        values[#values + 1] = value
    end
    return values
end

-- The field names a row result shows: the requested ones, else the sheet's.
local function columnsFor(state, fields, firstField)
    local columns = { "RowId", "SubrowId" }
    if firstField then
        columns[3] = firstField
    end
    for _, name in ipairs(fields or state.fieldNames) do
        if name ~= firstField then
            columns[#columns + 1] = name
        end
    end
    return columns
end

-- Rows as a table, one column per field; `false` entries are missing rows.
local function rowsResult(state, rows, fields, firstField, missingIds)
    local columns = columnsFor(state, fields, firstField)
    local result = App.TableResult(columns)
    result.empty = "No rows."
    local cells = {}
    for index, row in ipairs(rows) do
        if row then
            for column, name in ipairs(columns) do
                cells[column] = row[name]
            end
        else
            for column = 1, #columns do
                cells[column] = nil
            end
            cells[1] = missingIds and missingIds[index]
            cells[2] = "missing"
        end
        App.AddRow(result, (unpack or table.unpack)(cells, 1, #columns))
    end
    return result
end

-- One row as one line per field, in the sheet's field order.
local function rowResult(state, row)
    local result = App.TableResult({ "Field", "Value" })
    App.AddRow(result, "RowId", row.RowId)
    App.AddRow(result, "SubrowId", row.SubrowId)
    if #state.fieldNames > 0 then
        for _, name in ipairs(state.fieldNames) do
            App.AddRow(result, name, row[name])
        end
    else
        local names = {}
        for name in pairs(App.CopyReadOnlyView(row)) do
            if name ~= "RowId" and name ~= "SubrowId" then
                names[#names + 1] = tostring(name)
            end
        end
        table.sort(names)
        for _, name in ipairs(names) do
            App.AddRow(result, name, row[name])
        end
    end
    return result
end

-- Raw text with its control bytes as \xNN.
local function escapeBytes(bytes)
    if type(bytes) ~= "string" then
        return bytes
    end
    return (bytes:gsub("[%c\128-\255]", function(byte)
        return string.format("\\x%02X", byte:byte())
    end))
end

function GameDataApiExplorer.Execute(app, state, action)
    local gameData = GameData
    if gameData == nil then
        state.lastResult = "Static data is not available in this build."
        return
    end
    if state.describedSheet ~= state.sheet then
        describeSheet(app, state)
    end
    local fields = state.fieldsText ~= "" and split(state.fieldsText, "[^,%s]+") or nil

    local ok, result
    if action == "context" then
        ok, result = app:CheckedCall("GameData", "GameData.GetContext", gameData.GetContext)
        if ok then
            local context = App.TableResult({ "Field", "Value" })
            for _, name in ipairs({ "Backend", "Available", "Generation", "Region", "Language", "Build" }) do
                App.AddRow(context, name, result[name])
            end
            result = context
        end
    elseif action == "describe" then
        ok, result = app:CheckedCall("GameData", "GameData.Describe", gameData.Describe, state.sheet)
        if ok then
            local description = result
            result = App.TableResult({ "index", "name", "type", "named" })
            result.note = string.format("%s (alias %s): %s rows, IDs %s to %s; indexes: %s", tostring(description.Name),
                App.Display(description.Alias), tostring(description.RowCount), App.Display(description.MinRowId),
                App.Display(description.MaxRowId), #description.Indexes > 0 and table.concat(description.Indexes, ", ") or "none")
            for index, field in ipairs(description.Fields) do
                App.AddRow(result, index, field.Name, field.Type, field.Named)
            end
        end
    elseif action == "row" or action == "staticRow" then
        if action == "row" then
            ok, result = app:CheckedCall("GameData", "GameData.GetRow", gameData.GetRow, state.sheet, state.rowId, state.subrowId)
        else
            ok, result = app:CheckedCall("GameData", "GameData.GetCachedRow", gameData.GetCachedRow, state.sheet, state.rowId)
        end
        if ok then
            result = result and rowResult(state, result) or app:ReturnsResult("GameData", action, nil)
        end
    elseif action == "search" then
        ok, result = app:CheckedCall("GameData", "GameData.SearchText", gameData.SearchText, state.sheet, state.field, state.text, state.offset, state.limit)
        if ok then
            result = rowsResult(state, result, nil, state.field)
        end
    elseif action == "page" then
        ok, result = app:CheckedCall("GameData", "GameData.GetPage", gameData.GetPage, state.sheet, state.offset, state.limit, fields)
        if ok then
            result = rowsResult(state, result, fields)
        end
    elseif action == "subrows" then
        ok, result = app:CheckedCall("GameData", "GameData.GetSubrows", gameData.GetSubrows, state.sheet, state.rowId, state.offset, state.limit)
        if ok then
            result = rowsResult(state, result)
        end
    elseif action == "findRows" and (state.indexName == "" or state.key == "") then
        ok, result = true, "Enter an index of Describe(sheet).Indexes and a key"
    elseif action == "findRows" then
        ok, result = app:CheckedCall("GameData", "GameData.FindRows", gameData.FindRows, state.sheet, state.indexName, state.key, state.offset, state.limit)
        if ok then
            result = rowsResult(state, result)
        end
    elseif action == "batch" then
        local ids = {}
        for index, text in ipairs(split(state.rowIdsText, "%d+")) do
            ids[index] = tonumber(text)
        end
        ok, result = app:CheckedCall("GameData", "GameData.GetBatch", gameData.GetBatch, state.sheet, ids, fields)
        if ok then
            result = rowsResult(state, result, fields, nil, ids)
        end
    elseif action == "rawString" then
        ok, result = app:CheckedCall("GameData", "GameData.GetRawString", gameData.GetRawString, state.sheet, state.rowId, state.field, state.subrowId)
        if ok then
            result = app:ReturnsResult("GameData", action, escapeBytes(result))
        end
    else
        return
    end
    state.lastResult = ok and result or App.FormatResult(result)
end

-- The sheet every call reads, and the inputs of each call.
gameDataGroup.subjects = {
    ["*"] = { { key = "sheet", label = "sheet", type = "text", hint = "Item", tooltip = "Exact exported sheet name" } },
}
gameDataGroup.subjectNote = "sheetNote"

local rowIdInput = { key = "rowId", label = "rowId", type = "int" }
local subrowIdInput = { key = "subrowId", label = "subrowId", type = "int", tooltip = "0 to 65535" }
local offsetInput = { key = "offset", label = "offset", type = "int" }
local limitInput = { key = "limit", label = "limit", type = "int", tooltip = "1 to 4096" }
local fieldsInput = { key = "fieldsText", label = "fields", type = "text", hint = "Name, Icon", tooltip = "Empty reads all fields" }
local fieldInput = { key = "field", label = "field", type = "text", hint = "Name" }
gameDataGroup.inputs = {
    row = { rowIdInput, subrowIdInput },
    staticRow = { rowIdInput },
    search = { fieldInput, { key = "text", label = "text", type = "text", hint = "Potion" }, offsetInput, limitInput },
    page = { offsetInput, limitInput, fieldsInput },
    subrows = { rowIdInput, offsetInput, limitInput },
    findRows = {
        { key = "indexName", label = "index", type = "text", tooltip = "An index the sheet note above names" },
        { key = "key", label = "key", type = "text", hint = "Decimal row key" },
        offsetInput,
        limitInput,
    },
    batch = { { key = "rowIdsText", label = "rowIds", type = "text", hint = "1, 2, 3", tooltip = "Up to 4096 row IDs" }, fieldsInput },
    rawString = { rowIdInput, fieldInput, subrowIdInput },
}

gameDataGroup.create = GameDataApiExplorer.Create
gameDataGroup.apply = GameDataApiExplorer.Apply
gameDataGroup.refresh = GameDataApiExplorer.Refresh
gameDataGroup.execute = GameDataApiExplorer.Execute
end
