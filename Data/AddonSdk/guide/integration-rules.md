# Integration rules

Purpose: when a user says "make me X in the game", these rules decide where X lives, how it looks and behaves, and what you check before you say it is done, so the result fits FFXIVMinion's existing interface.

Sources: the guide blocks of [FFXIVMinion.d.lua](../FFXIVMinion.d.lua) ("Writing an addon", "MinionCore: building bot modes and combat routines", "SETTINGS AND THE GUI") and [FFXIVMinion.GUI.d.lua](../FFXIVMinion.GUI.d.lua) ("A SIDEBAR PANEL"), [MinionCore.md](../MinionCore.md), and the examples in [../examples/](../examples/). When this file and a declaration disagree, the declaration wins.

## 1. Choose the surface

| The user asks for | Build | Start from |
| --- | --- | --- |
| A tool to look at or edit something (a list, an editor, a tracker, a calculator) | A sidebar entry (`RegisterSidebarPanel`) that shows and hides one window, drawn in `OnRender` | `examples/SidePanelExample` |
| Something that runs by itself (a farm loop, an errand, a route, any "do X until Y") | A bot mode: a tile in the MinionCore panel (`Modes.Register`), choices with `Modes.SetChoices`, settings in the mode's section drawn with `SettingRows`, published settings for agents | `examples/BotModeExample`, `MinionCore.md` "Bot modes" |
| A bigger window that belongs to a mode (an editor, a map, a list of its targets) | A sidebar panel the mode's tool row opens (`section.tools` with `panel`, at most 4 tools); the card's `section.button` for the main one | `examples/BotModeExample` (points window), `MinionCore.md` "Tools" |
| An action on one settings row ("edit this", "reset", "use my position") | `SettingRows.IconButton` right after that row | `MinionCore.md` "Settings rows" |
| How the character fights (a rotation, a job's priorities) | A combat routine (`Routines.Register`, Lua or data). Never a mode. | `MinionCore.md` "Combat routines" |
| A reaction in fights (mitigate, interrupt, heal on a cast or low HP) | An intent answer in the routine, the automated reactions surface (`Routines.CallEngine("automatedReactions", ...)`) or a fight plan (`Plans.Register`) | `MinionCore.md` "Automated reactions", "Fight plans" |
| A trigger outside combat ("when X is said or appears, do Y") | A `Reactions.Create` engine or `Event.On` handlers inside the addon that owns the feature | SDK "EVENTS"; `api-examples/Reactions.md` |
| A sequence of game steps the player wants to run from MinionCore | A plan (`QuestProfiles.Register`) or a task file, built from free steps | `MinionCore.md` "Plans and tasks" |
| Doing something MinionCore does by itself (retainers, selling, repairs, food) in the addon's own way while its plan runs | `globalOverwatchOff` in that plan's JSON. It ends with the plan; there is no global switch, never ask the player to turn something off for good. An own mode needs nothing: the Global overwatch acts only in MinionCore's plans | `MinionCore.md` "Turning Global overwatch off", `api-examples/QuestProfiles.md` |
| Own icons, colors or an own section in the mode picker | The look fields (`icon`, `iconId`, `color`, `background`, `group`) of the mode, its choices and plans; one `group` text for all of a developer's entries | `MinionCore.md` "Look and own section" |
| A one-off action ("sort my bags now", "copy my position") | A button in the window or mode section the feature already has. Not a new window. | `examples/SidePanelExample` ("Copy position") |
| An action on one item | An entry in the game's item context menu (`GameGUI.AddItemMenuEntry` with a callback; a filter shows it only on the items it is for). At most 4 per addon | `api-examples/GameGUI.md` |
| A fact about an item (its price, what it is good for) | A line in the game's item tooltip (`GameGUI.AddItemTooltipLine`; `{market}` and `{vendor}` fill in prices, a filter limits it to the items it is for). At most 4 per addon. MinionCore already shows the market and vendor price | `api-examples/GameGUI.md` |
| Showing something in the world (a range, a spot, a warning) | `Overlay` shapes and `Overlay.Label` | Section 4 below |
| A message the player must not miss | `Alerts.Show`; sticky (`Alerts.Severity.Error` with `sticky` true) only for real problems, rarely | SDK "SETTINGS AND THE GUI" |

If the request fits a built-in MinionCore module (questing, levelling, duties,
FATEs, gathering, crafting, retainers, travel, Assist, Party Follow), say so
and offer to configure or extend it (a plan, a task, a fight plan, a
routine). Do not rebuild it.

One addon owns one feature. Put several related panels or modes in that one
addon (distinct panel `id`s, up to 8 modes per addon) instead of several
addons that depend on each other.

A pack for one area of the game (field operations, deep dungeons, treasure
maps) is one addon that the player runs from the MinionCore panel:
`MinionCore.md` "One addon, one place". When a developer plans one, suggest
this shape before writing code: one mode, its activities as choices under one
`group`, settings
in the section with `SettingRows`, row actions with `SettingRows.IconButton`,
bigger windows on the tool row, combat as a routine and fight plans. Store
addons are reviewed against it.

When the addon is meant for the store, also apply `MinionCore.md` "Store
packs" and tell the developer what follows from it:

- A request that rebuilds MinionCore's shared base (quests and unlocks, Level
  up, story and normal duties, getting items, retainers, market selling,
  relics, collecting) is not a store pack: say so and offer a plan, task or
  fight plan instead. The exception is an order tool with large orders and
  production planning on top of "Get items"; it needs Premium.
- A pack that runs unattended or does what a Premium module does is marked
  "Needs Premium"; say which applies.
- Prefer plans, tasks, fight plans and data routines on MinionCore's steps;
  write a mode only for what they cannot do.
- One product for the whole area, no library product, no dependency on
  another store product.
- Keep its average below 1 ms per call in normal use (in-game Addons page);
  review refuses slower addons.
- A subscription offer runs at least 180 days.
- A game function the API lacks: name it and draft the request for it
  (what it should return or do, an example call). Do not build the pack
  around the gap.

## 2. Look

The user's interface rule: simple and clear. Common flows first, consistent
alignment, the existing widget style, advanced options only when relevant.

- No taglines, helper text, explanatory paragraphs or secondary labels. If a
  screen seems to need them, fix the layout instead. Tooltips only where a
  short label cannot say it.
- Settings rows: in a mode section, a routine's `OnSettings` popup and your
  own windows, draw settings with `SettingRows` (`Column`, `Switch`,
  `Number`, `Choice`, `Status`, `Begin`/`End` for a custom control). Build the
  label list once and pass one `SettingRows.Column(labels)` to every row, so
  labels and controls align in one column.
- Read-only values use `SettingRows.Status`, not a disabled input.
- An action that belongs to one row is `SettingRows.IconButton` in that row's
  free right slot, not a button on a line of its own. A mode's windows open
  from its tool row (`section.tools`), lit while they show.
- Sizes from `GUI.GetFrameHeight()` and `GUI.CalcTextSize`, never fixed
  pixels; colors from `GUI.GetStyleColorVec4` (`ImGuiCol.CheckMark` is the
  profile accent) or `IconColors`. Then the window follows font size, UI scale
  and language.
- Glyphs only from `Icons` (sidebar entry, mode tile, choice tiles, section,
  buttons). Pick the plainest match; reuse the same glyph for the same
  feature everywhere. A sidebar entry, mode, choice or plan may show a game
  icon (`iconId`) or your own square PNG (`image`) instead; keep the glyph
  too, for menus and titles.
- Windows: a stable ID (`GUI.Begin("Title###<panel id>", true)`), the size
  set once with `GUI.SetNextWindowSize(w, h, ImGuiCond.FirstUseEver)` so the
  player's own size and position win and are kept. Never set position or size
  every frame. Long lists go in a child (`GUI.BeginChild`).
- Closing a window hides its panel: when `GUI.Begin` returns not open, call
  `SetSidebarPanelVisible(id, false)` and return.
- Sidebar entry: short `title` (the feature's name, one or two words),
  `tooltip` only when it adds something, an `icon`, and `sortOrder` 0 unless
  the user asks for a place.
- Names: modes up to 48 bytes, a description of one line (160 bytes), choice
  names short and grouped (`group`). Use the player's words for the feature,
  not internal names. Status words: "Running", "Stopped", "Waiting for
  ...", never debug text.
- Text: keep English at the call site; `Lang.Get()` gives the profile's
  language and `Lang.GetText(key)` the native UI's own translation.
- Empty states: one disabled line (`GUI.TextDisabled("No target")`), not a
  paragraph.

## 3. Behave

- Register in `OnLoad`: panels, modes, choices, routines, plans, events.
  Check results: `Modes.Register` returns false when the mode limit is
  reached; tell the player once with an alert.
- Logic and timers in `OnUpdate` (also runs while the game is minimized or
  the GUI hidden); `OnRender` and `section.OnDraw` only draw, as cheaply as
  `OnUpdate`. Never decide or move in a draw callback.
- Never block the frame: no waiting loops, no full-sheet scans per update.
  Throttle with `MonotonicNow()`; read static lists once.
- A mode's state lives in your addon. Read the choice with `Modes.GetChoice`
  in `OnStart`. Start, Stop and the choice stay with the MinionCore panel;
  call `Modes.Start`/`Modes.Stop` only on the player's clear request (a mode
  that cannot go on may stop itself with a short alert, as the example does).
- Stop cleanly on every path: `OnStop`, `OnPause`, a failed step and
  `OnUnload` all stop your navigation controller, queries, held inputs and
  timers. The host drops a mode on unload without calling `OnStop`.
- Lock settings that apply at start while the mode runs (`enabled = false` on
  the row); refuse them in the published `SetSetting` too.
- Save settings with `LocalDB.Open`, read once in `OnLoad`, written only on
  change. Settings that depend on the character (positions, jobs, choices)
  go per character, keyed by `Entities.GetPlayer().ContentId` (the example's
  `Settings.UseCharacter`). The profile holds only what the host owns.
- Publish up to 16 settings of a mode (`settings`, `GetSetting`,
  `SetSetting`) so agents and the player's other tools can read and change
  them.
- Publish state with `Addon.SetState(key, status, reason, data)` whenever it
  changes, and checks with `Addon.Report`, so an agent can verify through
  `minion_addon_observations`.
- Combat: a mode that talks, rides or interacts holds the routine with
  `Modes.HoldCombat(true)` and releases it after; `allowsCombat = false` for
  modes that never fight. Mark targets with `Modes.SetTargetHint` instead of
  fighting yourself.
- Movement through `Navigation.CreateController` or `Travel.CreateJourney`,
  one owner at a time; stop only what you own.
- Features MinionCore gates: check `Addon.FeatureState` before offering a
  button that starts a MinionCore plan.

## 4. Overlays and labels

- Frame shapes (`Overlay.Circle`, `Overlay.Line`, `Overlay.Text`,
  `Overlay.Draw`) last one update: call them every update from `OnUpdate`
  while they should show. Timed shapes (`Overlay.SetShape`) stay until they
  expire or you remove them, and follow uneven ground.
- Messages in a busy scene use `Overlay.Label` with a level
  (`Overlay.LabelLevel.Note`, `Alert`, `Now`); `Note` for information,
  `Now` only for "act now". Many plain labels at once: `Overlay.Text`.
- Respect `Overlay.Limits`; a full budget returns false. Draw only what the
  player turned on, and give every overlay a switch in your settings.

## 5. Do not

- Own top-level floating toolbars, always-on windows or windows that open
  themselves. A mode's windows open from its tool row (`section.tools`) or
  card button; other windows from their sidebar entry.
- Draw into the MinionCore panel, its bar or another mode's section, or read
  MinionCore's globals. Use `Modes`, `Routines` and `Routines.CallEngine`.
- Replace or copy a built-in module; extend it through plans, tasks, fight
  plans, routines and published settings.
- Hide unattended logic in a routine, a draw callback, an event handler or
  `OnUpdate` without a mode: anything that runs by itself is a mode the
  player starts and stops.
- Add your own Start/Stop buttons for a mode outside the MinionCore panel.
- Write the profile's host-owned settings, the login choice, or another
  addon's data.
- Copy the SDK declarations into the addon or load them.
- Leave test addons behind. Every loaded addon with a bot mode adds tiles to
  the player's mode picker, and debug windows clutter the sidebar. An example
  addon created only to look at, or used as a starting point and then
  replaced, is unloaded (`minion_addon_unload`) and its folder removed from
  `LuaMods/` before you report. No test addons, test modes or debug windows
  stay loaded when you say "done".

## 6. Self-check before "done"

Run every line and report the result of each.

1. `minion_addon_reload` (or `minion_addon_load`) succeeded and
   `minion_lua_diagnostics` of the new generation shows no error for the
   addon; `minion_addon_inventory` shows it loaded.
2. It appears where the table in section 1 says: sidebar entry, mode tile and
   choices (`minion_modes`), routine for the job (`minion_routines`), item
   menu entry.
3. `minion_screenshot` with a `region` around the panel or window you
   built and a small `maxWidth` (such as 600) shows it as intended: aligned
   rows, no helper text, sensible size. One picture per check, not a loop.
   An older launcher without the tool: ask the user to look.
4. Start and stop work: `minion_mode_control` `select`, `start`, `stop` with
   fresh values; the character stops moving after Stop and after
   `minion_addon_unload`.
5. Settings persist: change one, `minion_addon_reload`, read it again
   (`Modes.GetSettings` or observations).
6. `minion_addon_observations` shows the state you published, and an
   independent game reading confirms the effect.
7. `minion_performance` shows no new cost spike from the addon.
8. Nothing temporary is left: test and example addons you created only to
   try something are unloaded and removed from `LuaMods/`, test modes are
   gone from `minion_modes`, debug windows are closed.
9. You told the user what was verified live and what was not.
