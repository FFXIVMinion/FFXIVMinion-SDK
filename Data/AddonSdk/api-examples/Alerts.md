# Alerts

Alerts shows short messages over the game in the runtime's own alert area (info, success,
warning, error), optionally sticky until the player closes them, and plays game UI sounds. Each
addon has its own alerts; they go away when it unloads.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Tell the player something

Functions that show a warning with a sound, a sticky error, close one alert, and clear all of the addon's alerts.

Changes game state. Uses `Alerts.Show`, `Alerts.PlaySound`, `Alerts.Dismiss`, `Alerts.Clear`.

```lua
local lastAlert

local function Warn(text)
    Alerts.PlaySound(37) -- <se.1>
    lastAlert = Alerts.Show(text, Alerts.Severity.Warning, 6)
    return lastAlert
end

-- Stays until the player clicks its X; shows the time and a copy button.
local function ReportFailure(text)
    return Alerts.Show(text, Alerts.Severity.Error, nil, true)
end

local function CloseLast()
    return lastAlert and Alerts.Dismiss(lastAlert)
end

local function CloseAll()
    Alerts.Clear()
end
```

## Shown in recipes

- `Alerts.Show(text, severity, seconds, sticky)`: Shows an alert. seconds is clamped to 0.5 to 30; default 4. See recipe "Tell the player something".
- `Alerts.Dismiss(id)`: Closes one alert by the ID Alerts.Show returned; false when it is already gone. See recipe "Tell the player something".
- `Alerts.Clear()`: Removes every alert of the calling addon. See recipe "Tell the player something".
- `Alerts.PlaySound(effectId)`: Plays a game UI sound through the game's own sound function, at the user's game volume. See recipe "Tell the player something".
