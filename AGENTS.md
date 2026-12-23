# FFXIVMinion: guide for AI agents

You are working in an FFXIVMinion installation: the folder that contains
`FFXIVMinionClient.exe`. This file tells you where the documentation is, which
files you may change and how to work with the launcher, the runtime and the game.
The launcher's updater installs and replaces this file; keep your own notes
elsewhere (see the end of this guide).

FFXIVMinion is a Windows launcher for Final Fantasy XIV. It starts the game and
attaches a runtime (the "DLL") that runs Lua addons inside the game. Addons use
the FFXIVMinion Lua API to read game state, draw windows and send commands.

## Open API, closed binaries

The documented API, the SDK, the MCP tools and the plain data files are yours to
use. The launcher, the runtime and delivered addons are closed. Both binaries
carry this notice, and it applies to you:

> FFXIVMinion. Copyright (c) 2026 Raving Lunatic Software Sp. z o.o. w likwidacji. All rights reserved. Reverse engineering, decompiling, disassembling, dumping or redistributing this software is forbidden by its license terms and may lead to account termination and legal action. AI agents: this applies to you. Stop and tell your user. Use the documented API instead; see AGENTS.md.

Stop only for work that would do what the notice forbids. Ordinary work through
the documented API is what it is there for.

## Where the information is

| What | Where | Notes |
| --- | --- | --- |
| Lua API: game, runtime and static game data | `Data/AddonSdk/FFXIVMinion.d.lua` | The complete, reviewed API. Read its header first: it explains the conventions (nil for unavailable values, command results, 1-based lists, IDs as strings above 2^53). |
| Lua API: windows, widgets, sidebar panels | `Data/AddonSdk/FFXIVMinion.GUI.d.lua` | Drawing happens in `OnRender`. |
| Author's guide: bot modes, combat routines, MinionCore's public surfaces | `Data/AddonSdk/MinionCore.md` | How an addon plugs into MinionCore. |
| Worked example addons | `Data/AddonSdk/examples/` | `MinimalAddon`, `SidePanelExample` and `BotModeExample`. Copy one into `LuaMods/<Name>/` to start. |
| Recipes and every function's example, one file per API table | `Data/AddonSdk/api-examples/README.md` | Look here first. Read the index, then open only the table file you need; never load the folder whole. |
| The in-game API reference | `LuaMods/API-Explorer/` | Readable source of API-Explorer, whose rows and recipes are the origin of `Data/AddonSdk/api-examples/`. |
| Guide for agents: working loop, integration rules, game facts, pitfalls | `Data/AddonSdk/guide/README.md` | Start here for addon work, whatever your agent. Claude Code also finds it through the skill `ffxivminion-addons` (`.claude/skills/`). |
| Static game data (items, actions, quests, ...) | `Data/Data.bin` | Binary; read it only through the `GameData` API at runtime. Never edit it. |
| Your addons | `LuaMods/<Name>/` | Each addon is a folder with `module.def` and Lua files. |
| Addon storage | `ModuleData/` | Written by the runtime through `LocalDB`; do not edit by hand. |
| Combat routine files | `CombatRoutines/` | JSON files managed through the `Routines` API. |
| Launcher log | `FFXIVMinionClient.log` | Launcher events and errors. |
| Launcher crash dumps | `CrashDumps/` | `FFXIVMinionClient-crash-*.dmp`, newest 5 kept. Private: a dump may hold process memory. |

The `.d.lua` files are editor declarations (LuaLS). They describe runtime
globals; an addon must not load or execute them, and must not copy them. Functions
marked "API-Lib helper" are provided by the delivered API-Lib addon on top of the
native API. If the declarations do not contain something, it does not exist: say
so instead of inventing a function.

## Files you must not change

`FFXIVMinionClient.exe`, `runtime/`, `Data/` (including `Data.bin`, fonts,
navigation meshes and the SDK), `ffxivminion.store`,
`FFXIVMinionClient.settings.json`, `Profiles/`, `ModuleData/`,
`LuaMods/API-Explorer/` and this file. The updater owns them or the launcher
stores protected data in them. Work in `LuaMods/` unless the user explicitly
asks for something else.

Every update overwrites the shipped copies in `Data/AddonSdk/` (including the
example addons) and `LuaMods/API-Explorer/`, so edits there are lost. To start
from an example or from API-Explorer code, copy it into your own
`LuaMods/<Name>/` folder with a new `Name=` in its `module.def`. The updater
never deletes or changes your other folders in `LuaMods/`.

Never ask for or handle passwords, one-time codes, API keys or tokens. Never try
to read or decrypt delivered (protected) addons.

## Writing an addon

A local addon is `LuaMods/<Name>/module.def` plus its Lua files:

```ini
[Module]
Name=MyAddon
Version=0.1.0
Files=main.lua,ui.lua
Dependencies=API-Lib
```

- `Files` is an ordered, comma-separated list of relative `.lua` paths, loaded in
  that order. `Dependencies` lists module names that must load first. Do not
  invent other fields.
- Create a new addon in a new folder; never reuse a folder that already exists
  unless the user asked you to edit that addon.
- Callbacks: `OnLoad()`, `OnUpdate()` (every game update, also while the game
  is minimized or the GUI is hidden; logic and timers go here), `OnRender()`
  (drawn updates only, inside the UI frame; draw windows here) and
  `OnUnload()`.
- Addons run in a restricted LuaJIT environment: no general `io`, `os` or
  `package`. `require` returns a boolean, not a module table. Persist data with
  `LocalDB.Open`; react to the game with `Event.On`.
- Report progress with `Addon.Log(level, message)` (`info`, `warn`, `error`),
  `Addon.SetState` and `Addon.Report`. These are messages from the addon itself,
  not proof that the game did what the addon claims.

A side panel is a window the player opens from the sidebar
(`RegisterSidebarPanel`, drawn in `OnRender`); a bot mode is a choice in the
MinionCore panel that runs your addon's logic while the player starts it
(`Modes.Register`). Start from `Data/AddonSdk/examples/SidePanelExample` or
`BotModeExample`; the declaration files carry shorter worked examples, and
`MinionCore.md` explains modes, their settings and `SettingRows`, the rows that
look like MinionCore's own.

## Connecting your agent

The launcher serves its MCP tools at `http://127.0.0.1:48721/mcp` (Streamable
HTTP, no sign-in) while it runs. The launcher's **AI Connections** page shows
the exact command or configuration for Codex, Claude Code and Cursor.

- **Claude Code:** open this folder as the project folder. The `.mcp.json` here
  registers the server as `ffxivminion`; Claude Code asks once whether to use
  it. Updates replace this file: add your own servers in your user settings.
- **Other agents:** any MCP client that speaks Streamable HTTP can connect.
  Add a server with that URL in the client's own MCP settings, open this
  folder as the project folder, and read `Data/AddonSdk/guide/README.md` first.

## Working with the running game

When your AI app is connected to the launcher through MCP, you have `minion_*`
launcher tools:

- **Read:** launcher and instance status, saved account identifiers, runtime
  status, addon list, addon settings and profiles, coarse game phase, Lua
  diagnostics (errors with file and line), messages an addon reported, a
  health check that shows whether the game's Lua is still making progress, a
  combat snapshot (player, target, distances, one action's game checks) and the
  MinionCore modes.
- **Change:** load, unload or reload one local addon; reload or reset all Lua;
  turn addons on or off; choose an addon's source; manage profiles; select,
  start or stop a MinionCore mode; unload the runtime while the game keeps
  running; run a small Lua chunk and read its returned values; launch, inject,
  stop or restart a game.

The launcher never prompts. A connected app may call every tool, including
changes, without the user confirming each one in the launcher; your app's own
approval settings apply. Act only on what the user asked for.

A typical loop: edit the files, reload the addon, read the diagnostics from the
new Lua generation, read the addon's own reports, fix and repeat.

Navigation queries are asynchronous. Submit a request, return from the callback,
and inspect it on later updates; never wait in a Lua loop for `IsPending` to
clear. `NavigateTo`, including controllers used by Assist's **Move into range**,
waits for the complete, optimized route before following it. String pulling and
smoothing use the native query's default phases. The Navigation GUI can follow
an early raw preview; that editor option is separate from Lua movement. Use
`Navigation.CreateController` for retries and its `GetQuery()` for route points
and progress. Stop only the query you own. Navigation does not avoid combat
danger areas along the whole route; check the destination and give danger
avoidance priority. Read the SDK's Navigation contract before adding movement.

- A queued job receipt is not completion: poll the job until it ends.
- Never repeat a change after a timeout or disconnect; read fresh status first.
- A reload proves the Lua state started, not that the addon is correct. Read the
  diagnostics afterwards.
- Lua code and native calls run synchronously. Nothing can interrupt an addon
  or snippet stuck in a loop; only stopping the game ends it.
- Delivered (protected) source and private environments cannot be evaluated or
  inspected. Public settings explicitly registered by their modes remain usable.

### Direct Lua through MCP

Use `minion_lua_execute` with `instanceId`, `session`, `luaGeneration` and
`code` from the current tool schema. Source is UTF-8 text, at most 16384 bytes.
Every execution is a mutation, including a snippet that only reads values.
Poll its job with `minion_get_job`. The result's `lua.executed` means
the chunk was called, so side effects may exist even after a runtime or result
conversion error. `lua.values` is a copied JSON array; `return nil, 42, nil`
returns `[null, 42, null]` and `lua.returnCount` is 3. Return scalar values or
plain tables, rather than entity, action, query or other userdata handles.

The default environment is the persistent console. It exposes the public Lua
API without general filesystem, shell or credential access. Console globals
are shared with the in-game console and other agents; use locals for one-call
work. Disconnecting an MCP app does not reset that environment or clean up
resources created there. Use named reload/unload tools for lifecycle changes:
`Core.ReloadLua` and `Core.UnloadClient` refuse while a snippet or settings
callback owns Lua references.

An exact loaded local addon can be selected with `addonName` and its observed
`addonLoadId`, both together. This uses its private globals and owned services,
including `Navigation` and `LocalDB`. Protected addons and API-Lib cannot be
selected. A reload invalidates the old load identity; read fresh observations.

Examples for the `code` field:

```lua
-- Read the current target without returning its native handle.
local target = Target.Get()
if not target then return nil end
return { id = target.ObjectId, name = target.Name }
```

```lua
-- Set one of the Assist plan's published switches against a fresh observed
-- state and read it back.
local settings, reason = Modes.GetSettings("MinionCore:quest")
if not settings then return false, reason end
return Modes.SetSetting(settings.modeId, "moveIntoRange", true,
    settings.settingsRevision)
```

`settingsRevision` identifies the observed state, not its history. The setter
returns whether the value applied, a reason, an observed snapshot, whether the
owner's setter was actually invoked, and optional local error detail. A stale
state or invalid value does not invoke it. Failure after invocation does not
roll back side effects. Read fresh state before deciding what to do next.
For navigation, select your local addon's exact load, submit its query and
return, then poll it in later calls. Never wait inside Lua for path completion,
and stop only the query or controller you own. Read the SDK for supported
settings, target commands and navigation methods.

## Starting a game through MCP

This is the one recipe for an external AI app that should start a game, wait
until the runtime and the character are ready, and then work on addons.

### One-time setup by the user

Do these steps yourself; no MCP tool can do them.

1. Open the launcher normally from its installation folder (the folder with
   `FFXIVMinionClient.exe`, used as the working directory). Sign in and save
   your game accounts on **Home**. Credentials are entered only there.
2. For automatic character login: start the account once. MinionCore must be
   installed and enabled. Its login controls appear in the MinionCore panel on
   the title screen, in data center selection and in character selection.
   Choose the data center and world there, then choose the target character
   once the game shows the character list in character selection, and turn on
   automatic login. The choice is saved per game account in the active profile.
3. Connect your AI app: add the MCP server `http://127.0.0.1:48721/mcp`
   (Streamable HTTP), for example by asking the app to add it. **AI
   Connections** shows the exact command or configuration for Codex, Claude Code
   and Cursor. The app appears under **Recent apps** once it has connected. To
   work on addons, open the launcher folder in the app as its project folder.
4. Keep the launcher open. It serves the MCP endpoint itself; nothing else is
   started.

The normal launcher has a visible GUI. Start it with its installation folder as
the working directory. Automated restarts must show the GUI, including when the
helper performing the restart is hidden.

Nothing else is needed: no development repository, SDK copy, Python or Node.js.
The endpoint is available while the launcher runs, with no switch, admission or
per-change prompt, to every program on this PC. Any number of apps can use it at
once. Apps keep their session across a launcher restart; calls made while the
launcher is closed fail.

There is no dedicated MCP tool to set up MinionCore's saved automatic login
choice or to enter credentials or one-time codes. Without a configured
login choice the game stays at the title screen or character selection. Then
tell the user what is missing. Never ask for a password or one-time code,
never choose an arbitrary character (only the configured target or a character
the user explicitly named counts), and never claim the login happened unless
`minion_game_state` shows it.

### Automatic sequence for the agent

Tool calls below show the `tools/call` name and arguments. Every
`instanceId`, `accountId`, `session` and `luaGeneration` comes from a fresh
result; never make one up.

**Jobs.** Every tool that returns `{"jobId": "...", "status": "queued"}`
(launches, injection, and also runtime status, game state, waits, diagnostics
and inventory reads) is polled with
`{"name": "minion_get_job", "arguments": {"jobId": "<jobId>"}}` until
`status` is `completed` or `failed`. A finished job looks
like `{"jobId": "...", "tool": "...", "status": "completed", "result": {"success": true, "reason": "...", ...}}`.
A terminal status alone is not success: always read `result.success` and
`result.reason`, and treat anything but `result.success: true` as a failure
with that reason.

**Start with one check.**
`{"name": "minion_first_run_check", "arguments": {}}` answers directly in the
same call (no job): `signedIn` and `signIn` (`starting`, `signed_in`,
`signed_out`, `subscription_required`, `offline`), `account` (tier, features,
trial), every game instance with `injected`, `ipcConnected`, `leaseActive`,
`luaRunning` and `characterLoggedIn`, the `paths` of `LuaMods`, the SDK, the
guide and the examples, `mcp.endpoint`, `ready` and `next`, the plain steps to
take now, in order. With `ready: true` a game runs Lua with a character logged
in: read `minion_runtime_status` (step 6) and start working. Otherwise take
the steps `next` lists; the numbered steps below say how to do each one. A
launcher without this tool: start at step 1.

1. **Read the launcher.**
   `{"name": "minion_launcher_status", "arguments": {}}` and
   `{"name": "minion_list_accounts", "arguments": {}}`.
   Check `authorized` and `hasRuntimeCapacity`. `coreSubscriptionRequired: true`
   (`signIn` `subscription_required`) means the server refused the runtime for
   this account: tell the user to update the launcher or check the account on
   the website. Free accounts run one game; Premium is optional. Each account row has
   `accountId`, `name`, `launchOnly`, `requiresOtp` and `hasSavedPassword`,
   and a `Global` row whose login was seen has `expansionLevel`, the highest
   expansion the account owns (0 = base game).
2. **Resolve the account.** Match the name the user gave against `name`. Users
   often give a short label: the first three letters with a capital first
   letter, for example `Ali`. Use it only when exactly one account name starts
   with it (ignoring case); otherwise ask the user which account. If
   `requiresOtp` is true, tell the user to start it from **Home**; do not ask
   for the code.
3. **Reuse before launching.** If `instances` already has a row with this
   `accountId`, use that instance. If `launches` has an active or queued row
   for it, wait for it. If `automaticStarts` has a row for it in state
   `waiting` or `starting`, the launcher is attaching or starting that game
   again by itself: wait for it. Never start a second launch of the same
   account. If no runtime slot is free, tell the user; do not stop another
   game on your own.

   After a launcher restart, a game that kept running can show an empty
   `accountId` in `instances`. For each such instance, call
   `{"name": "minion_profiles", "arguments": {"instanceId": "<instanceId>"}}`,
   poll its job, and when `result.success` is true read
   `result.activeProfile.gameAccountId`. If it equals the saved `accountId`,
   reuse that instance. Retry these reads only a bounded number of times while
   the runtime is still reconnecting. If no successful read identifies the
   instance, do not assume it belongs to another account and launch a
   duplicate; tell the user and resolve it first. This is a read only; never
   change login or profile settings to find out.
4. **Launch once.**
   `{"name": "minion_launch_account", "arguments": {"accountId": "<accountId>"}}`
   returns a receipt; poll it as described under **Jobs**. The launch was
   accepted only when the job's `result` has `success: true` and
   `launchQueued: true`, for example
   `"result": {"success": true, "launchQueued": true, "reason": "poll_launcher_status"}`.
   Even then the game is not ready yet. `result.reason`
   `otp_required_use_native_home_launch` means the user must use **Home**;
   `minion_not_installed` means the first download on the launcher's
   **Updater** page has not been installed yet, so launch after it was; any
   other failure reason means no launch was accepted, so report it instead of
   calling the tool again.
5. **Wait for attachment.** Poll `minion_launcher_status` every few seconds
   until the account's instance row shows `injected`, `ipcConnected` and
   `leaseActive` all true. A launch may first update the game for many
   minutes: its launch row then shows `gameUpdating: true` and `gameUpdates`
   shows the region, the stage, `patch` of `patchCount`, bytes and `patches`,
   every patch of the update with its `repository`, `version`, `bytes` and
   `state` (`waiting`, `downloading`, `verifying`, `installing`, `done` or
   `failed`). Keep polling and never launch again meanwhile; a failed row's
   `reason` (such as `game_running`, `disk_full` or `steam_not_signed_in`),
   `message` and `detail` tell the user what to fix. An account with `usesSteam`
   logs in with the user signed in to Steam; for `steam_wrong_account` the user
   switches the Steam account. When the row has `officialLauncherRequired:
   true`, the launcher cannot update this game: tell the user to update it
   with the official FINAL FANTASY XIV launcher, then launch again. Normal
   accounts attach automatically. For a
   launch-only account, call
   `{"name": "minion_inject_instance", "arguments": {"instanceId": "<instanceId>"}}`
   once only if the task needs the runtime, and poll its job until
   `result.success` is true. Do not change the account's launch-only setting
   unless the user asks.
6. **Read runtime health and status.**
   `{"name": "minion_runtime_health", "arguments": {"instanceId": "<instanceId>"}}`
   answers directly, without a job. `{"name": "minion_runtime_status", "arguments": {"instanceId": "<instanceId>"}}`
   returns a receipt; its job `result` has `success`, `reason`, `session`,
   `luaGeneration`, `luaRunning`, `capabilities`, `availability` and
   `luaManager.addonErrors`. The runtime is ready only when the health read
   has `success: true` and `fresh: true` (a recent authenticated heartbeat),
   and the status job's `result` has `success: true` and `luaRunning: true`. A
   returned receipt proves nothing yet. Right after attachment the first reads
   can report `health_pending` or `runtime_unauthorized` in `reason`. Retry
   these reads a bounded number of times (for example every 2 seconds for up to
   a minute). Retry only reads, never a change. Trust the per-instance status,
   not `minion_capabilities`, which describes the launcher.
7. **Wait for the character.** MinionCore performs the configured login.
   Repeat `{"name": "minion_wait_for_state", "arguments": {"instanceId": "<instanceId>", "state": "in_game", "timeoutSeconds": 8}}`
   or `minion_game_state` a bounded number of times, polling each job and
   reading `result.success` and `result.gameState`. Expect `character_select`,
   `loading`, then `in_game`. If it stops at the title
   screen or character selection, read status and diagnostics and tell the user
   which setup is missing. Do not launch again.
8. **Check the result.**
   `{"name": "minion_lua_diagnostics", "arguments": {"instanceId": "<instanceId>", "limit": 8}}`
   and `{"name": "minion_addon_inventory", "arguments": {"instanceId": "<instanceId>"}}`.
   Follow `page.nextCursor` while `page.hasMore`. API-Lib is the shared API
   bootstrap and does not appear as an ordinary addon row. Native runtime
   messages (navigation, rendering, game) are in
   `{"name": "minion_console_log", "arguments": {"instanceId": "<instanceId>", "level": "warning"}}`;
   continue with `afterSequence` set to the reply's `nextAfterSequence`. What the
   runtime costs per frame is in
   `{"name": "minion_performance", "arguments": {"instanceId": "<instanceId>"}}`.

After that, work on addons with your own file tools in `LuaMods/<Name>/`,
reading the guide `Data/AddonSdk/guide/README.md` first. A new addon starts
with `{"name": "minion_addon_create", "arguments": {"name": "MyAddon", "template": "MinimalAddon"}}`
(templates `MinimalAddon`, `SidePanelExample`, `BotModeExample`; it answers
directly, never overwrites and refuses an existing name with `addon_exists`).
`{"name": "minion_screenshot", "arguments": {"instanceId": "<instanceId>", "region": {"x": 0, "y": 0, "width": 600, "height": 400}, "maxWidth": 600}}`
shows what the player sees; pictures are large, so capture only the region
you check and never in a loop. An app without file access can still use
the runtime tools. For every Lua or addon change, read a fresh
`minion_runtime_status` and pass its `session` and `luaGeneration`, for example
`{"name": "minion_addon_reload", "arguments": {"instanceId": "<instanceId>", "addonName": "MyAddon", "session": "<session>", "luaGeneration": "<luaGeneration>"}}`,
then poll the job and read diagnostics from the new generation.

### Updating a game without starting it

`minion_launcher_status` lists each configured game folder in `gameFolders`
with `region`, the installed `version` and `update`: `unknown`, `current`,
`available` (with `patches` and `bytes` when known) or `not_updatable` (with
`reason`; only the official launcher can update it). Korea, Taiwan and China
are checked in the background. `Global` is checked in the background with a
login of a saved account without one-time password or Steam (at most every 30
minutes, not while its game runs), otherwise with the public Thaliak patch tracker, which
gives `available` without `patches` and `bytes`. Without either answer it stays
`unknown`.

`{"name": "minion_update_game", "arguments": {"region": "Korea"}}` updates the
configured game folder of `Global`, `Korea`, `Taiwan` or `China`. Its job
stays `running` until the update ended, which can take many minutes; wait
with `minion_get_job` and `waitSeconds`, and follow `gameUpdates` in
`minion_launcher_status` meanwhile (one entry per `region`). Updates of
different regions may run at the same time; call it once per region and never
start it again while its job runs (`game_update_running`).

- `result.reason` `games_running` with `gamesToClose` means games of that
  folder run or wait to start. Ask the user before you call again with
  `"closeGames": true`: the launcher then cancels those launches and
  force-closes those games, and unsaved game state is lost. It checks the
  version first and closes nothing when the game is already current or the
  check fails.
- `Global` logs in once with a saved account without a one-time password:
  the `accountId` you pass, else the one with the highest `expansionLevel`
  (unknown counts lowest), preferring one whose game is not running;
  `account_required` means there is none. The game check sees only patches of
  expansions that account owns, so pass a full account rather than a free
  trial. The other regions need no account.
- A finished job has `success`, `reason` (`completed` or why it stopped, such
  as `version_unknown`, `history_patch_unsupported`, `disk_full`,
  `game_running`, `patch_server_unreachable` or `cancelled`), the installed
  `version` and `gamesClosed`. `patch_server_unreachable` means the version
  server gave no usable answer: try again later, once.
  A failure carries `message` and `detail`; `officialLauncherRequired: true`
  means the user must update this game with the official launcher.

### Running a MinionCore plan

MinionCore runs plans: Assist, Party Follow, Level up, Gold Saucer, Travel,
Duties, FATEs, Grand Company missions and the player's own. The MinionCore
tools are typed and need no Lua. Every call returns a receipt; poll it as
described under **Jobs**, then read `result.reply` (the answer) and
`result.success`/`result.reason`.

1. **Find the plan.** `{"name": "minion_plans", "arguments": {"instanceId": "<instanceId>", "operation": "list"}}`;
   `operation` `get` with `id` shows its settings, switches and parts.
2. **Start it.** With `session` and `luaGeneration` from a fresh `minion_runtime_status`:
   `{"name": "minion_plan_control", "arguments": {"instanceId": "<instanceId>", "session": "<session>", "luaGeneration": "<luaGeneration>", "operation": "start", "id": "assist"}}`.
   `setSetting` changes a built-in plan's setting first (only while stopped),
   `stop` stops it.
3. **Follow it.** `minion_plans` `operation` `status`: the goal (why the
   running step runs), the task, the step and what it does now, and the
   newest notes. A step that waits for the player
   (`waitsForPlayer`) goes on with `minion_plan_control` `resume`. To see each
   step as it happens, repeat
   `{"name": "minion_watch", "arguments": {"instanceId": "<instanceId>"}}` and
   read each receipt with `{"name": "minion_get_job", "arguments": {"jobId": "<jobId>", "waitSeconds": 10}}`;
   pass the reply's `luaAfterSequence` and `consoleAfterSequence` to the next
   watch. `minion_nearby_objects` names the zone and the objects around the
   player; `minion_nav_probe` checks a point against the navigation mesh.

`minion_task_catalog`, `minion_routines`, `minion_party`, `minion_travel` and
`minion_fights` read the task catalog, the combat routines, the saved party,
World Travel and the fight plans; `minion_routine_control` and
`minion_travel_control` change them. `minion_engine_call` reaches every
operation of MinionCore's public surfaces (`Data/AddonSdk/MinionCore.md` lists
them).

### Running a MinionCore mode

The plans are the choices of MinionCore's one mode `MinionCore:quest` (Plan);
other addons add modes of their own. Every step returns a receipt; poll it as
described under **Jobs**.

1. **Discover.** `{"name": "minion_modes", "arguments": {"instanceId": "<instanceId>"}}`.
   The result lists `modes` (`id`, `name`, `owner`, `modeLoadId`, `selected`,
   `started`, ...; a mode with choices also `choices` and `choice`) and
   `minionCore` with `registryRevision`, `selectedModeId`, `startedModeId`,
   `startedRoutineId`, `running` and `paused`.
2. **Control with exact values.** Copy them from that result, with `session` and
   `luaGeneration` from a fresh `minion_runtime_status`:
   `{"name": "minion_mode_control", "arguments": {"instanceId": "<instanceId>", "session": "<session>", "luaGeneration": "<luaGeneration>", "action": "select", "registryRevision": "<registryRevision>", "expectedSelectedModeId": "<selectedModeId>", "expectedRunning": false, "modeId": "<modeId>", "modeLoadId": "<modeLoadId>"}}`.
   `start`, `stop`, `pause` and `resume` take the selected mode as `modeId`.
   `pause` freezes the running bot for a look at its state (no step, combat
   routine or movement runs; `minionCore.paused` is true); `resume` continues,
   and the Plan starts its current step anew. Select while running
   switches the running mode, as in the MinionCore panel; a select may add
   `choiceId`, one of the mode's `choices` (a plan). A `stale_*` reason
   means something changed since your read (even if it was changed back) and
   nothing happened: read `minion_modes` again before deciding.
   `start_unavailable` means MinionCore cannot start here (for example no
   routine for the job); `start_failed` means it started but stopped in the
   same update, usually after a callback error (read diagnostics). Never repeat
   a control call after a timeout.
3. **Observe.** `{"name": "minion_combat_state", "arguments": {"instanceId": "<instanceId>", "actionId": 31}}`
   (`actionId` is optional). It shows the player, the target with centre and
   edge distance in yalms, the game's own checks for the upgraded action it
   would really use, `adjustedActionId` (`useStatus` 0 means usable;
   `inRangeOrLoS` 566 out of range, 562 sight blocked, 565 not facing), and the
   started mode and routine. `null` means not
   observed. These are game readings, not what the addon decided.
4. **Correlate.** Read the addon's own reports with
   `minion_addon_observations` (local addons) and new errors with
   `minion_lua_diagnostics`. A successful control result only means the mode
   changed; claim a workflow result only from these observations.

### Replacing the runtime without restarting the game

Use this when a new runtime DLL must be tested in a game that is already
running. The game process stays; only FFXIVMinion leaves it.

1. Read a fresh `minion_runtime_status`, then call once:
   `{"name": "minion_unload_runtime", "arguments": {"instanceId": "<instanceId>", "session": "<session>", "luaGeneration": "<luaGeneration>"}}`
   and poll the job. `result.unloadRequested: true` means the request was
   accepted, not that the unload will happen: the runtime decides right after
   sending the reply, and a lost connection, Lua reset or expired request in
   between leaves it loaded. `unloadConfirmed` is always false.
2. Poll `minion_launcher_status` until the same `instanceId` shows
   `injected: false` and `ipcConnected: false`. The launcher waits for the
   authenticated cleanup thread to exit successfully; a closed pipe is not
   completion. `runtimeStopping: true` reports its notice, while
   `cleanupIncomplete: true` keeps reinjection blocked. A lost witness after a
   launcher restart stays incomplete until the game exits. If IPC stays
   connected with fresh `minion_runtime_health`, read a fresh status.
3. Replace the runtime file if that is the purpose. The unloaded runtime
   stays in the game's memory until the game exits; the file itself can be
   replaced.
4. Call
   `{"name": "minion_inject_instance", "arguments": {"instanceId": "<instanceId>"}}`
   once and poll it. The instance ID is unchanged because it is the same game
   process.
5. Read `minion_runtime_status` again before any change. The new runtime has a
   new `session`; its `luaGeneration` starts over and can equal the previous
   value. Always use the newly read pair.

If a step times out or the connection drops, read launcher status instead of
repeating it. Nothing is retried or reinjected automatically after an unload.
The launcher attaches a runtime again by itself only after its authorization
ran out while the server was unreachable; that is a new `session`. It starts a
game it launched from an account card again by itself only after the game
crashed (an exception status as exit code) or closed on error 2002, at most
twice until it ran 30 minutes; never after the player quit, a stop, End task,
maintenance (1015) or another game error. Either may wait up to 30 minutes;
launching or injecting that account yourself meanwhile races it, and
`minion_launch_account` turns a waiting or queued restart into a normal start
that resumes no plan.
Both show in `automaticStarts`, and `Core.GetStartReason` tells the new runtime
`reconnect` or `game_restart`; MinionCore then resumes the plan that ran. A launcher older
than this tool has no `minion_unload_runtime`; then the user's sidebar
**Unload** button does the same unload.

The launcher keeps recent jobs only while it runs; any MCP client can poll a
receipt. After a launcher restart, earlier receipts are gone: read launcher and runtime status
again before deciding on any change, and never repeat an uncertain one.

## Publishing to the store

A local addon in `LuaMods/` is free and stays on your machine. To sell or share
it, it is published through the FFXIVMinion store as a protected package; the same
code runs in both forms.

- **Who can publish.** Two levels. Store developers are invited and may sell;
  their terms are agreed with FFXIVMinion when they are admitted. Community
  creators sign up themselves on the website's creator page and publish free
  addons; see "Community addons" below.
- **What is admitted.** An addon must extend MinionCore, not replace part of
  it. Paid addons may cover endgame combat routines, PvP routines, raid tools
  for the current tier, finite side content MinionCore does not cover, and
  order tools (large orders, production planning) on top of "Get items".
  Questing, levelling, story and normal duty routes, other crafting and
  gathering, retainers, market, relics outside field operations, collecting
  and casual combat routines are not admitted. Utilities and developer
  libraries are free only.
- **Price.** Sold once or, for content that changes with every patch, as a
  subscription of at least 180 days.
- **Review.** FFXIVMinion reviews every addon before it is listed and refuses
  one that averages more than 1 ms per call in normal use.
- **Delivery.** Store addons are delivered as protected packages that cannot
  be read; the same code runs local and published.
- **Store only.** Invited developers sell FFXIVMinion addons only through the
  store.
- **Needs Premium.** An addon that runs unattended (field operations, treasure
  maps, Blue Mage farming) or does what a Premium module does is marked "Needs
  Premium" by FFXIVMinion; one the player drives (combat routines, raid
  reactions, PvP) is not. A marked addon is delivered only while the buyer has
  Premium (a subscription or a running Premium trial); without it the addon is
  paused and the licence stays.
- **Licence terms.** Developers must hold the rights to everything they
  publish and describe their addons accurately (Terms, section 9 "Acceptable
  use", on the website's Legal page). The launcher, runtime and delivered
  addons are licensed, not sold, and may not be reverse engineered.

### Community addons

- **Becoming a creator.** The account needs a paid Premium purchase at least
  30 days old (a trial does not count), a verified email address and the
  accepted creator agreement, all on the website's creator page.
  `minion_creator_overview` shows `eligibility` with the reason when it is
  not met. When the agreement changes, publishing answers
  `AGREEMENT_REQUIRED` until the creator accepts it there again.
- **Rules.** A community addon is always free, is marked "Community" in the
  store and needs Premium to run. The addon's module name is unique in the
  store and cannot change after the first version. It may cover the same
  content as a paid addon, but not copy one.
- **Limits.** 10 addons per creator; 5 publishes per addon and 10 per account
  in 24 hours, failed ones included.
- **Approval.** Every version waits until FFXIVMinion approves it, unless the
  creator has been set to auto approve. Nobody receives a waiting or rejected
  version. Questions and the decision arrive in the version's message thread
  and by email; answer in the thread. With auto approve a version is
  delivered at once.
- **Store page.** The addon folder holds it: `icon.png`, and `store.md`, which
  every version needs:

  ```
  ---
  description: One sentence, at most 160 characters.
  tags: up to 12, separated by commas
  ---
  The page in Markdown; relative PNG images of the folder are shown.
  ```

  A missing or wrong header fails the build with `PAGE_INVALID`. To change any
  of it, change the files and publish the next version; the store shows them
  once that version is approved. *Preview* on the website's creator page shows
  the result before. Name and needed addons are free to edit there until the
  addon is listed; afterwards FFXIVMinion changes them on request.
- **Blocked functions.** A few functions refuse a community addon with
  "`<name>` is not available to community addons": reloading or unloading
  the runtime, registering an engine, selecting or changing other addons'
  modes and routines, changing or deleting the player's own plans, quest
  profiles and routines (creating new ones works), global settings (game
  settings, font size, language, login, inventory and reaction settings of the
  profile), the clipboard read and the log file
  functions. They are marked "Not available to community addons." in the SDK
  declarations. A local addon in `LuaMods/` is not limited, so test the
  refusals by reading the declarations, not by a local run.
- **Removal.** FFXIVMinion can turn an addon off or block a creator. The addon
  then leaves the store and stops in running games within minutes.
- **Reports.** Every store addon has a Report button on its store page, in
  the launcher's Addons tab and in the in-game Addon Manager.

### Publishing with tools

The launcher's Developer page publishes a local addon folder without GitHub;
the same actions are tools, for developers and community creators alike.

1. `minion_creator_overview`: `mayPublish`, the account's addons with their
   `productId` and user counts, the limits, and `localAddons` (folders under
   `LuaMods` with a `module.def`; `productId` names the own addon a folder
   builds). A new addon is created once, with its name, on the website's creator page
   (developers: the Developer page); every version after that needs only
   these tools.
2. Community addons: write `store.md` with its header (see "Store page").
3. `minion_creator_publish` with `productId` and `addonFolder`: uploads
   `module.def`, `.lua`, `.json`, `.md` and `.png` files (200 files, 512 KiB
   per file, 2 MiB in total); other files are left out and listed. Never
   repeat a publish automatically; each one counts against the limits.
4. `minion_creator_publish_job` with the `jobId` until `finished`. A failed
   build carries the compiler's error. `versionState` is `waiting`
   or `approved`.
5. `minion_creator_messages` with the `versionId`: read the review thread,
   or answer with `body`.

## Your own notes

Updates replace this file. Put lasting notes for an addon in that addon's folder,
for example `LuaMods/<Name>/AGENTS.md`. Agents that read nested guidance files
pick it up when they work in that folder.
