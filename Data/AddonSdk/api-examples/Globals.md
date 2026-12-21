# Globals

Globals are what every addon file sees without a table: the lifecycle callbacks the runtime
calls (`OnLoad`, `OnUpdate`, `OnRender`, `OnUnload`), logging (`log`, `warn`, `err`, `dbg`),
`MonotonicNow` for timing, `require` for more files of the addon, and the sidebar panel
calls. Decide in `OnUpdate`, draw only in `OnRender`, and release what you own in
`OnUnload`. `_ADDON` holds the addon's name.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Write an addon with a sidebar window

The four callbacks, a throttled update, a window shown from the sidebar, extra files with require, and the log levels.

Changes game state. Uses `OnLoad`, `OnUpdate`, `OnRender`, `OnUnload`, `require`, `log`, `warn`, `err`, `dbg`, `MonotonicNow`, `RegisterSidebarPanel`, `UnregisterSidebarPanel`, `IsSidebarPanelVisible`, `SetSidebarPanelVisible`, `ToggleSidebarPanel`.

```lua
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
end
```

## Shown in recipes

- `log(...)`: Basic logging helpers. See recipe "Write an addon with a sidebar window".
- `warn(...)`: Writes one line at warning level. See recipe "Write an addon with a sidebar window".
- `err(...)`: Writes one line at error level. See recipe "Write an addon with a sidebar window".
- `dbg(...)`: Writes one line at debug level. See recipe "Write an addon with a sidebar window".
- `MonotonicNow()`: Same function as Core.MonotonicNow, kept global because most addon loops use it. See recipe "Write an addon with a sidebar window".
- `OnLoad()`: Called once after all of the addon's files ran. See recipe "Write an addon with a sidebar window".
- `OnUpdate()`: Called every update after the API caches, native events and the active combat routine, also while the game is minimized or the GUI is hidden; read game state and run logic here. See recipe "Write an addon with a sidebar window".
- `OnRender()`: Called right after OnUpdate, inside the ImGui frame, in updates that are drawn; draw windows here. See recipe "Write an addon with a sidebar window".
- `OnUnload(reason)`: Called once before the addon stops, on unload, reload or failure. See recipe "Write an addon with a sidebar window".
- `require(path)`: Runs one more Lua file of this addon, at most once per load: a later call for the same file returns true without running it again. See recipe "Write an addon with a sidebar window".
- `RegisterSidebarPanel(options)`: Registers the calling addon's sidebar panel. See recipe "Write an addon with a sidebar window".
- `UnregisterSidebarPanel(id)`: Removes a panel this addon registered. See recipe "Write an addon with a sidebar window".
- `IsSidebarPanelVisible(id)`: Reports whether a panel this addon owns is currently shown. See recipe "Write an addon with a sidebar window".
- `SetSidebarPanelVisible(id, visible)`: Shows or hides a panel this addon owns. See recipe "Write an addon with a sidebar window".
- `ToggleSidebarPanel(id)`: Inverts the visibility of a panel this addon owns. See recipe "Write an addon with a sidebar window".
