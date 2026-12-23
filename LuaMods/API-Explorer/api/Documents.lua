-- Plans and QuestProfiles: MinionCore's shareable JSON documents (both groups
-- have the same functions; only the folder and the document kind differ), and
-- QuestModules: the quest catalog's module files.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

-- QuestProfiles only: how the plan's tile looks in the mode picker.
local lookParameters = {
    row("icon", "string?", "One glyph from Icons. Default: MinionCore's plan glyph."),
    row("iconId", "integer?", "Game icon drawn instead of the glyph, 1 to 1999999."),
    row("image", "string?", "A PNG file of the addon drawn instead of iconId and the glyph: its path in the addon folder, at most 512 KiB and 128 x 128 pixels, best 64 x 64."),
    row("color", "string|integer?", "The glyph's color: an IconColors name or 0xAARRGGBB (alpha ignored)."),
    row("background", "string|integer?", "The tile's fill, as color."),
    row("group", "string?", "Section heading in the mode picker, up to 32 bytes, shared with modes and plans of the same text. Default: \"Other plans\". \"MinionCore\" raises."),
}

-- The members of one document group. `name` is the group's table, `folder`
-- the player's folder next to the client, `kind` the document in words.
-- `inPicker`: its documents are tiles of the mode picker and have a look.
local function documentMembers(name, folder, kind, defaultName, inPicker, extra)
    local refused = "unknown: no such ID"
    local registerParameters = {
        row("id", "string", "Letters, digits, '_', '-', '.', ':' (1 to 64), not starting with \"user:\"."),
        row("data", "string", "The JSON text."),
        row("allowCopy", "boolean?", "Lets players copy a published " .. kind .. " with Duplicate."),
    }
    for _, parameter in ipairs(inPicker and lookParameters or {}) do
        registerParameters[#registerParameters + 1] = parameter
    end
    local members = {
        {
            id = name .. ".List", name = "List", kind = "function", action = "list",
            sideEffect = "Lists every " .. kind .. ".",
            signature = name .. ".List(): Api." .. name .. ".Info[]",
            summary = "Every " .. kind .. " as metadata: ID, owner, origin, source, file and the caller's rights. A new table each call.",
            returns = { row("list", "table", "Rows of id, owner, origin, source, file, editable, copyable and readable" .. (inPicker and ", and the look given in Register: icon, group, iconId, image, color and background." or ".")) },
        },
        {
            id = name .. ".GetData", name = "GetData", kind = "function", action = "getData",
            signature = name .. ".GetData(id: string): string?, string?",
            summary = "The JSON of a " .. kind .. " the caller may read.",
            parameters = { row("id", "string", "An ID from List.") },
            returns = { row("data", "string?", "The JSON text."), row("reason", "string?", refused .. "; protected: copy it first with Duplicate.") },
        },
        {
            id = name .. ".GetRevision", name = "GetRevision", kind = "function", action = "revision",
            signature = name .. ".GetRevision(): integer",
            summary = "Changes with every registration and file change, so readers decode again only then.",
            returns = { row("revision", "integer", "Compare with the last value read.") },
        },
        {
            id = name .. ".ReloadFiles", name = "ReloadFiles", kind = "function", action = "reload", command = true,
            signature = name .. ".ReloadFiles(): boolean",
            summary = "Reads the " .. folder .. " folder again in the next update, after the player changed files outside the game.",
            returns = { row("requested", "boolean", "Always true.") },
        },
        {
            id = name .. ".Register", name = "Register", kind = "function", command = true,
            example = "local first = " .. name .. ".List()[1]\nlocal json = first and " .. name .. ".GetData(first.id)\nif json then\n    " .. name .. ".Register({\n        id = \"myAddon.example\",\n        data = json,\n        allowCopy = true,\n" .. (inPicker and "        icon = Icons.Route,\n        color = \"green\",\n        group = \"My pack\",\n" or "") .. "    })\nend",
            signature = name .. (inPicker and ".Register(definition: Api.QuestProfiles.Definition): boolean" or ".Register(definition: { id: string, data: string, allowCopy?: boolean }): boolean"),
            summary = "Registers or replaces one of the caller's " .. kind .. "s. 1024 per addon, 2048 in all, 256 KiB each.",
            parameters = registerParameters,
            returns = { row("registered", "boolean", "False when another addon owns the ID or a limit is reached.") },
            failure = inPicker and "Raises for an invalid ID, text or look." or "Raises for an invalid ID or text.",
        },
        {
            id = name .. ".Unregister", name = "Unregister", kind = "function", command = true,
            example = name .. ".Unregister(\"myAddon.example\")",
            signature = name .. ".Unregister(id: string): boolean",
            summary = "Removes one of the caller's " .. kind .. "s.",
            parameters = { row("id", "string", "An ID the caller registered.") },
            returns = { row("removed", "boolean", "False for another owner's or an unknown ID.") },
        },
        {
            id = name .. ".SetData", name = "SetData", kind = "function", command = true,
            example = "local id = \"user:" .. defaultName .. "\"\nlocal json = " .. name .. ".GetData(id)\nlocal saved, reason = " .. name .. ".SetData(id, json)",
            signature = name .. ".SetData(id: string, data: string): boolean?, string?",
            summary = "Replaces the JSON of one of the player's files. It is read again in the next update. Not available to community addons.",
            parameters = { row("id", "string", "A \"user:\" ID."), row("data", "string", "1 byte to 256 KiB.") },
            returns = { row("saved", "boolean?", "True when written."), row("reason", "string?", "unknown, readOnly (not a file), tooLarge or writeFailed.") },
        },
        {
            id = name .. ".Create", name = "Create", kind = "function", command = true,
            example = "local json = " .. name .. ".GetData(\"user:" .. defaultName .. "\")\nlocal id, reason = " .. name .. ".Create(json,\n    \"" .. defaultName .. "\")",
            signature = name .. ".Create(data: string, name?: string): string?, string?",
            summary = "Saves text as a new file in " .. folder .. ": a new " .. kind .. ", or one pasted from someone else. It appears in the next update.",
            parameters = { row("data", "string", "1 byte to 256 KiB."), row("name", "string?", "Wanted file name, made unique; default \"" .. defaultName .. "\".") },
            returns = { row("id", "string?", "The new \"user:\" ID."), row("reason", "string?", "tooLarge, tooMany (512 files), invalidName or writeFailed.") },
        },
        {
            id = name .. ".Duplicate", name = "Duplicate", kind = "function", command = true,
            example = "local first = " .. name .. ".List()[1]\nif first then\n    local copyId, reason = " .. name .. ".Duplicate(first.id)\nend",
            signature = name .. ".Duplicate(id: string, name?: string): string?, string?",
            summary = "Copies a copyable " .. kind .. " into " .. folder .. " without handing protected text to the caller.",
            parameters = { row("id", "string", "An ID from List."), row("name", "string?", "Wanted file name, made unique; default the ID.") },
            returns = { row("copyId", "string?", "The new \"user:\" ID."), row("reason", "string?", "unknown, protected, tooMany or writeFailed.") },
        },
        {
            id = name .. ".Delete", name = "Delete", kind = "function", command = true,
            example = "-- Ask the player first.\nlocal deleted, reason = " .. name .. ".Delete(\"user:" .. defaultName .. "\")",
            signature = name .. ".Delete(id: string): boolean?, string?",
            summary = "Deletes one of the player's files. Ask the player first; it cannot be undone. Not available to community addons.",
            parameters = { row("id", "string", "A \"user:\" ID.") },
            returns = { row("deleted", "boolean?", "True when removed."), row("reason", "string?", "unknown, readOnly or writeFailed.") },
        },
    }
    for _, member in ipairs(extra or {}) do
        members[#members + 1] = member
    end
    return members
end

-- A long text as a short preview for a result row.
local function preview(text)
    if type(text) ~= "string" then
        return text
    end
    local shown = text:gsub("%s+", " ")
    if #shown > 160 then
        shown = shown:sub(1, 160) .. " ..."
    end
    return shown .. "  (" .. #text .. " bytes)"
end

local infoColumns = { "id", "source", "origin", "owner", "file", "editable", "copyable", "readable" }
local planColumns = { "id", "source", "origin", "owner", "file", "editable", "copyable", "readable", "group", "iconId", "image", "color", "background" }

local function colorText(color)
    return color and string.format("0x%08X", color) or nil
end

-- Live calls of one group: List, GetData, GetRevision, ReloadFiles and, for
-- Plans, IsSourceWritable. Nothing here writes the player's files.
local function documentHandlers(name)
    local handlers = {}

    function handlers.Create(app, state)
        state.docId = ""
        state.lastResult = ""
    end

    function handlers.Apply(app, state, pending)
        if pending.docId ~= nil then state.docId = pending.docId end
    end

    function handlers.Execute(app, state, action)
        local api = _G[name]
        if not api then
            state.lastResult = name .. " is not available (MinionCore's host is missing)."
            return
        end
        if action == "list" then
            local ok, list = app:CheckedCall(name, name .. ".List", api.List)
            if not ok then
                state.lastResult = App.FormatResult(list)
                return
            end
            local result = App.TableResult(name == "QuestProfiles" and planColumns or infoColumns)
            result.empty = "None."
            for _, info in ipairs(list) do
                App.AddRow(result, info.id, info.source, info.origin, info.owner, info.file, info.editable, info.copyable, info.readable,
                    info.group, info.iconId, info.image, colorText(info.color), colorText(info.background))
            end
            state.lastResult = result
        elseif action == "getData" then
            -- Without an ID: the first entry the caller may read.
            local id = state.docId
            if id == "" then
                for _, info in ipairs(api.List()) do
                    if info.readable then
                        id = info.id
                        break
                    end
                end
            end
            if id == "" then
                state.lastResult = "No readable document."
                return
            end
            local ok, text, reason = app:CheckedCall(name, name .. ".GetData", api.GetData, id)
            if not ok then
                state.lastResult = App.FormatResult(text)
                return
            end
            local result = app:ReturnsResult(name, action, preview(text), reason)
            result.note = "id " .. id
            state.lastResult = result
        else
            local calls = { revision = "GetRevision", reload = "ReloadFiles", sourceWritable = "IsSourceWritable" }
            local call = calls[action]
            if not call or not api[call] then
                return
            end
            local ok, value = app:CheckedCall(name, name .. "." .. call, api[call])
            state.lastResult = ok and app:ReturnsResult(name, action, value) or App.FormatResult(value)
        end
    end

    return handlers
end

-- Plans only: the engine's shipped plan files, read-only in an installed
-- client. Documented here; the live call asks only IsSourceWritable (false for
-- the Explorer, which is not the engine).
local planSourceMembers = {
    {
        id = "Plans.IsSourceWritable", name = "IsSourceWritable", kind = "function", action = "sourceWritable",
        signature = "Plans.IsSourceWritable(): boolean",
        summary = "Whether the engine's shipped plan files may be written. Shown: this caller's answer.",
        returns = { row("writable", "boolean", "False in an installed client: the shipped plans are read-only.") },
    },
    {
        id = "Plans.ListSource", name = "ListSource", kind = "function",
        example = [[
local names, reason = Plans.ListSource()
for _, name in ipairs(names or {}) do
    log(name)
end]],
        signature = "Plans.ListSource(): string[]?, string?",
        summary = "The engine's shipped plan files: top-level .lua names of its plans folder, at most 256.",
        returns = { row("names", "string[]?", "File names."), row("reason", "string?", "readOnly.") },
    },
    {
        id = "Plans.ReadSource", name = "ReadSource", kind = "function",
        example = "local names = Plans.ListSource() or {}\nlocal text, reason = Plans.ReadSource(names[1] or \"\")",
        signature = "Plans.ReadSource(name: string): string?, string?",
        summary = "The text of one shipped plan file, at most 8 MiB.",
        parameters = { row("name", "string", "A name from ListSource.") },
        returns = { row("text", "string?", "The file's text."), row("reason", "string?", "readOnly, invalidName, unknown, tooLarge or readFailed.") },
    },
    {
        id = "Plans.WriteSource", name = "WriteSource", kind = "function", command = true,
        example = "local name = (Plans.ListSource() or {})[1]\nlocal text = name and Plans.ReadSource(name)\nif text then\n    local written, reason =\n        Plans.WriteSource(name, text)\nend",
        signature = "Plans.WriteSource(name: string, text: string): boolean?, string?",
        summary = "Replaces one existing shipped plan file through a temporary file; never adds a file.",
        parameters = { row("name", "string", "A name from ListSource."), row("text", "string", "1 byte to 8 MiB.") },
        returns = { row("written", "boolean?", "True when written."), row("reason", "string?", "readOnly, invalidName, unknown, tooLarge or writeFailed.") },
    },
}

for _, kind in ipairs({
    { name = "Plans", folder = "FightPlans", kind = "fight plan", defaultName = "plan", icon = Icons.Map or Icons.Info,
      summary = "MinionCore's fight plans as JSON documents: addons register plans, the player's own are files in FightPlans next to the client. Data only; published plans are read-only." },
    { name = "QuestProfiles", folder = "QuestProfiles", kind = "quest profile", defaultName = "profile", icon = Icons.Scroll or Icons.Info,
      summary = "MinionCore's Quest Studio profiles as JSON documents: addons register profiles, the player's own are files in QuestProfiles next to the client. Data only; published profiles are read-only." },
}) do
    local handlers = documentHandlers(kind.name)
    ApiExplorerRegistry.Register({
        id = kind.name, icon = kind.icon,
        source = "FFXIVMinion.d.lua / " .. kind.name,
        summary = kind.summary,
        members = kind.name == "Plans" and documentMembers(kind.name, kind.folder, kind.kind, kind.defaultName, false, planSourceMembers)
            or documentMembers(kind.name, kind.folder, kind.kind, kind.defaultName, true),
        inputs = { getData = { { key = "docId", label = "id", type = "text", hint = "An ID from List; empty: the first readable" } } },
        create = handlers.Create,
        apply = handlers.Apply,
        execute = handlers.Execute,
    })
end

-- QuestModules: the catalog's module files in four folders. Live calls list
-- and read; nothing here writes or removes files.
local SOURCE = row("source", "\"official\"|\"mine\"|\"community\"|\"outbox\"",
    "official: shipped with the client; mine: the player's modules and copies; community: the launcher's mirror of shared modules (read-only); outbox: actions queued for the launcher.")
local sources = { "official", "mine", "community", "outbox" }
local headerColumns = { "name", "parsed", "id", "kind", "minLevel", "maxLevel", "revision", "quest", "author", "size", "modified", "title" }
local moduleHandlers = {}

function moduleHandlers.Create(app, state)
    state.source = "official"
    state.fileName = ""
    state.headerRead = 0
    state.lastResult = ""
end

function moduleHandlers.Apply(app, state, pending)
    if pending.source ~= nil then state.source = pending.source end
    if pending.fileName ~= nil then state.fileName = pending.fileName end
    if pending.headerRead ~= nil then state.headerRead = math.max(0, pending.headerRead) end
end

function moduleHandlers.Execute(app, state, action)
    if not QuestModules then
        state.lastResult = "QuestModules is not available (MinionCore's host is missing)."
        return
    end
    -- A call's return values, each named as its contract names it.
    local function returns(memberId, fn, ...)
        local ok, a, b = app:CheckedCall("QuestModules", memberId, fn, ...)
        state.lastResult = ok and app:ReturnsResult("QuestModules", action, a, b) or App.FormatResult(a)
        return ok, a, b
    end

    if action == "list" then
        local ok, files, reason = app:CheckedCall("QuestModules", "QuestModules.List", QuestModules.List, state.source)
        if not ok or not files then
            state.lastResult = ok and app:ReturnsResult("QuestModules", action, files, reason) or App.FormatResult(files)
            return
        end
        local result = App.TableResult({ "name", "size", "modified" })
        result.empty = "The folder is empty."
        for _, file in ipairs(files) do
            App.AddRow(result, file.name, file.size, file.modified)
        end
        state.lastResult = result
    elseif action == "read" then
        -- Without a name: the folder's first file.
        local name = state.fileName
        if name == "" then
            local files = QuestModules.List(state.source) or {}
            name = files[1] and files[1].name or ""
        end
        if name == "" then
            state.lastResult = "The folder is empty."
            return
        end
        local ok, text, reason = app:CheckedCall("QuestModules", "QuestModules.Read", QuestModules.Read, state.source, name)
        if not ok then
            state.lastResult = App.FormatResult(text)
            return
        end
        local result = app:ReturnsResult("QuestModules", action, preview(text), reason)
        result.note = state.source .. "/" .. name
        state.lastResult = result
    elseif action == "readHeaders" then
        local ok, id = returns("QuestModules.ReadHeaders", QuestModules.ReadHeaders, state.source)
        if ok and id then
            state.headerRead = id
        end
    elseif action == "takeHeaders" then
        local ok, headers, reason = app:CheckedCall("QuestModules", "QuestModules.TakeHeaders", QuestModules.TakeHeaders, state.headerRead)
        if not ok or not headers then
            state.lastResult = ok and app:ReturnsResult("QuestModules", action, headers, reason) or App.FormatResult(headers)
            return
        end
        local result = App.TableResult(headerColumns)
        result.empty = "No module files."
        for _, header in ipairs(headers) do
            App.AddRow(result, header.name, header.parsed, header.id, header.kind, header.minLevel, header.maxLevel,
                header.revision, header.quest, header.author, header.size, header.modified, header.title)
        end
        state.lastResult = result
    elseif action == "communitySync" then
        returns("QuestModules.RequestCommunitySync", QuestModules.RequestCommunitySync)
    elseif action == "officialWritable" then
        returns("QuestModules.IsOfficialWritable", QuestModules.IsOfficialWritable)
    elseif action == "revision" then
        returns("QuestModules.GetRevision", QuestModules.GetRevision)
    elseif action == "contentAccess" then
        returns("QuestModules.ContentAccess", QuestModules.ContentAccess)
    elseif action == "reload" then
        returns("QuestModules.ReloadFiles", QuestModules.ReloadFiles)
    end
end

local sourceInput = { key = "source", label = "source", type = "choice", options = sources, values = sources }

ApiExplorerRegistry.Register({
    id = "QuestModules", icon = Icons.Cubes or Icons.Info,
    source = "FFXIVMinion.d.lua / QuestModules",
    summary = "The quest catalog's module files: \"official\" ships with the client, \"mine\" holds the player's modules and copies (QuestModules next to the client), \"community\" is the launcher's mirror of shared modules and \"outbox\" holds actions queued for it (CommunityModules next to the client). MinionCore reads and writes them; the host parses only the header fields ReadHeaders returns.",
    members = {
        {
            id = "QuestModules.List", name = "List", kind = "function", action = "list",
            sideEffect = "Lists every file of the chosen folder.",
            signature = "QuestModules.List(source: string): Api.QuestModules.File[]?, string?",
            summary = "Every module, pack and index file of a folder without its text, sorted by name, at most 20000. Symbolic links are never listed.",
            parameters = { SOURCE },
            returns = { row("files", "table?", "Rows of name (a relative path of at most two levels), size in bytes and modified in Unix seconds (0 when unknown); nil for an unknown source."), row("reason", "string?", "unknownSource.") },
        },
        {
            id = "QuestModules.Read", name = "Read", kind = "function", action = "read",
            signature = "QuestModules.Read(source: string, name: string): string?, string?",
            summary = "The whole text of one file, at most 8 MiB. A protected pack (modules that need Premium) is read only by MinionCore's engine and returns its content, or nil and locked, pending or readFailed; the Explorer and every other addon get locked.",
            parameters = { SOURCE, row("name", "string", "As List names it, such as \"msq-009/quest-66005.json\".") },
            returns = { row("text", "string?", "The file's text; for a pack its modules."), row("reason", "string?", "unknownSource, invalidName, unknown, tooLarge, readFailed (also a damaged pack), locked (no access to this content, or the caller is not MinionCore's engine) or pending (access is being checked; read again shortly).") },
        },
        {
            id = "QuestModules.ContentAccess", name = "ContentAccess", kind = "function", action = "contentAccess",
            signature = "QuestModules.ContentAccess(): string",
            summary = "Whether protected packs can be read now.",
            returns = { row("access", "string", "open; pending while access is being checked (ask again shortly); locked without access.") },
        },
        {
            id = "QuestModules.ReadHeaders", name = "ReadHeaders", kind = "function", action = "readHeaders",
            signature = "QuestModules.ReadHeaders(source: string): integer?, string?",
            summary = "Starts reading the header fields of every module file (.json) of a folder on a worker thread. One read per folder: asking again while it runs returns the same ID. Run it, then collect the read with TakeHeaders.",
            parameters = { SOURCE },
            returns = { row("id", "integer?", "The read, for TakeHeaders."), row("reason", "string?", "unknownSource.") },
        },
        {
            id = "QuestModules.TakeHeaders", name = "TakeHeaders", kind = "function", action = "takeHeaders",
            signature = "QuestModules.TakeHeaders(id: integer): Api.QuestModules.Header[]?, string?",
            summary = "The headers of a finished read, sorted by name, as a new list; the read is forgotten then. Each row has name, size, modified and parsed; a parsed row also has hasPart, schema, id, kind, title, minLevel, maxLevel, revision, author, quest (part.quest), baseId, baseRevision, territories and tags, each only when the file gives it with that JSON type.",
            parameters = { row("id", "integer", "From ReadHeaders.") },
            returns = { row("headers", "table?", "One row per file; nil while the read runs."), row("reason", "string?", "pending while it runs, unknown for no such read (or one collected already), readFailed when the worker failed.") },
        },
        {
            id = "QuestModules.Write", name = "Write", kind = "function", command = true,
            example = "local json = QuestModules.Read(\"mine\", \"my-quest.json\")\nlocal written, reason = QuestModules.Write(\n    \"mine\", \"my-quest.json\", json)",
            signature = "QuestModules.Write(source: string, name: string, text: string): boolean?, string?",
            summary = "Writes one module file through a temporary file, so a reader never sees half of it. \"official\" and \"community\" are read-only in an installed client.",
            parameters = { SOURCE, row("name", "string", "A .json path of at most two levels (outbox: a name without a folder); segments use letters, digits, '_', '-' and '.'."), row("text", "string", "At most 256 KiB; an outbox action at most 16 KiB.") },
            returns = { row("written", "boolean?", "True when written."), row("reason", "string?", "unknownSource, readOnly, tooLarge, invalidName, tooMany (4096 modules in the player's folder or 64 queued actions) or writeFailed.") },
        },
        {
            id = "QuestModules.Delete", name = "Delete", kind = "function", command = true,
            example = "-- Ask the player first.\nlocal removed, reason = QuestModules.Delete(\n    \"mine\", \"my-quest.json\")",
            signature = "QuestModules.Delete(source: string, name: string): boolean?, string?",
            summary = "Removes one module file (.json). \"official\" and \"community\" are read-only in an installed client. Ask the player first; it cannot be undone.",
            parameters = { SOURCE, row("name", "string", "As List names it.") },
            returns = { row("removed", "boolean?", "True when removed."), row("reason", "string?", "unknownSource, readOnly or writeFailed.") },
        },
        {
            id = "QuestModules.IsOfficialWritable", name = "IsOfficialWritable", kind = "function", action = "officialWritable",
            signature = "QuestModules.IsOfficialWritable(): boolean",
            summary = "Whether \"official\" may be written here.",
            returns = { row("writable", "boolean", "False in an installed client.") },
        },
        {
            id = "QuestModules.ReloadFiles", name = "ReloadFiles", kind = "function", action = "reload", command = true,
            signature = "QuestModules.ReloadFiles(): boolean",
            summary = "Bumps the revision after files changed outside the game, so readers list them again.",
            returns = { row("requested", "boolean", "Always true.") },
        },
        {
            id = "QuestModules.RequestCommunitySync", name = "RequestCommunitySync", kind = "function", action = "communitySync", command = true,
            signature = "QuestModules.RequestCommunitySync(): boolean",
            summary = "Asks the launcher to send the queued actions and look for new community modules. It checks the server at most once a minute; the revision changes when the community folder changed.",
            returns = { row("requested", "boolean", "False without a launcher connection.") },
        },
        {
            id = "QuestModules.GetRevision", name = "GetRevision", kind = "function", action = "revision",
            signature = "QuestModules.GetRevision(): integer",
            summary = "Changes with every module write or removal, reload, Lua reload and launcher notice that the community folder changed.",
            returns = { row("revision", "integer", "Compare with the last value read.") },
        },
    },
    inputs = {
        list = { sourceInput },
        read = { sourceInput, { key = "fileName", label = "name", type = "text", hint = "As List names it; empty: the first file" } },
        readHeaders = { sourceInput },
        takeHeaders = { { key = "headerRead", label = "id", type = "int", tooltip = "From ReadHeaders; the last read is filled in" } },
    },
    create = moduleHandlers.Create,
    apply = moduleHandlers.Apply,
    execute = moduleHandlers.Execute,
})
end
