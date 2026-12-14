# Chat

Chat reads the retained chat history (the last 128 lines with channel, sender and text), sends
text or slash commands through the chat box, adds local lines only you see, and strips game
markup from names (`Chat.GetPlainText`). New lines also arrive as `Event.Chat.NewMessage`.
Most tasks start with `Chat.History.GetCursor` and `Chat.History.GetSince(cursor)` to read only
the lines since the last check.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Read new chat lines

The number of retained lines, the newest cursor, the last line with its channel and plain sender, and the lines after a cursor.

Read-only; needs a character in game. Uses `Api.Chat.History.GetCount`, `Api.Chat.History.GetCursor`, `Api.Chat.History.GetAt`, `Api.Chat.History.GetSince`, `Chat.GetPlainText`.

```lua
local history = Chat.History
local count, cursor = history.GetCount() or 0, history.GetCursor() or 0
log(string.format("Chat: %d lines, cursor %d", count, cursor))
local last = count > 0 and history.GetAt(count) -- index 1 is the oldest
if last then
    log(string.format("Last: [%s] %s: %s", tostring(last.Channel), Chat.GetPlainText(last.Sender or ""),
        Chat.GetPlainText(last.Text or "")))
end
-- Keep the cursor between updates and read only what came after it.
local seen = 0
for _, message in history.GetSince(math.max(cursor - 5, 0)) do
    seen = seen + 1
end
log("Lines in the last 5 cursors: " .. seen)
```

### Send a command and post a local note

Functions that send a slash command, add a line only you see, and send a PvP quick chat.

Changes game state. Uses `Chat.Send`, `Chat.AppendLocalMessage`, `Chat.SendPvPQuickChat`.

```lua
-- Goes to the server like typed text; nothing confirms it arrived.
local function StartCountdown(seconds)
    return Chat.Send("/countdown " .. seconds)
end

-- Only this client shows it. Channel: a LogKind ID, such as 56 (Echo).
local function Note(text)
    return Chat.AppendLocalMessage(_ADDON, text, 56)
end

local function PvPQuickChat(quickChatId)
    return Chat.SendPvPQuickChat(quickChatId)
end
```

## Shown in recipes

- `Chat.Send(text)`: Submit text through the game chat box. See recipe "Send a command and post a local note".
- `Chat.AppendLocalMessage(sender, text, channel)`: Add a local chat line without sending it to the server. See recipe "Send a command and post a local note".
- `Chat.SendPvPQuickChat(quickChatId, param1, param2)`: Submit a QuickChat row through the game PvP quick-chat command. See recipe "Send a command and post a local note".
- `Chat.GetPlainText(text)`: The visible text of a chat sender or message: game markup (player links, colors and other macros) is skipped and private-use icon glyphs (the party slot number, the world icon) are removed, so a party member's ChatMessage.Sender becomes the plain name. See recipe "Read new chat lines".
- `Api.Chat.History.GetCount()`: Count, or nil when chat history is unavailable. See recipe "Read new chat lines".
- `Api.Chat.History.GetCursor()`: Latest cursor; 0 when empty, nil when unavailable. See recipe "Read new chat lines".
- `Api.Chat.History.GetAt(index)`: Message at index 1 to 128, or nil. See recipe "Read new chat lines".
- `Api.Chat.History.GetSince(cursor)`: Iterate retained messages after cursor. See recipe "Read new chat lines".
