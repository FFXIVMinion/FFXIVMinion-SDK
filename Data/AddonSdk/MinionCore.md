# MinionCore for addon authors

What an addon may use to work with MinionCore: bot modes, combat routines,
fight plans, plans and tasks, MinionCore's public surfaces and the Premium
rules. Everything here is reachable from a local addon in `LuaMods/<Name>/`.
The functions are declared in `FFXIVMinion.d.lua` (game and runtime) and
`FFXIVMinion.GUI.d.lua` (windows and widgets) beside this file. Working
addons are in `examples/`.

## What MinionCore is

MinionCore decides what the bot does. The runtime hosts it: the native `Modes`
and `Routines` groups own every registration, the active mode, Start and Stop,
the MinionCore panel, its bar and the sidebar entry. Exactly one mode is
active; the combat routine chosen for the current job runs beside it while the
mode allows combat. The player chooses both; an addon only offers them.

The MinionCore addon is one client of that host. It registers the mode
**Plan** (`MinionCore:quest`), whose picker choices are the plans (Assist,
Party Follow, Level up, the player's own plans), and the combat engine that
runs routines written as data, fight plans and automated reactions. Addons run
in separate Lua environments: never read MinionCore's globals. Use the native
groups and `Routines.CallEngine`. A mode or routine addon does not depend on
the MinionCore addon; it needs only the runtime.

## Call order and limits

Each update, on the game thread:

1. Native events run (`Event.On` handlers).
2. The host applies queued choices (stops the old mode, starts the new one),
   runs the running mode's `OnUpdate`, then the routine's `OnUpdate` unless
   the mode holds combat.
3. Every addon's `OnUpdate`, then its `OnRender` in a drawn update.
4. In a drawn update the panel, the bar and the section window are drawn:
   `section.OnDraw` where the section shows, a routine's `OnSettings` while
   its popup is open.

While the game is minimized or the GUI is hidden, steps 1 to 3 run without
`OnRender` and nothing is drawn.

- A Lua error in a mode's or routine's `OnStart`, `OnUpdate` or `OnStop` stops
  MinionCore with a sticky alert; the failing entry gets no `OnStop`. An error
  in `section.OnDraw` switches the section off, in `OnSettings` hides the
  popup, in `OnChoicePicked` turns that callback off, each until the next
  registration.
- Control calls (`Modes.Select`, `Modes.Start`, `Modes.Stop`,
  `Routines.Select`, `Routines.SetToggle`) record a request that takes effect
  in the next update, never inside the caller. `Modes.Start` and `Modes.Stop`
  from an addon show an alert that names the addon: call them only on a clear
  request by the player.
- When an addon unloads, the host drops its modes and routines **without**
  `OnStop`; a running mode of that addon stops the bot. Stop your own
  movement and timers in `OnUnload`.

| Limit | Value |
| --- | --- |
| Modes | 8 per addon, 32 in total |
| Mode ID | 1 to 32 letters, digits, `_`, `-`, `.`; the host makes it `"<addon>:<id>"` |
| Choices per mode | 64; choice ID 1 to 128 letters, digits, `_`, `-`, `.`, `:` |
| Published settings per mode | 16 |
| Target hints | 32 |
| Routines | 64 per addon, 128 in total; 16 toggles each |
| Fight plans, plans | 1024 per addon, 2048 in total; 256 KiB of JSON each |

## Bot modes

A mode is the bot's job: questing, FATEs, a farm loop. It appears as a tile in
the mode picker of the MinionCore panel; the player chooses it and presses
Start. `examples/BotModeExample` is a complete mode.

### Modes.Register

Register in `OnLoad`. Registering again replaces the mode; a running mode
restarts. Bad fields raise; `false` means the limit is reached.

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | string | Local ID, see Limits. |
| `name` | string | Card and picker text, up to 48 bytes. |
| `description` | string? | One line under the name, up to 160 bytes. |
| `icon`, `iconId`, `color`, `background`, `group` | | How its tile looks and where it stands, see Look and own section. |
| `allowsCombat` | boolean? | False: the combat routine never runs while this mode runs. Default true. |
| `runsInLobby` | boolean? | True: Start also works on the title screen and in character selection. Default false. |
| `OnUpdate` | function | Every update while the mode runs, before the routine. Required. |
| `OnStart`, `OnStop` | function? | The mode starts; it stops (Stop, another mode or choice, its own `Unregister`). Target hints are cleared after `OnStop`. |
| `OnPause`, `OnResume` | function? | The player paused the bot (a right-click on Start/Stop). No `OnUpdate` runs until `OnResume`; stop movement in `OnPause`. A stop during a pause gets no `OnResume`. |
| `OnChoicePicked` | `fun(choiceId)`? | The player clicked one of the mode's choice tiles, after it was selected. Never for `Modes.Select` or an agent's select. |
| `section` | table? | The mode's own GUI, below. |
| `settings` | table? | Up to 16 published settings, below. Needs `GetSetting` and `SetSetting`. |
| `GetSetting` | `fun(key): boolean\|number`? | Reads one published setting. |
| `SetSetting` | `fun(key, value): boolean`? | Changes one; true when accepted. |

The mode's state lives in your addon: read the choice with
`Modes.GetChoice("<addon>:<id>")` in `OnStart`. Helpers for the running mode's
owner: `Modes.HoldCombat(held)` pauses the routine without stopping it (talking
to an NPC, riding); `Modes.SetTargetHint(entity, "avoid"|"prefer"|nil)` marks
targets for the routine. Readers: `Modes.List`, `Modes.GetActive`,
`Modes.IsRunning`, `Modes.IsPaused`, `Modes.IsCombatAllowed`,
`Modes.IsSectionShown`.

### The section

`section = { title?, icon?, button?, tools?, bar?, OnDraw }`. While the mode
is chosen, the host draws `OnDraw(view)`:

| View | Where | Size |
| --- | --- | --- |
| `"panel"` | Under the mode card | 16 frame heights wide; scrolled past the screen's bottom edge or 28 frame heights |
| `"window"` | Its own window (the button beside the card, unless `button` is set) | Fills the window; put long lists in a child |
| `"bar"` | The drawer under the bar, only with `bar = true` | At least 15 frame heights wide; scrolled past 14 |

`OnDraw` draws widgets only, never `GUI.Begin` or `GUI.End`, and runs once per
frame for each place it shows. Keep it as cheap as `OnUpdate`. `button = {
icon, tooltip?, OnClick }` replaces the window button with your own (such as
"open the editor"). `title` (up to 48 bytes) and `icon` name the window and the
bar button. No addon draws into the panel, the bar or another mode's section.

Settings belong in the section, drawn with `SettingRows` (below) so they look
like MinionCore's own. Save them in your addon's `LocalDB`; the profile holds
only what the host owns.

### Tools

`tools` is the section's tool row: up to 4 icon buttons that the host draws
above `OnDraw`, aligned to the right edge, wherever the section shows (panel,
own window, bar drawer). They open the mode's bigger windows (an editor, a
map, a list) or run one action.

| Tool field | Meaning |
| --- | --- |
| `icon` | One glyph from `Icons`. Required. |
| `tooltip` | Up to 96 bytes. |
| `panel` | ID of a sidebar panel this addon registered (`RegisterSidebarPanel`). The host shows or hides it on a click and lights the icon while it shows. Disabled while this addon owns no such panel. |
| `OnClick` | A function run on a click, like `OnDraw`. An error disables the tool until the mode registers again. |

Each tool has exactly one of `panel` and `OnClick`; bad fields raise. The
card's `button` stays the mode's main tool (MinionCore's Plan mode opens the
Task Studio with it); `tools` hold the rest.

```lua
RegisterSidebarPanel({ id = "MyAddon.map", title = "Farm map", icon = Icons.Map })
Modes.Register({
    id = "farm", name = "Farm", OnUpdate = update,
    section = {
        OnDraw = drawSection,
        tools = {
            { icon = Icons.Map, tooltip = "Farm map", panel = "MyAddon.map" },
            { icon = Icons.ArrowsRotate, tooltip = "Reset counters", OnClick = resetCounters },
        },
    },
})
```

### Choices

A mode that runs one of several things lists them as choices; the picker then
shows their tiles instead of the mode's own, and the card shows the chosen
one. The host saves the choice per profile; choosing another while the mode
runs restarts it.

```lua
Modes.SetChoices("walk", {
    { id = "line", name = "Back and forth", icon = Icons.Route, color = "green" },
    { id = "square", name = "Square", icon = Icons.ArrowsSpin, color = "blue" },
})
```

| Choice field | Meaning |
| --- | --- |
| `id` | Unique in the list. |
| `name` | Tile and card text, up to 48 bytes. |
| `description` | Tooltip, up to 160 bytes. |
| `icon`, `iconId`, `image`, `color`, `background`, `group` | The choice's own look; what it leaves out comes from its mode. Its own `icon`, `iconId` or `image` replaces the mode's picture. |
| `badge` | Glyph from `Icons` in the tile's corner, such as `Icons.Lock`. |

An empty list shows the mode's own tile again. Changing the list never
restarts the mode.

### Look and own section

Optional fields of `Modes.Register`, of each choice and of
`QuestProfiles.Register`:

| Field | Type | Meaning |
| --- | --- | --- |
| `icon` | string | One glyph from `Icons`. Default: a robot for a mode, MinionCore's plan glyph for a plan. |
| `iconId` | integer | A game icon (1 to 1999999) instead of the glyph, such as `Items.GetItemIconId(itemId)`. The glyph shows until it is loaded and when there is none with this ID. |
| `image` | string | A PNG file of your addon instead of `iconId` and the glyph, drawn as a square: its path in the addon folder, such as `"images/maps.png"`. At most 512 KiB and 128 x 128 pixels; any smaller size works, and 64 x 64 stays sharp at every UI scale. A missing or bad file raises. |
| `color` | string or integer | The glyph's color: an `IconColors` name (`"red"`) or `0xAARRGGBB` (alpha ignored). |
| `background` | string or integer | The tile's fill, same values. The text turns dark on a light fill. |
| `group` | string | The section's heading, up to 32 bytes. |

Entries with the same `group` share one section, whichever mode or addon they
come from. Give all your modes, choices and plans the same text and they stand
together under your heading:

```lua
Modes.Register({ id = "maps", name = "Treasure maps", OnUpdate = update, icon = Icons.Map, color = "yellow", group = "My pack" })
QuestProfiles.Register({ id = "MyAddon.daily", data = json, iconId = 60561, background = 0xFF24364A, group = "My pack" })
```

The mode card, the bar's section button and the sidebar's MinionCore entry
show the chosen entry's look. Text-only places, such as window titles, menus
and tooltips, show its glyph, so give an `icon` also with an `image`. Images
are read once per addon load: reload the addon after editing one. A published
addon carries its PNG files in its package.

- Tiles without a group stand at the top, then MinionCore's sections, then
  the addons' in the order their groups first appear; tiles in a section are
  sorted by name. The first group of a mode with choices is shown in full;
  every other section shows five rows and then scrolls.
- The chosen tile always has the accent fill and a plain glyph, so do not use
  a color as the only sign of a state; use `badge`.
- `group = "MinionCore"` raises: that heading is MinionCore's own.
- Colors are for telling your entries apart. Give one section one or two
  colors, not one per tile, and prefer `IconColors`, which are chosen for the
  dark UI.
- `Modes.List` and `QuestProfiles.List` return the fields; colors as
  `0xFFRRGGBB`.

### Published settings

Settings listed in `settings` are readable and writable by agents and other
addons through `Modes.GetSettings(modeId)` and `Modes.SetSetting(modeId, key,
value, settingsRevision)`; the launcher's `minion_modes` shows them.

| Field | Meaning |
| --- | --- |
| `id` | 1 to 32 letters, digits, `_`, `-`, `.`; unique in the mode. |
| `label` | 1 to 96 bytes. |
| `type` | `"boolean"` or `"number"`. |
| `min`, `max`, `step` | Numbers only; finite; `step` optional. |

The host checks type, range and step before calling `SetSetting`, then reads
the value back with `GetSetting`. Return false from `SetSetting` to refuse
(for example while the mode runs). Callbacks are never handed to readers.

### Example

```lua
local running = false
local LABELS = { "State" }

function OnLoad()
    Modes.Register({
        id = "hello",
        name = "Hello",
        icon = Icons.Hand,
        allowsCombat = false,
        OnStart = function() running = true end,
        OnUpdate = function() end,
        OnStop = function() running = false end,
        section = { OnDraw = function(view)
            local column = SettingRows.Column(LABELS)
            SettingRows.Status("state", LABELS[1], running and "Running" or "Stopped", column)
        end },
    })
end
```

## Settings rows

`SettingRows` (API-Lib) draws the rows of MinionCore's own settings: a gray
bar one frame high, the label at the left, the control from a shared label
column. Sizes come from the frame height, so rows follow the font size and UI
scale. Call them in `section.OnDraw`, a window or `OnSettings`; no call
allocates a table.

| Function | Returns | Draws |
| --- | --- | --- |
| `SettingRows.Column(labels)` | width | Nothing: the widest of `labels`. Pass it to every row. |
| `SettingRows.Switch(id, label, value, column, enabled?)` | changed, value | A switch. |
| `SettingRows.Number(id, label, value, column, min, max, step?, enabled?)` | changed, value | A whole-number field, clamped and snapped to `step` from `min`. |
| `SettingRows.Choice(id, label, items, selected, column, enabled?)` | changed, index | A dropdown of `items` (strings), filling the row. |
| `SettingRows.Status(id, label, text, column, tooltip?, color?)` | none | A read-only value, cut to fit; the whole text on hover. |
| `SettingRows.Begin(id, label, column)` | right | A row for your own control: the cursor is where the control starts, `right` its right edge. Draw one control one frame high, then `SettingRows.End()`. Rows do not nest. |
| `SettingRows.IconButton(icon, tooltip?, lit?, enabled?)` | pressed | One icon in the free slot at the right end of the row drawn just before, such as "edit this" or "reset". Call it right after the row, once; otherwise it raises. `lit` fills it while the view it opens shows. |

`enabled = false` dims a switch and ignores edits. `id` must be unique among
the rows of one window. Build the `labels` table once, not per frame.

```lua
local LABELS = { "Pause at each point", "Distance (yalms)", "Route" }
local pause, distance = true, 8
local routeName, editorOpen = "Limsa loop", false

local function drawSection(view)
    local column = SettingRows.Column(LABELS)
    local changed
    changed, pause = SettingRows.Switch("pause", LABELS[1], pause, column)
    changed, distance = SettingRows.Number("distance", LABELS[2], distance, column, 3, 20)
    SettingRows.Status("route", LABELS[3], routeName, column)
    if SettingRows.IconButton(Icons.Pen, "Edit the route", editorOpen) then
        editorOpen = not editorOpen
    end
end
```

## Side panel windows

A tool with its own window (an editor, a list) registers a sidebar entry and
draws the window in `OnRender`: `RegisterSidebarPanel({ id?, title?, tooltip?,
icon?, sortOrder?, visible? })`, `IsSidebarPanelVisible(id)`,
`SetSidebarPanelVisible(id, visible)`. See `examples/SidePanelExample` and the
sidebar section of `FFXIVMinion.GUI.d.lua`. Start, Stop and the choice of mode
stay in the MinionCore panel.

A registered panel is listed under the sidebar's "All windows". It is on the
strip only after the player pins it there (an addon cannot pin). A window
that belongs to a mode opens from the mode's tool row (`section.tools` with
`panel`), as `examples/BotModeExample` does with its points window.

## One addon, one place

A pack that covers one area of the game is one addon, and the player uses it
from the MinionCore panel:

| What | Where |
| --- | --- |
| Starting it | One mode (`Modes.Register`); its activities are choices (`Modes.SetChoices`), such as one Field Operations mode with Eureka, Bozja and Occult Crescent. Never a Start button of your own. |
| Its heading in the picker | One `group` text for its mode, choices and plans, such as the pack's name (Look and own section). |
| Its settings | The mode's section, in `SettingRows`; one-off actions on a row with `SettingRows.IconButton`. |
| Its bigger windows | Sidebar panels opened from the section's tool row (`tools`, at most 4) or the card's `button`. |
| Combat | A routine (`Routines.Register`), fight plans (`Plans.Register`) and automated reactions, picked in the panel's combat row. |
| Sequences for plans | Plans and tasks (`QuestProfiles.Register`) built from MinionCore's steps. |

Store addons are reviewed against this table. An addon that opens windows by
itself, draws its own toolbar, or splits one area of the game into several
addons that depend on each other is sent back.

## Store packs

Rules for addons sold in the store, on top of the table above.

**What a pack may cover.** MinionCore's shared base stays MinionCore's:
quests and unlocks, Level up (FATEs, leves, Hunting Log, Grand Company
missions), story and normal duties, getting items (gathering, crafting,
buying), retainers, market selling, relics and collecting. No store addon
replaces or copies them, also not with Premium. A pack goes deeper where
MinionCore has a basic version (Deep Dungeon, fishing, Gold Saucer) or covers
what MinionCore does not (field operations with the relic steps inside them,
Blue Mage, Beastmaster, treasure maps, hunts, endgame combat, raid tools,
PvP).

Order tools are the one exception for getting items: a pack may add large
orders and production planning on top of MinionCore's "Get items". It needs
Premium and uses MinionCore's own travel, gathering and crafting.

**When it needs Premium.** A pack that runs unattended, or does what a
Premium module does, is marked "Needs Premium" (see Premium below). A pack
the player drives (combat routines, raid tools, PvP) runs on Free.

**How it is packaged.**

1. One product per developer and area of the game: all expansions, all jobs
   and all activities of that area inside, not one product each.
2. Content before code. Plans, tasks, fight plans and data routines built on
   MinionCore's steps run in MinionCore's runner, can stand in the player's
   own plans, and need Premium through the steps they use. Write your own
   mode only for what those steps cannot do.
3. Code is one mode with choices, laid out as in "One addon, one place".
4. No "core" or library products. Code shared between your packs ships
   inside each pack. A pack depends only on MinionCore and API-Lib, never on
   another store product.
5. Use MinionCore's services instead of your own: travel (`travel` surface),
   combat through routines, mechanics as fight plans, prerequisites as plans.

**How it is sold.** Once, or as a subscription for content that changes with
every patch (endgame routines, PvP, raid tools). A subscription runs at least
180 days: offer 6 months, a year or both. The duration of an offer that was
sold is fixed; add a new offer for another duration. Subscribers keep the price
they subscribed at: a higher price applies to new buyers only, and a sale price
stays with everyone who subscribes or renews during the sale. A raid product
holds all current fights.

**How fast it must be.** Review refuses an addon that averages more than 1 ms
per call in normal use. The in-game Addons page shows the average and marks
1 ms as slow. Only your own event handlers count; fight plans, plans and data
routines run in MinionCore's engine.

**A missing game function.** API-Lib and the native API are maintained for
every addon. Request a function you need (what it should
return or do, and how you would call it); it ships with a client update,
declared in the SDK and shown in the API-Explorer. A general Lua helper over
the existing API may be sent as a patch for review. Logic for your area stays
in your pack.

## Combat routines

A routine fights for one or more jobs. The player picks one per job in the
panel. Register it with `Routines.Register(definition)`; it runs while
MinionCore runs and the active mode allows combat. Routine IDs are unique
across addons: prefix them with your addon's name. `"user:"` is reserved.

| Field | Meaning |
| --- | --- |
| `id` | 1 to 64 letters, digits, `_`, `-`, `.`, `:`. |
| `name`, `description` | Up to 64 and 256 bytes. |
| `icon`, `color` | A name from `Icons` and from `IconColors` for its glyph. |
| `jobs` | ClassJob IDs; omit for every job. Include the base class (Marauder 3 with Warrior 21) to cover levels 1 to 100. |
| `mode` | `"pve"` (default) or `"pvp"`. |
| `role` | Blue Mage only (`jobs = { 36 }`): `tank`, `healer`, `melee`, `ranged`, `caster`. |
| `tags` | Up to 6 of `general`, `leveling`, `dungeon`, `raid`, `healFocus`, `damageFocus`. |
| `toggles` | Up to 16 `{ id, label, tooltip?, default?, icon?, short?, color? }`: tiles on the bar, saved per profile. `short` is 1 to 3 capital letters or digits. Read with `Routines.GetToggle(routineId, toggleId)`. |
| `allowCopy` | A published addon allows players to copy this routine's data. |
| `data` | JSON of a data routine (below), up to 256 KiB. No callbacks then. |
| `OnUpdate` | A Lua routine: every update while it runs. |
| `OnStart`, `OnStop`, `OnSettings` | Starts; stops; draws the settings popup. |

A Lua routine (runnable for Marauder and Warrior):

```lua
local HEAVY_SWING = 31
local action = nil

function OnLoad()
    Routines.Register({
        id = "MyAddon.swing",
        name = "Heavy Swing only",
        jobs = { 3, 21 },
        OnStart = function()
            action = Actions.GetAction(ActionType.Action, HEAVY_SWING)
        end,
        OnUpdate = function()
            local target = Target.Get()
            if target and action and action:GetUseStatus(target) == 0 and action.IsInRange then
                Actions.Use(ActionType.Action, HEAVY_SWING, target)
            end
        end,
    })
end
```

### Danger avoidance

MinionCore walks the player out of danger areas while a routine runs, and cuts
a cast that would end too late. The running routine may change that:

| `Routines.SetAvoidance(...)` | Effect |
| --- | --- |
| `"on"` | The default. |
| `"finishCasts"` | A cast under way always ends first, then the walk goes, even if a hit lands meanwhile. |
| `"off"` | Nothing moves the player for a danger: no dodge, no walk to a fight plan's place, no turn away from a gaze and no stop for Pyretic. The routine is in charge. MinionCore's walk into range still keeps out of danger areas. |

Only the addon of the running routine may set it (false for anyone else). It
lasts until the routine changes it or stops; every start begins with `"on"`,
so set it in `OnStart`, or around one important cast:

```lua
-- Every update: this cast must go through, others may be cut.
local player = Entities.GetPlayer()
local casting, actionId = player:GetCastInfo()
Routines.SetAvoidance(casting and actionId == MY_BIG_CAST and "finishCasts" or "on")
```

`Routines.GetAvoidance()` returns the setting, what the dodge does now
(`idle`, `waiting`, `walking`, `holding`) and the longest cast in seconds that
still ends in time (nil: no limit). Start a cast only while it does not walk
and the cast fits:

```lua
local _, dodge, castBudget = Routines.GetAvoidance()
if dodge ~= "walking" and (not castBudget or castSeconds <= castBudget) then
    -- start the cast
end
```

A data routine sets `"settings": { "avoidance": "finishCasts" }`, or the
player does in the Combat Studio under Details. The engine still starts only
casts that fit; `finishCasts` protects one from a danger that shows up later.

### Data routines (schema 1)

A data routine is JSON that MinionCore's engine runs, also from the player's
`CombatRoutines/<job>/<name>.json` files. Unknown fields are rejected; each
problem names its path (`gcd[2].when[1]: needs atLeast`). At start every
action must be in the job kit and in the right lane.

```lua
Routines.Register({ id = "MyAddon.war", name = "My Warrior", jobs = { 3, 21 }, data = [[
{ "schema": 1, "id": "MyAddon.war", "name": "My Warrior", "jobs": [3, 21], "tags": ["general"],
  "toggles": [ { "id": "aoe", "label": "AoE", "default": true } ],
  "gcd": [
    { "id": "overpower", "action": 41, "when": [ { "type": "toggle", "id": "aoe" }, { "type": "enemiesInArea", "atLeast": 3 } ] },
    { "id": "path", "combo": [31, 37, 42] } ],
  "ogcd": [ { "id": "berserk", "action": 38, "when": [ { "type": "inCombat" } ] } ] }
]] })
```

| Top-level field | Meaning |
| --- | --- |
| `schema` | Always 1. |
| `id`, `name`, `description`, `icon`, `color`, `jobs`, `mode`, `role`, `tags`, `toggles` | As in the registration. |
| `actionMode` | `reborn` (default) or `evolved` (patch 8.0; refused before it). |
| `gamePatch`, `levelRange` | Informational: a patch string, `[min, max]`. |
| `settings` | `tickMs` (50 to 250, default 100), `queueWindow` (default 0.5 s), `abilityLock` (default 0.6 s), `avoidance` (`on`, `finishCasts` or `off`, below). |
| `opener`, `gcd`, `ogcd` | Entries: at most 64 per lane, 128 in all; `gcd` needs one. |
| `intents` | `{ <intent>: [entries] }`, at most 8 each; `[]` turns an intent off. |
| `reactions` | Reserved: `[]`. |

An entry is `{ id, action | combo, when?, target?, input?, emergency?, note?,
disabled? }`. IDs are unique across lanes and intents. `action` and `combo`
(2 to 8 IDs) use the job kit's base IDs; the engine uses trait upgrades.
`emergency` (`ogcd` only) is checked before the opener every tick. `input`
`"hold"` is for Evolved routines only.

`target`: `target` (default: the enemy target, yourself for self actions, your
position for ground actions; only enemies are attacked), `self`,
`lowestParty`, `tank`, `deadMember`, `debuffedMember`, `meleeMember`,
`rangedMember`. An entry without its target waits.

Each tick (default 100 ms) the engine answers open intent requests, then
`emergency` entries, then the opener in order, then the first usable `gcd`
entry inside the queue window, else the first usable `ogcd` entry while a
weave slot is free. An entry is usable when enabled, learned at the synced
level, all `when` conditions hold, it has a target, the game reports it ready
and the target is in range and sight.

Conditions (`when`, all must hold; `action` defaults to the entry's). Ranges:
action IDs 1 or more, status IDs 1 to 65535, counts 0 to 99, percents 0 to
100, seconds 0 to 3600, levels 1 to 100, gauge values 0 to 65535, distances 0
to 100 yalms.

| `type` | Fields | Holds when |
| --- | --- | --- |
| `toggle` | `id`, `is?` | The toggle is on (`is` false: off). |
| `gauge` | `field`, `atLeast?`, `atMost?`, `equals?` | The job gauge value matches (`Actions.GaugeFields` names, first letter lower case). |
| `gaugeCompare` | `field`, `compare` (`below`, `above`, `equal`), `other` | One gauge value against another. |
| `buttonShows` | `action?`, `shows` | The action's button shows that action now. |
| `status` | `on` (`self`, `target`, `actionTarget`, `party`), `statusId`, `state` (`present`, `missing`, `below`, `missingOrBelow`, `stacksAtLeast`), `seconds?`, `stacks?`, `anySource?`; for `party` also `atLeast?`, `hpBelow?`, `maxDistance?` | The status matches; only your own unless `anySource`. |
| `targetHp`, `selfHp`, `selfMp` | `atLeast?`, `below?` | The percent matches. |
| `killTime` | `atLeast?` or `below?` | Seconds the target still lives at its HP loss of the last 15 s; without an estimate it counts as long-lived (`atLeast` holds, `below` fails). |
| `combo` | `after` | The game's combo continues from that action. |
| `charges` | `action?`, `atLeast?` or `full?` | Enough charges, or all of them. |
| `cooldown` | `action?`, `readyWithin`, `is?` | Ready within that many seconds (`is` false: not). |
| `highlight` | `action?` | The action glows on the hotbar. |
| `enemiesInArea` | `shape?` (`action`, `circle`), `action?`, `around?` (`self`, `actionTarget`), `radius?` (default 5), `atLeast` | Enough enemies in the action's area, or in a circle. |
| `partyBelow` | `percent`, `atLeast?` or `atMost?`, `maxDistance?`, `alone?` | That many living members below the percent, counting incoming damage and heals. |
| `inMelee`, `moving`, `boss`, `pet`, `inCombat` | `is?` | In melee range; moving; the target is a boss; your pet is out; a pull runs. |
| `targetCasting` | `interruptible?`, `cast?` | The target casts. |
| `partyHas` | `role` (`tank`, `melee`, `ranged`, `healer`), `is?` | Another living member of that role is within 30 yalms. |
| `raiseNeeded` | `is?`, `action?` | A dead member within 30 yalms nobody raises yet. |
| `level` | `atLeast?` or `below?` | The synced level matches. |
| `pullTime` | `atLeast?`, `below?` | Seconds since the pull started. |
| `countdown` | `atMost` | A pull countdown runs with at most that many seconds left. |

While a pull countdown runs, attacks wait for its zero (a cast starts so that
it ends there) and other `ogcd` entries wait for the pull; an entry with a
`countdown` condition goes at its own time. Action ID 4000000000 is the
potion, an ability in every PvE kit: the engine uses the carried medicine
with the most main attribute for the job (`Inventory.FindPotion`) in its
place, and the entry waits while none is carried.

Intents are needs a fight plan or a mode asks for without naming an action:
`mitigation`, `invulnerability`, `protectMember`, `partyMitigation`,
`knockbackImmunity`, `interrupt`, `stun`, `sleep`, `selfHeal`, `partyHeal`,
`cleanse`, `raise`, `provoke`, `shirk`, `burst`, `holdBurst`, `gapClose`,
`movementSpeed`, `instantCast`, `attackFirst`. A routine answers one with
single-action entries in `intents.<name>`, first ready first; an intent it does
not list uses MinionCore's reviewed answers for the job. `holdBurst` and
`attackFirst` take no answers.

The player's routine files: `Routines.GetData(id)`, `Routines.SetData(id,
json)`, `Routines.Duplicate(id, fileName?)`, `Routines.Delete(id)` (ask
first), `Routines.ReloadFiles()`. Published routines are read-only and copied
only with `allowCopy`; their JSON is never handed to you.

## Automated reactions

MinionCore asks the running routine for intents when enemies cast and when
the player's HP is low, in every mode; there is no switch. Read and change
them through the `automatedReactions` surface: `get`, `listRules`, and with the
`registration` and `revision` tokens of a fresh `get`: `configure`, `reaction`. The
fields and replies are listed at `Routines.CallEngine` in `FFXIVMinion.d.lua`.

```lua
local state = Routines.CallEngine("automatedReactions", { op = "get" })
return Routines.CallEngine("automatedReactions", { op = "reaction",
    expectedRegistration = state.registration, expectedRevision = state.revision,
    actionId = 411, change = "set", intent = "stun", delay = 1 })
```

A stale token changes nothing (`stale_registration`, `stale_revision`). Put
back what you changed (`change = "reset"` returns an action to the catalog).
The shared thresholds are also published settings of every MinionCore mode:
`reactionHealBelow`, `reactionMitigateBelow`, `guideGoSound`,
`dutySupportNoKnockback`.

## Fight plans

A fight plan is JSON for one duty, chosen by territory. It never names job
actions: it asks the routine for intents before or on enemy casts and places
the player for mechanics. One plan serves every job. Register yours with the
`Plans` group; the player's own are files in `FightPlans/`.

```lua
Plans.Register({ id = "MyAddon.plan.ihuykatumu", data = [[
{ "schema": 2, "id": "MyAddon.plan.ihuykatumu", "name": "Ihuykatumu (my plan)", "territories": [1167],
  "intents": [ { "id": "press", "intent": "partyMitigation", "actions": [36492], "seconds": 6 } ],
  "mechanics": [ { "id": "wave", "kind": "avoid", "on": "cast", "actions": [36493], "shape": "cone", "radius": 40, "angle": 90 } ] }
]] })
```

| Field | Meaning |
| --- | --- |
| `schema`, `id`, `name`, `territories` | 2; the plan's ID and name; TerritoryType IDs. |
| `intents` | `{ id, intent, actions? (enemy Action IDs), entries? (timeline entry names), lead? (s, default 4), onCast? (default true), seconds? (default 5), who? (everyone, tank, targeted), enemies? (attackFirst only), only?, note?, disabled? }`. |
| `mechanics` | Up to 64 zones: `{ id, kind (avoid, goal, stack, spread, gaze, knockback, special), on (cast, action, marker, tether, status, text, mapEffect, object, castEnd, statusEnd, targetable, timeline) with its trigger IDs, at?, shape? (circle, donut, cone, rect, cross), radius?, innerRadius?, angle?, length?, halfWidth?, heading?, delay?, seconds?, roles?, label? }`. |
| `timeline` | `{ source, entries }`: the fight's timeline, synced to casts. |
| `parts`, `encounters`, `overwatch`, `arena`, `ignoreCasts`, `use`, `sleep` | Phases, bosses, events at no set time, the arena, casts danger avoidance leaves out, objects to use, enemies to sleep. |

The Fight Planner writes every field; to learn a field's exact form, build the
plan there, copy it and read the JSON. For a duty the player's pick wins, then
the player's own file, then the first plan by name. `Plans.List`, `GetData`,
`Create`, `Duplicate`, `SetData`, `Delete` and `ReloadFiles` work as for
routines; published plans are read-only and copied only with `allowCopy`.

## Plans and tasks

The Plan mode runs **plans**; a plan has **tasks** (parts), a task has
**steps**. The Task Studio edits them.

**Plans** are JSON documents (schema 2) in the `QuestProfiles` group: the
player's files in `QuestProfiles/`, and plans addons register. A valid
registered plan appears in the picker under its `group`, or without one under
"Other plans" (Look and own section has the other fields). The picker lists at
most 64 plans: MinionCore's, then "Other plans", then the addons' own sections.

```lua
QuestProfiles.Register({ id = "MyAddon.walk", data = [[
{ "schema": 2, "id": "MyAddon.walk", "name": "Walk demo",
  "parts": [ { "id": "walk", "title": "Walk and wait",
    "steps": [
      { "id": "go", "action": "move", "at": { "territory": 132, "x": 30.0, "y": -8.0, "z": 25.0 } },
      { "id": "rest", "action": "wait", "seconds": 5 } ] } ] }
]], icon = Icons.Route, color = "green", group = "My pack" })
```

A plan is `{ schema, id, name, note?, options?, runWhile?, globalOverwatchOff?, parts }`; a part
`{ id, title, quest?, only?, every? ("day", "week"), loop?, steps }` (at most
512 parts and 128 steps a part); a step `{ id, action, only?, done?, note?,
...the action's fields }`. `only` and `done` are API-Lib conditions. IDs are
stable. Steps that run free:

| `action` | Fields (`*` required) |
| --- | --- |
| `move` | `at*` `{ territory, x, y, z, radius? }`, `direct?` |
| `interact` | `target*` `{ base, name? }`, `at*`, `answers?`, `once?` |
| `say` | `command*`, `target?`, `at?`, `emote?` |
| `wait` | `seconds` |
| `target` | `target*`, `at?` |
| `useAction` | `actionId*`, `kind?` (`action`, `general`), `target?`, `at?`, `repeat?` |
| `useItem` | `item*`, `target?`, `at?`, `onGround?` |
| `useObject` | `objects?` (base IDs), `at?`, `range?`, `optional?` |
| `defeat` | `targets?`, `count?`, `at?`, `clear?`, `seconds?` (with `clear`: how long no enemy is left, default 2), `exclude?`, `protect?` |
| `defeatAttackers` | `seconds?`, `at?` |
| `follow` | `target?`, `at*`, `distance?` |
| `equip`, `gear`, `switchJob`, `switchCharacter`, `manual`, `runProfile` | `item*`; `itemLevel?`; `jobs?`; `character*`, `homeWorld*`; `text*`; `profile*` |

Activities (quests, duties, FATEs, gathering, crafting, travel and the others)
are steps too; they need Premium features (see Premium). Build them in the
Task Studio and read the saved JSON rather than writing them by hand.

### Turning Global overwatch off

In every plan MinionCore also does some things by itself, the **Global
overwatch**: it fights back, repairs, sells, visits the retainers and so on.
A plan that does one of them its own way lists it in `globalOverwatchOff`:

```lua
{ "schema": 2, "id": "MyAddon.queue", "name": "My queue",
  "globalOverwatchOff": [ "retainers" ],
  "parts": [ ... ] }
```

It holds only while that plan runs, also for the plans and tasks its steps
run. When the plan ends, is stopped or its addon unloads, nothing has to be
turned on again: the next plan has every entry. There is no global switch.
Your own mode (`Modes.Register`) needs none: the Global overwatch belongs to
the Plan mode and does not act while another mode runs.

| ID | Off: while the plan runs, MinionCore does not |
| --- | --- |
| `defend` | fight or run from what attacks the character. Steps that wait for a fight to end keep waiting. |
| `maneuver` | hammer a key in an Active Time Maneuver. |
| `death` | accept a raise or return home; the plan does not wait for either. |
| `repair` | repair gear or warn about it. |
| `bags` | sell items or store materials in the saddlebags when the bags are full or gil is low. |
| `unlocks` | use unlock items and open coffers. |
| `food` | buy and eat food. |
| `materia` | extract materia. |
| `chocobo` | buy greens and summon the chocobo. |
| `dutyReady` | go on with other tasks while a duty is queued: the duty step waits and enters itself. A duty queued by hand is not entered. |
| `leveRunning` | finish a leve no step runs. |
| `gear` | buy better gear. |
| `wear` | put on the recommended gear. |
| `promotion` | get promoted in the Grand Company. |
| `attune`, `attuneCurrents` | attune aetherytes, or aether currents, on the way. |
| `retainers` | visit the retainers: gil, listings, prices and ventures, also not to make room in full bags. Market items are still kept from the vendor, so with full bags and nothing else to sell the plan stops: sell or empty the bags in time. |

An unknown ID makes the plan invalid. The plan's own steps always run: a Get
items step still fetches materials from the retainers, a Retainers step still
visits them. Players see and change the list on the plan's card in the Task
Studio, under Global overwatch (an addon's plan: in their copy).

**Tasks** are catalog modules: one part with a header, schema 1, in the
`QuestModules` group.

| Source | What it holds | An addon may |
| --- | --- | --- |
| `"official"` | Tasks shipped with the client | List and read; Premium tasks read only with this account's Premium. Read-only in an installed client. |
| `"mine"` | The player's tasks and copies, `<kind>-<level>/<file>.json`, at most 4096 | List, read, write, delete. |
| `"community"` | The launcher's mirror of tasks other players share | List and read. Never write. |
| `"outbox"` | Actions queued for the launcher's community sync | Nothing: the format is internal. |

```lua
local task = [[
{ "schema": 1, "id": "custom:walk-demo", "kind": "custom", "title": "Walk demo",
  "minLevel": 1, "maxLevel": 100, "territories": [132], "revision": 1,
  "part": { "id": "m", "title": "Walk demo", "steps": [
    { "id": "go", "action": "move", "at": { "territory": 132, "x": 30.0, "y": -8.0, "z": 25.0 } } ] } }
]]
local written, why = QuestModules.Write("mine", "custom-001/custom-walk-demo.json", task)
```

Header: `id` (`<prefix>:<key>`, at most 56 bytes), `kind` (msq, chronicle,
class, side, allied, leve, other, fate, hunt, huntlog, gather, fish, duty,
custom), `title`, `minLevel`, `maxLevel`, `territories` (at most 64), `tags?`
(at most 12 lowercase words), `revision`, `author?`. The file name is
`<kind>-<minLevel, 3 digits>/<id with ":" as "->.json`. The player adds the
task to a plan in the Task Studio.

`QuestModules.Read(source, name)` returns the text, or nil and a reason:

| Reason | Meaning | Do |
| --- | --- | --- |
| `locked` | Premium content this account cannot read now (no Premium, or a trial of another game account), or a caller other than MinionCore's engine (only the engine reads packs). | Treat as not available; never retry in a loop. |
| `pending` | Access is being confirmed. | Read again later, at most every 5 s. |
| `readFailed` | A damaged file or one this client cannot read. | Final. Tell the player to update the game data. |

`QuestModules.ContentAccess()` tells whether Premium tasks read now: `open`,
`pending` or `locked`.

## Public surfaces

`Routines.CallEngine(surface, request)` asks MinionCore's engine one question,
also when MinionCore is a published package. The request is a plain table
(string keys or a list, no functions or metatables, at most 4 levels, 64
values and 2 KiB of text) and is copied; the reply is a new table. It never
starts a routine on its own.

```lua
local reply, reason, invoked = Routines.CallEngine("plans", { op = "list", page = 1 })
```

Without a reply, `reason` is `busy` (another call runs), `unknown_surface`,
`invalid_request`, `unavailable` (MinionCore's engine is not loaded),
`engine_failed`, `stale_registration` (the engine registered again during the
call) or `invalid_reply`; `invoked` tells whether the engine ran. A reply has
`ok`; `ok = false` comes with a fixed `reason` such as `unknown_operation`,
`unknown_field` (with `field`), `invalid_page`, `invalid_value`, `premium`,
`off`. Lists come in pages and long texts are cut.

| Surface | `op` | Fields | Reply |
| --- | --- | --- | --- |
| `plans` | `list` | `page?` | 16 plans a page: `id`, `name`, `source` (builtIn, file, addon), `problem`, `premium` or `off` (the feature it lacks), `chosen`, `running`. |
| `plans` | `get` | `id`, `page?` | `name`, `source`, `note`, `chosen`, `runWhile`, `loop`, `repeatUntil`, `globalOverwatchOff`, a built-in plan's `settings`, `switches`, 8 `parts` a page, up to 8 `problems`. |
| `plans` | `steps` | `id`, `part`, `page?` | 16 steps a page (`id`, `action`, `text`, `only`, `done`, `result`, `why`) and `satisfies`. |
| `plans` | `status` | none | The running plan or the last run: `plan`, `status`, `reason`, `task`, `step`, `waitsForPlayer`, `minutes`, up to 16 `tasks`, 8 `counters`, 8 `notes`. |
| `plans` | `select`, `start`, `stop` | `id`; `id?`; none | Chooses the plan; start also starts MinionCore (`unknown_plan` for a plan that is not valid or not listed: nothing is chosen or started; `premium` or `off` with `feature` and `why`). |
| `plans` | `setSetting` | `id`, `setting`, `value?` | A built-in plan's setting for this character; no value: its default (`plan_running` while the Plan mode runs). |
| `plans` | `setSwitch`, `resume`, `test`, `open` | `id`, `switch`, `value`; none; `id`, `part`, `step?`; `id?` | A plan's switch; the Ask me step goes on (`not_waiting`); a test of one part or step; the Task Studio on the plan. |
| `taskCatalog` | `search` | `text?`, `kind?`, `page?` | 12 tasks a page: `id`, `title`, `kind`, `level`, `quest`, `origin`; `matches`, `loading`. |
| `taskCatalog` | `get` | `id`, `page?` | The task's facts and 16 steps a page; `premium` for Premium content this account cannot read, `unreadable_task`, `unknown_task`, `catalog_loading`. |
| `routines` | `list` | `page?` | The current job's routines, 8 a page, with toggles; `active`; the engine's latest actions while one runs. |
| `routines` | `select`, `toggle`, `open` | `id?`; `id`, `toggle`, `value`; `id` | Chooses the routine (`not_for_this_job`); sets a toggle; shows it in the Combat Studio. |
| `party` | `get` | none | `role`, up to 8 `members`, the leader's `order`, `follow`. |
| `travel` | `get` | none | `destination`, `route`, `journey`, `travelling`. |
| `travel` | `setDestination`, `clearDestination` | `territory`, `x?`, `y?`, `z?`, `label?`, `aetheryte?`; none | World Travel's destination; replies as `get`. |
| `fights` | `get` | none | The fight plan runner: `status`, `plan`, `upcoming`, `recent`, `candidates`, `dodge`, `approach`. |
| `fights` | `list` | `page?` | 12 fight plans a page. |
| `automatedReactions` | see above | | |

MinionCore's plans are also the choices of its mode:
`Modes.Select("MinionCore:quest", "partyFollow")` chooses Party Follow as the
panel does.

## Sharing values between addons

`Addon.ShareWith(productId, value)` publishes one value for another product,
and `Addon.GetShared(productId)` reads the value a provider published for the
caller. Both work only between published addons with store product IDs; a
local addon gets nil. MinionCore shares nothing this way: use the native groups
and `Routines.CallEngine`.

## Premium

The account's features come from the server:
`Addon.FeatureState(id)` is `"on"`, `"premium"` (exists; this account lacks
it) or `"off"` (off for everyone); `Addon.HasFeature(id)` is true exactly when
`"on"`; `Addon.FeatureEndsIn(id)` and `Addon.TrialEndsIn()` give seconds left.
No addon can change them. Developer accounts have every feature on.

| Feature IDs (one per MinionCore panel module) |
| --- |
| `quests`, `duties`, `deep-dungeon`, `fates`, `level-up`, `hunting-log`, `leves`, `societies`, `gc-missions`, `get-items`, `retainers`, `workshop`, `ishgard-restoration`, `cosmic-exploration`, `ocean-fishing`, `gold-saucer`, `travel`, `assist`, `party-follow`, `community` |

The list also holds `auto-restart`, which only the launcher reads: its own
restart of a crashed game and re-attach after a lost connection, and
`web-requests`, which the runtime checks for the `Http` API.

What this means for an addon:

- **Your own mode, routine, section and settings run on Free.** Neither the
  host nor MinionCore gates another addon's mode by features. Local addons
  stay free.
- **A MinionCore plan runs only with every feature it needs.** Building,
  editing and browsing are free; the run is refused with "This module needs a
  Premium subscription." A plan of free steps (table above) runs on Free;
  each activity step needs its feature. A plan your addon registers follows
  the same rule. The `plans` surface's `start` and `test` answer `premium` or
  `off` with `feature` and `why` instead of starting.
- **Premium content reads as `locked` or `pending`.** A Premium task returns
  its text only for an account with Premium. Show them as not available ("Premium"), never as
  missing, and never retry `locked` in a loop.
- **Show what the account can do.** Check `Addon.FeatureState` before offering
  a button that starts a MinionCore plan; `Core.OpenWebsite("store")` opens
  the store for "Get Premium".
- **Store addons marked "Needs Premium"** are delivered only while the account
  has Premium (a subscription or a running Premium trial); without it the
  addon pauses and the licence stays. An addon that runs unattended, or does
  what a Premium module does (such as a deeper Deep Dungeon or fishing pack),
  is marked so; one the player drives (combat routines, raid tools, PvP) is
  not. No store addon replaces MinionCore's shared base (see Store packs).

## Not public

Do not use or guess these; they change without notice.

- MinionCore's Lua tables and globals (`MinionCore.*`, its settings database,
  its built-in plans' internals). They are in another environment.
- `Routines.RegisterEngine`: only MinionCore registers the engine.
- `Plans.IsSourceWritable`, `ListSource`, `ReadSource`, `WriteSource` and
  writing `"official"` tasks: shipped plans and tasks are read-only in an
  installed client, and these calls are refused there.
- The `"outbox"` action format, the layout of shipped task files, and the
  community sync.
- Drawing into the MinionCore panel, the bar or another mode's section.
- Unsaved Task Studio, Combat Studio or Fight Planner state; open them with
  the surfaces' `open` operations instead.
- Anything about how protected packages or Premium content are protected.
  Handle `locked` and `pending`; do not try to read around them.
