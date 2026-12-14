-- Loot, Chat and GameData recipes: several calls doing one task, for the
-- Recipes sections and the generated api-examples files. Rolling and sending
-- chat are functions you call.
do
ApiExplorerRegistry.AddRecipes("Loot", [[
Loot reads the need/greed window's slots (item, quantity, HQ, roll state and result, time left,
materia and dyes) and rolls on them. `Loot.CanRoll` applies the window's rules (Need only while
Need is offered); `Loot.Roll` sends the choice and the server's result arrives later in the slot.
Most tasks start with `Loot.GetItem(slot)` for slots 1 to `Loot.SlotCount`, or `Loot.FindItem`.]], {
    {
        id = "LootSlots",
        title = "Read the need/greed slots",
        summary = "Every slot with item, quantity, roll state, result and time left, its materia and dyes, and a lookup by item.",
        uses = { "Loot.GetItem", "Api.LootItem:GetMateria", "Api.LootItem:GetStains", "Loot.FindItem", "Loot.CanRoll" },
        safe = true,
        needs = "character",
        expect = "^Loot: %d+ items",
        example = [[
local lines = {}
for slot = 1, Loot.SlotCount do
    local item = Loot.GetItem(slot)
    if item then
        local materiaId = item:GetMateria(1)
        local stain = item:GetStains()
        lines[#lines + 1] = string.format("%d: %s x%d%s, state %s, result %s, %.0f s left, need allowed %s, materia %s, dye %s",
            slot, Items.GetItemName(item.ItemId) or tostring(item.ItemId), item.Quantity or 0, item.IsHQ and " HQ" or "",
            tostring(item.RollState), tostring(item.RollResult), item.TimeRemaining or 0,
            tostring(Loot.CanRoll(slot, Loot.RollType.Need)), tostring(materiaId), tostring(stain))
    end
end
log(string.format("Loot: %d items %s", #lines, table.concat(lines, "; ")))
local first = Loot.GetItem(1)
if first then
    log("First item again by ID: slot " .. tostring((Loot.FindItem(first.ItemId) or {}).Index))
end]],
    },
    {
        id = "RollAll",
        title = "Roll on every open slot",
        summary = "A function that needs what the job can wear, greeds the rest and passes when nothing else is offered.",
        uses = { "Loot.GetItem", "Loot.CanRoll", "Loot.Roll" },
        example = [[
-- wants(itemId) -> true for items worth Need, such as gear the current job can wear.
local function RollOpenSlots(wants)
    for slot = 1, Loot.SlotCount do
        local item = Loot.GetItem(slot)
        if item and item.RollState ~= Loot.RollState.Rolled then
            local choice = Loot.RollType.Pass
            if wants(item.ItemId) and Loot.CanRoll(slot, Loot.RollType.Need) then
                choice = Loot.RollType.Need
            elseif Loot.CanRoll(slot, Loot.RollType.Greed) then
                choice = Loot.RollType.Greed
            end
            Loot.Roll(slot, choice) -- one slot per call; Stale when the slot changed this update
            return true
        end
    end
    return false
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Chat", [[
Chat reads the retained chat history (the last 128 lines with channel, sender and text), sends
text or slash commands through the chat box, adds local lines only you see, and strips game
markup from names (`Chat.GetPlainText`). New lines also arrive as `Event.Chat.NewMessage`.
Most tasks start with `Chat.History.GetCursor` and `Chat.History.GetSince(cursor)` to read only
the lines since the last check.]], {
    {
        id = "ReadChat",
        title = "Read new chat lines",
        summary = "The number of retained lines, the newest cursor, the last line with its channel and plain sender, and the lines after a cursor.",
        uses = { "Api.Chat.History.GetCount", "Api.Chat.History.GetCursor", "Api.Chat.History.GetAt",
            "Api.Chat.History.GetSince", "Chat.GetPlainText" },
        safe = true,
        needs = "character",
        expect = "^Chat: %d+ lines",
        example = [[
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
log("Lines in the last 5 cursors: " .. seen)]],
    },
    {
        id = "SendChat",
        title = "Send a command and post a local note",
        summary = "Functions that send a slash command, add a line only you see, and send a PvP quick chat.",
        uses = { "Chat.Send", "Chat.AppendLocalMessage", "Chat.SendPvPQuickChat" },
        example = [[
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
end]],
    },
})

ApiExplorerRegistry.AddRecipes("GameData", [[
GameData reads the game's static sheets from Data.bin (Item, Action, Quest, TerritoryType ...):
rows by ID, pages, subrows, prepared indexes and text search. `GameData.GetCachedRow(sheet, id)` is
the usual read: shared and copied once. The native readers (`GetRow`, `GetPage`, `FindRows`,
`SearchText`) return new tables; name the fields of wide sheets. `GameData.Describe(sheet)` lists a
sheet's fields and indexes. Data.bin matches one game build and client language.]], {
    {
        id = "ReadSheets",
        title = "Read rows of a game sheet",
        summary = "The blob's build and language, the Item sheet's fields and indexes, one row cached and copied, a batch, a page with chosen fields, a text search, subrows and raw text.",
        uses = { "GameData.IsInitialized", "GameData.GetContext", "GameData.Describe", "GameData.GetCachedRow",
            "GameData.GetRow", "GameData.GetBatch", "GameData.GetPage", "GameData.SearchText", "GameData.FindRows",
            "GameData.GetSubrows", "GameData.GetRawString" },
        safe = true,
        expect = "^Data%.bin build %S+",
        example = [[
if not GameData.IsInitialized() then
    log("Data.bin build none: static data unavailable")
    return
end
local context = GameData.GetContext()
local sheet = GameData.Describe("Item")
log(string.format("Data.bin build %s, region %s, language %s; Item: %d rows, %d fields, indexes %s", tostring(context.Build),
    tostring(context.Region), tostring(context.Language), sheet.RowCount, #sheet.Fields, table.concat(sheet.Indexes, ", ")))
local FIRE_SHARD = 2 -- Item row 2: a stable ID
local cached = GameData.GetCachedRow("Item", FIRE_SHARD) -- shared, read-only
local copy = GameData.GetRow("Item", FIRE_SHARD) -- a new table you may change
local batch = GameData.GetBatch("Item", { 2, 3, 4 }, { "Name" })
local page = GameData.GetPage("Item", 0, 10, { "Name", "LevelItem" })
local found = GameData.SearchText("Item", "Name", cached.Name, 0, 5)
log(string.format("%s (copy %s), batch %d, page %d, search %d", cached.Name, tostring(copy.Name), #batch, #page, #found))
if sheet.Indexes[1] then
    local matches = GameData.FindRows("Item", sheet.Indexes[1], "1", 0, 3) -- key is decimal text
    log(string.format("Index %s key 1: %d rows", sheet.Indexes[1], #matches))
end
local shop = GameData.GetPage("GilShop", 0, 1)[1]
local wares = shop and GameData.GetSubrows("GilShopItem", shop.RowId, 0, 5) or {}
log(string.format("Gil shop %s sells %d items here; raw name %d bytes", tostring(shop and shop.RowId), #wares,
    #(GameData.GetRawString("Item", FIRE_SHARD, "Name") or "")))]],
    },
})
end
