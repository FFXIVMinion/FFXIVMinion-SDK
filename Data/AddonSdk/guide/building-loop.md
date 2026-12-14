# Building loop

Purpose: the exact edit, load, observe and fix cycle for one local addon, with the MCP calls and what each answer means.

Startup (launch, attach, wait for `in_game`) is in [AGENTS.md](../../../AGENTS.md#starting-a-game-through-mcp). This file starts with a ready game.

## Identity of every change

- Every changing tool needs `instanceId`, `session` and `luaGeneration` from a
  fresh `minion_runtime_status` job result. Read it again after any reload,
  reset, unload or reinjection: a reload raises `luaGeneration`; a new runtime
  has a new `session` and its generation starts over.
- A refusal such as `stale_session` or `stale_lua_generation` sent nothing.
  Read status again; do not retry with the old pair.
- After a launcher restart old job receipts are gone. Read launcher and
  runtime status before deciding anything.

## The cycle

1. **Edit** `LuaMods/<Name>/` with your file tools. Keep `module.def` and
   `Files=` in sync with the files you add.
2. **Load or reload.**
   - Not loaded yet: `minion_addon_load` with `addonName`. It also loads the
     addon's enabled local dependencies. A profile that disables the addon
     refuses the load; enable it with `minion_set_addon_enabled` (applies at
     the next safe reset).
   - Loaded: `minion_addon_reload` (unloads, loads from disk). Only this
     addon restarts.
   - `minion_reset_lua_state` with `variant` `addons` rebuilds all local
     addons; `full` and `minion_reload_lua` rebuild everything, protected
     addons and MinionCore included. Both stop a running mode. Use them only
     when an addon reload cannot do the job, and only after reading
     `minion_plans` status and `minion_modes`.
3. **Poll the job.** `result.success: false` is a refusal with a reason; a
   timeout leaves the outcome unknown: read status, never repeat the call.
4. **Diagnostics.** `minion_lua_diagnostics` with `addonName` and the new
   `luaGeneration`. Rows carry file, line and `loadId`. Page with
   `afterSequence`. The log keeps recent rows only and drops old ones; read it
   while the fault happens. A missing row proves nothing.
5. **Inventory.** `minion_addon_inventory` shows load state and the first
   failure code (missing dependency, failed file). `minion_addon_manager`
   shows enabled state, source and quarantine.
6. **Observations.** `minion_addon_observations` returns your
   `Addon.SetState` state, `Addon.Report` checks, the `loadId` and the source
   hashes. Compare the hashes with your files to confirm the code you edited
   is the code that runs.
7. **Game readings.** Confirm the effect with independent reads (see
   [testing-and-verification.md](testing-and-verification.md)).
8. Fix and repeat.

## Following a run

- `minion_watch` waits up to 10 s for new Lua rows (diagnostics, addon logs)
  and native console rows. Pass `luaAfterSequence` and
  `consoleAfterSequence` from the last reply to the next watch; read each
  receipt with `minion_get_job` and `waitSeconds`.
- `minion_console_log` pages native messages (`category` nav, render, game,
  net). Route failures, mesh builds and obstacle switches appear here, not in
  Lua diagnostics.
- `minion_combat_state` with `actionId`: the player, target, centre and edge
  distance in yalms, the trait-adjusted action and the game's own checks
  (`useStatus` 0 usable; `inRangeOrLoS` 566 out of range, 562 sight blocked,
  565 not facing). `null` means not observed.
- `minion_performance`: per-frame cost of the runtime. Look here when the
  game stutters after your change. A background game window may run at 11
  to 16 frames per second; route searches and other sliced work then take
  far longer in wall time.

## Lua through MCP

`minion_lua_execute` runs at most 16384 bytes of UTF-8 Lua synchronously on
the game thread.

- Return scalars or plain tables. `return nil, 42` gives `[null, 42]`.
  Handles (entities, actions, queries) do not convert.
- The console environment is shared with the in-game console and other
  agents: use `local`. Globals you set stay until a reload.
- With `addonName` + `addonLoadId` the chunk runs inside your loaded addon:
  its globals, its `Navigation` owner and its `LocalDB`. Protected addons and
  API-Lib cannot be selected.
- `lua.executed: true` means the chunk ran, so side effects may exist even
  when the result failed to convert.
- A chunk that loops forever stalls the game; there is no interrupt.
- Navigation from a chunk: submit the query and return; poll it in later
  calls. Never wait inside the chunk.
- Event subscriptions (`Event.On`) work only in addon code. From the console
  they return an inactive handle.

Handy reads (put them in `code`):

```lua
-- Visible windows: the first thing to check in a stall.
local open = {}
for window in GameGUI.GetWindows() do
    if window.IsVisible then open[#open + 1] = window.Name end
end
return open
```

```lua
-- Player conditions that block movement and interaction.
local names = { "Mounted", "InCombat", "OccupiedInEvent", "OccupiedInQuestEvent",
    "Casting", "BetweenAreas", "WatchingCutscene", "Carrying", "Swimming", "Diving" }
local on = {}
for _, name in ipairs(names) do
    if Player.HasCondition(name) then on[#on + 1] = name end
end
return on, GameGUI.GetErrorText()
```

## MinionCore surfaces

Typed tools (`minion_plans`, `minion_plan_control`, `minion_modes`,
`minion_mode_control`, `minion_task_catalog`, `minion_routines`,
`minion_fights`, `minion_travel`, `minion_party`) wrap
`Routines.CallEngine`. From your addon call `Routines.CallEngine` directly;
never read MinionCore's globals. `minion_engine_call` reaches any listed
surface. Replies come in pages; long texts are cut.

To test your own bot mode: load the addon, `minion_modes` (copy
`registryRevision`, `selectedModeId`, `modeLoadId`), `minion_mode_control`
`select` then `start` with those exact values, observe, then `stop`.
`pause` freezes the bot for a look; `resume` restarts the current step.

## Before you hand off

- Diagnostics of the latest generation are clean for your addon.
- Observations show the state you expect, and game readings confirm it.
- Your mode is stopped (unless the user wants it running) and your addon
  stops its movement in `OnUnload`.
- You told the user what was verified in the game and what was not.
