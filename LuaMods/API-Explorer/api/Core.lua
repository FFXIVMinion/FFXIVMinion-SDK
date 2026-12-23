-- General runtime functions: identity of this launch, clocks, interface size,
-- language, the profile and the account's features. The reads are live; the commands are reference
-- rows with examples and never run from here, except OpenWebsite from its button.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
CoreApiExplorer = {}

local group = {
    id = "Core",
    icon = Icons.Gears or Icons.Gear or Icons.Cube,
    source = "FFXIVMinion.d.lua / Core",
    summary = "This launch, clocks, interface size, language, profile settings and account features.",
    members = {},
}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description or "" }
end

-- Example feature names (one per MinionCore panel module, plus auto-restart,
-- which only the launcher reads); the server may send more. The live rows ask
-- for each of these only.
local knownFeatures = {
    "assist", "auto-restart", "community", "cosmic-exploration", "deep-dungeon", "duties", "fates", "gc-missions", "get-items",
    "gold-saucer", "hunting-log", "ishgard-restoration", "level-up", "leves", "ocean-fishing", "party-follow", "quests", "retainers",
    "societies", "travel", "workshop",
}

-- Joins the non-nil texts that describe(id) returns for the known features.
local function featureList(describe)
    local parts = {}
    for _, id in ipairs(knownFeatures) do
        parts[#parts + 1] = describe(id)
    end
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

-- { name, signature, summary, returns, read, parameters? }; read returns the live text.
-- Names without a dot live in the Core table; Lang and Addon keep their own tables.
local specs = {
    { "GetInstanceId", "Core.GetInstanceId(): string?", "Identifier of this running game; new for every launch.",
        { row("instanceId", "string?", "Nil without the launcher.") },
        function() return Core.GetInstanceId() end },
    { "GetGameAccountId", "Core.GetGameAccountId(): string?",
        "Launcher account card this game was started from; the same for every launch.",
        { row("gameAccountId", "string?", "Nil when not started from an account card.") },
        function() return Core.GetGameAccountId() end },
    { "GetStartReason", "Core.GetStartReason(): string", "Why the launcher started this runtime; the same after a Lua reload.",
        { row("reason", "string", "manual (player or agent), reconnect (attached again after a lost connection), game_restart (game started again after it closed unexpectedly) or unknown.") },
        function() return Core.GetStartReason() end },
    { "GetGameRegion", "Core.GetGameRegion(): string", "Game client region; regions can run different game versions.",
        { row("region", "string", "euna (Global), cn, kr or tw.") },
        function() return Core.GetGameRegion() end },
    { "GetLauncherLocale", "Core.GetLauncherLocale(): string?", "Launcher language, such as en-US.",
        { row("locale", "string?", "Nil without the launcher.") },
        function() return Core.GetLauncherLocale() end },
    { "GetAddonName", "Core.GetAddonName(): string?", "Name of the calling addon.",
        { row("name", "string?", "Nil outside an addon.") },
        function() return Core.GetAddonName() end },
    { "Now", "Core.Now(): integer", "Wall-clock milliseconds since 1970; follows clock changes.",
        { row("milliseconds", "integer", "Unix time in milliseconds.") },
        function() return Core.Now() end },
    { "GetLocalTime", "Core.GetLocalTime(unixSeconds?: integer): Api.LocalTime?", "The PC's local date and time for a Unix time; default now.",
        { row("time", "Api.LocalTime?", "year, month, day, hour, minute, second and weekday (1 Monday to 7 Sunday); nil when Windows cannot convert it.") },
        function()
            local time = Core.GetLocalTime()
            return time and string.format("%04d-%02d-%02d %02d:%02d:%02d, weekday %d", time.year, time.month, time.day, time.hour, time.minute, time.second, time.weekday)
        end,
        { row("unixSeconds", "integer?", "Seconds since 1970, 0 to 32535215999; default now.") } },
    { "MonotonicNow", "Core.MonotonicNow(): integer", "Milliseconds since the host started; use it for timeouts. Also global as MonotonicNow.",
        { row("milliseconds", "integer", "Host uptime.") },
        function() return Core.MonotonicNow() end },
    { "GetFontSize", "Core.GetFontSize(): number", "Profile font size in pixels.",
        { row("pixels", "number", "Font size.") },
        function() return Core.GetFontSize() end },
    { "GetCutsceneSkip", "Core.GetCutsceneSkip(): string", "Profile Manager cutscene choice (General > Cutscenes).",
        { row("choice", "string", "Never, WhileRunning (while a bot mode runs) or Always.") },
        function() return Core.GetCutsceneSkip() end },
    { "GetUiScale", "Core.GetUiScale(): number", "Scale applied to addon windows.",
        { row("scale", "number", "1.0 is unscaled.") },
        function() return Core.GetUiScale() end },
    { "Lang.Get", "Lang.Get(): string", "Profile language code.",
        { row("language", "string", "Such as en or de.") },
        function() return Lang.Get() end },
    { "Addon.HasFeature", "Addon.HasFeature(featureId: string): boolean",
        "Whether the account may use a named feature now; the server decides, and the answer can change while the game runs. The value checks an example list of features; the server may send more.",
        { row("enabled", "boolean", "False for an unknown, locked, ended or non-string name.") },
        function() return featureList(function(id) return Addon.HasFeature(id) and id or nil end) end,
        { row("featureId", "string", "Such as quests or duties: 1 to 32 bytes of a-z, 0-9 and -.") } },
    { "Addon.FeatureState", "Addon.FeatureState(featureId: string): 'on'|'premium'|'off'",
        "How a named feature stands for this account. The value lists the example features that are premium.",
        { row("state", "'on'|'premium'|'off'", "on: HasFeature is true; premium: not owned or ended; off: off for everyone, unknown or not a string.") },
        function() return featureList(function(id) return Addon.FeatureState(id) == "premium" and id or nil end) end,
        { row("featureId", "string", "Feature name, as for Addon.HasFeature.") } },
    { "Addon.FeatureEndsIn", "Addon.FeatureEndsIn(featureId: string): integer?",
        "Seconds until an enabled feature switches off. The value checks the same example list.",
        { row("seconds", "integer?", "Nil when the feature is off or has no known end.") },
        function()
            return featureList(function(id)
                local seconds = Addon.FeatureEndsIn(id)
                return seconds and (id .. " " .. tostring(seconds) .. " s") or nil
            end)
        end,
        { row("featureId", "string", "Feature name, as for Addon.HasFeature.") } },
    { "Addon.TrialEndsIn", "Addon.TrialEndsIn(): integer?",
        "Seconds until the Premium trial ends; its features are on only for the game account it started on.",
        { row("seconds", "integer?", "Nil when no trial feature is on now (no trial, ended, or another or no game account logged in).") },
        function() return Addon.TrialEndsIn() end },
}

local function fontSizesText()
    local sizes = Core.FontSizes
    return tostring(sizes.Minimum) .. " to " .. tostring(sizes.Maximum) .. ", default " .. tostring(sizes.Default)
end

specs[#specs + 1] = { "FontSizes", "Core.FontSizes: Api.FontSizes", "Accepted font sizes for SetFontSize.",
    { row("sizes", "Api.FontSizes", "Minimum, Maximum and Default in pixels.") }, fontSizesText }

for _, spec in ipairs(specs) do
    local id = "Core." .. spec[1]
    group.members[#group.members + 1] = {
        id = id, name = spec[1], kind = spec[1] == "FontSizes" and "read-only table" or "function",
        signature = spec[2], summary = spec[3], parameters = spec[6], returns = spec[4],
        liveKey = id,
    }
end

group.members[#group.members + 1] = {
    id = "Core.SetFontSize", name = "SetFontSize", kind = "function",
    signature = "Core.SetFontSize(fontSize: number): boolean",
    summary = "Change the profile font size for the running client.",
    parameters = { row("fontSize", "number", "Pixels within Core.FontSizes.") },
    returns = { row("accepted", "boolean", "False without a profile or outside Core.FontSizes.") },
    sideEffect = "Saved in the profile; every window resizes.",
    command = true,
    example = "Core.SetFontSize(Core.FontSizes.Default)",
}
local websitePages = { "store", "account" }
group.members[#group.members + 1] = {
    id = "Core.OpenWebsite", name = "OpenWebsite", kind = "function", action = "openWebsite", command = true,
    signature = "Core.OpenWebsite(page: 'store'|'account'): boolean",
    summary = "Open a page of the FFXIVMinion website in the player's browser.",
    parameters = { row("page", "'store'|'account'", "Website page; raises for any other value.") },
    returns = { row("opened", "boolean", "False within 5 seconds of the last open or when the browser cannot start.") },
    sideEffect = "A browser tab opens; at most one per 5 seconds for all addons.",
    example = [[
if GUI.Button("Get Premium") then
    Core.OpenWebsite("store")
end]],
}
group.members[#group.members + 1] = {
    id = "Core.ReloadLua", name = "ReloadLua", kind = "function",
    signature = "Core.ReloadLua()",
    summary = "Reload every addon; the reload happens after the call returns.",
    sideEffect = "Every addon unloads and loads again.",
    command = true,
    example = "Core.ReloadLua()",
}
group.members[#group.members + 1] = {
    id = "Core.UnloadClient", name = "UnloadClient", kind = "function",
    signature = "Core.UnloadClient()",
    summary = "Unload the client from the game; the unload happens after the call returns.",
    sideEffect = "All addons stop and the client leaves the game.",
    command = true,
    example = "Core.UnloadClient()",
}
group.members[#group.members + 1] = {
    id = "Core.SetGameError", name = "SetGameError", kind = "function",
    signature = "Core.SetGameError(code: integer)",
    summary = "Tell the launcher which game error dialog is open.",
    parameters = { row("code", "integer", "Error number shown in the dialog, such as 1015; 0 when none is open. 0 to 999999.") },
    sideEffect = "When the game closes, the launcher shows the last code on its account.",
    failure = "Raises for a code that is not a whole number from 0 to 999999.",
    command = true,
    example = [[
Core.SetGameError(1015)
-- the dialog closed again:
Core.SetGameError(0)]],
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Login.Get", name = "Profile.Login.Get", kind = "function",
    signature = "Profile.Login.Get(): Api.Profile.LoginChoice",
    summary = "Auto login choice of this game account, saved in the profile.",
    returns = { row("choice", "Api.Profile.LoginChoice",
        "Enabled, DataCenterId, WorldId, CharacterName and HomeWorldId.") },
    liveKey = "Core.Profile.Login.Get",
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Login.Set", name = "Profile.Login.Set", kind = "function",
    signature = "Profile.Login.Set(choice: Api.Profile.LoginChoice): boolean",
    summary = "Replace the auto login choice of this game account.",
    parameters = { row("choice", "Api.Profile.LoginChoice", "Missing fields become 0, \"\" or false.") },
    returns = { row("saved", "boolean", "False when the profile cannot save it.") },
    sideEffect = "MinionCore's login window sets it.",
    failure = "Raises for row IDs outside 0 to 65535 or a name over 32 bytes.",
    command = true,
    example = [[
local choice = Profile.Login.Get()
choice.Enabled = false
Profile.Login.Set(choice)]],
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Inventory.Get", name = "Profile.Inventory.Get", kind = "function",
    signature = "Profile.Inventory.Get(): Api.Profile.InventorySettings",
    summary = "Bag room settings of the profile (Profile Manager > Inventory): what bot modes sell.",
    returns = { row("settings", "Api.Profile.InventorySettings",
        "ActBelow, KeepHQ, KeepSpiritbond, KeepMaterials, EatFood, UseItems, WearBestGear, MarketMinGil, KeepGil, GearGilPercent, GearMaxGil, Filters (Enabled, Category, Level any/below/upto/superseded, MaxItemLevel, MaxRarity, Source, Outcome, Unique, Name), Keep, AlwaysSell, AlwaysUse, MarketItems and VendorItems.") },
    liveKey = "Core.Profile.Inventory.Get",
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Inventory.Set", name = "Profile.Inventory.Set", kind = "function",
    signature = "Profile.Inventory.Set(settings: Api.Profile.InventorySettings): boolean",
    summary = "Replace the profile's bag room settings.",
    parameters = { row("settings", "Api.Profile.InventorySettings", "Missing fields take their defaults; a given Filters or Keep list replaces the defaults.") },
    returns = { row("saved", "boolean", "False when the profile cannot save them.") },
    sideEffect = "Every character on the profile uses them.",
    failure = "Raises for values out of range, more than 32 filters or more than 1000 items in a list.",
    command = true,
    example = [[
local settings = Profile.Inventory.Get()
settings.KeepHQ = true
Profile.Inventory.Set(settings)]],
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Reactions.Get", name = "Profile.Reactions.Get", kind = "function",
    signature = "Profile.Reactions.Get(): Api.Profile.ReactionSettings",
    summary = "Reaction settings of the profile (Profile Manager > General > Reactions).",
    returns = { row("settings", "Api.Profile.ReactionSettings",
        "HealBelow and MitigateBelow: percent of max HP for a self heal or mitigation; GoSound: a sound on the fight guide's Go now; DutySupportNoKnockback: no knockbacks in duties with NPC companions only.") },
    liveKey = "Core.Profile.Reactions.Get",
}
group.members[#group.members + 1] = {
    id = "Core.Profile.Reactions.Set", name = "Profile.Reactions.Set", kind = "function",
    signature = "Profile.Reactions.Set(settings: Api.Profile.ReactionSettings): boolean",
    summary = "Replace the profile's reaction settings.",
    parameters = { row("settings", "Api.Profile.ReactionSettings", "Missing fields take their defaults: 75, 65, false and true.") },
    returns = { row("saved", "boolean", "False when the profile cannot save them.") },
    sideEffect = "Every character on the profile uses them; MinionCore reads them again within a second.",
    failure = "Raises unless HealBelow and MitigateBelow are whole numbers from 1 to 95 and GoSound and DutySupportNoKnockback are booleans.",
    command = true,
    example = [[
local settings = Profile.Reactions.Get()
settings.HealBelow = 60
Profile.Reactions.Set(settings)]],
}

ApiExplorerRegistry.Register(group)

local function formatValue(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    return tostring(value)
end

local function readLogin()
    local login = Profile.Login.Get()
    if login.DataCenterId == 0 and login.CharacterName == "" then
        return login.Enabled and "On, nothing chosen" or "Nothing chosen"
    end
    return (login.Enabled and "On" or "Off") .. ", data center " .. tostring(login.DataCenterId) ..
        ", world " .. tostring(login.WorldId) .. ", " ..
        (login.CharacterName ~= "" and login.CharacterName or "no character")
end

local function readInventory()
    local settings = Profile.Inventory.Get()
    local enabled = 0
    local superseded = 0
    for _, filter in ipairs(settings.Filters) do
        if filter.Enabled then
            enabled = enabled + 1
            if filter.Level == "superseded" then
                superseded = superseded + 1
            end
        end
    end
    return string.format("Sell below %d free; %d of %d filters on, %d superseded; keep %d, always sell %d",
        settings.ActBelow, enabled, #settings.Filters, superseded, #settings.Keep, #settings.AlwaysSell)
end

local function readReactions()
    local settings = Profile.Reactions.Get()
    return string.format("Heal below %d%%, mitigate below %d%%; Go now sound %s; no knockback in Duty Support %s", settings.HealBelow, settings.MitigateBelow,
        settings.GoSound and "on" or "off", settings.DutySupportNoKnockback and "on" or "off")
end

function CoreApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Core" then
        return
    end
    for _, spec in ipairs(specs) do
        local id = "Core." .. spec[1]
        local ok, value = app:CheckedCall("Core", id, spec[5])
        app.live[id] = ok and formatValue(value) or "Unavailable"
    end
    local ok, text = app:CheckedCall("Core", "Core.Profile.Login.Get", readLogin)
    app.live["Core.Profile.Login.Get"] = ok and text or "Unavailable"
    ok, text = app:CheckedCall("Core", "Core.Profile.Inventory.Get", readInventory)
    app.live["Core.Profile.Inventory.Get"] = ok and text or "Unavailable"
    ok, text = app:CheckedCall("Core", "Core.Profile.Reactions.Get", readReactions)
    app.live["Core.Profile.Reactions.Get"] = ok and text or "Unavailable"
end

-- OpenWebsite is the only call here that runs, and only from its button.
function CoreApiExplorer.Create(app, state)
    state.websitePage = 0
    state.lastResult = ""
end

function CoreApiExplorer.Apply(app, state, pending)
    if pending.websitePage ~= nil then state.websitePage = math.max(0, math.min(#websitePages - 1, pending.websitePage)) end
end

function CoreApiExplorer.Execute(app, state, action)
    if action ~= "openWebsite" then
        return
    end
    local ok, opened = app:CheckedCall("Core", "Core.OpenWebsite", Core.OpenWebsite, websitePages[state.websitePage + 1])
    state.lastResult = ok and app:ReturnsResult("Core", action, opened) or App.FormatResult(opened)
end

group.inputs = {
    openWebsite = { { key = "websitePage", label = "page", type = "choice", options = websitePages } },
}

group.refresh = CoreApiExplorer.Refresh
group.create = CoreApiExplorer.Create
group.apply = CoreApiExplorer.Apply
group.execute = CoreApiExplorer.Execute
end
