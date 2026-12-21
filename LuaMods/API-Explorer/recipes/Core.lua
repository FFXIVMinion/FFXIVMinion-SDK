-- Core recipes, and the recipes of the tables without their own page (Globals,
-- LocalDB, Addon), for the Recipes section and the generated api-examples
-- files. Writes are functions you call.
do
ApiExplorerRegistry.AddRecipes("Core", [[
Core describes this launch (addon name, account, region, start reason), the clocks, the
interface size and the profile settings other addons read (Lang, Profile). Most tasks start
with `Core.MonotonicNow` (durations and timeouts; also the global `MonotonicNow`) and
`Core.GetLocalTime` (dates for the player; Lua has no os table). Values that are not known
outside an addon or a launcher account, such as `Core.GetAddonName`, return nil.]], {
    {
        id = "LaunchInfo",
        title = "Describe this launch and its clocks",
        summary = "Region, locale, account and start reason, the wall clock and local time, the uptime clock, the interface size and the profile choices.",
        uses = { "Core.GetGameRegion", "Core.GetLauncherLocale", "Core.GetAddonName", "Core.GetInstanceId",
            "Core.GetGameAccountId", "Core.GetStartReason", "Core.Now", "Core.GetLocalTime", "Core.MonotonicNow",
            "Core.GetFontSize", "Core.GetUiScale", "Core.GetCutsceneSkip", "Api.Lang.Get", "Api.Lang.GetText",
            "Api.Profile.Login.Get", "Api.Profile.Inventory.Get", "Api.Profile.Reactions.Get" },
        safe = true,
        expect = "^Region %a+",
        example = [[
log(string.format("Region %s, launcher locale %s, language %s, addon %s, start %s", Core.GetGameRegion(),
    tostring(Core.GetLauncherLocale()), Lang.Get(), tostring(Core.GetAddonName()), Core.GetStartReason()))
-- The instance ID changes every launch; key saved data by the game account ID.
log(string.format("Instance %s, game account %s", tostring(Core.GetInstanceId()), tostring(Core.GetGameAccountId())))
local now = Core.GetLocalTime() -- Lua has no os table
local unixSeconds = math.floor(Core.Now() / 1000)
log(string.format("Local time %04d-%02d-%02d %02d:%02d (Unix %d), uptime %d ms", now.year, now.month, now.day, now.hour,
    now.minute, unixSeconds, Core.MonotonicNow()))
log(string.format("Font %s px, UI scale %.2f, cutscenes %s", tostring(Core.GetFontSize()), Core.GetUiScale(),
    Core.GetCutsceneSkip()))
-- A native UI string in the profile language, with the English text as fallback.
local stopText = Lang.GetText("Stop") or "Stop"
local login = Profile.Login.Get()
local inventory = Profile.Inventory.Get()
local reactions = Profile.Reactions.Get()
log(string.format("'%s'; auto login %s; sell below %d free slots; reaction settings %s", stopText,
    tostring(login.Enabled), inventory.ActBelow, type(reactions)))]],
    },
    {
        id = "ProfileLanguage",
        title = "Change the profile language",
        summary = "A function that switches the active profile's language, for a language picker.",
        uses = { "Api.Lang.Set", "Api.Lang.Get" },
        example = [[
-- language: a code such as "en", "de", "fr" or "ja"; false when invalid or without a profile.
local function SetLanguage(language)
    if Lang.Get() == language then
        return true
    end
    return Lang.Set(language)
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Core", [[
Globals are what every addon file sees without a table: the lifecycle callbacks the runtime
calls (`OnLoad`, `OnUpdate`, `OnRender`, `OnUnload`), logging (`log`, `warn`, `err`, `dbg`),
`MonotonicNow` for timing, `require` for more files of the addon, and the sidebar panel
calls. Decide in `OnUpdate`, draw only in `OnRender`, and release what you own in
`OnUnload`. `_ADDON` holds the addon's name.]], {
    {
        id = "AddonSkeleton",
        title = "Write an addon with a sidebar window",
        summary = "The four callbacks, a throttled update, a window shown from the sidebar, extra files with require, and the log levels.",
        uses = { "OnLoad", "OnUpdate", "OnRender", "OnUnload", "require", "log", "warn", "err", "dbg", "MonotonicNow",
            "RegisterSidebarPanel", "UnregisterSidebarPanel", "IsSidebarPanelVisible", "SetSidebarPanelVisible",
            "ToggleSidebarPanel" },
        example = [[
-- main.lua, listed last in module.def Files=. Globals stay in this addon's environment.
local nextCheck = 0
local status = "starting"

function OnLoad()
    -- Runs once after every listed file ran. require loads one more file, once.
    if not require("helpers/format") then
        warn("helpers/format.lua is missing")
    end
    -- color tints the glyph; iconId (a game icon) or image (a PNG of the addon) replace it.
    if not RegisterSidebarPanel({ title = "My addon", tooltip = "Status of my addon", icon = Icons.Robot, color = "teal" }) then
        err("No sidebar panel")
    end
    log("Loaded " .. _ADDON)
end

function OnUpdate()
    -- Every update, also minimized. Throttle work with the millisecond clock.
    local now = MonotonicNow()
    if now < nextCheck then
        return
    end
    nextCheck = now + 1000
    local player = Entities.GetPlayer()
    status = player and ("HP " .. player.Hp) or "no character"
    dbg("status: " .. status) -- debug level, hidden by default
end

function OnRender()
    if not IsSidebarPanelVisible() then
        return
    end
    local open, visible = GUI.Begin("My addon###" .. _ADDON, true)
    if not open then
        SetSidebarPanelVisible(_ADDON, false)
        return
    end
    if visible then
        GUI.Text(status)
        if GUI.Button("Hide") then
            ToggleSidebarPanel()
        end
    end
    GUI.End()
end

function OnUnload(reason)
    -- Panels, events and databases are released after this returns; stop movement here.
    UnregisterSidebarPanel()
    log("Unloading " .. _ADDON .. ": " .. reason)
end]],
    },
}, "Globals")

ApiExplorerRegistry.AddRecipes("Core", [[
LocalDB is SQLite storage owned by the addon: up to 8 databases per addon, opened by name
with `LocalDB.Open`, optionally encrypted for the Windows user. `database:Execute` runs a
statement that returns no rows; `database:Prepare` gives a statement to bind, step and read.
Read settings once in `OnLoad` and write only when a value changes, never every update.
Every call raises on an SQL error.]], {
    {
        id = "SaveRecords",
        title = "Store and read records in an addon database",
        summary = "Create a table, insert rows in one transaction, read them back with column names and types, and close.",
        uses = { "LocalDB.Open", "Api.AddonDatabase:Execute", "Api.AddonDatabase:Begin", "Api.AddonDatabase:Commit",
            "Api.AddonDatabase:Rollback", "Api.AddonDatabase:Prepare", "Api.AddonDatabase:LastInsertId",
            "Api.AddonDatabase:GetChanges", "Api.AddonDatabase:Close", "Api.DatabaseStatement:Bind",
            "Api.DatabaseStatement:BindInt64", "Api.DatabaseStatement:BindBlob", "Api.DatabaseStatement:Step",
            "Api.DatabaseStatement:Reset", "Api.DatabaseStatement:Iterate", "Api.DatabaseStatement:GetValue",
            "Api.DatabaseStatement:GetValues", "Api.DatabaseStatement:GetColumnCount",
            "Api.DatabaseStatement:GetColumnName", "Api.DatabaseStatement:GetColumnType", "Api.DatabaseStatement:Close" },
        example = [[
local database

-- Call from OnLoad: creates the file on first use.
local function OpenSales()
    database = LocalDB.Open("sales") -- LocalDB.Open("sales", true) encrypts it
    database:Execute([=[CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY, itemId INTEGER, quantity INTEGER, gil REAL, buyer TEXT, contentId INTEGER, note BLOB)]=])
end

-- sales: { { itemId = 5106, quantity = 99, gil = 1200, buyer = "Name", contentId = "18014398509481984" }, ... }
local function SaveSales(sales)
    database:Begin()
    local ok, failure = pcall(function()
        local insert = database:Prepare(
            "INSERT INTO sales (itemId, quantity, gil, buyer, contentId, note) VALUES (?, ?, ?, ?, ?, ?)")
        for _, sale in ipairs(sales) do
            insert:Bind(1, sale.itemId)
            insert:Bind(2, sale.quantity)
            insert:Bind(3, sale.gil)
            insert:Bind(4, sale.buyer)
            insert:BindInt64(5, sale.contentId) -- above 2^53: exact decimal text
            insert:BindBlob(6, "\0raw")
            insert:Step()
            insert:Reset() -- bind and step again
        end
        insert:Close()
    end)
    if not ok then
        database:Rollback()
        error(failure)
    end
    database:Commit()
    return database:LastInsertId(), database:GetChanges()
end

local function PrintSales(itemId)
    local query = database:Prepare("SELECT itemId, quantity, gil, buyer FROM sales WHERE itemId = ?")
    query:Bind(1, itemId)
    local header = {}
    for column = 1, query:GetColumnCount() do
        header[column] = query:GetColumnName(column)
    end
    log(table.concat(header, ", "))
    for _, row in query:Iterate() do
        local id, quantity, gil, buyer = row:GetValues()
        local isText = row:GetColumnType(4) == DatabaseColumnType.Text
        log(string.format("%d x %d for %s gil to %s (%s)", id, quantity, tostring(gil), tostring(buyer),
            isText and "named" or "no name"))
    end
    query:Reset()
    if query:Step() then
        log("First quantity: " .. tostring(query:GetValue(2)))
    end
    query:Close()
end

-- Call from OnUnload, or let the runtime close it after OnUnload returns.
local function CloseSales()
    database:Close()
end]],
    },
}, "LocalDB")

ApiExplorerRegistry.AddRecipes("Core", [[
Addon holds services of the addon's own environment: the account's features (Premium,
trial), diagnostics the launcher's agent tools read (`Addon.SetState`, `Addon.Report`,
`Addon.Log`) and values a provider addon shares with its consumers. The server decides an
account's features and the answer can change while the game runs (a trial or an event ends),
so check when a run starts. Not available in the developer console.]], {
    {
        id = "Features",
        title = "Gate a feature on the account",
        summary = "Whether a feature is on, Premium or off, when it ends, and the trial's time left, for a lock badge or a Get Premium button.",
        uses = { "Addon.HasFeature", "Addon.FeatureState", "Addon.FeatureEndsIn", "Addon.TrialEndsIn" },
        example = [[
-- Feature names follow the MinionCore modules: "quests", "duties", "level-up" ...
local function DescribeFeature(featureId)
    if Addon.HasFeature(featureId) then
        local seconds = Addon.FeatureEndsIn(featureId)
        return seconds and string.format("on for %d more days", math.ceil(seconds / 86400)) or "on"
    end
    local state = Addon.FeatureState(featureId) -- "premium": the account lacks it; "off": off for everyone
    local trial = Addon.TrialEndsIn()
    return state .. (trial and string.format(", trial ends in %d h", math.ceil(trial / 3600)) or "")
end]],
    },
    {
        id = "Diagnostics",
        title = "Report diagnostics to the agent tools",
        summary = "A state snapshot, an assertion result and a log line that the launcher's addon tools show.",
        uses = { "Addon.SetState", "Addon.Report", "Addon.Log" },
        example = [[
-- At most 16 string pairs; 32 Addon.Log lines per minute.
local function ReportRun(step, itemCount, expectedCount)
    Addon.SetState("run", "running", "step " .. step, { step = tostring(step), items = tostring(itemCount) })
    local status = itemCount == expectedCount and "pass" or "fail"
    Addon.Report("item count after step " .. step, status, tostring(itemCount), tostring(expectedCount))
    if status == "fail" then
        Addon.Log("warn", string.format("Step %d: %d items, expected %d", step, itemCount, expectedCount))
    end
end]],
    },
    {
        id = "SharedValue",
        title = "Share a value between a provider and its consumer",
        summary = "A provider addon publishes one value for a product; the consumer reads it.",
        uses = { "Addon.ShareWith", "Addon.GetShared" },
        example = [[
local PRODUCT = "00000000-0000-0000-0000-000000000000" -- the consumer's product UUID

-- In the provider: once; a second call keeps the first value.
local function Publish(api)
    return Addon.ShareWith(PRODUCT, api)
end

-- In the consumer: nil until the provider published.
local function ReadProvider(providerProduct)
    return Addon.GetShared(providerProduct)
end]],
    },
}, "Addon")
end
