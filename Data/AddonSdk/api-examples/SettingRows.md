# SettingRows

Settings rows that look like MinionCore's own: a gray bar, the label at the left, the control from one shared column. Draw calls inside a window; no call makes a table.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Functions

### `SettingRows.Begin(id, label, column)`

Starts a row for a custom control: draws the bar and the label and leaves the cursor where the control starts.

Notes: Needs API-Lib.

```lua
-- inside a window:
local column = SettingRows.Column({ "Name" })
local right = SettingRows.Begin("name", "Name", column)
local x = GUI.GetCursorScreenPos()
GUI.SetNextItemWidth(right - x)
local name, changed = GUI.InputText("##name", "My preset")
SettingRows.End()
```

### `SettingRows.Choice(id, label, items, selected, column, enabled)`

A dropdown row that fills the row.

Notes: Needs API-Lib.

```lua
local SPEEDS = { "Walk", "Run", "Mount" } -- at file level
local speed = 2
-- inside a window:
local column = SettingRows.Column({ "Speed" })
local changed
changed, speed = SettingRows.Choice("speed", "Speed",
    SPEEDS, speed, column)
```

### `SettingRows.Column(labels)`

The label column for a set of rows: the widest label.

Notes: Needs API-Lib.

```lua
local LABELS = { "Pause at each point", "Distance (yalms)" }
-- inside a window:
local column = SettingRows.Column(LABELS)
```

### `SettingRows.End()`

Ends the row Begin started; the cursor goes to the next line.

Notes: Needs API-Lib.

```lua
-- inside a window:
local column = SettingRows.Column({ "Ready" })
SettingRows.Begin("ready", "Ready", column)
GUI.Text("Yes")
SettingRows.End()
```

### `SettingRows.IconButton(icon, tooltip, lit, enabled)`

One icon button in the free slot at the right end of the row drawn just before, such as "edit this" or "reset".

Notes: Needs API-Lib.

```lua
local editorOpen = false -- at file level
-- inside a window:
local column = SettingRows.Column({ "Route" })
SettingRows.Status("route", "Route", "Limsa loop", column)
if SettingRows.IconButton(Icons.Pen, "Edit the route", editorOpen) then
    editorOpen = not editorOpen
end
```

### `SettingRows.Number(id, label, value, column, minimum, maximum, step, enabled)`

A whole-number row, four frame heights wide.

Notes: Needs API-Lib.

```lua
local distance = 5 -- at file level
-- inside a window:
local column = SettingRows.Column({ "Distance (yalms)" })
local changed
changed, distance = SettingRows.Number("distance",
    "Distance (yalms)", distance, column, 3, 20)
```

### `SettingRows.Status(id, label, text, column, tooltip, color)`

A read-only row: the value on the field color, cut to fit with "..."; on hover the whole value and `tooltip`.

Notes: Needs API-Lib.

```lua
-- inside a window:
local column = SettingRows.Column({ "Zone" })
SettingRows.Status("zone", "Zone", "Limsa Lominsa Lower Decks",
    column, "Where the character stands")
```

### `SettingRows.Switch(id, label, value, column, enabled)`

A switch row; a click on the switch flips it.

Notes: Needs API-Lib.

```lua
local pause = true -- at file level
-- inside a window:
local column = SettingRows.Column({ "Pause at each point" })
local changed
changed, pause = SettingRows.Switch("pause",
    "Pause at each point", pause, column)
```
