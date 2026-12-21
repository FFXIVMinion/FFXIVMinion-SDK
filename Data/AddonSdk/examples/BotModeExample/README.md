# BotModeExample

A custom bot mode in the MinionCore panel. It walks between points near where
it starts and reports what it does. It never fights (`allowsCombat = false`).

- **Own section in the picker** (`group`), "Walk example", with two choices:
  **Back and forth** (to one point and back, green glyph) and **Square**
  (around four corners, blue glyph).
- **Settings** in the panel under the mode card, in the same rows as
  MinionCore's own (`SettingRows` from API-Lib): Pause at each point (switch),
  Distance (yalms, 3 to 20), Direction (North, East, South, West). They are
  saved per character and locked while the mode runs. Agents read and change
  them through the mode's published settings.
- **Status rows**: State and Laps; the bar's drawer shows State. The Laps row
  has an icon button at its right end that resets the count
  (`SettingRows.IconButton`).
- **Tool row**: above the settings, one icon (a map) opens and closes the
  **Walk points** window (`section.tools` with `panel`); it is lit while the
  window shows. The window is the addon's own sidebar panel: it is listed
  under the sidebar's "All windows" and stays off the strip unless the player
  pins it.
- **Points on the mesh**: every point is taken from the navigation mesh and
  must be reachable from the start (`SamplePosition` of the controller's
  query). When the wanted direction is not (a wall, a bridge's edge), the
  other three directions are tried clockwise, then half the distance.
- **Clean stop**: Stop, another mode, a pause, a failed walk and the addon's
  unload all stop the navigation controller. Without a reachable point, or
  when a walk fails, the mode stops itself with a message.

## Load it

1. Copy this folder to `LuaMods/BotModeExample/` next to
   `FFXIVMinionClient.exe`.
2. In the game, open the Addons page and load **BotModeExample**. An agent
   connected to the launcher loads it with `minion_addon_load` (name
   `BotModeExample`).
3. Open the MinionCore panel, click the mode card and pick **Back and forth**
   or **Square** under "Walk example".
4. Press Start. Open ground works best; beside a wall or on a bridge the mode
   picks another direction or a shorter distance.

It needs the API-Lib with `SettingRows.IconButton`; with an older one the
addon does not load and the Addons page shows "BotModeExample needs API-Lib's
SettingRows".

## What you see

- Back and forth: the character walks `Distance` yalms in `Direction` (or the
  first reachable alternative) and back, pausing 2 seconds at each end while
  the switch is on. Laps counts each arrival back at the start.
- Square: the same distance along four sides, turning right.
- Walk points: one row per point ("x, y, z"; point 1 is the start), the point
  walked to in the accent color; "No points yet" before the first walk.
- State shows "Waiting for navigation" (until the mesh is ready), "Walking to
  point 2", "Pausing at point 2", "Paused" or "Stopped".
- Nothing reachable nearby: the alert "Walk example: No reachable point near
  here. Move to open ground." and the mode stops; State keeps the message.
- A walk that fails: the alert "Walk example: No route to point N (reason)"
  and the mode stops.
- Stop, a right-click pause on Start/Stop, or unloading the addon stops the
  character at once.

## Files

| File | Content |
| --- | --- |
| `settings.lua` | Per-character values in the addon's LocalDB (`character`, `key`, `value`). |
| `walk.lua` | The loop: points checked on the mesh, `Navigation.CreateController`, pause, stop. |
| `points.lua` | The tool window: a sidebar panel drawn in `OnRender`, its rows. |
| `main.lua` | `Modes.Register`, `Modes.SetChoices`, the section, its tool row and rows, published settings, `OnUnload`. |

Every surface it uses is described in `Data/AddonSdk/MinionCore.md`.
