# API-Explorer

API-Explorer is an addon that shows the FFXIVMinion Lua API while the game
runs: every group of the API, the live value of what can be read safely, a
**Run** button for calls, and a Lua example for most functions. Its source is
readable on purpose: copy from it into your own addon.

Open it from the sidebar entry **API Explorer**. The contract of every function
is in `Data/AddonSdk/FFXIVMinion.d.lua` and `FFXIVMinion.GUI.d.lua`; the
Explorer follows them. When the two disagree, the declarations win.

## Layout

- `api/<Group>.lua`: one file per API group, such as `api/Navigation.lua` for
  `Navigation`. `api/Registry.lua` sorts the groups into categories.
- `views/MainPanel.lua`, `ui/Theme.lua`, `framework/App.lua`: the Explorer's
  own window. They show how a larger addon draws a three-column window, but
  you do not need them to use the API.
- `main.lua`: the addon's callbacks.

## One row per API member

Each group file lists its members as tables:

| Field | Meaning |
| --- | --- |
| `id` | The full name, such as `"Navigation.CreateQuery"` or `"Navigation.Query.FindPathAsync"` for a method of an object. |
| `signature` | Parameters and return types. |
| `summary` | What it does, with limits and units. |
| `parameters`, `returns` | One row per value: name, type and meaning. |
| `failure` | When it raises or what it returns on failure. |
| `sideEffect` | What a run changes in the game. |
| `command` | `true`: the call changes game or addon state. The Explorer runs it only on a click. |
| `example` | Lua for the call; the panel shows it with a copy button. |

## Finding the example for a function

Search the `api` folder for the member's ID, for example
`id = "Navigation.CreateQuery"`, and read its `example` field. Some files
build their examples in one table near the group's end (`local examples = {`),
keyed by the same ID. Recipes, several calls doing one task, are in the
`recipes` folder and in the group's Recipes section; the same examples, one
file per API table, are in `Data/AddonSdk/api-examples/` (start at its
`README.md`).

- An example runs as written in an addon: it makes the values it needs
  (the player's position, the current target, an item ID with a comment).
- A method's example uses the object its constructor's example made:
  `query` from the group's `CreateQuery` (such as `Entities.CreateQuery`), `nav` from
  `Navigation.CreateController`, `timeline` from `Timeline.Create`, `engine`
  from `Reactions.Create`, `handle` from `Event.On`.
- "-- inside a window:" means `OnRender` between `GUI.Begin` and `GUI.End`;
  "-- every update:" means `OnUpdate`; "-- at file level" means outside every
  function, so the value is kept between frames.
- `log(...)` writes a line to the addon log and the console.

Members without an example are usually shown live or run with the **Run**
button: read the group's `execute` and `refresh` functions in the same file to
see the exact call.
