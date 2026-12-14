# SidePanelExample

A window of its own in the sidebar: the character's name and position with a
"Copy position" button, and the target's name and distance behind a "Show
target" checkbox that is saved in the addon's own database.

## Load it

1. Copy this folder to `LuaMods/SidePanelExample/` next to
   `FFXIVMinionClient.exe`.
2. In the game, open the Addons page and load **SidePanelExample**. An agent
   connected to the launcher loads it with `minion_addon_load` (name
   `SidePanelExample`).

## What you see

- A sidebar entry "Side panel example" with a compass glyph. A click opens the
  window; its close button or a second click hides it.
- The window shows the character's name and X, Y, Z. "Copy position" puts them
  on the clipboard.
- With "Show target" on, the target's name and distance in yalms, or "No
  target". The checkbox keeps its state after a reload.

## How it works

| Part | Where |
| --- | --- |
| Sidebar entry | `RegisterSidebarPanel` in `OnLoad`. |
| Window | `OnRender`: drawn only while `IsSidebarPanelVisible`; closing it calls `SetSidebarPanelVisible(id, false)`. |
| Saved value | `LocalDB.Open("settings")`, read once in `OnLoad`, written on change. |
| Cleanup | `OnUnload` closes the database. The panel and its window leave with the addon. |

A window belongs to tools such as an editor or a list. A bot mode's Start,
Stop and settings belong in the MinionCore panel: see `BotModeExample`.
