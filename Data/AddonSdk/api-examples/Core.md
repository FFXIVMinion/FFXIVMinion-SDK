# Core

Core describes this launch (addon name, account, region, start reason), the clocks, the
interface size and the profile settings other addons read (Lang, Profile). Most tasks start
with `Core.MonotonicNow` (durations and timeouts; also the global `MonotonicNow`) and
`Core.GetLocalTime` (dates for the player; Lua has no os table). Values that are not known
outside an addon or a launcher account, such as `Core.GetAddonName`, return nil.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Change the profile language

A function that switches the active profile's language, for a language picker.

Changes game state. Uses `Api.Lang.Set`, `Api.Lang.Get`.

```lua
-- language: a code such as "en", "de", "fr" or "ja"; false when invalid or without a profile.
local function SetLanguage(language)
    if Lang.Get() == language then
        return true
    end
    return Lang.Set(language)
end
```

### Describe this launch and its clocks

Region, locale, account and start reason, the wall clock and local time, the uptime clock, the interface size and the profile choices.

Read-only. Uses `Core.GetGameRegion`, `Core.GetLauncherLocale`, `Core.GetAddonName`, `Core.GetInstanceId`, `Core.GetGameAccountId`, `Core.GetStartReason`, `Core.Now`, `Core.GetLocalTime`, `Core.MonotonicNow`, `Core.GetFontSize`, `Core.GetUiScale`, `Core.GetCutsceneSkip`, `Api.Lang.Get`, `Api.Lang.GetText`, `Api.Profile.Login.Get`, `Api.Profile.Inventory.Get`, `Api.Profile.Reactions.Get`.

```lua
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
    tostring(login.Enabled), inventory.ActBelow, type(reactions)))
```

## Functions

### `Core.OpenWebsite(page)`

Opens a page of the FFXIVMinion website in the player's browser, such as the store from a "Get Premium" button.

```lua
if GUI.Button("Get Premium") then
    Core.OpenWebsite("store")
end
```

### `Api.Profile.Inventory.Set(settings)`

Replace the settings; missing fields take their defaults, a given Filters or Keep list replaces the defaults.

```lua
local settings = Profile.Inventory.Get()
settings.KeepHQ = true
Profile.Inventory.Set(settings)
```

### `Api.Profile.Login.Set(choice)`

Replace the choice; missing fields become 0, "" or false.

```lua
local choice = Profile.Login.Get()
choice.Enabled = false
Profile.Login.Set(choice)
```

### `Api.Profile.Reactions.Set(settings)`

Replace the settings; missing fields take their defaults.

```lua
local settings = Profile.Reactions.Get()
settings.HealBelow = 60
Profile.Reactions.Set(settings)
```

### `Core.ReloadLua()`

Requests a full Lua reload.

```lua
Core.ReloadLua()
```

### `Core.SetFontSize(fontSize)`

Sets the active profile's UI font size.

```lua
Core.SetFontSize(Core.FontSizes.Default)
```

### `Core.SetGameError(code)`

Tells the launcher which game error dialog is open.

```lua
Core.SetGameError(1015)
-- the dialog closed again:
Core.SetGameError(0)
```

### `Core.UnloadClient()`

Requests a client unload.

```lua
Core.UnloadClient()
```

## Shown in recipes

- `Core.GetLauncherLocale()`: Returns the launcher locale, such as `en-US`. See recipe "Describe this launch and its clocks".
- `Core.GetAddonName()`: Returns the name of the addon whose code runs, as the host loaded it (assigning _ADDON does not change it), or nil outside an addon (the developer console). See recipe "Describe this launch and its clocks".
- `Core.GetInstanceId()`: Returns the identifier of this running game process, or nil when absent. See recipe "Describe this launch and its clocks".
- `Core.GetGameAccountId()`: Returns the identifier of the launcher account card this game was started from. See recipe "Describe this launch and its clocks".
- `Core.GetStartReason()`: Returns why the launcher started this runtime: `manual` (the player or an agent launched the game or attached Minion), `reconnect` (the launcher attached Minion again by itself after a lost server connection) or `game_restart` (the launcher started the game again by itself after it closed unexpectedly). See recipe "Describe this launch and its clocks".
- `Core.GetGameRegion()`: Returns the game client region: `euna` (Global), `cn`, `kr` or `tw`. See recipe "Describe this launch and its clocks".
- `Core.Now()`: Wall-clock milliseconds since the Unix epoch. See recipe "Describe this launch and its clocks".
- `Core.GetLocalTime(unixSeconds)`: Returns the PC's local date and time for a Unix time, such as a file's `modified` time in Routines.List. See recipe "Describe this launch and its clocks".
- `Core.MonotonicNow()`: Host uptime in milliseconds, unaffected by system clock changes. See recipe "Describe this launch and its clocks".
- `Core.GetFontSize()`: Returns the active profile's UI font size in pixels. See recipe "Describe this launch and its clocks".
- `Core.GetCutsceneSkip()`: The Profile Manager's cutscene choice (General > Cutscenes): "Never", "WhileRunning" (while a bot mode runs; MinionCore leaves out Assist and Combat only) or "Always". See recipe "Describe this launch and its clocks".
- `Core.GetUiScale()`: Returns the interface scale factor currently applied to addon windows. See recipe "Describe this launch and its clocks".
- `Api.Lang.Get()`: Returns the active profile's language code, or `en` when there is no profile. See recipe "Change the profile language".
- `Api.Lang.Set(language)`: Sets the active profile's language (letters, digits, dashes or underscores); false when invalid or when there is no profile. See recipe "Change the profile language".
- `Api.Lang.GetText(key)`: Native UI translation of `key` in the active language (Data/Locale/<code>.txt), or nil. See recipe "Describe this launch and its clocks".
- `Api.Profile.Login.Get()`: A new table with the saved choice. See recipe "Describe this launch and its clocks".
- `Api.Profile.Inventory.Get()`: A new table with the saved settings. See recipe "Describe this launch and its clocks".
- `Api.Profile.Reactions.Get()`: A new table with the saved settings. See recipe "Describe this launch and its clocks".
