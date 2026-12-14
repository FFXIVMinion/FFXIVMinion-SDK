-- Chat history is read at a bounded rate. Sending and local output require a click.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ChatApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Chat",
    icon = Icons.Edit or Icons.List or Icons.Cube,
    source = "FFXIVMinion.d.lua / Chat, Event.Chat",
    summary = "Send text, inspect recent chat, and watch new messages.",
    tabs = {
        { id = "history", label = "History" },
        { id = "message", label = "Message" },
        { id = "chat", label = "Chat" },
        { id = "events", label = "Events" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind, signature = signature,
        summary = summary, parameters = parameters, returns = returns,
        action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

local history = add("history", "Chat.History", "History", "read-only table",
    "Chat.History: Api.Chat.History", "Recent chat messages, oldest first.")
history.children = {
    { id = "Chat.History.GetCount", name = "GetCount", kind = "function",
      signature = "Chat.History.GetCount(): integer?", summary = "Retained message count, up to 128.",
      returns = { row("count", "integer?", "Nil when history is unavailable.") },
      liveKey = "chat.history.count" },
    { id = "Chat.History.GetCursor", name = "GetCursor", kind = "function",
      signature = "Chat.History.GetCursor(): integer?", summary = "Latest message cursor.",
      returns = { row("cursor", "integer?", "Zero when empty; nil when unavailable.") },
      liveKey = "chat.history.cursor" },
    { id = "Chat.History.GetAt", name = "GetAt", kind = "function",
      signature = "Chat.History.GetAt(index: integer): Api.ChatMessage?",
      summary = "Message at an index, oldest first.",
      parameters = { row("index", "integer", "History index, 1 to 128.") },
      returns = { row("message", "Api.ChatMessage?", "Message or nil.") },
      action = "getAt" },
    { id = "Chat.History.GetSince", name = "GetSince", kind = "function",
      signature = "for cursor, message in Chat.History.GetSince(cursor) do ... end",
      summary = "Iterate retained messages after a cursor.",
      parameters = { row("cursor", "integer", "Last cursor already processed. Use 0 for all retained messages.") },
      returns = { row("cursor", "integer", "Message cursor."),
                  row("message", "Api.ChatMessage", "Retained message.") },
      action = "getSince", sideEffect = "Lists every retained message after the cursor." },
}

local messageFields = {
    { "IsValid", "boolean", "False once the message left the retained history; Cursor is nil then." },
    { "Cursor", "integer?", "Message cursor." },
    { "Channel", "integer?", "LogKind channel ID." },
    { "SourceKind", "integer?", "Source relation kind." },
    { "TargetKind", "integer?", "Target relation kind." },
    { "Timestamp", "integer?", "Unix time in seconds." },
    { "Sender", "string?", "Displayed sender." },
    { "Text", "string?", "Displayed text." },
    { "Raw", "string?", "Raw SeString bytes." },
}
for _, spec in ipairs(messageFields) do
    local name = spec[1]
    local member = add("message", "ChatMessage." .. name, name, spec[2] .. " property",
        "Chat.History.GetAt(index)." .. name .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, name == "Raw" and "raw" or nil,
        "chat.message." .. name)
    member.freeText = name == "Sender" or name == "Text" or name == "Raw"
end

add("chat", "Chat.Send", "Send", "function", "Chat.Send(text: string): boolean, string",
    "Submit text through the game chat box.",
    { row("text", "string", "Message or slash command, 1 to 1024 bytes.") },
    { row("submitted", "boolean", "Request submitted."),
      row("status", "string", "Submitted or Unavailable.") }, "send")
local send = group.members[#group.members]
send.failure = "Raises for empty text or text over 1024 bytes."
send.command = true
add("chat", "Chat.AppendLocalMessage", "AppendLocalMessage", "function",
    "Chat.AppendLocalMessage(sender: string, text: string, channel: integer): boolean, string",
    "Show a local chat line without sending it.",
    { row("sender", "string", "Displayed sender, up to 128 bytes."),
      row("text", "string", "Displayed text, up to 1024 bytes."),
      row("channel", "integer", "LogKind ID, 0 to 127.") },
    { row("submitted", "boolean", "Line added locally."),
      row("status", "string", "Submitted or Unavailable.") }, "append")
local append = group.members[#group.members]
append.failure = "Raises for a sender over 128 bytes, text over 1024 bytes or an invalid channel."
append.command = true

add("chat", "Chat.SendPvPQuickChat", "SendPvPQuickChat", "function",
    "Chat.SendPvPQuickChat(quickChatId: integer, param1?: integer, param2?: integer): boolean, string",
    "Submit a PvP QuickChat row through the game command.",
    { row("quickChatId", "integer", "QuickChat row ID."),
      row("param1", "integer?", "First game parameter, defaults to 0."),
      row("param2", "integer?", "Second game parameter, defaults to 0.") },
    { row("submitted", "boolean", "Command sent."),
      row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") }, "quickChat").command = true

add("chat", "Chat.GetPlainText", "GetPlainText", "function",
    "Chat.GetPlainText(text: string): string",
    "Visible text without game markup and icon glyphs, such as a sender's plain name. Shows the sender and text of the message at the index.",
    { row("text", "string", "Raw or displayed game text, such as ChatMessage.Sender.") },
    { row("plain", "string", "Text without player links, macros and private-use icons; a cross-world name is followed directly by its world.") },
    "plainText").failure = "Raises when text is not a string."

local formatMember = add("chat", "LogKind.Format", "LogKind format", "static property",
    'GameData.GetCachedRow("LogKind", channel).Format: string?',
    "Format text of a chat channel, read from the LogKind row.", { row("channel", "integer", "LogKind row ID.") },
    { row("format", "string?", "Format text or nil.") }, "logKindFormat")
formatMember.staticData = true
formatMember.liveKey = "chat.logKind.format"

local events = add("events", "Event.Chat", "Chat", "read-only table",
    "Event.Chat: Api.Event.Chat", "Chat event selectors.")
events.children = {
    { id = "Event.Chat.NewMessage", name = "NewMessage", kind = "event",
      signature = "Event.On(Event.Chat.NewMessage, function(cursor, channel, timestamp, sourceKind, targetKind, sender, text, raw) ... end)",
      summary = "New chat line observed after the first history sample.",
      parameters = {
          row("cursor", "integer", "Message cursor."),
          row("channel", "integer", "LogKind channel ID."),
          row("timestamp", "integer", "Unix time in seconds."),
          row("sourceKind", "integer", "Source relation kind."),
          row("targetKind", "integer", "Target relation kind."),
          row("sender", "string", "Displayed sender."),
          row("text", "string", "Displayed text."),
          row("raw", "string", "Raw SeString bytes."),
      },
      liveKey = "Event.Chat.NewMessage" },
}
ApiExplorerRegistry.Register(group)

local function display(value)
    return App.Display(value)
end

local function readField(message, name)
    return message[name]
end

local function rawPreview(raw)
    if type(raw) ~= "string" then return "nil" end
    local parts = {}
    for index = 1, math.min(#raw, 16) do
        parts[index] = string.format("%02X", raw:byte(index))
    end
    local suffix = #raw > 16 and " ..." or ""
    return tostring(#raw) .. " bytes: " .. table.concat(parts, " ") .. suffix
end

-- Text for one line of a choice: no control characters, no ImGui "##" IDs.
local function labelText(text, limit)
    text = (text or ""):gsub("%c", " "):gsub("#", "＃")
    if #text > limit then
        text = text:sub(1, limit) .. "..."
    end
    return text
end

function ChatApiExplorer.Create(app, state)
    state.index = 1
    state.cursor = 0
    state.channel = 1
    state.quickChatId = 1
    state.quickChatParam1 = 0
    state.quickChatParam2 = 0
    state.sender = ""
    state.text = ""
    state.lastResult = ""
    state.nextRefreshAt = 0
    state.historyCount = nil
    state.historyCursor = nil
    state.messageLabels = {}
    state.messageIndexes = {}
    state.messageSummary = ""
    state.monitoring = false
    state.eventHandle = nil
end

function ChatApiExplorer.Apply(app, state, pending)
    if pending.messagePick ~= nil and state.messageIndexes[pending.messagePick + 1] then
        pending.index = state.messageIndexes[pending.messagePick + 1]
    end
    if pending.index ~= nil then
        state.index = math.max(1, math.min(128, math.floor(pending.index)))
        state.nextRefreshAt = 0
    end
    if pending.cursor ~= nil then state.cursor = math.max(0, math.floor(pending.cursor)) end
    if pending.channel ~= nil then
        state.channel = math.max(0, math.min(127, math.floor(pending.channel)))
        state.nextRefreshAt = 0
    end
    if pending.quickChatId ~= nil then
        state.quickChatId = math.max(0, math.min(2147483647, math.floor(pending.quickChatId)))
    end
    if pending.quickChatParam1 ~= nil then
        state.quickChatParam1 = math.max(-2147483648, math.min(2147483647, math.floor(pending.quickChatParam1)))
    end
    if pending.quickChatParam2 ~= nil then
        state.quickChatParam2 = math.max(-2147483648, math.min(2147483647, math.floor(pending.quickChatParam2)))
    end
    if pending.sender ~= nil then state.sender = pending.sender end
    if pending.text ~= nil then state.text = pending.text end
end

local function selectedMessage(app, state)
    local ok, message = app:CheckedCall("Chat", "Chat.History.GetAt", Chat.History.GetAt, state.index)
    if not ok then return nil, App.FormatResult(message) end
    if not message then return nil, "No message at index " .. tostring(state.index) .. "." end
    return message
end

-- The choice of messages, newest first.
local function rebuildHistory(app, state, count)
    local labels, indexes = {}, {}
    for index = count, 1, -1 do
        local ok, message = app:CheckedCall("Chat", "Chat.History.GetAt", Chat.History.GetAt, index)
        if ok and message then
            labels[#labels + 1] = tostring(index) .. "  [" .. display(message.Channel) .. "]  " ..
                labelText(message.Sender, 32) .. ": " .. labelText(message.Text, 60)
            indexes[#indexes + 1] = index
        end
    end
    state.messageLabels = labels
    state.messageIndexes = indexes
end

function ChatApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Chat" then return end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500

    local okCount, count = app:CheckedCall("Chat", "Chat.History.GetCount", Chat.History.GetCount)
    local okCursor, cursor = app:CheckedCall("Chat", "Chat.History.GetCursor", Chat.History.GetCursor)
    app.live["chat.history.count"] = okCount and display(count) or App.FormatResult(count)
    app.live["chat.history.cursor"] = okCursor and display(cursor) or App.FormatResult(cursor)

    if okCount and okCursor and (count ~= state.historyCount or cursor ~= state.historyCursor) then
        state.historyCount = count
        state.historyCursor = cursor
        rebuildHistory(app, state, count or 0)
    end

    if app.selectedTabId == "chat" then
        if GameData.IsInitialized() then
            local ok, data = app:CheckedCall("Chat", "LogKind.Format",
                GameData.GetCachedRow, "LogKind", state.channel)
            app.live["chat.logKind.format"] = ok and display(data and data.Format) or App.FormatResult(data)
        else
            app.live["chat.logKind.format"] = "Data unavailable"
        end
        return
    end
    if app.selectedTabId ~= "message" then return end
    local message, failure = selectedMessage(app, state)
    state.messageSummary = message and ("Index " .. tostring(state.index) .. ", cursor " .. display(message.Cursor)) or failure
    for _, spec in ipairs(messageFields) do
        local name = spec[1]
        local key = "chat.message." .. name
        if message then
            local readOk, value = app:CheckedCall("Chat", "ChatMessage." .. name, readField, message, name)
            if readOk and name == "Raw" then
                app.live[key] = rawPreview(value)
            else
                app.live[key] = readOk and display(value) or App.FormatResult(value)
            end
        else
            app.live[key] = "Unavailable"
        end
    end
end

local function stopMonitoring(app, state)
    if state.eventHandle then
        app:CheckedCall("Chat", "Event.Chat.NewMessage", Event.Off, state.eventHandle)
        state.eventHandle = nil
    end
    state.monitoring = false
end

local function startMonitoring(app, state)
    local ok, handle = app:CheckedCall("Chat", "Event.Chat.NewMessage", Event.On,
        Event.Chat.NewMessage, function(cursor, channel, timestamp, sourceKind, targetKind, sender, text, raw)
            app.live["Event.Chat.NewMessage"] = tostring(cursor) .. "  [" .. tostring(channel) .. "]  " ..
                tostring(sender) .. ": " .. tostring(text) .. "  (" .. tostring(raw and #raw) .. " raw bytes)"
        end)
    if ok and handle then
        state.eventHandle = handle
        state.monitoring = true
    end
end

function ChatApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    if action == "getAt" then
        local message, failure = selectedMessage(app, state)
        if not message then
            state.lastResult = failure
            return
        end
        local result = App.TableResult({ "Field", "Value" })
        for _, spec in ipairs(messageFields) do
            local name = spec[1]
            App.AddRow(result, name, name == "Raw" and rawPreview(message.Raw) or message[name])
        end
        state.lastResult = result
    elseif action == "getSince" then
        local result = App.TableResult({ "cursor", "channel", "sender", "text" })
        result.empty = "No newer retained messages."
        local ok, failure = app:CheckedCall("Chat", "Chat.History.GetSince", function()
            for cursor, message in Chat.History.GetSince(state.cursor) do
                App.AddRow(result, cursor, message.Channel, message.Sender, message.Text)
            end
        end)
        state.lastResult = ok and result or App.FormatResult(failure)
    elseif action == "raw" then
        local message, failure = selectedMessage(app, state)
        if not message then
            state.lastResult = failure
            return
        end
        local raw = message.Raw
        if type(raw) ~= "string" then
            state.lastResult = "nil"
            return
        end
        -- 16 bytes per row.
        local result = App.TableResult({ "offset", "bytes" })
        result.note = tostring(#raw) .. " bytes"
        for offset = 0, #raw - 1, 16 do
            local parts = {}
            for index = offset + 1, math.min(#raw, offset + 16) do
                parts[#parts + 1] = string.format("%02X", raw:byte(index))
            end
            App.AddRow(result, offset, table.concat(parts, " "))
        end
        state.lastResult = result
    elseif action == "plainText" then
        local message, failure = selectedMessage(app, state)
        if not message then
            state.lastResult = failure
            return
        end
        local result = App.TableResult({ "text", "plain" })
        for _, field in ipairs({ "Sender", "Text" }) do
            local ok, plain = app:CheckedCall("Chat", "Chat.GetPlainText", Chat.GetPlainText, message[field] or "")
            App.AddRow(result, "message." .. field, ok and plain or App.FormatResult(plain))
        end
        state.lastResult = result
    elseif action == "send" then
        local ok, sent, status = app:CheckedCall("Chat", "Chat.Send", Chat.Send, state.text)
        state.lastResult = ok and app:ReturnsResult("Chat", action, sent, status) or App.FormatResult(sent)
    elseif action == "append" then
        local ok, appended, status = app:CheckedCall("Chat", "Chat.AppendLocalMessage",
            Chat.AppendLocalMessage, state.sender, state.text, state.channel)
        state.lastResult = ok and app:ReturnsResult("Chat", action, appended, status) or App.FormatResult(appended)
    elseif action == "quickChat" then
        if state.quickChatId < 1 then
            state.lastResult = "Enter a QuickChat row ID."
            return
        end
        local ok, submitted, status = app:CheckedCall("Chat", "Chat.SendPvPQuickChat", Chat.SendPvPQuickChat,
            state.quickChatId, state.quickChatParam1, state.quickChatParam2)
        state.lastResult = ok and app:ReturnsResult("Chat", action, submitted, status) or App.FormatResult(submitted)
    elseif action == "logKindFormat" then
        local ok, data = app:CheckedCall("Chat", "LogKind.Format", GameData.GetCachedRow, "LogKind", state.channel)
        state.lastResult = ok and app:ReturnsResult("Chat", action, data and data.Format) or App.FormatResult(data)
    end
end

-- The message the Message rows describe, and the inputs of each call.
local function messagePick(state)
    for position, index in ipairs(state.messageIndexes) do
        if index == state.index then
            return position - 1
        end
    end
    return 0
end
group.subjects = {
    message = { { key = "messagePick", label = "Message", type = "choice", optionsKey = "messageLabels", get = messagePick,
        tooltip = "A retained message, newest first" } },
}
group.subjectNote = "messageSummary"
group.monitor = { action = "monitor", stateKey = "monitoring" }

local indexInput = { key = "index", label = "index", type = "int", tooltip = "History index, 1 to 128" }
local textInput = { key = "text", label = "text", type = "text", hint = "Message or slash command" }
local channelInput = { key = "channel", label = "channel", type = "int", tooltip = "LogKind row ID, 0 to 127" }
group.inputs = {
    getAt = { indexInput },
    plainText = { indexInput },
    getSince = { { key = "cursor", label = "cursor", type = "int", tooltip = "0 lists every retained message" } },
    send = { textInput },
    append = {
        { key = "sender", label = "sender", type = "text", hint = "Sender", tooltip = "Up to 128 bytes" },
        textInput,
        channelInput,
    },
    quickChat = {
        { key = "quickChatId", label = "quickChatId", type = "int", tooltip = "QuickChat row ID" },
        { key = "quickChatParam1", label = "param1", type = "int" },
        { key = "quickChatParam2", label = "param2", type = "int" },
    },
    logKindFormat = { channelInput },
}

function ChatApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.create = ChatApiExplorer.Create
group.apply = ChatApiExplorer.Apply
group.refresh = ChatApiExplorer.Refresh
group.execute = ChatApiExplorer.Execute
group.dispose = ChatApiExplorer.Dispose
end
