-- Game icons are cached by the native GUI texture manager. This view keeps only
-- stable handles; the native Image calls resolve textures after device resets.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GUIApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "GUI", icon = Icons.Eye,
    source = "FFXIVMinion.GUI.d.lua / GUI",
    summary = "Load and preview game icons from IDs and sheet rows. Drag a sample onto Custom to try drag and drop.",
    members = {
        {
            id = "GUI.InputTextMultiline", name = "InputTextMultiline", kind = "function",
            signature = "GUI.InputTextMultiline(label: string, text: string, sizeX: number, sizeY: number, flags: integer): string, boolean",
            summary = "Edit multiline UTF-8 text. WordWrap reflows at the field width without adding newlines.",
            parameters = {
                row("label", "string", "Widget label and ID."),
                row("text", "string", "Current text."),
                row("sizeX", "number", "Width; -1 uses the remaining space."),
                row("sizeY", "number", "Height in pixels."),
                row("flags", "integer", "ImGuiInputTextFlags. WordWrap supports ReadOnly, but not Password."),
            },
            returns = { row("text", "string", "Resulting text; soft breaks are not saved."), row("changed", "boolean", "True when edited.") },
        },
        {
            id = "GUI.GetIconTexture", name = "GetIconTexture", kind = "function",
            signature = "GUI.GetIconTexture(iconId: integer, forceRefresh?: boolean): Api.GUI.IconTexture?",
            summary = "Get a reusable game icon handle.",
            parameters = {
                row("iconId", "integer", "Game icon ID."),
                row("forceRefresh", "boolean?", "Reload the icon; defaults to false."),
            },
            returns = { row("texture", "Api.GUI.IconTexture?", "Icon handle or nil. A new icon may draw nothing for a few frames while many icons load.") },
            action = "getIcon",
        },
        {
            id = "GUI.GetIconTextureEx", name = "GetIconTextureEx", kind = "function",
            signature = "GUI.GetIconTextureEx(iconId: integer, language: integer, highResolution?: boolean, forceRefresh?: boolean): Api.GUI.IconTexture?",
            summary = "Get an icon with a TextureLanguage and resolution.",
            parameters = {
                row("iconId", "integer", "Game icon ID."),
                row("language", "integer", "TextureLanguage value."),
                row("highResolution", "boolean?", "Use high resolution; defaults to true."),
                row("forceRefresh", "boolean?", "Reload the icon; defaults to false."),
            },
            returns = { row("texture", "Api.GUI.IconTexture?", "Icon handle or nil.") },
            action = "getIconEx",
        },
        {
            id = "GUI.Image", name = "Image", kind = "function",
            signature = "GUI.Image(textureHandle: Api.GUI.IconTexture, width?: number, height?: number)",
            summary = "Draw a game icon. The preview above uses this call.",
            parameters = {
                row("textureHandle", "Api.GUI.IconTexture", "Handle from GetIconTexture or GetIconTextureEx."),
                row("width", "number?", "Draw width; defaults to icon width."),
                row("height", "number?", "Draw height; defaults to icon height."),
            },
        },
        {
            id = "GUI.ImageButton", name = "ImageButton", kind = "function",
            signature = "GUI.ImageButton(id: string, textureHandle: Api.GUI.IconTexture, width?: number, height?: number): boolean",
            summary = "Draw a clickable icon. Click a sample above to select its ID.",
            parameters = {
                row("id", "string", "Widget ID."),
                row("textureHandle", "Api.GUI.IconTexture", "Game icon handle."),
                row("width", "number?", "Button width; defaults to icon width."),
                row("height", "number?", "Button height; defaults to icon height."),
            },
            returns = { row("pressed", "boolean", "True when clicked.") },
        },
        {
            id = "GUI.BeginDragDropSource", name = "BeginDragDropSource", kind = "function",
            signature = "GUI.BeginDragDropSource(flags?: integer): boolean",
            summary = "Start dragging the previous item. Draw the drag preview until EndDragDropSource. The samples above use it.",
            parameters = { row("flags", "integer?", "ImGuiDragDropFlags; defaults to None.") },
            returns = { row("dragging", "boolean", "True while the item is dragged. Call EndDragDropSource only then.") },
        },
        {
            id = "GUI.SetDragDropPayload", name = "SetDragDropPayload", kind = "function",
            signature = "GUI.SetDragDropPayload(type: string, value: string|number|boolean, condition?: integer): boolean",
            summary = "Set the dragged value inside a source. Raises outside a source.",
            parameters = {
                row("type", "string", "1 to 32 bytes; must not start with '_'."),
                row("value", "string|number|boolean", "Copied; strings up to 4096 bytes."),
                row("condition", "integer?", "ImGuiCond.Always (default) or ImGuiCond.Once."),
            },
            returns = { row("accepted", "boolean", "True when a target accepted it this or last frame.") },
        },
        {
            id = "GUI.EndDragDropSource", name = "EndDragDropSource", kind = "function",
            signature = "GUI.EndDragDropSource()",
            summary = "End a source. Raises when no source is open.",
        },
        {
            id = "GUI.BeginDragDropTarget", name = "BeginDragDropTarget", kind = "function",
            signature = "GUI.BeginDragDropTarget(): boolean",
            summary = "Make the previous item a drop target. The Custom preview above uses it.",
            returns = { row("hovered", "boolean", "True while a drag is over the item. Call EndDragDropTarget only then.") },
        },
        {
            id = "GUI.AcceptDragDropPayload", name = "AcceptDragDropPayload", kind = "function",
            signature = "GUI.AcceptDragDropPayload(type: string, flags?: integer): string|number|boolean|nil, boolean?, boolean?",
            summary = "Get the dropped value inside a target. Raises outside a target.",
            parameters = {
                row("type", "string", "Type to accept."),
                row("flags", "integer?", "ImGuiDragDropFlags; AcceptBeforeDelivery also returns while hovering."),
            },
            returns = {
                row("value", "string|number|boolean|nil", "Nil until the mouse is released over the target."),
                row("delivered", "boolean?", "True on the release frame."),
                row("preview", "boolean?", "True while hovering with the value."),
            },
        },
        {
            id = "GUI.EndDragDropTarget", name = "EndDragDropTarget", kind = "function",
            signature = "GUI.EndDragDropTarget()",
            summary = "End a target. Raises when no target is open.",
        },
        {
            id = "GUI.GetDragDropPayload", name = "GetDragDropPayload", kind = "function",
            signature = "GUI.GetDragDropPayload(): string?, string|number|boolean|nil",
            summary = "What is being dragged now, for example to highlight drop zones.",
            returns = {
                row("type", "string?", "Nil while nothing is dragged."),
                row("value", "string|number|boolean|nil", "The dragged value."),
            },
        },
        {
            id = "GUI.GetDisplaySize", name = "GetDisplaySize", kind = "function",
            signature = "GUI.GetDisplaySize(): number, number",
            summary = "The game screen's size, for example to keep a window placed at the mouse on screen.",
            returns = {
                row("width", "number", "Pixels."),
                row("height", "number", "Pixels."),
            },
        },
        {
            id = "GUI.CalcTextSize", name = "CalcTextSize", kind = "function",
            signature = "GUI.CalcTextSize(text: string, hideAfterDoubleHash?: boolean, wrapWidth?: number): number, number",
            summary = "Size of text in the current font.",
            parameters = {
                row("text", "string", "Text to measure; use string.sub for part of it."),
                row("hideAfterDoubleHash", "boolean?", "Ignore everything after \"##\"; defaults to false."),
                row("wrapWidth", "number?", "Wrap width in pixels; defaults to no wrap."),
            },
            returns = { row("width", "number", "Pixels."), row("height", "number", "Pixels.") },
        },
        {
            id = "GUI.LogToFile", name = "LogToFile", kind = "function",
            signature = "GUI.LogToFile(autoOpenDepth: integer, fileName: string)",
            summary = "Copy the text of the following widgets into a file of the launcher's Logs folder until GUI.LogFinish.",
            parameters = {
                row("autoOpenDepth", "integer", "Tree depth to open while logging; -1 keeps the current state."),
                row("fileName", "string", "Path relative to the Logs folder in the launcher folder; missing folders are created."),
            },
            failure = "Raises without a file name, for an absolute path or for one that leaves the Logs folder.",
        },
        {
            id = "GUI.DrawRectFilled", name = "DrawRectFilled", kind = "function",
            signature = "GUI.DrawRectFilled(x1: number, y1: number, x2: number, y2: number, color: integer, rounding?: number)",
            summary = "Filled, optionally rounded rectangle in the current window. The draw sample above uses every Draw call.",
            parameters = { row("x1", "number", "Left, screen pixels."), row("y1", "number", "Top."), row("x2", "number", "Right."), row("y2", "number", "Bottom."), row("color", "integer", "0xAARRGGBB, like Overlay.Color."), row("rounding", "number?", "Corner radius, 0 to 256.") },
            failure = "Raises outside GUI.Begin/GUI.End and for a bad color or size.",
        },
        {
            id = "GUI.DrawRect", name = "DrawRect", kind = "function",
            signature = "GUI.DrawRect(x1: number, y1: number, x2: number, y2: number, color: integer, rounding?: number, thickness?: number)",
            summary = "Rectangle outline in the current window.",
            parameters = { row("x1", "number", "Left, screen pixels."), row("y1", "number", "Top."), row("x2", "number", "Right."), row("y2", "number", "Bottom."), row("color", "integer", "0xAARRGGBB, like Overlay.Color."), row("rounding", "number?", "Corner radius; default 0."), row("thickness", "number?", "Line width in pixels; default 1.") },
        },
        {
            id = "GUI.DrawCircleFilled", name = "DrawCircleFilled", kind = "function",
            signature = "GUI.DrawCircleFilled(x: number, y: number, radius: number, color: integer)",
            summary = "Filled circle, for status dots and switch knobs.",
            parameters = { row("x", "number", "Center X, screen pixels."), row("y", "number", "Center Y."), row("radius", "number", "Pixels."), row("color", "integer", "0xAARRGGBB, like Overlay.Color.") },
        },
        {
            id = "GUI.DrawCircle", name = "DrawCircle", kind = "function",
            signature = "GUI.DrawCircle(x: number, y: number, radius: number, color: integer, thickness?: number)",
            summary = "Circle outline.",
            parameters = { row("x", "number", "Center X, screen pixels."), row("y", "number", "Center Y."), row("radius", "number", "Pixels."), row("color", "integer", "0xAARRGGBB, like Overlay.Color."), row("thickness", "number?", "Line width in pixels; default 1.") },
        },
        {
            id = "GUI.DrawLine", name = "DrawLine", kind = "function",
            signature = "GUI.DrawLine(x1: number, y1: number, x2: number, y2: number, color: integer, thickness?: number)",
            summary = "Straight line, for separators and timeline axes.",
            parameters = { row("x1", "number", "Start X, screen pixels."), row("y1", "number", "Start Y."), row("x2", "number", "End X."), row("y2", "number", "End Y."), row("color", "integer", "0xAARRGGBB, like Overlay.Color."), row("thickness", "number?", "Line width in pixels; default 1.") },
        },
        {
            id = "GUI.DrawText", name = "DrawText", kind = "function",
            signature = "GUI.DrawText(x: number, y: number, color: integer, text: string)",
            summary = "Text at a position in the current font; at most 1024 bytes.",
            parameters = { row("x", "number", "Left, screen pixels."), row("y", "number", "Top."), row("color", "integer", "0xAARRGGBB, like Overlay.Color."), row("text", "string", "At most 1024 bytes.") },
        },
        {
            id = "GUI.DrawImage", name = "DrawImage", kind = "function",
            signature = "GUI.DrawImage(textureHandle: lightuserdata, x1: number, y1: number, x2: number, y2: number, rounding?: number)",
            summary = "A game icon stretched into a rectangle with rounded corners.",
            parameters = { row("textureHandle", "lightuserdata", "From GUI.GetIconTexture."), row("x1", "number", "Left, screen pixels."), row("y1", "number", "Top."), row("x2", "number", "Right."), row("y2", "number", "Bottom."), row("rounding", "number?", "Corner radius; default 0.") },
        },
    },
}
-- Lua for the calls the Explorer does not run.
local examples = {
    ["GUI.InputTextMultiline"] = [[
local note = "" -- at file level, kept between frames
-- in OnRender, inside a window:
local text, changed = GUI.InputTextMultiline("##note",
    note, -1, 80, ImGuiInputTextFlags.WordWrap)
if changed then
    note = text
end]],
    ["GUI.Image"] = [[
local icon = GUI.GetIconTexture(112)
if icon then
    GUI.Image(icon, 32, 32)
end]],
    ["GUI.ImageButton"] = [[
local icon = GUI.GetIconTexture(112)
if icon and GUI.ImageButton("##pick", icon, 40, 40) then
    log("Picked icon 112")
end]],
    ["GUI.BeginDragDropSource"] = [[
local icon = GUI.GetIconTexture(112)
if icon then
    GUI.ImageButton("##drag", icon, 40, 40)
    if GUI.BeginDragDropSource() then
        GUI.SetDragDropPayload("my.icon", 112)
        GUI.Image(icon, 32, 32)
        GUI.EndDragDropSource()
    end
end]],
    ["GUI.BeginDragDropTarget"] = [[
local icon = GUI.GetIconTexture(112)
if icon then
    GUI.Image(icon, 56, 56)
    if GUI.BeginDragDropTarget() then
        local value = GUI.AcceptDragDropPayload("my.icon")
        if value then
            log("Dropped icon " .. value)
        end
        GUI.EndDragDropTarget()
    end
end]],
    ["GUI.GetDragDropPayload"] = [[
local kind, value = GUI.GetDragDropPayload()
if kind == "my.icon" then
    -- highlight the drop zones
end]],
    ["GUI.GetDisplaySize"] = [[
local width, height = GUI.GetDisplaySize()]],
    ["GUI.CalcTextSize"] = [[
local width, height = GUI.CalcTextSize("Name")]],
    ["GUI.LogToFile"] = [[
GUI.LogToFile(-1, "window.txt") -- Logs/window.txt
GUI.Text("Copied into the file")
GUI.LogFinish()]],
    ["GUI.DrawRectFilled"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(120, 24)
GUI.DrawRectFilled(x, y, x + 120, y + 24,
    0xFF26262B, 8)]],
    ["GUI.DrawRect"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(120, 24)
GUI.DrawRect(x, y, x + 120, y + 24,
    0x80FFFFFF, 8, 1)]],
    ["GUI.DrawCircleFilled"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(16, 16)
GUI.DrawCircleFilled(x + 8, y + 8, 4, 0xFF58D068)]],
    ["GUI.DrawCircle"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(24, 24)
GUI.DrawCircle(x + 12, y + 12, 10, 0xFF4F9EEA, 2)]],
    ["GUI.DrawLine"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(120, 8)
GUI.DrawLine(x, y + 4, x + 120, y + 4,
    0xFFBBBBBB, 2)]],
    ["GUI.DrawText"] = [[
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(120, GUI.GetTextLineHeight())
GUI.DrawText(x, y, 0xFFFFFFFF, "Ready")]],
    ["GUI.DrawImage"] = [[
local icon = GUI.GetIconTexture(112)
local x, y = GUI.GetCursorScreenPos()
GUI.Dummy(48, 48)
if icon then
    GUI.DrawImage(icon, x, y, x + 48, y + 48, 6)
end]],
}
examples["GUI.SetDragDropPayload"] = examples["GUI.BeginDragDropSource"]
examples["GUI.EndDragDropSource"] = examples["GUI.BeginDragDropSource"]
examples["GUI.AcceptDragDropPayload"] = examples["GUI.BeginDragDropTarget"]
examples["GUI.EndDragDropTarget"] = examples["GUI.BeginDragDropTarget"]
for _, member in ipairs(group.members) do
    member.example = examples[member.id]
end
ApiExplorerRegistry.Register(group)

local sampleSpecs = {
    { source = "Direct", rowId = 112, iconId = 112 },
    { source = "Action", rowId = 7, sheet = "Action" },
    { source = "Item", rowId = 2, sheet = "Item" },
    { source = "Status", rowId = 360, sheet = "Status" },
    { source = "Mount", rowId = 1, sheet = "Mount" },
    { source = "Weather", rowId = 1, sheet = "Weather" },
    { source = "ContentType", label = "Content", rowId = 1, sheet = "ContentType" },
}
local languageNames = { "None", "HQ", "JA", "EN", "DE", "FR", "CHS", "CHT", "KO", "TC" }
local languageValues = {}
for index, name in ipairs(languageNames) do
    languageValues[index] = TextureLanguage[name]
end
-- Drag and drop payload type for the sample icons.
local iconPayloadType = "api.gui.icon"

function GUIApiExplorer.Create(app, state)
    state.iconId = 112
    state.language = TextureLanguage.None
    state.highResolution = true
    state.size = 56
    state.texture = nil
    state.textureDirty = true
    state.iconStatus = ""
    state.previewTooltip = "Icon 112"
    state.samplesReady = false
    state.samples = {}
    for index, spec in ipairs(sampleSpecs) do
        state.samples[index] = {
            source = spec.label or spec.source, iconId = spec.iconId or 0,
            displayId = spec.iconId and tostring(spec.iconId) or "—",
            tooltip = spec.source .. " row " .. tostring(spec.rowId),
            buttonId = "##api.gui.sample." .. tostring(index),
        }
    end
end

function GUIApiExplorer.Apply(app, state, pending)
    if pending.iconId ~= nil then
        state.iconId = math.max(0, math.min(4294967295, pending.iconId))
        state.previewTooltip = "Icon " .. tostring(state.iconId)
    end
    if pending.language ~= nil then state.language = pending.language end
    if pending.highResolution ~= nil then state.highResolution = pending.highResolution end
    if pending.size ~= nil then state.size = math.max(24, math.min(96, pending.size)) end
    if pending.iconId ~= nil or pending.language ~= nil or pending.highResolution ~= nil then
        state.texture = nil
        state.textureDirty = true
    end
end

local function loadIcon(app, iconId, language, highResolution, forceRefresh)
    if iconId < 1 then return nil end
    local ok, texture = app:CheckedCall("GUI", "GUI.GetIconTextureEx",
        GUI.GetIconTextureEx, iconId, language, highResolution, forceRefresh)
    return ok and texture or nil
end

local function prepareSamples(app, state)
    if not GameData then return end
    local ready, initialized = app:CheckedCall("GameData", "GameData.IsInitialized",
        GameData.IsInitialized)
    if not ready or not initialized then return end
    state.samplesReady = true
    for index, spec in ipairs(sampleSpecs) do
        local sample = state.samples[index]
        local iconId, name = spec.iconId, ""
        if not iconId then
            local ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow",
                GameData.GetCachedRow, spec.sheet, spec.rowId)
            if ok and data then
                iconId = tonumber(data.Icon)
                name = data.Name or data.Singular or ""
            end
        end
        sample.iconId = iconId or 0
        sample.displayId = sample.iconId > 0 and tostring(sample.iconId) or "—"
        sample.tooltip = spec.source .. " " .. tostring(spec.rowId) ..
            (name ~= "" and " - " .. tostring(name) or "") .. " | icon " .. sample.displayId
        sample.texture = loadIcon(app, sample.iconId, TextureLanguage.None, true, false)
    end
end

function GUIApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "GUI" then return end
    if not state.samplesReady then prepareSamples(app, state) end
    if not state.textureDirty then return end
    state.textureDirty = false
    state.texture = loadIcon(app, state.iconId, state.language, state.highResolution, false)
    state.iconStatus = "Icon " .. tostring(state.iconId) .. (state.texture and " loaded." or " is unavailable.")
end

function GUIApiExplorer.Execute(app, state, action)
    if action == "getIcon" then
        local ok, texture = app:CheckedCall("GUI", "GUI.GetIconTexture",
            GUI.GetIconTexture, state.iconId, false)
        state.texture = ok and texture or nil
        state.lastResult = ok and app:ReturnsResult("GUI", action, texture) or App.FormatResult(texture)
    elseif action == "getIconEx" then
        local ok, texture = app:CheckedCall("GUI", "GUI.GetIconTextureEx",
            GUI.GetIconTextureEx, state.iconId, state.language, state.highResolution, false)
        state.texture = ok and texture or nil
        state.lastResult = ok and app:ReturnsResult("GUI", action, texture) or App.FormatResult(texture)
    elseif action == "reload" then
        state.samplesReady = false
        state.texture = loadIcon(app, state.iconId, state.language, state.highResolution, true)
    end
    state.textureDirty = false
    state.iconStatus = "Icon " .. tostring(state.iconId) .. (state.texture and " loaded." or " is unavailable.")
end

local function drawSample(app, state, index, size)
    local sample = state.samples[index]
    local selected = state.iconId == sample.iconId and sample.iconId > 0
    if sample.texture then
        if GUI.ImageButton(sample.buttonId, sample.texture, size, size) then
            app:SetState("GUI", "iconId", sample.iconId)
        end
        if GUI.BeginDragDropSource() then
            GUI.SetDragDropPayload(iconPayloadType, sample.iconId)
            GUI.Image(sample.texture, 32, 32)
            GUI.EndDragDropSource()
        end
    else
        GUI.Dummy(size, size)
    end
    if GUI.IsItemHovered() then GUI.SetTooltip(sample.tooltip) end
    if selected then
        local color = Theme.colors.accent
        GUI.TextColored(color[1], color[2], color[3], color[4], sample.source)
    else
        GUI.TextDisabled(sample.source)
    end
end

-- One row that uses every window draw call: a rounded card, an outline, a
-- status dot, a ring, a line, text and the selected icon with rounded corners.
local function drawPrimitivesSample(state)
    local height = GUI.GetFrameHeight() * 2
    local width = GUI.GetContentRegionAvail()
    local x, y = GUI.GetCursorScreenPos()
    GUI.Dummy(width, height)
    GUI.DrawRectFilled(x, y, x + width, y + height, 0xFF26262B, 8)
    GUI.DrawRect(x, y, x + width, y + height, 0x80FFFFFF, 8, 1)
    local center = y + height * 0.5
    GUI.DrawCircleFilled(x + height * 0.5, center, height * 0.15, 0xFF58D068)
    GUI.DrawCircle(x + height * 1.2, center, height * 0.25, 0xFF4F9EEA, 2)
    GUI.DrawLine(x + height * 1.7, center, x + height * 2.7, center, 0xFFBBBBBB, 2)
    GUI.DrawText(x + height * 3.0, center - GUI.GetTextLineHeight() * 0.5, 0xFFFFFFFF, "GUI.Draw* sample")
    if state.texture then
        local size = height - 8
        GUI.DrawImage(state.texture, x + width - size - 4, y + 4, x + width - 4, y + 4 + size, 6)
    end
end

-- The icon preview, the sample icons and the draw sample: a real ImGui tool,
-- so it stays drawn by the group. The preview is a drop target for the samples.
local function drawPreview(app, state)
    GUI.TableSetupColumn("Custom", ImGuiTableColumnFlags.WidthStretch, 1)
    for _, spec in ipairs(sampleSpecs) do
        GUI.TableSetupColumn(spec.source, ImGuiTableColumnFlags.WidthStretch, 1)
    end
    GUI.TableNextRow()
    GUI.TableNextColumn()
    local cellWidth = GUI.GetContentRegionAvail()
    local previewSize = math.min(state.size, math.max(24, cellWidth - 2))
    if state.texture then
        GUI.Image(state.texture, previewSize, previewSize)
    else
        GUI.Dummy(previewSize, previewSize)
    end
    if GUI.BeginDragDropTarget() then
        local droppedIconId = GUI.AcceptDragDropPayload(iconPayloadType)
        if droppedIconId then
            app:SetState("GUI", "iconId", droppedIconId)
        end
        GUI.EndDragDropTarget()
    end
    if GUI.IsItemHovered() then GUI.SetTooltip(state.previewTooltip) end
    GUI.TextDisabled("Custom")
    -- Sample buttons shrink with the column: at most 40 pixels.
    local sampleSize = math.max(16, math.min(40, cellWidth - 2 * Theme.metrics.spacing))
    for index = 1, #sampleSpecs do
        GUI.TableNextColumn()
        drawSample(app, state, index, sampleSize)
    end
end

function GUIApiExplorer.DrawTabPanel(app, state)
    local flags = bit.bor(ImGuiTableFlags.SizingStretchSame, ImGuiTableFlags.BordersInnerV)
    if GUI.BeginTable("##api.gui.samples", #sampleSpecs + 1, flags) then
        -- Close the table before passing a draw error on, so ImGui stays balanced.
        local ok, failure = pcall(drawPreview, app, state)
        GUI.EndTable()
        if not ok then
            error(failure, 0)
        end
    end
    drawPrimitivesSample(state)
    GUI.Separator()
end

-- The icon every row and the preview use.
group.subjects = {
    ["*"] = {
        { key = "iconId", label = "Icon", type = "int", tooltip = "Game icon ID; drag a sample onto Custom to set it" },
        { key = "language", label = "Language", type = "choice", options = languageNames, values = languageValues,
            tooltip = "TextureLanguage, for GetIconTextureEx and the preview" },
        { key = "highResolution", label = "High resolution", type = "bool" },
        { key = "size", label = "Preview size", type = "int", tooltip = "24 to 96 pixels" },
        { key = "reload", label = "Reload icons", type = "button", action = "reload",
            tooltip = "Reload the icon with forceRefresh and the sample rows" },
    },
}
group.subjectNote = "iconStatus"

group.create = GUIApiExplorer.Create
group.apply = GUIApiExplorer.Apply
group.refresh = GUIApiExplorer.Refresh
group.execute = GUIApiExplorer.Execute
group.drawTabPanel = GUIApiExplorer.DrawTabPanel
end
