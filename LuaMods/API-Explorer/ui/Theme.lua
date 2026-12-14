-- Shared look and feel for every API-Explorer view.
-- Palette and metrics live here so a view never carries raw numbers or colours.

-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
Theme = {}

Theme.colors = {
    accent = { 0.32, 0.62, 0.92, 1.00 },
    accentSoft = { 0.20, 0.34, 0.49, 1.00 },
    good = { 0.43, 0.78, 0.52, 1.00 },
    bad = { 0.93, 0.43, 0.41, 1.00 },
    warn = { 0.95, 0.72, 0.32, 1.00 },
    muted = { 0.62, 0.65, 0.70, 1.00 },
    text = { 0.90, 0.92, 0.95, 1.00 },
    textDisabled = { 0.50, 0.54, 0.60, 1.00 },
    window = { 0.075, 0.085, 0.105, 0.98 },
    panel = { 0.105, 0.12, 0.15, 1.00 },
    frame = { 0.15, 0.17, 0.21, 1.00 },
    frameHover = { 0.20, 0.23, 0.29, 1.00 },
    border = { 0.20, 0.23, 0.28, 1.00 },
    button = { 0.16, 0.20, 0.27, 1.00 },
    buttonHovered = { 0.22, 0.28, 0.38, 1.00 },
    buttonActive = { 0.32, 0.62, 0.92, 1.00 },
    scrollbarBg = { 0.075, 0.085, 0.105, 1.00 },
    scrollbarGrab = { 0.24, 0.28, 0.34, 1.00 },
    scrollbarHovered = { 0.31, 0.36, 0.44, 1.00 },
    scrollbarActive = { 0.32, 0.62, 0.92, 1.00 },
    separator = { 0.17, 0.20, 0.24, 1.00 },
    checkMark = { 0.32, 0.62, 0.92, 1.00 },
    popup = { 0.10, 0.11, 0.14, 1.00 },
    tableHeader = { 0.13, 0.15, 0.19, 1.00 },
    tableBorder = { 0.18, 0.21, 0.26, 1.00 },
    rowAlt = { 0.115, 0.13, 0.16, 1.00 },
    kindFunction = { 0.55, 0.72, 0.93, 1.00 },
    kindEvent = { 0.88, 0.72, 0.42, 1.00 },
    kindTable = { 0.53, 0.79, 0.65, 1.00 },
    kindConstant = { 0.78, 0.62, 0.88, 1.00 },
}

Theme.metrics = {
    windowWidth = 1280,
    windowHeight = 800,
    minWidth = 820,
    minHeight = 520,
    groupWidth = 204,
    -- Every label column: contract labels, subject labels and input labels.
    labelWidth = 100,
    -- Input rows: the input's own label, then one widget width for every input.
    inputLabelWidth = 176,
    inputWidth = 210,
    -- The members and the details stand side by side from this width on (the
    -- width right of the group rail); below it the details move under the members.
    wideLayoutWidth = 860,
    membersShare = 0.5,
    -- The icon column and the tree indent are measured from the real glyphs on
    -- the first draw (Theme.MeasureIcons); these are only the starting values.
    iconColumn = 30,
    iconWidth = 22,
    indentStep = 16,
    rowHeight = 22,
    -- Side padding of the member rows' tree nodes; it sets their arrow gutter.
    treePadding = 2,
    -- ResultBox shows a dump over this many text lines before it scrolls.
    resultLines = 9,
    padding = 8,
    spacing = 6,
    rounding = 5,
}

-- Kind presentation: one glyph and one tint per member kind, so a reader can
-- tell a function from a value table without reading the Kind column.
local kindStyles = {
    ["function"] = { icon = "Code", color = "kindFunction" },
    ["event"] = { icon = "Bolt", color = "kindEvent" },
    ["table"] = { icon = "Cube", color = "kindTable" },
    ["read-only table"] = { icon = "Cubes", color = "kindTable" },
    ["integer constant"] = { icon = "Star", color = "kindConstant" },
    ["constant"] = { icon = "Star", color = "kindConstant" },
}
-- Kinds without their own entry ("integer property", "table field", "handle")
-- take the style of the first word they contain.
local kindPatterns = {
    { "constant", { icon = "Star", color = "kindConstant" } },
    { "property", { icon = "Info", color = "kindConstant" } },
    { "field", { icon = "Info", color = "kindConstant" } },
    { "method", { icon = "Code", color = "kindFunction" } },
    { "function", { icon = "Code", color = "kindFunction" } },
}
local kindContainer = { icon = "Cube", color = "kindTable" }

local function kindStyle(kind)
    local style = kindStyles[kind]
    if not style then
        style = kindContainer
        for _, pattern in ipairs(kindPatterns) do
            if string.find(kind or "", pattern[1], 1, true) then
                style = pattern[2]
                break
            end
        end
        kindStyles[kind or ""] = style
    end
    return style
end

local pushedColors = 0
local pushedVars = 0

function Theme.Push()
    local colors = Theme.colors
    local function color(index, value)
        GUI.PushStyleColor(index, unpack(value))
        pushedColors = pushedColors + 1
    end
    local function style(index, valueX, valueY)
        -- ImVec2 variables (padding, spacing) take two values; scalar ones take
        -- one. Passing the wrong variant makes ImGui assert.
        if valueY ~= nil then
            GUI.PushStyleVar(index, valueX, valueY)
        else
            GUI.PushStyleVar(index, valueX)
        end
        pushedVars = pushedVars + 1
    end

    pushedColors = 0
    pushedVars = 0

    color(ImGuiCol.WindowBg, colors.window)
    color(ImGuiCol.ChildBg, colors.panel)
    color(ImGuiCol.PopupBg, colors.popup)
    color(ImGuiCol.Border, colors.border)
    color(ImGuiCol.Text, colors.text)
    color(ImGuiCol.TextDisabled, colors.textDisabled)
    color(ImGuiCol.FrameBg, colors.frame)
    color(ImGuiCol.FrameBgHovered, colors.frameHover)
    color(ImGuiCol.FrameBgActive, colors.accentSoft)
    color(ImGuiCol.Button, colors.button)
    color(ImGuiCol.ButtonHovered, colors.buttonHovered)
    color(ImGuiCol.ButtonActive, colors.buttonActive)
    color(ImGuiCol.Header, colors.accentSoft)
    color(ImGuiCol.HeaderHovered, colors.accentSoft)
    color(ImGuiCol.HeaderActive, colors.accent)
    color(ImGuiCol.ScrollbarBg, colors.scrollbarBg)
    color(ImGuiCol.ScrollbarGrab, colors.scrollbarGrab)
    color(ImGuiCol.ScrollbarGrabHovered, colors.scrollbarHovered)
    color(ImGuiCol.ScrollbarGrabActive, colors.scrollbarActive)
    color(ImGuiCol.CheckMark, colors.checkMark)
    color(ImGuiCol.Separator, colors.separator)
    color(ImGuiCol.TableHeaderBg, colors.tableHeader)
    color(ImGuiCol.TableBorderStrong, colors.tableBorder)
    color(ImGuiCol.TableBorderLight, colors.separator)
    color(ImGuiCol.TableRowBg, colors.panel)
    color(ImGuiCol.TableRowBgAlt, colors.rowAlt)

    style(ImGuiStyleVar.WindowPadding, Theme.metrics.padding, Theme.metrics.padding)
    style(ImGuiStyleVar.FramePadding, Theme.metrics.padding, 4)
    style(ImGuiStyleVar.ItemSpacing, Theme.metrics.spacing, Theme.metrics.spacing)
    style(ImGuiStyleVar.WindowRounding, Theme.metrics.rounding)
    style(ImGuiStyleVar.ChildRounding, Theme.metrics.rounding)
    style(ImGuiStyleVar.FrameRounding, Theme.metrics.rounding)
    -- The children are drawn with Borders, so this is the 1px line between the
    -- group rail and the panes on its right.
    style(ImGuiStyleVar.ChildBorderSize, 1)
end

function Theme.Pop()
    if pushedColors > 0 then
        GUI.PopStyleColor(pushedColors)
    end
    if pushedVars > 0 then
        GUI.PopStyleVar(pushedVars)
    end
    pushedColors = 0
    pushedVars = 0
end

---Icon glyph for a member kind, with a readable fallback.
function Theme.KindIcon(kind)
    local style = kindStyle(kind)
    return Icons[style.icon] or Icons.Info
end

---Palette entry for a member kind, with a readable fallback.
function Theme.KindColor(kind)
    local style = kindStyle(kind)
    return Theme.colors[style.color] or Theme.colors.muted
end

local measuredIcons = false

---Every kind glyph this theme can draw, so the caller can measure them once.
function Theme.KindGlyphs()
    local glyphs = {}
    for _, name in ipairs({ "Code", "Bolt", "Cube", "Cubes", "Star", "Info" }) do
        if Icons[name] then
            glyphs[#glyphs + 1] = Icons[name]
        end
    end
    return glyphs
end

---Measures the widest icon once and derives the label column and the tree
---indent from it. Font Awesome glyph advances differ per icon, so a hardcoded
---gap either clips labels or lets nested icons overlap each other.
function Theme.MeasureIcons(glyphs)
    if measuredIcons then
        return
    end

    local widest = 0
    for _, glyph in ipairs(glyphs) do
        local width = GUI.CalcTextSize(glyph)
        if width and width > widest then
            widest = width
        end
    end

    Theme.metrics.iconWidth = widest
    Theme.metrics.iconColumn = Theme.metrics.padding + widest + Theme.metrics.spacing
    Theme.metrics.indentStep = math.max(14, math.ceil(widest * 0.75))
    measuredIcons = true
end

---Spacing that puts the next item in the label column, measured from the icon
---that was just drawn, so every label starts at the same x in its row whatever
---width the preceding glyph has.
function Theme.LabelGap()
    local width = GUI.GetItemRectSize()
    return math.max(2, Theme.metrics.iconColumn - (width or Theme.metrics.iconWidth))
end

---Spacing between a member row's icon and its tree node, so the node starts
---at the same x whatever width the glyph has.
function Theme.RowGap()
    local width = GUI.GetItemRectSize()
    return math.max(2, Theme.metrics.iconWidth + 4 - (width or Theme.metrics.iconWidth))
end

---Icon plus text on one line, text starting in the fixed icon column.
function Theme.Header(icon, text)
    local color = Theme.colors.accent
    GUI.TextColored(color[1], color[2], color[3], color[4], icon)
    GUI.SameLine(0, Theme.LabelGap())
    GUI.Text(text)
end

---A kind-tinted icon plus text, aligned like Theme.Header.
function Theme.KindHeader(kind, text)
    local color = Theme.KindColor(kind)
    GUI.TextColored(color[1], color[2], color[3], color[4], Theme.KindIcon(kind))
    GUI.SameLine(0, Theme.LabelGap())
    GUI.Text(text)
end

---Small muted label used as a section title.
function Theme.Section(text)
    GUI.TextDisabled(text)
    GUI.Separator()
end

---Aligned label and wrapped value. The extra offset serves indented sections.
function Theme.Field(label, value, additionalOffset)
    GUI.TextDisabled(label)
    GUI.SameLine(Theme.metrics.labelWidth + (additionalOffset or 0))
    GUI.TextWrapped(value)
end

---A tab button of a fixed width. A tab the group does not have is drawn muted
---and ignores clicks, so every tab keeps its place in every group.
function Theme.TabButton(label, selected, enabled, width)
    local colors = Theme.colors
    local pushed = 0
    if selected then
        GUI.PushStyleColor(ImGuiCol.Button, unpack(colors.accentSoft))
        pushed = 1
    elseif not enabled then
        GUI.PushStyleColor(ImGuiCol.Button, unpack(colors.panel))
        GUI.PushStyleColor(ImGuiCol.ButtonHovered, unpack(colors.panel))
        GUI.PushStyleColor(ImGuiCol.ButtonActive, unpack(colors.panel))
        GUI.PushStyleColor(ImGuiCol.Text, unpack(colors.textDisabled))
        pushed = 4
    end
    pushedColors = pushedColors + pushed
    -- Less side padding than a normal button, so five tabs fit a narrow column.
    GUI.PushStyleVar(ImGuiStyleVar.FramePadding, 2, 4)
    local clicked = GUI.Button(label, width, Theme.metrics.rowHeight + 6)
    GUI.PopStyleVar()
    if pushed > 0 then
        GUI.PopStyleColor(pushed)
        pushedColors = pushedColors - pushed
    end
    return clicked and enabled
end

---A compact source button. Only a click returns true; the selected fill is visual.
function Theme.SourceButton(label, selected, width)
    if selected then
        local color = Theme.colors.accentSoft
        GUI.PushStyleColor(ImGuiCol.Button, color[1], color[2], color[3], color[4])
        pushedColors = pushedColors + 1
    end
    local clicked = GUI.Button(label, width, Theme.metrics.rowHeight + 6)
    if selected then
        GUI.PopStyleColor()
        pushedColors = pushedColors - 1
    end
    return clicked
end

---Read-only, scrolling box for action results. Values dumped by the C++ d()
---helper arrive as indented multi-line text, so they need real lines and their
---own scroll area instead of one clipped line. Pass showLabel=false when
---the surrounding view already identifies the result. InputTextMultiline's
---negative width means "use the full content width".
---A read-only text box. `lines` sets its height; a larger `height` in pixels
---(such as the space left in the pane) makes it grow, never shrink below `lines`.
function Theme.ResultBox(label, text, lines, showLabel, height)
    if showLabel ~= false then GUI.TextDisabled(label) end
    local lineHeight = GUI.GetTextLineHeight() or 16
    local minimum = (lines or Theme.metrics.resultLines) * lineHeight + 2 * Theme.metrics.padding
    height = math.max(minimum, height or 0)
    GUI.InputTextMultiline("##" .. tostring(label), tostring(text or ""), -1, height, ImGuiInputTextFlags.ReadOnly)
end

function Theme.Muted(text)
    GUI.TextDisabled(text)
end

---"1 member" / "2 members" without repeating the plural rules at call sites.
function Theme.Count(amount, singular, plural)
    return tostring(amount) .. " " .. (amount == 1 and singular or (plural or (singular .. "s")))
end
end
