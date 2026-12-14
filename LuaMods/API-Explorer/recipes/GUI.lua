-- GUI recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Drawing runs only inside OnRender, so none of
-- these is run by the live example check.
do
ApiExplorerRegistry.AddRecipes("GUI", [[
GUI is Dear ImGui 1.91.5 for addon windows: windows, text, buttons, inputs, tables, tabs,
trees, popups, drawing and game icons. Draw only inside `OnRender`, and only while your
sidebar panel is shown (`IsSidebarPanelVisible`; see Globals). Widgets return their new
value and whether it changed (`value, changed = GUI.Checkbox(label, value)`); keep the
value in your own state. Every Begin* that returns true needs its End*, and every Push*
its Pop*, or later widgets break. Size from `GUI.GetFrameHeight()` so the window fits every
font size; the enum tables (ImGuiCond, ImGuiWindowFlags, ImGuiCol ...) hold the flags.]], {
    {
        id = "SettingsWindow",
        title = "Draw a settings window with common widgets",
        summary = "A sidebar window with text, a checkbox, inputs, sliders, a combo, radio buttons, a collapsing section, tooltips and a progress bar.",
        uses = { "GUI.GetFrameHeight", "GUI.GetDisplaySize", "GUI.SetNextWindowPos", "GUI.SetNextWindowSize",
            "GUI.SetNextWindowSizeConstraints", "GUI.Begin", "GUI.End", "GUI.Text", "GUI.TextDisabled", "GUI.TextColored",
            "GUI.TextWrapped", "GUI.BulletText", "GUI.LabelText", "GUI.Separator", "GUI.Spacing", "GUI.SameLine",
            "GUI.Checkbox", "GUI.SetNextItemWidth", "GUI.InputText", "GUI.InputTextWithHint", "GUI.InputInt",
            "GUI.InputFloat", "GUI.SliderInt", "GUI.SliderFloat", "GUI.Combo", "GUI.RadioButton", "GUI.CollapsingHeader",
            "GUI.IsItemHovered", "GUI.SetTooltip", "GUI.Button", "GUI.SmallButton", "GUI.ProgressBar",
            "IsSidebarPanelVisible", "SetSidebarPanelVisible" },
        example = [[
local state = { enabled = true, name = "", note = "", count = 3, range = 2.5, speed = 50, mode = 0, size = 1 }
local modes = { "Walk", "Mount", "Fly" }

local function DrawSettings()
    GUI.TextColored(0.4, 0.8, 1, 1, "Gathering")
    GUI.TextDisabled("Applies to the next run")
    state.enabled = GUI.Checkbox("Enabled", state.enabled)
    GUI.SetNextItemWidth(GUI.GetFrameHeight() * 8)
    state.name = GUI.InputText("Name", state.name)
    state.note = GUI.InputTextWithHint("##note", "A note", state.note)
    state.count = GUI.InputInt("Count", state.count)
    state.range = GUI.InputFloat("Range", state.range)
    state.speed = GUI.SliderInt("Speed", state.speed, 0, 100)
    state.size = GUI.SliderFloat("Size", state.size, 0.5, 2, "%.1f")
    state.mode = GUI.Combo("Travel", state.mode, modes, #modes) -- 0-based index
    for index = 0, 2 do
        if GUI.RadioButton(modes[index + 1] .. "##radio", state.mode == index) then
            state.mode = index
        end
        GUI.SameLine()
    end
    GUI.Spacing()
    GUI.Separator()
    if GUI.CollapsingHeader("Details") then
        GUI.TextWrapped("Long text wraps at the window edge instead of widening it.")
        GUI.BulletText("One point")
        GUI.LabelText("Value", tostring(state.count))
    end
    GUI.ProgressBar(state.speed / 100, -1, 0, state.speed .. " %")
    if GUI.Button("Save") then
        log("Saved " .. state.name)
    end
    if GUI.IsItemHovered() then
        GUI.SetTooltip("Writes the settings")
    end
    GUI.SameLine()
    if GUI.SmallButton("Reset") then
        state.count = 3
    end
    GUI.Text(string.format("%d items", state.count))
end

function OnRender()
    if not IsSidebarPanelVisible() then
        return
    end
    local frame = GUI.GetFrameHeight()
    local screenWidth = GUI.GetDisplaySize()
    GUI.SetNextWindowPos(screenWidth - frame * 20, frame * 4, ImGuiCond.FirstUseEver)
    GUI.SetNextWindowSize(frame * 16, frame * 14, ImGuiCond.FirstUseEver)
    GUI.SetNextWindowSizeConstraints(frame * 10, frame * 6, frame * 40, frame * 40)
    -- With a close button: open, visible. Closed, the binding already ended the window.
    local open, visible = GUI.Begin("Settings###" .. _ADDON, true)
    if not open then
        SetSidebarPanelVisible(_ADDON, false)
        return
    end
    if visible then
        DrawSettings()
    end
    GUI.End()
end]],
    },
    {
        id = "ItemTable",
        title = "List items in a table with icons and a context menu",
        summary = "A scrolling child region with a table: header row, icon column, selectable rows and a right-click menu per row.",
        uses = { "GUI.GetContentRegionAvail", "GUI.BeginChild", "GUI.EndChild", "GUI.BeginTable", "GUI.TableSetupColumn",
            "GUI.TableHeadersRow", "GUI.TableNextRow", "GUI.TableNextColumn", "GUI.TableSetColumnIndex", "GUI.EndTable",
            "GUI.PushID", "GUI.PopID", "GUI.GetIconTexture", "GUI.Image", "GUI.GetTextLineHeight",
            "GUI.AlignTextToFramePadding", "GUI.Selectable", "GUI.BeginPopupContextItem", "GUI.MenuItem", "GUI.EndPopup" },
        example = [[
-- rows: { { itemId = 5106, name = "Copper Ore", iconId = 21001, count = 12 }, ... } built in OnUpdate.
local selected = nil

local function DrawItemTable(rows)
    local _, height = GUI.GetContentRegionAvail()
    if GUI.BeginChild("items", 0, height - GUI.GetFrameHeight()) then
        local flags = bit.bor(ImGuiTableFlags.RowBg, ImGuiTableFlags.BordersInnerV, ImGuiTableFlags.ScrollY)
        if GUI.BeginTable("itemTable", 3, flags) then
            local icon = GUI.GetTextLineHeight()
            GUI.TableSetupColumn("##icon", ImGuiTableColumnFlags.WidthFixed, icon)
            GUI.TableSetupColumn("Item", ImGuiTableColumnFlags.WidthStretch)
            GUI.TableSetupColumn("Count", ImGuiTableColumnFlags.WidthFixed, icon * 3)
            GUI.TableHeadersRow()
            for _, row in ipairs(rows) do
                GUI.PushID(row.itemId) -- same labels in every row need their own ID
                GUI.TableNextRow()
                GUI.TableNextColumn()
                local texture = GUI.GetIconTexture(row.iconId)
                if texture then
                    GUI.Image(texture, icon, icon)
                end
                GUI.TableNextColumn()
                GUI.AlignTextToFramePadding()
                local _, pressed = GUI.Selectable(row.name, selected == row.itemId, ImGuiSelectableFlags.SpanAllColumns)
                if pressed then
                    selected = row.itemId
                end
                if GUI.BeginPopupContextItem("menu") then
                    if GUI.MenuItem("Copy name") then
                        GUI.SetClipboardText(row.name)
                    end
                    GUI.EndPopup()
                end
                GUI.TableSetColumnIndex(2)
                GUI.Text(tostring(row.count))
                GUI.PopID()
            end
            GUI.EndTable()
        end
    end
    GUI.EndChild() -- also when BeginChild returned false
end]],
    },
    {
        id = "TabsAndTrees",
        title = "Organize a window with tabs and trees",
        summary = "A tab bar with two tabs, a tree with nested nodes opened the first time, indentation and spacing.",
        uses = { "GUI.BeginTabBar", "GUI.BeginTabItem", "GUI.EndTabItem", "GUI.EndTabBar", "GUI.SetNextItemOpen",
            "GUI.TreeNode", "GUI.TreeNodeEx", "GUI.TreePop", "GUI.IsItemToggledOpen", "GUI.Indent", "GUI.Unindent",
            "GUI.Bullet", "GUI.NewLine", "GUI.Dummy" },
        example = [[
-- zones: { { name = "Limsa Lominsa", spots = { "Aetheryte", "Market" } }, ... }
local function DrawTabs(zones)
    if not GUI.BeginTabBar("tabs") then
        return
    end
    if GUI.BeginTabItem("Zones") then
        for index, zone in ipairs(zones) do
            GUI.SetNextItemOpen(index == 1, ImGuiCond.Once)
            local open = GUI.TreeNode(zone.name .. "##" .. index)
            if GUI.IsItemToggledOpen() then
                log("Toggled " .. zone.name)
            end
            if open then
                for _, spot in ipairs(zone.spots) do
                    GUI.Bullet()
                    GUI.Text(spot)
                end
                GUI.TreePop() -- only when TreeNode returned true
            end
        end
        GUI.EndTabItem()
    end
    if GUI.BeginTabItem("About") then
        if GUI.TreeNodeEx("Leaf##about", ImGuiTreeNodeFlags.Leaf) then
            GUI.TreePop()
        end
        GUI.Indent()
        GUI.Text("Indented")
        GUI.Unindent()
        GUI.Dummy(0, GUI.GetFrameHeight()) -- empty space of one row
        GUI.NewLine()
        GUI.EndTabItem()
    end
    GUI.EndTabBar()
end]],
    },
    {
        id = "Popups",
        title = "Confirm with a modal and pick from lists",
        summary = "A confirmation modal, a plain popup, a custom combo with a default focus, a list box, a tooltip window and popups on the window or empty space.",
        uses = { "GUI.OpenPopup", "GUI.IsPopupOpen", "GUI.BeginPopupModal", "GUI.CloseCurrentPopup", "GUI.BeginPopup",
            "GUI.EndPopup", "GUI.IsWindowAppearing", "GUI.SetKeyboardFocusHere", "GUI.BeginCombo", "GUI.EndCombo",
            "GUI.Selectable", "GUI.SetItemDefaultFocus", "GUI.BeginListBox", "GUI.EndListBox", "GUI.ListBox",
            "GUI.BeginTooltip", "GUI.EndTooltip", "GUI.BeginPopupContextWindow", "GUI.BeginPopupContextVoid",
            "GUI.GetMousePosOnOpeningCurrentPopup" },
        example = [[
local choices = { "First", "Second", "Third" }
local current, listIndex, renameText = 1, 0, ""

local function DrawPopups(onConfirm)
    if GUI.Button("Delete") and not GUI.IsPopupOpen("Confirm delete") then
        GUI.OpenPopup("Confirm delete") -- once, not every frame
    end
    if GUI.BeginPopupModal("Confirm delete", true, ImGuiWindowFlags.AlwaysAutoResize) then
        GUI.Text("Delete the profile?")
        if GUI.Button("Yes") then
            onConfirm()
            GUI.CloseCurrentPopup()
        end
        GUI.SameLine()
        if GUI.Button("No") then
            GUI.CloseCurrentPopup()
        end
        GUI.EndPopup()
    end
    if GUI.Button("Rename") then
        GUI.OpenPopup("rename")
    end
    if GUI.BeginPopup("rename") then
        if GUI.IsWindowAppearing() then
            GUI.SetKeyboardFocusHere() -- type at once
        end
        renameText = GUI.InputText("##rename", renameText)
        GUI.EndPopup()
    end
    if GUI.BeginCombo("Pick", choices[current]) then
        for index, label in ipairs(choices) do
            local _, pressed = GUI.Selectable(label, index == current)
            if index == current then
                GUI.SetItemDefaultFocus()
            end
            if pressed then
                current = index
            end
        end
        GUI.EndCombo()
    end
    listIndex = GUI.ListBox("Short list", listIndex, choices, #choices) -- 0-based index
    if GUI.BeginListBox("Custom list", 0, GUI.GetFrameHeight() * 3) then
        for _, label in ipairs(choices) do
            GUI.Selectable(label)
        end
        GUI.EndListBox()
    end
    if GUI.IsItemHovered() then
        GUI.BeginTooltip()
        GUI.Text("Any widgets fit in a tooltip window")
        GUI.EndTooltip()
    end
    if GUI.BeginPopupContextWindow("windowMenu") then
        local x, y = GUI.GetMousePosOnOpeningCurrentPopup()
        GUI.Text(string.format("Opened at %.0f, %.0f", x, y))
        GUI.EndPopup()
    end
    if GUI.BeginPopupContextVoid("voidMenu") then
        GUI.Text("Right-click outside every window")
        GUI.EndPopup()
    end
end]],
    },
    {
        id = "CustomWidget",
        title = "Draw a custom switch",
        summary = "A clickable switch drawn with the window draw calls over an invisible button, with layout reads, clipping and a hand cursor.",
        uses = { "GUI.GetCursorScreenPos", "GUI.InvisibleButton", "GUI.IsItemClicked", "GUI.IsItemActive",
            "GUI.GetItemRectMin", "GUI.GetItemRectMax", "GUI.GetItemRectSize", "GUI.IsMouseHoveringRect",
            "GUI.SetMouseCursor", "GUI.GetMouseCursor", "GUI.PushClipRect", "GUI.PopClipRect", "GUI.DrawRectFilled",
            "GUI.DrawCircleFilled", "GUI.DrawTextCentered", "GUI.CalcTextSize", "GUI.BeginGroup", "GUI.EndGroup",
            "GUI.GetCursorPos", "GUI.SetCursorPos", "GUI.GetCursorPosX", "GUI.GetCursorPosY", "GUI.SetCursorPosX",
            "GUI.SetCursorPosY", "GUI.SetCursorScreenPos", "GUI.GetCursorStartPos", "GUI.GetFrameHeightWithSpacing",
            "GUI.GetTextLineHeightWithSpacing", "GUI.CalcItemWidth", "GUI.PushItemWidth", "GUI.PopItemWidth",
            "GUI.PushTextWrapPos", "GUI.PopTextWrapPos" },
        example = [[
-- Returns the new value. Colors are 0xAARRGGBB.
local function Switch(id, on, label)
    local height = GUI.GetFrameHeight()
    local width = height * 1.8
    GUI.BeginGroup()
    local x, y = GUI.GetCursorScreenPos()
    if GUI.InvisibleButton(id, width, height) then
        on = not on
    end
    if GUI.IsItemClicked(ImGuiMouseButton.Right) then
        log(label .. ": right-clicked")
    end
    local minX, minY = GUI.GetItemRectMin()
    local maxX, maxY = GUI.GetItemRectMax()
    local hovered = GUI.IsMouseHoveringRect(minX, minY, maxX, maxY)
    if hovered and GUI.GetMouseCursor() ~= ImGuiMouseCursor.Hand then
        GUI.SetMouseCursor(ImGuiMouseCursor.Hand)
    end
    local track = on and 0xFF3A8FD9 or 0xFF555555
    GUI.DrawRectFilled(minX, minY, maxX, maxY, GUI.IsItemActive() and 0xFF2A6FA9 or track, height / 2)
    local knob = on and (maxX - height / 2) or (minX + height / 2)
    GUI.DrawCircleFilled(knob, y + height / 2, height / 2 - 2, 0xFFFFFFFF)
    GUI.SameLine()
    GUI.AlignTextToFramePadding()
    GUI.Text(label)
    GUI.EndGroup()
    return on
end

-- A badge with centered text, clipped to its box; then layout from saved positions.
local function Badge(text)
    local textWidth = GUI.CalcTextSize(text)
    local x, y = GUI.GetCursorScreenPos()
    local width, height = textWidth + GUI.GetFrameHeight(), GUI.GetFrameHeight()
    GUI.PushClipRect(x, y, x + width, y + height, true)
    GUI.DrawRectFilled(x, y, x + width, y + height, 0xFF2E7D32, 4)
    GUI.DrawTextCentered(x, y, x + width, y + height, 0xFFFFFFFF, text)
    GUI.PopClipRect()
    GUI.Dummy(width, height)
    local itemWidth = GUI.GetItemRectSize()
    local startX, startY = GUI.GetCursorStartPos()
    local cursorX, cursorY = GUI.GetCursorPos()
    GUI.SetCursorPos(cursorX, cursorY + GUI.GetFrameHeightWithSpacing() - GUI.GetTextLineHeightWithSpacing())
    GUI.SetCursorPosX(math.max(GUI.GetCursorPosX(), startX))
    GUI.SetCursorPosY(math.max(GUI.GetCursorPosY(), startY))
    GUI.PushItemWidth(GUI.CalcItemWidth() / 2)
    GUI.PushTextWrapPos(itemWidth * 4)
    GUI.Text("Wraps at four badge widths")
    GUI.PopTextWrapPos()
    GUI.PopItemWidth()
    GUI.SetCursorScreenPos(x, y + height * 2)
end]],
    },
    {
        id = "Styling",
        title = "Color and style widgets",
        summary = "Push and pop style colors and variables, read theme colors, convert HSV, edit colors and switch fonts.",
        uses = { "GUI.PushStyleColor", "GUI.PopStyleColor", "GUI.PushStyleVar", "GUI.PopStyleVar", "GUI.GetStyleColorVec4",
            "GUI.GetStyleColorName", "GUI.ColorConvertHSVtoRGB", "GUI.ColorConvertRGBtoHSV", "GUI.ColorEdit3",
            "GUI.ColorEdit4", "GUI.ColorPicker3", "GUI.ColorPicker4", "GUI.GetFont", "GUI.PushFont", "GUI.PopFont",
            "GUI.GetFontSize", "GUI.GetWindowDpiScale", "GUI.SetWindowFontScale", "GUI.GetFontTexUvWhitePixel" },
        example = [[
local lineColor = { 1, 0.5, 0 }        -- red, green, blue from 0 to 1
local fillColor = { 0, 0.6, 1, 0.4 }   -- with alpha

local function DrawStyled()
    -- A red button: every Push needs its Pop in the same frame.
    GUI.PushStyleColor(ImGuiCol.Button, 0.7, 0.2, 0.2, 1)
    GUI.PushStyleVar(ImGuiStyleVar.FrameRounding, 6)
    GUI.PushStyleVar(ImGuiStyleVar.FramePadding, 12, 4) -- two-component variable
    GUI.Button("Stop")
    GUI.PopStyleVar(2)
    GUI.PopStyleColor()
    local red, green, blue = GUI.GetStyleColorVec4(ImGuiCol.Text)
    GUI.Text(string.format("%s: %.2f %.2f %.2f", GUI.GetStyleColorName(ImGuiCol.Text), red, green, blue))
    local hue, saturation, value = GUI.ColorConvertRGBtoHSV(red, green, blue)
    local r, g, b = GUI.ColorConvertHSVtoRGB((hue + 0.5) % 1, saturation, value)
    GUI.TextColored(r, g, b, 1, "Complementary color")
    local changed
    lineColor, changed = GUI.ColorEdit3("Line", lineColor)
    fillColor = GUI.ColorEdit4("Fill", fillColor, ImGuiColorEditFlags.AlphaBar)
    if GUI.CollapsingHeader("Pickers") then
        lineColor = GUI.ColorPicker3("##linePicker", lineColor)
        fillColor = GUI.ColorPicker4("##fillPicker", fillColor)
    end
    if changed then
        log("Line color changed")
    end
    -- Fonts: the current one, pushed again (a pushed font from elsewhere works the same).
    local font = GUI.GetFont()
    GUI.PushFont(font)
    GUI.Text(string.format("Font %.0f px at DPI scale %.2f", GUI.GetFontSize(), GUI.GetWindowDpiScale()))
    GUI.PopFont()
    GUI.SetWindowFontScale(1) -- obsolete; prefer the user's font size
    local u, v = GUI.GetFontTexUvWhitePixel() -- for custom draw-list code only
    GUI.TextDisabled(string.format("white pixel %.3f, %.3f", u, v))
end]],
    },
    {
        id = "MouseAndKeys",
        title = "React to keys, the mouse and the clipboard",
        summary = "Key and mouse state in a window, dragging, hover and focus tests, input capture and the clipboard.",
        uses = { "GUI.IsKeyDown", "GUI.IsKeyPressed", "GUI.IsKeyReleased", "GUI.IsMouseClicked", "GUI.IsMouseDoubleClicked",
            "GUI.IsMouseDown", "GUI.IsMouseReleased", "GUI.IsMouseDragging", "GUI.GetMouseDragDelta",
            "GUI.ResetMouseDragDelta", "GUI.GetMousePos", "GUI.IsAnyMouseDown", "GUI.IsWindowHovered",
            "GUI.IsWindowFocused", "GUI.IsAnyItemHovered", "GUI.IsAnyItemActive", "GUI.IsAnyItemFocused",
            "GUI.SetNextFrameWantCaptureMouse", "GUI.SetNextFrameWantCaptureKeyboard", "GUI.GetClipboardText",
            "GUI.SetClipboardText", "GUI.GetTime", "GUI.GetFrameCount" },
        example = [[
-- ImGuiKey values of Dear ImGui 1.91 (no enum table in the SDK): Escape 526, Enter 525;
-- modifiers ImGuiMod_Ctrl 4096, ImGuiMod_Shift 8192.
local KEY_ESCAPE, KEY_ENTER, KEY_CTRL = 526, 525, 4096
local panX, panY = 0, 0

local function HandleInput(onClose)
    if GUI.IsWindowFocused() and GUI.IsKeyPressed(KEY_ESCAPE, false) then
        onClose()
    end
    if GUI.IsKeyDown(KEY_CTRL) and GUI.IsKeyReleased(KEY_ENTER) then
        GUI.SetClipboardText(string.format("%.1f, %.1f", panX, panY))
    end
    if GUI.IsWindowHovered() and not GUI.IsAnyItemHovered() then
        if GUI.IsMouseDragging(ImGuiMouseButton.Right) then
            local dx, dy = GUI.GetMouseDragDelta(ImGuiMouseButton.Right)
            panX, panY = panX + dx, panY + dy
            GUI.ResetMouseDragDelta(ImGuiMouseButton.Right)
        end
        if GUI.IsMouseDoubleClicked(ImGuiMouseButton.Left) then
            panX, panY = 0, 0
        end
        GUI.SetNextFrameWantCaptureMouse(true) -- keep the click from the game
    end
    if GUI.IsAnyItemActive() or GUI.IsAnyItemFocused() then
        GUI.SetNextFrameWantCaptureKeyboard(true) -- typing does not move the character
    end
    local mouseX, mouseY = GUI.GetMousePos()
    GUI.Text(string.format("Mouse %.0f, %.0f, left %s, clicked %s, released %s, any %s", mouseX, mouseY,
        tostring(GUI.IsMouseDown(ImGuiMouseButton.Left)), tostring(GUI.IsMouseClicked(ImGuiMouseButton.Left)),
        tostring(GUI.IsMouseReleased(ImGuiMouseButton.Left)), tostring(GUI.IsAnyMouseDown())))
    GUI.Text(string.format("Frame %d at %.1f s, clipboard %d bytes", GUI.GetFrameCount(), GUI.GetTime(),
        #(GUI.GetClipboardText() or "")))
end]],
    },
    {
        id = "VectorFields",
        title = "Edit numbers, positions and angles",
        summary = "Drag, slider and input fields for one to four values, vertical sliders, an angle, value text and the edit-state tests.",
        uses = { "GUI.DragFloat", "GUI.DragFloat2", "GUI.DragFloat3", "GUI.DragFloat4", "GUI.DragInt", "GUI.DragInt2",
            "GUI.DragInt3", "GUI.DragInt4", "GUI.SliderAngle", "GUI.SliderFloat2", "GUI.SliderFloat3", "GUI.SliderFloat4",
            "GUI.SliderInt2", "GUI.SliderInt3", "GUI.SliderInt4", "GUI.VSliderFloat", "GUI.VSliderInt", "GUI.InputFloat2",
            "GUI.InputFloat3", "GUI.InputFloat4", "GUI.InputInt2", "GUI.InputInt3", "GUI.InputInt4", "GUI.InputDouble",
            "GUI.Value", "GUI.ArrowButton", "GUI.IsItemEdited", "GUI.IsItemActivated", "GUI.IsItemDeactivated",
            "GUI.IsItemDeactivatedAfterEdit", "GUI.IsItemFocused", "GUI.IsItemVisible" },
        example = [[
local v = { radius = 5, count = 3, heading = 0, volume = 0.5, level = 50, gil = 1000.5,
    pos2 = { 0, 0 }, pos3 = { 0, 0, 0 }, rect = { 0, 0, 10, 10 }, cell = { 1, 1 }, cell3 = { 1, 1, 1 },
    cell4 = { 1, 1, 1, 1 } }

local function DrawNumbers(onCommit)
    v.radius = GUI.DragFloat("Radius", v.radius, 0.1, 0, 30, "%.1f yalms")
    v.count = GUI.DragInt("Count", v.count, 1, 0, 99)
    v.heading = GUI.SliderAngle("Heading", v.heading) -- radians, shown in degrees
    -- Table forms return a new table and whether it changed.
    v.pos2 = GUI.DragFloat2("XZ", v.pos2)
    v.pos3 = GUI.DragFloat3("XYZ", v.pos3, 0.5)
    v.rect = GUI.DragFloat4("Rect", v.rect)
    v.cell = GUI.DragInt2("Cell", v.cell)
    v.cell3 = GUI.DragInt3("Cell 3", v.cell3)
    v.cell4 = GUI.DragInt4("Cell 4", v.cell4)
    v.pos2 = GUI.SliderFloat2("XZ slider", v.pos2, -100, 100)
    v.pos3 = GUI.SliderFloat3("XYZ slider", v.pos3, -100, 100)
    v.rect = GUI.SliderFloat4("Rect slider", v.rect, 0, 100)
    v.cell = GUI.SliderInt2("Cell slider", v.cell, 0, 9)
    v.cell3 = GUI.SliderInt3("Cell 3 slider", v.cell3, 0, 9)
    v.cell4 = GUI.SliderInt4("Cell 4 slider", v.cell4, 0, 9)
    v.pos2 = GUI.InputFloat2("XZ input", v.pos2)
    v.pos3 = GUI.InputFloat3("XYZ input", v.pos3, "%.2f")
    v.rect = GUI.InputFloat4("Rect input", v.rect)
    v.cell = GUI.InputInt2("Cell input", v.cell)
    v.cell3 = GUI.InputInt3("Cell 3 input", v.cell3)
    v.cell4 = GUI.InputInt4("Cell 4 input", v.cell4)
    v.gil = GUI.InputDouble("Gil", v.gil)
    if GUI.IsItemDeactivatedAfterEdit() then
        onCommit(v) -- once, when the user leaves the field after a change
    end
    local height = GUI.GetFrameHeight() * 4
    v.volume = GUI.VSliderFloat("##volume", GUI.GetFrameHeight(), height, v.volume, 0, 1)
    GUI.SameLine()
    v.level = GUI.VSliderInt("##level", GUI.GetFrameHeight(), height, v.level, 1, 100)
    GUI.SameLine()
    if GUI.ArrowButton("##up", ImGuiDir.Up) then
        v.level = math.min(v.level + 1, 100)
    end
    GUI.Value("Level", v.level)
    GUI.Text(string.format("edited %s, activated %s, deactivated %s, focused %s, visible %s",
        tostring(GUI.IsItemEdited()), tostring(GUI.IsItemActivated()), tostring(GUI.IsItemDeactivated()),
        tostring(GUI.IsItemFocused()), tostring(GUI.IsItemVisible())))
end]],
    },
    {
        id = "WindowControl",
        title = "Size, scroll and place a window",
        summary = "Window position and size reads, next-window settings, scrolling a log to its end, visibility tests and IDs.",
        uses = { "GUI.SetNextWindowBgAlpha", "GUI.SetNextWindowCollapsed", "GUI.SetNextWindowContentSize",
            "GUI.SetNextWindowFocus", "GUI.GetWindowPos", "GUI.GetWindowSize", "GUI.GetWindowWidth", "GUI.GetWindowHeight",
            "GUI.IsWindowCollapsed", "GUI.SetWindowCollapsed", "GUI.SetWindowFocus", "GUI.SetWindowPos", "GUI.SetWindowSize",
            "GUI.GetScrollX", "GUI.GetScrollY", "GUI.GetScrollMaxX", "GUI.GetScrollMaxY", "GUI.SetScrollX",
            "GUI.SetScrollY", "GUI.SetScrollHereX", "GUI.SetScrollHereY", "GUI.SetScrollFromPosX", "GUI.SetScrollFromPosY",
            "GUI.IsRectVisible", "GUI.GetID", "GUI.SetNextItemAllowOverlap", "GUI.GetTreeNodeToLabelSpacing",
            "GUI.TreePush", "GUI.TextUnformatted" },
        example = [[
local lines, follow = {}, true

local function DrawLogWindow(bringToFront)
    local frame = GUI.GetFrameHeight()
    GUI.SetNextWindowBgAlpha(0.85)
    GUI.SetNextWindowCollapsed(false, ImGuiCond.FirstUseEver)
    GUI.SetNextWindowContentSize(0, #lines * GUI.GetTextLineHeightWithSpacing())
    if bringToFront then
        GUI.SetNextWindowFocus()
    end
    local visible = GUI.Begin("Log###" .. _ADDON .. "Log")
    if visible and not GUI.IsWindowCollapsed() then
        for _, line in ipairs(lines) do
            if GUI.IsRectVisible(GUI.GetWindowWidth(), frame) then
                GUI.TextUnformatted(line) -- no format parsing: % signs are safe
            else
                GUI.Dummy(0, GUI.GetTextLineHeight())
            end
        end
        -- Stay at the end while the user has not scrolled up.
        if follow and GUI.GetScrollY() >= GUI.GetScrollMaxY() then
            GUI.SetScrollHereY(1)
        end
        local x, y = GUI.GetWindowPos()
        local width, height = GUI.GetWindowSize()
        if x < 0 or y < 0 then
            GUI.SetWindowPos(math.max(x, 0), math.max(y, 0)) -- keep it on screen
        end
        if height > GUI.GetWindowHeight() + 1 or width < frame * 10 then
            GUI.SetWindowSize(math.max(width, frame * 10), height)
        end
        log(string.format("id %d, scroll %.0f/%.0f %.0f/%.0f, tree spacing %.0f", GUI.GetID("Log"), GUI.GetScrollX(),
            GUI.GetScrollMaxX(), GUI.GetScrollY(), GUI.GetScrollMaxY(), GUI.GetTreeNodeToLabelSpacing()))
    end
    GUI.End()
end

-- Jumps used by a "go to" button: scroll so a local position is visible.
local function ScrollTo(localX, localY)
    GUI.SetScrollX(0)
    GUI.SetScrollY(localY)
    GUI.SetScrollFromPosX(localX, 0.5)
    GUI.SetScrollFromPosY(localY, 0.5)
    GUI.SetScrollHereX(0.5)
end

-- Rarely needed: change the current window from inside it, or overlap items.
local function WindowTweaks()
    GUI.SetWindowCollapsed(false)
    GUI.SetWindowFocus()
    GUI.SetNextItemAllowOverlap()
    GUI.TreePush("group") -- indents and pushes an ID like an open TreeNode
    GUI.Text("Inside")
    GUI.TreePop()
end]],
    },
    {
        id = "MenusAndColumns",
        title = "Add a menu bar, legacy columns and docking",
        summary = "A window menu bar and the main menu bar, legacy Columns, docking IDs, a closable tab and logging widget text to the clipboard.",
        uses = { "GUI.BeginMenuBar", "GUI.EndMenuBar", "GUI.BeginMenu", "GUI.EndMenu", "GUI.BeginMainMenuBar",
            "GUI.EndMainMenuBar", "GUI.Columns", "GUI.NextColumn", "GUI.GetColumnIndex", "GUI.GetColumnOffset",
            "GUI.GetColumnWidth", "GUI.GetColumnsCount", "GUI.SetColumnOffset", "GUI.SetColumnWidth", "GUI.SetTabItemClosed",
            "GUI.DockSpace", "GUI.GetWindowDockID", "GUI.IsWindowDocked", "GUI.SetNextWindowDockID", "GUI.LogToClipboard",
            "GUI.LogText", "GUI.LogFinish", "GUI.LogButtons", "GUI.LogToTTY" },
        example = [[
-- The window must be begun with ImGuiWindowFlags.MenuBar for BeginMenuBar.
local function DrawMenuBar(onExport)
    if GUI.BeginMenuBar() then
        if GUI.BeginMenu("File") then
            if GUI.MenuItem("Export", "Ctrl+E") then
                onExport()
            end
            GUI.EndMenu()
        end
        GUI.EndMenuBar()
    end
end

-- The game screen's own menu bar; use sparingly.
local function DrawMainMenu()
    if GUI.BeginMainMenuBar() then
        GUI.Text("Addon")
        GUI.EndMainMenuBar()
    end
end

-- Legacy columns; prefer BeginTable for new code.
local function DrawColumns(rows)
    GUI.Columns(2, "legacy", true)
    if GUI.GetColumnsCount() == 2 and GUI.GetColumnIndex() == 0 then
        GUI.SetColumnWidth(0, GUI.GetFrameHeight() * 8)
        GUI.SetColumnOffset(1, GUI.GetColumnOffset(0) + GUI.GetColumnWidth(0))
    end
    for _, row in ipairs(rows) do
        GUI.Text(row.name)
        GUI.NextColumn()
        GUI.Text(tostring(row.count))
        GUI.NextColumn()
    end
    GUI.Columns(1)
end

-- Docking: a dock space and windows placed into it.
local function DrawDock(dockId, closedTabLabel)
    GUI.DockSpace(dockId)
    GUI.SetNextWindowDockID(dockId, ImGuiCond.FirstUseEver)
    GUI.Text(string.format("docked %s in %d", tostring(GUI.IsWindowDocked()), GUI.GetWindowDockID()))
    if closedTabLabel then
        GUI.SetTabItemClosed(closedTabLabel) -- tell the tab bar before it draws
    end
end

-- Copies the text of the widgets drawn between Log* calls.
local function CopyAsText(drawBody)
    GUI.LogToClipboard()
    GUI.LogText("Report\n")
    drawBody()
    GUI.LogFinish()
end

local function DebugLogging()
    GUI.LogButtons() -- buttons for TTY, file and clipboard logging
    GUI.LogToTTY()
    GUI.LogFinish()
end]],
    },
    {
        id = "ScreenText",
        title = "Write over the game screen",
        summary = "A label and a frame drawn over every window without a window of your own, and a language-specific icon.",
        uses = { "GUI.DrawForegroundRect", "GUI.DrawForegroundText", "GUI.GetIconTextureEx", "GUI.DrawImage" },
        example = [[
-- Inside OnRender. Colors are 0 to 1 per channel; positions are screen pixels.
local function DrawScreenLabel(text)
    local width = GUI.GetDisplaySize()
    local x, y = width / 2 - 100, 40
    GUI.DrawForegroundRect(x - 6, y - 4, 212, GUI.GetFrameHeight() + 8, 1, 0.8, 0.2, 1, 2)
    GUI.DrawForegroundText(x, y, text, 1, 1, 1, 1)
end

-- An icon in the English variant at high resolution, drawn into the current window.
local function DrawEnglishIcon(iconId, size)
    local texture = GUI.GetIconTextureEx(iconId, TextureLanguage.EN, true)
    if texture then
        local x, y = GUI.GetCursorScreenPos()
        GUI.DrawImage(texture, x, y, x + size, y + size)
        GUI.Dummy(size, size)
    end
end]],
    },
})
end
