-- SettingRows: API-Lib's label-and-control rows, drawn as MinionCore's mode
-- sections draw theirs. Shown live: one row of each kind above the members.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local ID = row("id", "string", "Unique among the rows of one window.")
local LABEL = row("label", "string", "Shown at the left; cut with \"...\" in a narrow window.")
local COLUMN = row("column", "number", "From SettingRows.Column.")
local ENABLED = row("enabled", "boolean?", "False ignores input. Default true.")
local CHANGED = row("changed", "boolean", "The user changed it this frame.")

local group = {
    id = "SettingRows", icon = Icons.Sliders or Icons.Gear or Icons.Info,
    source = "FFXIVMinion.d.lua / SettingRows (API-Lib)",
    summary = "Settings rows that look like MinionCore's own: a gray bar, the label at the left, the control from one shared column. Draw calls inside a window; no call makes a table.",
    members = {
        { id = "SettingRows.Column", name = "Column", kind = "function",
            signature = "SettingRows.Column(labels: string[]): number",
            summary = "The label column for a set of rows: the widest label. Measure once per draw and pass it to every row.",
            parameters = { row("labels", "string[]", "Every row's label; build the list once.") },
            returns = { row("width", "number", "Pixels.") },
            example = [[
local LABELS = { "Pause at each point", "Distance (yalms)" }
-- inside a window:
local column = SettingRows.Column(LABELS)]] },
        { id = "SettingRows.Begin", name = "Begin", kind = "function",
            signature = "SettingRows.Begin(id: string, label: string, column: number): number",
            summary = "Starts a row for a custom control: draws the bar and the label and leaves the cursor where the control starts. Draw one control one frame high, then End.",
            parameters = { ID, LABEL, COLUMN },
            returns = { row("right", "number", "The control's right edge, in screen pixels.") },
            failure = "Raises while a row is still open; that row is then forgotten.",
            example = [[
-- inside a window:
local column = SettingRows.Column({ "Name" })
local right = SettingRows.Begin("name", "Name", column)
local x = GUI.GetCursorScreenPos()
GUI.SetNextItemWidth(right - x)
local name, changed = GUI.InputText("##name", "My preset")
SettingRows.End()]] },
        { id = "SettingRows.End", name = "End", kind = "function",
            signature = "SettingRows.End()",
            summary = "Ends the row Begin started; the cursor goes to the next line.",
            failure = "Raises without Begin.",
            example = [[
-- inside a window:
local column = SettingRows.Column({ "Ready" })
SettingRows.Begin("ready", "Ready", column)
GUI.Text("Yes")
SettingRows.End()]] },
        { id = "SettingRows.Switch", name = "Switch", kind = "function",
            signature = "SettingRows.Switch(id: string, label: string, value: boolean, column: number, enabled?: boolean): boolean, boolean",
            summary = "A switch row; a click on the switch flips it.",
            parameters = { ID, LABEL, row("value", "boolean", "The current value."), COLUMN, ENABLED },
            returns = { CHANGED, row("value", "boolean", "The new value.") },
            example = [[
local pause = true -- at file level
-- inside a window:
local column = SettingRows.Column({ "Pause at each point" })
local changed
changed, pause = SettingRows.Switch("pause",
    "Pause at each point", pause, column)]] },
        { id = "SettingRows.Number", name = "Number", kind = "function",
            signature = "SettingRows.Number(id: string, label: string, value: integer, column: number, minimum: integer, maximum: integer, step?: integer, enabled?: boolean): boolean, integer",
            summary = "A whole-number row, four frame heights wide. Typed values are clamped to minimum..maximum and snapped to step from minimum.",
            parameters = { ID, LABEL, row("value", "integer", "The current value."), COLUMN,
                row("minimum", "integer", "Lowest value."), row("maximum", "integer", "Highest value."),
                row("step", "integer?", "Default 1; below 1 counts as 1."), ENABLED },
            returns = { CHANGED, row("value", "integer", "The new value.") },
            example = [[
local distance = 5 -- at file level
-- inside a window:
local column = SettingRows.Column({ "Distance (yalms)" })
local changed
changed, distance = SettingRows.Number("distance",
    "Distance (yalms)", distance, column, 3, 20)]] },
        { id = "SettingRows.Choice", name = "Choice", kind = "function",
            signature = "SettingRows.Choice(id: string, label: string, items: string[], selected: integer, column: number, enabled?: boolean): boolean, integer",
            summary = "A dropdown row that fills the row.",
            parameters = { ID, LABEL, row("items", "string[]", "The choices' texts, at least one."),
                row("selected", "integer", "Index into items."), COLUMN, ENABLED },
            returns = { CHANGED, row("selected", "integer", "The new index.") },
            example = [[
local SPEEDS = { "Walk", "Run", "Mount" } -- at file level
local speed = 2
-- inside a window:
local column = SettingRows.Column({ "Speed" })
local changed
changed, speed = SettingRows.Choice("speed", "Speed",
    SPEEDS, speed, column)]] },
        { id = "SettingRows.Status", name = "Status", kind = "function",
            signature = "SettingRows.Status(id: string, label: string, text: string, column: number, tooltip?: string, color?: integer)",
            summary = "A read-only row: the value on the field color, cut to fit with \"...\"; on hover the whole value and the tooltip.",
            parameters = { ID, LABEL, row("text", "string", "The value."), COLUMN,
                row("tooltip", "string?", "Shown under the value on hover."),
                row("color", "integer?", "0xAARRGGBB for the value. Default: the text color.") },
            example = [[
-- inside a window:
local column = SettingRows.Column({ "Zone" })
SettingRows.Status("zone", "Zone", "Limsa Lominsa Lower Decks",
    column, "Where the character stands")]] },
        { id = "SettingRows.IconButton", name = "IconButton", kind = "function",
            signature = "SettingRows.IconButton(icon: string, tooltip?: string, lit?: boolean, enabled?: boolean): boolean",
            summary = "One icon button in the free slot at the right end of the row drawn just before, such as opening that item in an editor. Drawn like the MinionCore panel's icon buttons.",
            parameters = { row("icon", "string", "One glyph from Icons."),
                row("tooltip", "string?", "Shown on hover."),
                row("lit", "boolean?", "Filled while the view it opens shows."), ENABLED },
            returns = { row("pressed", "boolean", "Clicked this frame (never while disabled).") },
            failure = "Raises unless a row ended right before it in this window and frame; one button per row.",
            example = [[
local editorOpen = false -- at file level
-- inside a window:
local column = SettingRows.Column({ "Route" })
SettingRows.Status("route", "Route", "Limsa loop", column)
if SettingRows.IconButton(Icons.Pen, "Edit the route", editorOpen) then
    editorOpen = not editorOpen
end]] },
    },
}
ApiExplorerRegistry.Register(group)

-- The live rows' values: a sample, kept while the Explorer runs.
local LABELS = { "Pause at each point", "Distance (yalms)", "Speed", "Status" }
local SPEEDS = { "Walk", "Run", "Mount" }
local sample = { pause = true, distance = 5, speed = 2 }

local function drawSample()
    local column = SettingRows.Column(LABELS)
    local _
    _, sample.pause = SettingRows.Switch("sample.pause", LABELS[1], sample.pause, column)
    _, sample.distance = SettingRows.Number("sample.distance", LABELS[2], sample.distance, column, 3, 20)
    _, sample.speed = SettingRows.Choice("sample.speed", LABELS[3], SPEEDS, sample.speed, column)
    SettingRows.Status("sample.status", LABELS[4], sample.pause and "Pauses at each point" or "Walks on", column)
    -- The status row's icon flips the switch above, lit while it is on.
    if SettingRows.IconButton(Icons.Pause, "Pause at each point", sample.pause) then
        sample.pause = not sample.pause
    end
end

function group.drawTabPanel(app, state)
    if not SettingRows then
        Theme.Muted("SettingRows is not available (API-Lib is missing).")
        GUI.Separator()
        return
    end
    drawSample()
    GUI.Separator()
end
end
