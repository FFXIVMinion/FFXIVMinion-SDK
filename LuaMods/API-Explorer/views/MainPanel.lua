-- The sidebar panel, three columns that never change places: the group rail
-- (where), the members of the selected group (what) and the contract of the
-- selected member with its inputs and result (how). In a narrow window the
-- details move under the members.
-- Every group is drawn by the same parts: the five member tabs, the subject
-- row, the member table with its sections, and the detail form. A group
-- declares what it needs (ApiExplorerGroup.subjects, inputs, monitor); it does
-- not draw its own layout.
-- This view draws prepared data only and queues intent.

---@class MainPanelInstance
---@field windowTitle string
---@field placement number[]|nil # { x, y, width, height }, applied to the next frame only.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
MainPanel = {}

function MainPanel.Create()
    return setmetatable({ windowTitle = "API Explorer###API-Explorer" }, { __index = MainPanel })
end

-- Icons this panel draws, measured once so the label column and the tree
-- indent always clear the widest glyph.
local panelGlyphCache = nil

local function panelGlyphs(app)
    if not panelGlyphCache then
        local glyphs = {}
        for _, group in ipairs(app.groups) do
            glyphs[#glyphs + 1] = group.icon
        end
        for _, glyph in ipairs(Theme.KindGlyphs()) do
            glyphs[#glyphs + 1] = glyph
        end
        glyphs[#glyphs + 1] = Icons.TriangleExclamation
        glyphs[#glyphs + 1] = Icons.ChevronDown
        glyphs[#glyphs + 1] = Icons.ChevronRight
        glyphs[#glyphs + 1] = Icons.Search
        panelGlyphCache = glyphs
    end
    return panelGlyphCache
end

-- Containers this view opens are remembered so an error inside the draw can
-- close them again. An aborted draw leaves ImGui holding dangling windows, and
-- the engine's next mismatched End/EndChild then aborts the client, not just
-- the addon - so the view cleans up after itself and reports the error instead.
local openContainers = {}
local openTrees = 0
local openIds = 0
local openTextColors = 0

local function pushErrorText()
    GUI.PushStyleColor(ImGuiCol.Text, unpack(Theme.colors.bad))
    openTextColors = openTextColors + 1
end

local function popErrorText()
    openTextColors = openTextColors - 1
    GUI.PopStyleColor()
end

local function openWindow(title, open)
    openContainers[#openContainers + 1] = "window"
    return GUI.Begin(title, open)
end

local function closeWindow()
    if openContainers[#openContainers] == "window" then
        openContainers[#openContainers] = nil
    end
    GUI.End()
end

local function openChild(id, width, height, flags)
    openContainers[#openContainers + 1] = "child"
    return GUI.BeginChild(id, width, height, flags)
end

local function closeChild()
    openContainers[#openContainers] = nil
    GUI.EndChild()
end

local function openTable(id, columns, flags)
    if not GUI.BeginTable(id, columns, flags) then
        return false
    end
    openContainers[#openContainers + 1] = "table"
    return true
end

local function closeTable()
    openContainers[#openContainers] = nil
    GUI.EndTable()
end

---A tree node records its own push: ImGui pushes a level whenever the call
---returns true - leaf nodes included, because TreeNodeUpdateNextOpen() is always
---true for ImGuiTreeNodeFlags.Leaf - and the matching TreePop() is required in
---both cases (imgui_widgets.cpp TreeNodeBehavior, the push is not leaf-guarded).
local function treeNode(label, flags)
    local opened = GUI.TreeNodeEx(label, flags) and true or false
    if opened then
        openTrees = openTrees + 1
    end
    return opened
end

local function popTree()
    if openTrees > 0 then
        openTrees = openTrees - 1
    end
    GUI.TreePop()
end

local function pushId(id)
    openIds = openIds + 1
    GUI.PushID(id)
end

local function popId()
    if openIds > 0 then
        openIds = openIds - 1
    end
    GUI.PopID()
end

---Closes everything the failed draw left open, newest first: the trees and IDs
---that belong to the innermost container first, then the containers themselves.
---The window stays on the stack and is closed by the normal path.
local function unwindContainers()
    while openTrees > 0 do
        openTrees = openTrees - 1
        pcall(GUI.TreePop)
    end
    while openIds > 0 do
        openIds = openIds - 1
        pcall(GUI.PopID)
    end
    while openTextColors > 0 do
        openTextColors = openTextColors - 1
        pcall(GUI.PopStyleColor)
    end
    while #openContainers > 0 and openContainers[#openContainers] ~= "window" do
        local kind = openContainers[#openContainers]
        openContainers[#openContainers] = nil
        if kind == "child" then
            pcall(GUI.EndChild)
        elseif kind == "table" then
            pcall(GUI.EndTable)
        end
    end
end

local function valueText(app, member)
    if member.liveKey then
        return app.live[member.liveKey] or "-", false
    end
    if member.children then
        return member.childCountText or Theme.Count(#member.children, "entry", "entries"), true
    end
    if member.displayValue then
        return member.displayValue, false
    end
    return member.returnsText or "", true
end

local function tooltip(text)
    if text and GUI.IsItemHovered() then
        GUI.SetTooltip(text)
    end
end

---Shows the whole text of the hovered cell when its column cuts it. Measured
---only for the one hovered item.
local function clippedTooltip(text, startX)
    if GUI.IsItemHovered() then
        local width = GUI.CalcTextSize(text)
        local columnWidth = GUI.GetContentRegionAvail()
        if width > columnWidth - (startX or 0) then
            GUI.SetTooltip(text)
        end
    end
end

-- Inputs -------------------------------------------------------------------
-- One widget per input, the same for the subject row and the detail form.

local function choiceIndex(input, state)
    local value = input.get and input.get(state) or state[input.key]
    local values = input.values or state[input.valuesKey or ""]
    if not values then
        return value or 0
    end
    for index, candidate in ipairs(values) do
        if candidate == value then
            return index - 1
        end
    end
    return 0
end

local function drawInput(app, group, state, input, width)
    local id = "##api.input." .. input.key
    local value = input.get and input.get(state) or state[input.key]
    if input.type == "button" then
        if GUI.Button(input.label .. id, width, 0) then
            app:SetAction(group.id, input.action)
        end
    elseif input.type == "bool" then
        local checked, changed = GUI.Checkbox(id, value and true or false)
        if changed then
            app:SetState(group.id, input.key, checked)
        end
    elseif input.type == "choice" then
        local options = input.options or state[input.optionsKey] or {}
        GUI.SetNextItemWidth(width)
        local index, changed = GUI.Combo(id, choiceIndex(input, state), options, #options)
        if changed then
            local values = input.values or state[input.valuesKey or ""]
            app:SetState(group.id, input.key, values and values[index + 1] or index)
        end
    elseif input.type == "int" then
        GUI.SetNextItemWidth(width)
        local number, changed = GUI.InputInt(id, value or 0, 0)
        if changed then
            app:SetState(group.id, input.key, number)
        end
    elseif input.type == "float" then
        GUI.SetNextItemWidth(width)
        local number, changed = GUI.InputFloat(id, value or 0)
        if changed then
            app:SetState(group.id, input.key, number)
        end
    else
        GUI.SetNextItemWidth(width)
        local text, changed = GUI.InputTextWithHint(id, input.hint or "", value or "")
        if changed then
            app:SetState(group.id, input.key, text)
        end
    end
    tooltip(input.tooltip)
end

---Label and widget rows. The label starts at `labelX`, the widget at `widgetX`;
---a width of -1 fills the row.
local function drawInputRows(app, group, state, inputs, labelX, widgetX, width)
    for _, input in ipairs(inputs) do
        pushId(input.key)
        GUI.SetCursorPosX(labelX)
        GUI.AlignTextToFramePadding()
        GUI.TextDisabled(input.type == "button" and "" or input.label)
        tooltip(input.tooltip)
        GUI.SameLine(widgetX)
        -- A fixed width never runs past the column's right edge.
        local rowWidth = width
        if width > 0 then
            rowWidth = math.max(60, math.min(width, GUI.GetContentRegionAvail()))
        end
        drawInput(app, group, state, input, rowWidth)
        popId()
    end
end

---Width of the label column of an input list: `minimum`, or more when a
---label is longer. Measured once per list, so the usual lists share one edge.
local function labelColumn(inputs, minimum)
    local width = inputs.labelColumn
    if not width then
        width = minimum
        for _, input in ipairs(inputs) do
            if input.type ~= "button" then
                width = math.max(width, math.ceil(GUI.CalcTextSize(input.label)) + 2 * Theme.metrics.padding)
            end
        end
        inputs.labelColumn = width
    end
    return width
end

-- Rail ---------------------------------------------------------------------

local function drawRail(app, width, height)
    openChild("##api.groups", width, height, ImGuiChildFlags.Borders)

    local clearWidth = GUI.GetFrameHeight()
    GUI.SetNextItemWidth(app.search ~= "" and -(clearWidth + Theme.metrics.spacing) or -1)
    local searchText, searchChanged = GUI.InputTextWithHint("##api.search", "Search everything", app.search)
    if searchChanged then
        app.request.search = searchText
    end
    if app.search ~= "" then
        GUI.SameLine()
        if GUI.Button((Icons.Trash or "x") .. "##api.search.clear", clearWidth, 0) then
            app.request.search = ""
        end
        tooltip("Clear the search")
    end

    GUI.Dummy(0, 2)

    for _, category in ipairs(app.categories) do
        local open = app.openCategories[category.id]
        pushId(category.id)
        GUI.Selectable("##api.category", false, ImGuiSelectableFlags.None, 0, Theme.metrics.rowHeight)
        if GUI.IsItemClicked() then
            app.request.category = category.id
        end
        GUI.SameLine(Theme.metrics.padding)
        GUI.TextDisabled(open and Icons.ChevronDown or Icons.ChevronRight)
        GUI.SameLine(0, Theme.LabelGap())
        GUI.TextDisabled(category.id)
        popId()

        if open then
            for _, group in ipairs(category.groups) do
                pushId(group.id)
                -- One full-width row: the highlight covers the row, while the icon and
                -- the label are drawn into fixed columns on top of it.
                GUI.Selectable("##api.grouprow", app.selectedGroupId == group.id, ImGuiSelectableFlags.None, 0, Theme.metrics.rowHeight)
                local clicked = GUI.IsItemClicked()
                GUI.SameLine(Theme.metrics.padding)
                local accent = Theme.colors.accent
                GUI.TextColored(accent[1], accent[2], accent[3], accent[4], group.icon)
                GUI.SameLine(0, Theme.LabelGap())
                GUI.Text(group.id)
                clippedTooltip(group.id)
                if (app.errorCounts[group.id] or 0) > 0 then
                    GUI.SameLine(width - Theme.metrics.padding - Theme.metrics.iconWidth)
                    local bad = Theme.colors.bad
                    GUI.TextColored(bad[1], bad[2], bad[3], bad[4], Icons.TriangleExclamation)
                    tooltip(app.errorTooltips[group.id])
                end
                popId()

                if clicked then
                    app.request.groupId = group.id
                end
            end
        end
    end

    closeChild()
end

-- Members ------------------------------------------------------------------

local function drawMemberRow(app, group, member, depth, reveal)
    GUI.TableNextRow()
    GUI.TableNextColumn()
    pushId(member.id)

    -- Every row is icon, arrow gutter, name: the icon moves right with the tree
    -- depth and ImGui reserves the same gutter for leaves and parents, so the
    -- names of one depth start on one line.
    local rowX, rowY = GUI.GetCursorPosX(), GUI.GetCursorPosY()
    local indent = depth * Theme.metrics.indentStep
    if indent > 0 then
        GUI.SetCursorPos(rowX + indent, rowY)
    end
    local memberError = app.errors[group.id] and app.errors[group.id][member.id]
    if memberError then
        pushErrorText()
    end
    local color = memberError and Theme.colors.bad or Theme.KindColor(member.kind)
    GUI.TextColored(color[1], color[2], color[3], color[4], Theme.KindIcon(member.kind))
    tooltip(member.kind)
    GUI.SameLine(0, Theme.RowGap())

    local flags = bit.bor(ImGuiTreeNodeFlags.SpanAvailWidth, ImGuiTreeNodeFlags.SpanAllColumns)
    local selected = app.selectedMemberId == member.id
    if selected then
        flags = bit.bor(flags, ImGuiTreeNodeFlags.Selected)
    end

    local opened = false
    if member.children then
        if reveal and reveal.open[member.id] then
            GUI.SetNextItemOpen(true, ImGuiCond.Always)
        end
        -- The arrow and a double click open a node; a single click selects.
        flags = bit.bor(flags, ImGuiTreeNodeFlags.OpenOnArrow, ImGuiTreeNodeFlags.OpenOnDoubleClick)
        opened = treeNode(member.name, flags)
    else
        -- A leaf node is always open and therefore always pushes a tree level,
        -- so its TreePop() is not optional either.
        flags = bit.bor(flags, ImGuiTreeNodeFlags.Leaf)
        if treeNode(member.name, flags) then
            popTree()
        end
    end

    if GUI.IsItemClicked() then
        app.request.memberId = member.id
    end
    if memberError then
        tooltip(memberError)
    else
        clippedTooltip(member.name, GUI.GetCursorPosX() - rowX + indent)
    end
    if selected and reveal and reveal.scroll then
        GUI.SetScrollHereY(0.5)
    end

    GUI.TableNextColumn()
    local text, muted = valueText(app, member)
    if muted and not memberError then
        GUI.TextDisabled(text)
    else
        GUI.Text(text)
    end
    if memberError then
        tooltip(memberError)
        popErrorText()
    else
        clippedTooltip(text)
    end

    if opened then
        for _, child in ipairs(member.children) do
            drawMemberRow(app, group, child, depth + 1, reveal)
        end
        popTree()
    end

    popId()
end

-- The five member tabs at equal widths. Every group shows all five in the
-- same place; a tab the group has no members for is muted.
local function drawRoleTabs(app)
    local roles = ApiExplorerRegistry.roles
    local available = GUI.GetContentRegionAvail()
    local spacing = Theme.metrics.spacing
    local width = math.floor((available - (#roles - 1) * spacing) / #roles)
    for index, role in ipairs(roles) do
        if index > 1 then
            GUI.SameLine(0, spacing)
        end
        local enabled = app.view.roles[role.id] and true or false
        if Theme.TabButton(role.label .. "##api.role." .. role.id, enabled and role.id == app.selectedRole, enabled, width) then
            if role.id ~= app.selectedRole then
                app.request.role = role.id
            end
        end
    end
end

-- What the rows describe (which entity, which director) and the events
-- switch: label left, one widget filling the row.
local function drawSubject(app, group, state)
    local drawn = false
    if group.subjects then
        local inputs = group.subjects[app.selectedTabId] or group.subjects["*"]
        if inputs then
            local widgetX = labelColumn(inputs, Theme.metrics.labelWidth)
            drawInputRows(app, group, state, inputs, GUI.GetCursorPosX(), widgetX, -1)
            drawn = true
            local note = group.subjectNote and state[group.subjectNote]
            if note and note ~= "" then
                GUI.SetCursorPosX(widgetX)
                GUI.PushStyleColor(ImGuiCol.Text, unpack(Theme.colors.textDisabled))
                GUI.TextWrapped(note)
                GUI.PopStyleColor()
            end
        end
    end
    if group.monitor and app.selectedRole == "events" then
        GUI.AlignTextToFramePadding()
        GUI.TextDisabled("Monitor")
        GUI.SameLine(Theme.metrics.labelWidth)
        local on = state[group.monitor.stateKey] and true or false
        local _, changed = GUI.Checkbox("##api.monitor", on)
        if changed then
            app:SetAction(group.id, group.monitor.action)
        end
        tooltip(on and "Stop watching these events" or "Watch these events")
        drawn = true
    end
    return drawn
end

-- A section of the member table: a full-width bar. Only the open one shows
-- its rows, and only it is refreshed.
local sectionFlags = nil

local function drawSection(app, state, section)
    if not sectionFlags then
        sectionFlags = bit.bor(ImGuiTreeNodeFlags.Framed, ImGuiTreeNodeFlags.SpanAllColumns,
            ImGuiTreeNodeFlags.NoTreePushOnOpen)
    end
    local open = section.id == app.selectedTabId
    GUI.TableNextRow()
    GUI.TableNextColumn()
    GUI.SetNextItemOpen(open, ImGuiCond.Always)
    -- A quiet bar: the table header colour, with the open section's name lit.
    local colors = Theme.colors
    GUI.PushStyleColor(ImGuiCol.Header, unpack(colors.tableHeader))
    GUI.PushStyleColor(ImGuiCol.HeaderHovered, unpack(colors.frameHover))
    GUI.PushStyleColor(ImGuiCol.HeaderActive, unpack(colors.frameHover))
    GUI.PushStyleColor(ImGuiCol.Text, unpack(open and colors.accent or colors.text))
    GUI.TreeNodeEx(section.label, sectionFlags)
    GUI.PopStyleColor(4)
    if GUI.IsItemClicked() and not open then
        app.request.tabId = section.id
    end
    GUI.TableNextColumn()
    local status = state.sectionStatus and state.sectionStatus[section.id]
    GUI.TextDisabled(status or section.countText)
    return open
end

local function drawHits(app)
    local flags = bit.bor(ImGuiTableFlags.BordersInnerH, ImGuiTableFlags.RowBg, ImGuiTableFlags.ScrollY,
        ImGuiTableFlags.SizingStretchProp)
    if openTable("##api.hit.table", 2, flags) then
        GUI.TableSetupColumn("Name", ImGuiTableColumnFlags.WidthStretch, 0.42)
        GUI.TableSetupColumn("Where", ImGuiTableColumnFlags.WidthStretch, 0.58)
        for _, hit in ipairs(app.view.hits) do
            GUI.TableNextRow()
            GUI.TableNextColumn()
            pushId(hit.id)
            local color = Theme.KindColor(hit.kind)
            GUI.TextColored(color[1], color[2], color[3], color[4], Theme.KindIcon(hit.kind))
            GUI.SameLine(0, Theme.LabelGap())
            local selected = app.selectedGroupId == hit.groupId and app.selectedMemberId == hit.memberId
            GUI.Selectable(hit.name, selected, ImGuiSelectableFlags.SpanAllColumns, 0, 0)
            if GUI.IsItemClicked() then
                app:RequestJump(hit)
            end
            GUI.TableNextColumn()
            GUI.TextDisabled(hit.where)
            popId()
        end
        closeTable()
    end
end

local function drawMembers(app, width, height)
    local group = app.groupById[app.selectedGroupId]
    openChild("##api.members", width, height, ImGuiChildFlags.Borders)

    if app.view.searching then
        Theme.Header(Icons.Search, app.view.hitText or "")
        GUI.Separator()
        if #app.view.hits == 0 then
            Theme.Muted("Nothing found.")
        else
            drawHits(app)
        end
        closeChild()
        return
    end

    if not group then
        Theme.Muted("No API group is selected.")
        closeChild()
        return
    end

    Theme.Header(group.icon, group.id)
    tooltip(group.summary)
    drawRoleTabs(app)
    GUI.Separator()

    if app.request.tabId or app.request.role or app.view.dirty then
        Theme.Muted("Opening...")
        closeChild()
        return
    end

    local state = app:StateFor(group)
    -- The subject ends with a line; a group's own tool draws below it and
    -- closes itself with its own line.
    if drawSubject(app, group, state) then
        GUI.Separator()
    end
    if group.drawTabPanel then
        group.drawTabPanel(app, state, app.selectedTabId)
    end

    if #app.view.members == 0 then
        Theme.Muted("Nothing here.")
        closeChild()
        return
    end

    local flags = bit.bor(ImGuiTableFlags.BordersInnerH, ImGuiTableFlags.RowBg, ImGuiTableFlags.ScrollY,
        ImGuiTableFlags.SizingStretchProp)
    if openTable("##api.member.table", 2, flags) then
        -- Weights are fractions of the stretchable width, so the columns keep
        -- these proportions at any window size.
        -- No header row: it would scroll away with the rows, and name and
        -- value need no title.
        GUI.TableSetupColumn("Name", ImGuiTableColumnFlags.WidthStretch, 0.5)
        GUI.TableSetupColumn("Value", ImGuiTableColumnFlags.WidthStretch, 0.5)

        -- A narrow arrow gutter, so nested names keep their room.
        GUI.PushStyleVar(ImGuiStyleVar.FramePadding, Theme.metrics.treePadding, 4)
        local reveal = app.view.reveal
        if #app.view.sections > 1 then
            for _, section in ipairs(app.view.sections) do
                if drawSection(app, state, section) then
                    for _, member in ipairs(app.view.members) do
                        drawMemberRow(app, group, member, 0, reveal)
                    end
                end
            end
        else
            for _, member in ipairs(app.view.members) do
                drawMemberRow(app, group, member, 0, reveal)
            end
        end
        GUI.PopStyleVar()
        -- A jump opens and scrolls once; afterwards the user's tree is his own.
        app.view.reveal = nil

        closeTable()
    end
    closeChild()
end

-- Details ------------------------------------------------------------------

local function drawContractRows(app, tableId, title, rows)
    if not rows or #rows == 0 then
        return
    end
    GUI.TextDisabled(title)
    GUI.SameLine(Theme.metrics.labelWidth)
    local flags = bit.bor(ImGuiTableFlags.BordersInnerH, ImGuiTableFlags.RowBg, ImGuiTableFlags.SizingStretchProp)
    if openTable(tableId, 3, flags) then
        GUI.TableSetupColumn("Name", ImGuiTableColumnFlags.WidthStretch, 0.30)
        GUI.TableSetupColumn("Type", ImGuiTableColumnFlags.WidthStretch, 0.24)
        GUI.TableSetupColumn("Description", ImGuiTableColumnFlags.WidthStretch, 0.46)
        for _, row in ipairs(rows) do
            GUI.TableNextRow()
            GUI.TableNextColumn()
            GUI.TextWrapped(row.name)
            GUI.TableNextColumn()
            GUI.PushStyleColor(ImGuiCol.Text, unpack(Theme.colors.textDisabled))
            GUI.TextWrapped(row.type)
            GUI.PopStyleColor()
            GUI.TableNextColumn()
            if row.referenceIcon then
                local color = Theme.colors.accent
                GUI.TextColored(color[1], color[2], color[3], color[4], row.referenceIcon)
                if row.referenceTarget then
                    tooltip(row.referenceTooltip)
                    if GUI.IsItemClicked() then
                        app:RequestJump(row.referenceTarget)
                    end
                end
                GUI.SameLine()
            end
            GUI.TextWrapped(row.description)
        end

        closeTable()
    end
end

local copyLabel = nil

---A small copy button at the right edge of the current row.
local function copyButton(id, text, hint)
    if not copyLabel then
        copyLabel = Icons.Copy or "Copy"
    end
    local size = GUI.GetFrameHeight()
    GUI.SameLine()
    GUI.SetCursorPosX(GUI.GetCursorPosX() + math.max(0, GUI.GetContentRegionAvail() - size))
    if GUI.Button(copyLabel .. id, size, 0) then
        GUI.SetClipboardText(text)
    end
    tooltip(hint)
end

-- A result takes the height that is left in the details, but at least this.
local MIN_RESULT_LINES = 8

local function resultHeight()
    local _, available = GUI.GetContentRegionAvail()
    local minimum = MIN_RESULT_LINES * (GUI.GetTextLineHeight() or 16) + 2 * Theme.metrics.padding
    return math.max(minimum, (available or 0) - 2)
end

local function drawResultTable(result, height)
    -- Each column is as wide as its content; a list wider than the details
    -- scrolls sideways instead of cutting its values.
    local flags = bit.bor(ImGuiTableFlags.BordersInnerH, ImGuiTableFlags.BordersOuter, ImGuiTableFlags.RowBg,
        ImGuiTableFlags.ScrollX, ImGuiTableFlags.ScrollY, ImGuiTableFlags.SizingFixedFit)
    openChild("##api.result", -1, height, ImGuiChildFlags.None)
    if openTable("##api.result.table", #result.columns, flags) then
        for _, column in ipairs(result.columns) do
            GUI.TableSetupColumn(column)
        end
        GUI.TableHeadersRow()
        for _, row in ipairs(result.rows) do
            GUI.TableNextRow()
            for index = 1, #result.columns do
                GUI.TableNextColumn()
                GUI.Text(row[index] or "")
                clippedTooltip(row[index] or "")
            end
        end
        closeTable()
    end
    closeChild()
end

---Inputs, the Run button and the result of the member's action.
local function drawAction(app, group, state, member)
    local metrics = Theme.metrics
    Theme.Section(member.role == "commands" and "Run command" or "Try it")

    local inputs = member.inputs or (group.inputs and group.inputs[member.action])
    if inputs then
        drawInputRows(app, group, state, inputs, metrics.labelWidth,
            metrics.labelWidth + labelColumn(inputs, metrics.inputLabelWidth), metrics.inputWidth)
    end

    GUI.SetCursorPosX(metrics.labelWidth)
    local command = member.role == "commands"
    if command then
        local warn = Theme.colors.warn
        GUI.PushStyleColor(ImGuiCol.Text, warn[1], warn[2], warn[3], warn[4])
    end
    local run = GUI.Button(member.runLabel, metrics.inputLabelWidth - metrics.spacing, 0)
    if command then
        GUI.PopStyleColor()
    end
    if run then
        app:SetAction(group.id, member.action)
    end
    tooltip(member.sideEffect or member.runTooltip)

    local result = state.lastResult
    GUI.TextDisabled("Result")
    if result ~= nil and result ~= "" then
        copyButton("##api.result.copy", App.ResultText(result), "Copy the result")
    end
    if type(result) == "table" then
        if result.note then
            GUI.TextDisabled(result.note)
        end
        if #result.rows == 0 then
            GUI.Text(result.empty or "No rows.")
        else
            drawResultTable(result, resultHeight())
        end
    else
        GUI.InputTextMultiline("##api.result.text", (result == nil or result == "") and "-" or tostring(result),
            -1, resultHeight(), ImGuiInputTextFlags.ReadOnly)
    end
end

---The member's name and contract, then what can be run or watched, always in
---this order. A part the member does not have is left out.
local function drawMemberContract(app, group, member)
    local state = app:StateFor(group)

    Theme.KindHeader(member.kind, member.id)
    GUI.SameLine()
    Theme.Muted(member.kind)
    copyButton("##api.call.copy", member.signature or member.id, "Copy the call")
    GUI.Separator()

    if member.summary and member.summary ~= "" then
        Theme.Field("Info", member.summary)
    end
    if member.signature then
        Theme.Field("Call", member.signature)
    end
    drawContractRows(app, "##api.inputs", "Input", member.parameters)
    drawContractRows(app, "##api.returns", member.returnsLabel or "Returns", member.returns)
    if member.sideEffect then
        -- For a command what it changes; for a read what Run shows here.
        Theme.Field(member.role == "commands" and "Effect" or "Run", member.sideEffect)
    end
    if member.failure then
        Theme.Field("Failure", member.failure)
    end
    if member.example then
        GUI.TextDisabled("Example")
        copyButton("##api.example.copy", member.example, "Copy the example")
        -- A framed box that grows with the text and wraps long lines.
        GUI.SetCursorPosX(Theme.metrics.labelWidth)
        GUI.PushStyleColor(ImGuiCol.ChildBg, unpack(Theme.colors.frame))
        openChild("##api.example", -1, 0, bit.bor(ImGuiChildFlags.AutoResizeY, ImGuiChildFlags.AlwaysUseWindowPadding))
        GUI.TextWrapped(member.example)
        closeChild()
        GUI.PopStyleColor()
    end

    if member.action then
        drawAction(app, group, state, member)
    elseif member.liveKey then
        Theme.Section(member.kind == "event" and "Last event" or "Live value")
        local value = app.live[member.liveKey] or "-"
        Theme.Field("Value", value)
        copyButton("##api.value.copy", value, "Copy the value")
        local log = app.eventLogs[member.liveKey]
        if log then
            GUI.TextDisabled("Earlier")
            GUI.InputTextMultiline("##api.event.log", log.text, -1, resultHeight(), ImGuiInputTextFlags.ReadOnly)
        end
    elseif member.displayValue then
        Theme.Section("Value")
        Theme.Field("Value", member.displayValue)
        copyButton("##api.value.copy", member.displayValue, "Copy the value")
    elseif member.children then
        Theme.Field("Holds", member.childCountText or Theme.Count(#member.children, "entry", "entries"))
    end
end

local function drawDetails(app, width, height)
    openChild("##api.detail", width, height, ImGuiChildFlags.Borders)

    local group = app.groupById[app.selectedGroupId]
    local member = group and app.memberById[app.selectedMemberId]
    if not group then
        Theme.Muted("No API group is selected.")
    elseif app.request.tabId or app.request.role or app.view.dirty then
        Theme.Muted("Opening...")
    elseif not member then
        Theme.Header(group.icon, group.id)
        GUI.Separator()
        GUI.TextWrapped(group.summary or "")
    else
        drawMemberContract(app, group, member)
    end

    closeChild()
end

---Draws the three columns. Runs inside pcall from Render, so it may fail
---without leaving the frame unbalanced.
local function drawPanel(app)
    Theme.Push()
    Theme.MeasureIcons(panelGlyphs(app))

    -- The cursor starts at the content origin, which already includes the
    -- window padding, and SetCursorPos takes those same window-local
    -- coordinates. Every pane edge is derived from that origin.
    local metrics = Theme.metrics
    local originX, originY = GUI.GetCursorPosX(), GUI.GetCursorPosY()
    local availableWidth, availableHeight = GUI.GetContentRegionAvail()
    local railWidth = metrics.groupWidth
    local rightX = originX + railWidth + metrics.spacing
    local rightWidth = originX + availableWidth - rightX

    drawRail(app, railWidth, availableHeight)
    if rightWidth >= metrics.wideLayoutWidth then
        local membersWidth = math.floor(rightWidth * metrics.membersShare)
        GUI.SetCursorPos(rightX, originY)
        drawMembers(app, membersWidth, availableHeight)
        GUI.SetCursorPos(rightX + membersWidth + metrics.spacing, originY)
        drawDetails(app, rightWidth - membersWidth - metrics.spacing, availableHeight)
    else
        local membersHeight = math.floor((availableHeight - metrics.spacing) * 0.5)
        GUI.SetCursorPos(rightX, originY)
        drawMembers(app, rightWidth, membersHeight)
        GUI.SetCursorPos(rightX, originY + membersHeight + metrics.spacing)
        drawDetails(app, rightWidth, availableHeight - membersHeight - metrics.spacing)
    end

    Theme.Pop()
end

function MainPanel:Render(app)
    if not IsSidebarPanelVisible(app.name) then
        return
    end

    -- A placement set from outside (ApiExplorer.panel.placement = { x, y, width,
    -- height }) is applied once: it lets an agent put the window where it can
    -- capture it.
    local placement = self.placement
    if placement then
        self.placement = nil
        GUI.SetNextWindowCollapsed(false)
        GUI.SetNextWindowPos(placement[1], placement[2])
        GUI.SetNextWindowSize(placement[3], placement[4], ImGuiCond.Always)
    else
        GUI.SetNextWindowSize(Theme.metrics.windowWidth, Theme.metrics.windowHeight, ImGuiCond.FirstUseEver)
    end
    GUI.SetNextWindowSizeConstraints(Theme.metrics.minWidth, Theme.metrics.minHeight, 4000, 2400)
    local open, draw = openWindow(self.windowTitle, true)
    local failure = nil
    if not open then
        -- The binding already ended a window closed by its X; only the bookkeeping remains.
        openContainers[#openContainers] = nil
        SetSidebarPanelVisible(app.name, false)
        return
    end
    if draw then
        -- ImGui requires a matching End() for every Begin() call, so the draw
        -- runs inside pcall: on error the view closes what it opened and the
        -- error is reported afterwards, which lets the engine log it and
        -- disable the addon instead of the client dying on ImGui's next
        -- mismatched End/EndChild.
        local ok, message = pcall(drawPanel, app)
        if not ok then
            failure = message
            unwindContainers()
            pcall(Theme.Pop)
        end
    end

    closeWindow()

    if failure then
        error(failure, 0)
    end
end
end
