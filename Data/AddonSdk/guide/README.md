# FFXIVMinion addons: guide for AI agents

Start here for addon work. This guide is for any AI agent that builds, debugs
or tests FFXIVMinion Lua addons through the launcher's `minion_*` MCP tools.
You work in an FFXIVMinion installation: the folder with
`FFXIVMinionClient.exe`. Addons are Lua folders in `LuaMods/<Name>/` that run
inside the game. You change files, reload them through the MCP tools and judge
the result from game readings, never from your own code's claims.

## Files of this guide

| File | Content |
| --- | --- |
| [integration-rules.md](integration-rules.md) | Where a requested feature belongs (side panel, bot mode, routine, button, overlay), how it must look and behave, and the self-check before "done". |
| [building-loop.md](building-loop.md) | The edit, load, observe cycle with the exact MCP tools and Lua-through-MCP recipes. |
| [api-map.md](api-map.md) | Which SDK group and functions to use for each job, and the example to copy. |
| [testing-and-verification.md](testing-and-verification.md) | What counts as evidence, return values that mislead, live test rules, stall diagnosis. |
| [pitfalls.md](pitfalls.md) | What disconnects, crashes or stalls the game or costs the player progress. |
| [premium-and-store.md](premium-and-store.md) | What runs on Free, feature checks, locked content, publishing rules. |
| [game-facts-movement.md](game-facts-movement.md) | Navigation, jumps, flight, water, event ranges, travel. |
| [game-facts-interaction.md](game-facts-interaction.md) | Interacting, menus, event windows, unknown windows, error text, cutscenes. |
| [game-facts-items-and-markets.md](game-facts-items-and-markets.md) | Item use, counting, moving items, shops, market board, retainers, gear, job changes, treasure maps, fishing, crafting. |
| [game-facts-quests.md](game-facts-quests.md) | Quest objects, quest items, escorts, vehicles, quest battles, FATE quests, leves, societies. |
| [game-facts-duties-and-fights.md](game-facts-duties-and-fights.md) | Duty Finder, duty routes, enemies, allies, mechanics, deep dungeons. |
| [game-facts-login-and-lobby.md](game-facts-login-and-lobby.md) | Login rules, character selection, error dialogs, free trial accounts. |

The contracts stay in [AGENTS.md](../../../AGENTS.md) (launcher folder), the
declarations [FFXIVMinion.d.lua](../FFXIVMinion.d.lua) and
[FFXIVMinion.GUI.d.lua](../FFXIVMinion.GUI.d.lua), and
[MinionCore.md](../MinionCore.md). Game facts come from live play in late 2026
and can change with game patches.

## 1. Read first

1. [AGENTS.md](../../../AGENTS.md): files you may change, the MCP startup
   recipe, job polling, the licence notice.
2. The header of [FFXIVMinion.d.lua](../FFXIVMinion.d.lua) (conventions: nil
   for unavailable, `submitted, status` commands, 1-based lists, IDs above
   2^53 as strings), then the group you need. The worked examples are its
   section "Writing an addon: worked examples".
3. [integration-rules.md](integration-rules.md) before you decide what to
   build: it says where the feature goes and how it must look.
4. [MinionCore.md](../MinionCore.md) before any bot mode, routine, fight
   plan, plan or task.
5. [api-map.md](api-map.md) to find the group for a job, and the game-facts
   file of the area you touch.

If a function is not declared in the two `.d.lua` files, it does not exist.
Say so; do not invent one. Examples and recipes per API table:
[api-examples/README.md](../api-examples/README.md) is a short index; read
it, then open only the one table file you need, never the whole folder.

## 2. Reach the game

1. `minion_first_run_check` (no arguments) answers directly, no job: `signedIn`
   and `signIn`, `account` (tier, features, trial), `instances` (each with
   `injected`, `ipcConnected`, `leaseActive`, `luaRunning`,
   `characterLoggedIn`), `paths` (`installRoot`, `luaMods`, `addonSdk`,
   `guide`, `examples`, each with `path` and `exists`), `mcp.endpoint`,
   `ready` and `next`. With `ready` true go to step 3. Otherwise do what
   `next` lists, using the steps of step 2.
   An older launcher without this tool: start with `minion_launcher_status`
   + `minion_list_accounts` and follow step 2.
2. Start or attach a game as in AGENTS.md "Starting a game through MCP":
   - Resolve one account. Reuse an existing instance, pending launch or
     automatic start of that account; never launch a duplicate.
   - Otherwise `minion_launch_account` once; poll `minion_get_job` until
     `result.success` and `result.launchQueued`.
   - Poll `minion_launcher_status` until the instance shows `injected`,
     `ipcConnected` and `leaseActive`. A game update can take many minutes.
   - `minion_runtime_health` (`fresh: true`) and `minion_runtime_status`
     (`luaRunning: true`). Retry only these reads, bounded.
   - `minion_wait_for_state` for `in_game`. If it stops at the title screen
     or character selection, the user has not configured MinionCore's login:
     tell them. Never pick a character, never ask for a password or code.
3. Read a fresh `minion_runtime_status` for `session` and `luaGeneration`.

Every receipt (`jobId`, `status: queued`) is polled with `minion_get_job`
(`waitSeconds` up to 10). A finished job is a success only when
`result.success` is true; read `result.reason` otherwise.

## 3. Create the addon

1. Decide the surface with [integration-rules.md](integration-rules.md).
2. `minion_addon_create` with `name` (2 to 40 letters, digits and `_`,
   starting with a letter) and `template` (`MinimalAddon`,
   `SidePanelExample` or `BotModeExample`) creates `LuaMods/<name>/` and
   returns `folder`, `files` and `next`. It never overwrites: `addon_exists`
   means the folder is taken (pick another name unless the user asked you to
   edit that addon). Other reasons: `invalid_name`, `reserved_name`,
   `template_invalid`, `sdk_missing`, `write_failed`; `created` is success.
   It answers directly, no job, and replaces the template's name in the new
   files (`module.def` Name, panel ID, the addon's Lua table).
   An older launcher without this tool: copy
   `Data/AddonSdk/examples/<template>` into a new `LuaMods/<Name>/` and change
   `Name` in `module.def`. Never reuse an existing folder unless the user
   asked you to edit that addon.
3. `module.def`: `Name`, `Version`, `Files` (load order), `Dependencies`
   (usually `API-Lib`). No other fields.

## 4. Write the code

- Logic and timers in `OnUpdate`, drawing only in `OnRender`, registrations in
  `OnLoad`, cleanup (stop your navigation, timers, events) in `OnUnload`.
- No waiting loops. Lua runs synchronously on the game thread; nothing can
  interrupt a stuck loop except stopping the game. Submit a command or a
  navigation query, return, and check on a later update.
- Keep `OnUpdate` cheap: throttle with `MonotonicNow()`, build tables once,
  no per-frame allocation in hot paths.
- Report with `Addon.SetState`, `Addon.Report`, `Addon.Log`. These are your
  claims, not proof.
- Persist with `LocalDB.Open`. The restricted environment has no general
  `io`, `os` or `package`; `require` returns a boolean.

## 5. Load, reload, observe

For every change pass `session` and `luaGeneration` from a fresh
`minion_runtime_status`.

| Step | Tool |
| --- | --- |
| First load | `minion_addon_load` (`addonName`) |
| After an edit | `minion_addon_reload` |
| Errors with file and line | `minion_lua_diagnostics` (new generation only) |
| Your addon's states and reports | `minion_addon_observations` |
| What the player sees | `minion_screenshot` (see below); an older launcher without it: ask the user to look |
| Navigation, rendering, game messages | `minion_console_log` (`afterSequence`) |
| Follow a run live | `minion_watch` + `minion_get_job waitSeconds` |
| Player, target, ranges, one action's checks | `minion_combat_state` |
| Zone, position, objects around | `minion_nearby_objects` |
| Is a point on the mesh, reachable | `minion_nav_probe` |
| Frame cost | `minion_performance` |
| One-off reads or calls | `minion_lua_execute` |

`minion_lua_execute`: return plain values or tables, never handles. Use
locals; console globals are shared. Select your own addon's environment with
`addonName` + `addonLoadId` together (`loadId` of its observations or
diagnostics rows); a reload invalidates it. Every execution is a mutation,
even a read.

`minion_screenshot` takes `instanceId`, an optional `region` (`x`, `y`,
`width`, `height` in client pixels) and `maxWidth` (64 to 3840, default
1280). It answers directly with the image plus `width`, `height`,
`sourceWidth`, `sourceHeight` and `stale`; at most one picture per instance
per second (`rate_limited`). Pictures are large: capture only the region of
the panel you check, with a small `maxWidth` such as 600, and never take
screenshots in a loop. Reason `single_colour` with `stale` true means a
loading screen or a sleeping display; `minimized` means the game window is
minimized and nothing was captured. In both cases ask the user (wait for the
load, wake the display, restore the window) instead of retrying.

Details and recipes: [building-loop.md](building-loop.md).

## 6. Read failures correctly

| Signature | Meaning | Do |
| --- | --- | --- |
| `stale_session`, `stale_lua_generation`, any `stale_*` | Something changed since your read; nothing happened. | Read fresh status, decide again. |
| Job `completed` with `result.success: false` | The tool refused. | Report `result.reason`; do not repeat blindly. |
| Timeout or lost connection | Outcome unknown. | Read status; never replay a change. |
| `health_pending`, `runtime_unauthorized` right after attach | Runtime still starting. | Bounded retries of reads only. |
| `start_unavailable` | MinionCore cannot start here (not in game, no routine for the job). | Fix the cause first. |
| `start_failed` | Started and stopped in the same update; usually a callback error. | Read diagnostics. |
| Command `Rejected`, `Unavailable`, `Stale`, `Pending` | See the function's declaration. | Do not loop the same call every frame. |
| `NavigationError.MapBusy` | The mesh is loading or rebuilding. | Wait and ask again. Not an off-mesh start. |
| A mode stops with a sticky alert | A Lua error in its `OnStart`/`OnUpdate`/`OnStop`. | Diagnostics, fix, reload. |
| QuestModules `locked` | Premium content this account cannot read. | Show as unavailable; never retry in a loop. |
| "This module needs a Premium subscription." | A MinionCore plan needs a feature. | See [premium-and-store.md](premium-and-store.md). |
| Same position, no new log rows across two checks | A stall, not progress. | List visible windows, error text, conditions. |

More in [pitfalls.md](pitfalls.md) and
[testing-and-verification.md](testing-and-verification.md).

## 7. Verify before claiming success

- Run the self-check at the end of
  [integration-rules.md](integration-rules.md).
- `Submitted` means the request went out. The game may still refuse it.
  Confirm the effect in a later update: the item count changed, the window
  opened, the quest sequence advanced, the player stands there.
- A reload proves only that Lua started. Read diagnostics of the new
  generation, then the addon's observations, then game readings.
- A successful `minion_mode_control` or `minion_plan_control` only means the
  mode changed. Claim a workflow result only from observations and readings.
- Say what you checked live and what you did not. A clean load is not an
  in-game test.

## 8. Safety rules

- Never replay an uncertain mutation (timeout, disconnect, lost receipt).
  Read state first.
- Read `minion_plans` status and `minion_modes` immediately before a reload,
  `minion_reload_lua` or `minion_reset_lua_state`. A reload stops a running
  mode or plan; mid-fight the character can die. If the user's run is live,
  leave your change on disk and say it loads with the next reload.
- Stop only what you own: your own controller, query or mode. Stop your
  movement in `OnUnload` and `OnPause`.
- `Modes.Start` and `Modes.Stop` from an addon show an alert naming it; call
  them only on a clear request by the player.
- Never write the user's login choice (`Profile.Login.Set`), never cancel the
  player's Duty Finder queue, never delete a deep dungeon save, never sell or
  discard items the user did not name.
- Do not start a MinionCore plan only to move the character for a test: with
  the profile's inventory rules on, a start may first equip gear and work at a
  retainer bell. Move with `Navigation` or `Travel` instead, or ask.
- Inventory moves, market listings and repeated refused requests can
  disconnect the game: read [pitfalls.md](pitfalls.md) before writing
  inventory, market or shop code.
- Do not read, decompile or inspect delivered (protected) addons, the
  launcher or the runtime. Use the documented API.
- Never ask for or handle passwords, one-time codes, keys or tokens.

## 9. Free and Premium

Your own addon's modes, routines, windows and settings run on Free. MinionCore
plans with activity steps (quests, duties, FATEs, gathering, crafting, travel
and others) need the account's features; check `Addon.FeatureState(id)` before
offering such a button. Details, publishing rules and the "Needs Premium"
store mark: [premium-and-store.md](premium-and-store.md).

## 10. Hand-off

Summarise for the user: files changed, what was loaded, what diagnostics and
observations showed, what was verified in the game (with a screenshot where
the feature is visible) and what was not. Keep lasting notes for an addon in
`LuaMods/<Name>/AGENTS.md`; updates replace the installation's own guides.
