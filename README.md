# FFXIVMinion SDK: Lua API for FFXIV addons

[FFXIVMinion](https://www.ffxivminion.com) is an FFXIV bot and automation
platform: a desktop launcher plus an in-game Lua runtime with navigation,
combat routines, quests, crafting, gathering and more. This repository is its
public addon SDK. It holds the Lua API declarations, the guides, example addons
and the readable source of API Explorer, the in-game API reference.

These are the same files every FFXIVMinion installation receives in
`Data/AddonSdk/` and `LuaMods/API-Explorer/`. They are updated with each
release.

## What is in here

| Path | Content |
| --- | --- |
| [`Data/AddonSdk/FFXIVMinion.d.lua`](Data/AddonSdk/FFXIVMinion.d.lua) | Game and runtime API: entities, player, party, actions, combat, navigation, inventory, market, crafting, gathering, fishing, quests, duties, travel and more. |
| [`Data/AddonSdk/FFXIVMinion.GUI.d.lua`](Data/AddonSdk/FFXIVMinion.GUI.d.lua) | Windows, widgets and the sidebar. |
| [`Data/AddonSdk/api-examples/`](Data/AddonSdk/api-examples/README.md) | Recipes and an example for every function, one file per API table. |
| [`Data/AddonSdk/examples/`](Data/AddonSdk/examples/) | Example addons: `MinimalAddon`, `SidePanelExample`, `BotModeExample`. |
| [`Data/AddonSdk/guide/`](Data/AddonSdk/guide/README.md) | Guide for building addons with an AI agent: working loop, integration rules, game facts, pitfalls. |
| [`Data/AddonSdk/MinionCore.md`](Data/AddonSdk/MinionCore.md) | How an addon plugs into MinionCore: bot modes, combat routines, plans. |
| [`LuaMods/API-Explorer/`](LuaMods/API-Explorer/README.md) | API Explorer's source: every API group with live values, a Run button and an example. Copy from it. |
| [`AGENTS.md`](AGENTS.md) | The guide AI agents read in an installation: files, MCP connection, starting a game, publishing. |

The `.d.lua` files are declarations for the
[Lua Language Server](https://luals.github.io/): open this folder in an editor
with LuaLS (for example VS Code with the Lua extension) to get completion and
type checks. They describe the runtime's globals; an addon never loads them. If
a function is not declared there, it does not exist.

## Getting started

1. Create a free account at [ffxivminion.com](https://www.ffxivminion.com) and
   install the launcher.
2. Copy an example from `Data/AddonSdk/examples/` into `LuaMods/<Name>/` of
   your installation and give it a new `Name=` in its `module.def`.
3. Start the game from the launcher. The addon loads with it; a side panel
   opens from the sidebar.

AI agents such as Codex, Claude Code and Cursor connect to the launcher's MCP
server and can write, reload and test addons in the running game; the
launcher's **AI Connections** page shows the setup. Start with
[`AGENTS.md`](AGENTS.md) and the
[agent guide](Data/AddonSdk/guide/README.md).

## Publishing

Addons can be shared or sold in the FFXIVMinion store; see
[Publishing to the store](AGENTS.md#publishing-to-the-store).

## License

The files in this repository are under the [MIT License](LICENSE). The
FFXIVMinion launcher and runtime are closed source and are not covered by it;
see [Open API, closed binaries](AGENTS.md#open-api-closed-binaries).
