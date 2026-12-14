# MinimalAddon

The four lifecycle callbacks (`OnLoad`, `OnUpdate`, `OnRender`, `OnUnload`), a
timer that runs every 5 seconds, and a diagnostic state.

## Load it

1. Copy this folder to `LuaMods/MinimalAddon/` next to `FFXIVMinionClient.exe`.
2. In the game, open the Addons page and load **MinimalAddon**. An agent
   connected to the launcher loads it with `minion_addon_load` (name
   `MinimalAddon`).

## What you see

- An alert "MinimalAddon loaded".
- Every 5 seconds the addon's state `status` updates with the seconds since
  loading, a report count and the character's X and Z position. Agents read it
  with `minion_addon_observations`.

## Files

| File | Content |
| --- | --- |
| `module.def` | Name, version and the Lua files in load order. |
| `main.lua` | The callbacks. |

The API is declared in `Data/AddonSdk/FFXIVMinion.d.lua`; MinionCore's addon
surfaces are in `Data/AddonSdk/MinionCore.md`.
