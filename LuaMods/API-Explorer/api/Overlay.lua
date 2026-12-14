-- Overlay: addon-owned world shapes, projection helpers and the API-Lib drawing
-- helpers. Demos use timed shapes, so they stay visible between refreshes.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local shapeReturn = { row("added", "boolean", "False when the shape is invalid or the budget is full.") }
local styleRows = {
    row("color", "integer?", "0xAARRGGBB outline; default white."),
    row("fillColor", "integer?", "0xAARRGGBB fill; default none."),
    row("thickness", "number?", "Outline half-width in yalms, 0.005 to 1."),
    row("flags", "integer?", "Overlay.Flag values."),
}

local lineStyleRows = {
    row("color", "integer?", "0xAARRGGBB; default white."),
    row("thickness", "number?", "Half-width in yalms, 0.005 to 1."),
    row("flags", "integer?", "Overlay.Flag values."),
}
local pointRows = {
    row("x", "number", "World X."), row("y", "number", "World Y (height)."), row("z", "number", "World Z."),
}
local segmentRows = {
    row("x1", "number", "Start X."), row("y1", "number", "Start Y."), row("z1", "number", "Start Z."),
    row("x2", "number", "End X."), row("y2", "number", "End Y."), row("z2", "number", "End Z."),
}

-- Rows of a shape call: its position, its own rows, then the style rows.
local function rowsOf(...)
    local result = {}
    for _, list in ipairs({ ... }) do
        for _, value in ipairs(list) do result[#result + 1] = value end
    end
    return result
end
local function withStyle(rows)
    return rowsOf(pointRows, rows, styleRows)
end
local setShapeRows = {
    row("id", "string", "Scoped to the calling addon; the same ID replaces the shape."),
    row("shape", "Api.Overlay.Shape", "Shape table: kind, position or anchor, size, colors, followHeading."),
    row("duration", "number", "Seconds, up to 600."),
    row("delay", "number?", "Seconds before it appears."),
}
local entityRow = row("entity", "Api.Entity|integer", "Entity or game object ID to draw at.")

local group = {
    id = "Overlay", icon = Icons.Crosshairs or Icons.Eye or Icons.Info,
    source = "FFXIVMinion.d.lua / Overlay",
    summary = "World shapes drawn by the native renderer, and screen and world projection.",
    tabs = {
        { id = "draw", label = "Draw" },
        { id = "timed", label = "Timed" },
        { id = "projection", label = "Projection" },
        { id = "helpers", label = "Helpers" },
    },
    members = {
        {
            tab = "draw", id = "Overlay.Line", name = "Line", kind = "function",
            signature = "Overlay.Line(x1, y1, z1, x2, y2, z2, color?, thickness?, flags?): boolean",
            summary = "A line for this update.", parameters = rowsOf(segmentRows, lineStyleRows), returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Arrow", name = "Arrow", kind = "function",
            signature = "Overlay.Arrow(x1, y1, z1, x2, y2, z2, color?, thickness?, flags?): boolean",
            summary = "An arrow for this update, pointing at the end.", parameters = rowsOf(segmentRows, lineStyleRows), returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Circle", name = "Circle", kind = "function",
            signature = "Overlay.Circle(x, y, z, radius, color?, fillColor?, thickness?, flags?): boolean",
            summary = "A circle for this update.",
            parameters = withStyle({ row("radius", "number", "Yalms, up to 300.") }), returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Donut", name = "Donut", kind = "function",
            signature = "Overlay.Donut(x, y, z, innerRadius, radius, color?, fillColor?, thickness?, flags?): boolean",
            summary = "A ring for this update.",
            parameters = withStyle({ row("innerRadius", "number", "Yalms; the hole."), row("radius", "number", "Yalms; the outer edge.") }),
            returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Cone", name = "Cone", kind = "function",
            signature = "Overlay.Cone(x, y, z, heading, halfAngle, radius, color?, fillColor?, thickness?, flags?): boolean",
            summary = "A cone for this update.",
            parameters = withStyle({ row("heading", "number", "Direction in radians, like an entity's Rotation."),
                row("halfAngle", "number", "Half the opening in radians."), row("radius", "number", "Length in yalms.") }),
            returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Rect", name = "Rect", kind = "function",
            signature = "Overlay.Rect(x, y, z, heading, length, halfWidth, color?, fillColor?, thickness?, flags?): boolean",
            summary = "A rectangle that starts at the point and extends along heading.",
            parameters = withStyle({ row("heading", "number", "Direction in radians."), row("length", "number", "Yalms."),
                row("halfWidth", "number", "Half the width in yalms.") }),
            returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Text", name = "Text", kind = "function",
            signature = "Overlay.Text(x, y, z, text, color?): boolean",
            summary = "Text centered on a world position for this update.",
            parameters = rowsOf(pointRows, { row("text", "string", "Text to show."), row("color", "integer?", "0xAARRGGBB; default white.") }),
            returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Label", name = "Label", kind = "function",
            signature = "Overlay.Label(x, y, z, text, color?, level?): boolean",
            summary = "A label on a plate for this update, readable in a busy scene.",
            parameters = rowsOf(pointRows, { row("text", "string", "Text to show."),
                row("color", "integer?", "0xAARRGGBB accent; its alpha fades the whole label. Default white."),
                row("level", "integer?", "Overlay.LabelLevel value; default Note.") }),
            returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Draw", name = "Draw", kind = "function",
            signature = "Overlay.Draw(shape: Api.Overlay.Shape): boolean",
            summary = "One shape table for this update, with anchors and offsets.",
            parameters = { row("shape", "Api.Overlay.Shape", "Shape table: kind, position or anchor, size, colors, followHeading.") },
            failure = "Unknown fields and wrong types raise.", returns = shapeReturn,
        },
        {
            tab = "draw", id = "Overlay.Kind", name = "Kind", kind = "read-only table", staticData = true,
            signature = "Overlay.Kind: Api.Overlay.Kind", summary = "Line 1, Arrow 2, Circle 3, Donut 4, Cone 5, Rect 6, Text 7.",
        },
        {
            tab = "draw", id = "Overlay.LabelLevel", name = "LabelLevel", kind = "read-only table", staticData = true,
            signature = "Overlay.LabelLevel: Api.Overlay.LabelLevel",
            summary = "Note 1, Alert 2, Now 3. Alert and Now stay at the screen edge with an arrow while off screen.",
        },
        {
            tab = "draw", id = "Overlay.Flag", name = "Flag", kind = "read-only table", staticData = true,
            signature = "Overlay.Flag: Api.Overlay.Flag", summary = "ThroughGeometry 1, Terrain 2 (timed shapes), FollowHeading 4.",
        },
        {
            tab = "draw", id = "Overlay.Limits", name = "Limits", kind = "read-only table", liveKey = "overlay.limits",
            signature = "Overlay.Limits", summary = "Per-addon shape budgets.",
        },
        {
            tab = "timed", id = "Overlay.SetShape", name = "SetShape", kind = "function", action = "demoCircle", command = true,
            signature = "Overlay.SetShape(id: string, shape: Api.Overlay.Shape, duration: number, delay?: number): boolean",
            summary = "Draws a timed shape in the world.",
            parameters = setShapeRows,
            returns = { row("added", "boolean", "False for an invalid shape or a full budget.") },
            sideEffect = "Draws a 3 yalm circle on you for 8 seconds.",
        },
        {
            tab = "timed", id = "Overlay.SetShape.cone", name = "SetShape (cone)", kind = "function", action = "demoCone", command = true,
            signature = "Overlay.SetShape('explorer.cone', { kind = Overlay.Kind.Cone, anchor = player, followHeading = true, ... }, 8)",
            summary = "A cone that turns with its anchor.", parameters = setShapeRows, returns = shapeReturn,
            sideEffect = "Draws a 10 yalm cone in front of you for 8 seconds.",
        },
        {
            tab = "timed", id = "Overlay.SetShape.text", name = "SetShape (text)", kind = "function", action = "demoText", command = true,
            signature = "Overlay.SetShape('explorer.text', { kind = Overlay.Kind.Text, anchor = target, ... }, 8)",
            summary = "A text label above an entity.", parameters = setShapeRows, returns = shapeReturn,
            sideEffect = "Draws a label above your target (or you) for 8 seconds.",
        },
        {
            tab = "timed", id = "Overlay.SetShape.label", name = "SetShape (label)", kind = "function", action = "demoLabels", command = true,
            signature = "Overlay.SetShape('explorer.label', { kind = Overlay.Kind.Text, level = Overlay.LabelLevel.Alert, anchor = target, ... }, 8)",
            summary = "A label above an entity, in any Overlay.LabelLevel.", parameters = setShapeRows, returns = shapeReturn,
            sideEffect = "Draws one label of each level above your target (or you) for 8 seconds.",
        },
        {
            tab = "timed", id = "Overlay.RemoveShape", name = "RemoveShape", kind = "function", action = "removeShape", command = true,
            signature = "Overlay.RemoveShape(id: string): boolean", summary = "Removes one timed shape of this addon.",
            parameters = { row("id", "string", "The ID given to SetShape.") }, returns = { row("removed", "boolean", "False for an unknown ID.") },
        },
        {
            tab = "timed", id = "Overlay.ClearShapes", name = "ClearShapes", kind = "function", action = "clear", command = true,
            signature = "Overlay.ClearShapes()", summary = "Removes every timed shape of this addon.",
        },
        {
            tab = "timed", id = "Overlay.GetShapeCounts", name = "GetShapeCounts", kind = "function", liveKey = "overlay.counts",
            signature = "Overlay.GetShapeCounts(): integer, integer", summary = "Shapes this addon draws, against Overlay.Limits.",
            returns = { row("frameShapes", "integer", "Shapes submitted this update."), row("timedShapes", "integer", "Timed shapes.") },
        },
        {
            tab = "projection", id = "Overlay.WorldToScreen", name = "WorldToScreen", kind = "function", liveKey = "overlay.worldToScreen",
            signature = "Overlay.WorldToScreen(x, y, z): number?, number?, boolean?",
            summary = "Where a world position is on the screen. Shown: your position.",
            parameters = pointRows,
            returns = { row("screenX", "number?", "Client-area pixels; nil without a camera."), row("screenY", "number?", "Client-area pixels."),
                row("visible", "boolean?", "False when the point is off screen or behind the camera.") },
        },
        {
            tab = "projection", id = "Overlay.GetMouseScreenPosition", name = "GetMouseScreenPosition", kind = "function",
            liveKey = "overlay.mouseScreen", signature = "Overlay.GetMouseScreenPosition(): number?, number?",
            summary = "Cursor position in client-area pixels.",
            returns = { row("screenX", "number?", "Pixels; nil without a window."), row("screenY", "number?", "Pixels.") },
        },
        {
            tab = "projection", id = "Overlay.GetMouseWorldPosition", name = "GetMouseWorldPosition", kind = "function",
            liveKey = "overlay.mouseWorld", signature = "Overlay.GetMouseWorldPosition(): number?, number?, number?",
            summary = "World position under the cursor.",
            returns = { row("x", "number?", "World X; nil when the cursor is over nothing."), row("y", "number?", "World Y."), row("z", "number?", "World Z.") },
        },
        {
            tab = "projection", id = "Overlay.ScreenToWorld", name = "ScreenToWorld", kind = "function", liveKey = "overlay.screenCenter",
            signature = "Overlay.ScreenToWorld(screenX, screenY): number?, number?, number?",
            summary = "The world position behind a screen pixel. Shown: the pixel under your character.",
            parameters = { row("screenX", "number", "Client-area pixels."), row("screenY", "number", "Client-area pixels.") },
            returns = { row("x", "number?", "World X; nil when nothing is hit."), row("y", "number?", "World Y."), row("z", "number?", "World Z.") },
        },
        {
            tab = "helpers", id = "Overlay.Color", name = "Color", kind = "function", action = "color",
            signature = "Overlay.Color(red, green, blue, alpha?): integer", summary = "Packs 0-255 channels into a 0xAARRGGBB color.",
            parameters = { row("red", "number", "0 to 255."), row("green", "number", "0 to 255."), row("blue", "number", "0 to 255."),
                row("alpha", "number?", "0 to 255; default 255.") },
            returns = { row("color", "integer", "0xAARRGGBB.") },
        },
        {
            tab = "helpers", id = "Overlay.WithAlpha", name = "WithAlpha", kind = "function",
            example = "local color = Overlay.Color(80, 200, 255)\nlocal faded = Overlay.WithAlpha(color, 80)",
            signature = "Overlay.WithAlpha(color, alpha): integer", summary = "The same color with another alpha.",
            parameters = { row("color", "integer", "0xAARRGGBB."), row("alpha", "number", "0 to 255.") },
            returns = { row("color", "integer", "0xAARRGGBB.") },
        },
        {
            tab = "helpers", id = "Overlay.DrawArea", name = "DrawArea", kind = "function",
            signature = "Overlay.DrawArea(area, color, fillColor?, thickness?, flags?): boolean",
            summary = "Draws an area for this update, in any of its shapes.",
            parameters = { row("area", "Api.SpellGeometry.AreaInput|DangerArea", "An area table such as { Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = 5 }, or a danger area."),
                row("color", "integer", "0xAARRGGBB outline."), row("fillColor", "integer?", "0xAARRGGBB fill; default none."),
                row("thickness", "number?", "Outline half-width in yalms."), row("flags", "integer?", "Overlay.Flag values.") },
            returns = { row("drawn", "boolean", "False for an unknown shape or a full budget.") },
        },
        {
            tab = "helpers", id = "Overlay.DrawCircleOn", name = "DrawCircleOn", kind = "function",
            signature = "Overlay.DrawCircleOn(entity, radius, color, fillColor?, addHitbox?): boolean",
            summary = "A circle under an entity for this update.",
            parameters = { entityRow, row("radius", "number", "Yalms."), row("color", "integer", "0xAARRGGBB outline."),
                row("fillColor", "integer?", "0xAARRGGBB fill."), row("addHitbox", "boolean?", "Add the entity's hitbox radius.") },
            returns = { row("drawn", "boolean", "False without a position or with a full budget.") },
        },
        {
            tab = "helpers", id = "Overlay.DrawLineBetween", name = "DrawLineBetween", kind = "function",
            signature = "Overlay.DrawLineBetween(first, second, color, thickness?, flags?): boolean",
            summary = "A line between two entities for this update, such as a tether.",
            parameters = { row("first", "Api.Entity|integer", "Start: entity or game object ID."), row("second", "Api.Entity|integer", "End: entity or game object ID."), row("color", "integer", "0xAARRGGBB."),
                row("thickness", "number?", "Half-width in yalms."), row("flags", "integer?", "Overlay.Flag values.") },
            returns = { row("drawn", "boolean", "False without positions or with a full budget.") },
        },
        {
            tab = "helpers", id = "Overlay.DrawTextOn", name = "DrawTextOn", kind = "function",
            signature = "Overlay.DrawTextOn(entity, text, color?, height?): boolean",
            summary = "Text above an entity for this update.",
            parameters = { entityRow, row("text", "string", "Text to show."), row("color", "integer?", "0xAARRGGBB; default white."),
                row("height", "number?", "Yalms above its position; default its height plus 0.5.") },
            returns = { row("drawn", "boolean", "False without a position or with a full budget.") },
        },
        {
            tab = "helpers", id = "Overlay.DrawLabelOn", name = "DrawLabelOn", kind = "function",
            signature = "Overlay.DrawLabelOn(entity, text, color?, level?, height?): boolean",
            summary = "A label on a plate above an entity for this update.",
            parameters = { entityRow, row("text", "string", "Text to show."), row("color", "integer?", "0xAARRGGBB accent; default white."),
                row("level", "integer?", "Overlay.LabelLevel value; default Note."),
                row("height", "number?", "Yalms above its position; default its height plus 0.5.") },
            returns = { row("drawn", "boolean", "False without a position or with a full budget.") },
        },
    },
}

-- Frame calls draw for one update: the demo repeats the call on you every
-- update for 8 seconds. Each entry gets the player, its position and heading.
local function forward(x, y, z, heading, distance)
    return x + math.sin(heading) * distance, y, z + math.cos(heading) * distance
end
local frameDemos = {
    Line = { "A 6 yalm line ahead of you.", function(_, x, y, z, heading)
        local x2, y2, z2 = forward(x, y, z, heading, 6)
        return Overlay.Line(x, y, z, x2, y2, z2, Overlay.Color(80, 200, 255))
    end },
    Arrow = { "A 6 yalm arrow ahead of you.", function(_, x, y, z, heading)
        local x2, y2, z2 = forward(x, y, z, heading, 6)
        return Overlay.Arrow(x, y, z, x2, y2, z2, Overlay.Color(80, 200, 255))
    end },
    Circle = { "A 3 yalm circle on you.", function(_, x, y, z)
        return Overlay.Circle(x, y, z, 3, Overlay.Color(80, 200, 255), Overlay.Color(80, 200, 255, 40))
    end },
    Donut = { "A ring from 2 to 4 yalms around you.", function(_, x, y, z)
        return Overlay.Donut(x, y, z, 2, 4, Overlay.Color(80, 200, 255), Overlay.Color(80, 200, 255, 40))
    end },
    Cone = { "A 60 degree, 8 yalm cone ahead of you.", function(_, x, y, z, heading)
        return Overlay.Cone(x, y, z, heading, math.pi / 6, 8, Overlay.Color(255, 180, 60), Overlay.Color(255, 180, 60, 40))
    end },
    Rect = { "An 8 by 3 yalm rectangle ahead of you.", function(_, x, y, z, heading)
        return Overlay.Rect(x, y, z, heading, 8, 1.5, Overlay.Color(255, 180, 60), Overlay.Color(255, 180, 60, 40))
    end },
    Text = { "Text above you.", function(_, x, y, z)
        return Overlay.Text(x, y + 2.5, z, "Overlay.Text", Overlay.Color(255, 255, 255))
    end },
    Label = { "A label above you.", function(_, x, y, z)
        return Overlay.Label(x, y + 2.5, z, "Overlay.Label", Overlay.Color(80, 200, 255), Overlay.LabelLevel.Note)
    end },
    Draw = { "A 2 yalm circle anchored on you.", function(player)
        return Overlay.Draw({ kind = Overlay.Kind.Circle, anchor = player, radius = 2, color = Overlay.Color(80, 200, 255) })
    end },
    DrawArea = { "A 4 yalm circle area on you.", function(_, x, y, z)
        return Overlay.DrawArea({ Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = 4 },
            Overlay.Color(255, 80, 80), Overlay.Color(255, 80, 80, 40))
    end },
    DrawCircleOn = { "A 1 yalm circle around your hitbox.", function(player)
        return Overlay.DrawCircleOn(player, 1, Overlay.Color(80, 200, 255), nil, true)
    end },
    DrawLineBetween = { "A line from you to your target.", function(player)
        local target = Target.Get()
        if not target then
            return nil, "Needs a target."
        end
        return Overlay.DrawLineBetween(player, target, Overlay.Color(255, 180, 60))
    end },
    DrawTextOn = { "Text above you.", function(player)
        return Overlay.DrawTextOn(player, "DrawTextOn")
    end },
    DrawLabelOn = { "A label above you.", function(player)
        return Overlay.DrawLabelOn(player, "DrawLabelOn", Overlay.Color(80, 200, 255), Overlay.LabelLevel.Alert)
    end },
}

-- Lua for each frame call, run every update. Each starts from the player's
-- position or the current target, so it runs as written.
local atPlayer = "local player = Entities.GetPlayer()\nlocal x, y, z = player:GetPosition()\n"
local onTarget = "local target = Target.Get()\nif target then\n    "
local examples = {
    ["Overlay.Line"] = atPlayer .. "Overlay.Line(x, y, z, x, y, z + 5,\n    Overlay.Color(80, 200, 255))",
    ["Overlay.Arrow"] = atPlayer .. "Overlay.Arrow(x, y, z, x, y, z + 5,\n    Overlay.Color(80, 200, 255))",
    ["Overlay.Circle"] = atPlayer .. "Overlay.Circle(x, y, z, 3, Overlay.Color(80, 200, 255),\n    Overlay.Color(80, 200, 255, 40))",
    ["Overlay.Donut"] = atPlayer .. "Overlay.Donut(x, y, z, 2, 4,\n    Overlay.Color(80, 200, 255))",
    ["Overlay.Cone"] = atPlayer .. "Overlay.Cone(x, y, z, player.Rotation, math.pi / 6,\n    8, Overlay.Color(255, 180, 60))",
    ["Overlay.Rect"] = atPlayer .. "Overlay.Rect(x, y, z, player.Rotation, 8, 1.5,\n    Overlay.Color(255, 180, 60))",
    ["Overlay.Text"] = atPlayer .. "Overlay.Text(x, y + 2.5, z, \"Here\")",
    ["Overlay.Label"] = atPlayer .. "Overlay.Label(x, y + 2.5, z, \"Here\",\n    Overlay.Color(80, 200, 255),\n    Overlay.LabelLevel.Alert)",
    ["Overlay.Draw"] = "Overlay.Draw({\n    kind = Overlay.Kind.Circle,\n    anchor = Entities.GetPlayer(),\n    radius = 2,\n})",
    ["Overlay.DrawArea"] = atPlayer .. "Overlay.DrawArea({ Shape = SpellGeometry.Shape.Circle,\n    X = x, Y = y, Z = z, Radius = 4 },\n    Overlay.Color(255, 80, 80))",
    ["Overlay.DrawCircleOn"] = onTarget .. "Overlay.DrawCircleOn(target, 1,\n        Overlay.Color(80, 200, 255), nil, true)\nend",
    ["Overlay.DrawLineBetween"] = onTarget .. "Overlay.DrawLineBetween(Entities.GetPlayer(), target,\n        Overlay.Color(255, 180, 60))\nend",
    ["Overlay.DrawTextOn"] = onTarget .. "Overlay.DrawTextOn(target, \"Pull\")\nend",
    ["Overlay.DrawLabelOn"] = onTarget .. "Overlay.DrawLabelOn(target, \"Pull\",\n        Overlay.Color(80, 200, 255),\n        Overlay.LabelLevel.Alert)\nend",
}
for _, member in ipairs(group.members) do
    local name = member.id:match("^Overlay%.([%w]+)$")
    local demo = name and frameDemos[name]
    if demo and examples[member.id] then
        member.action = "frame." .. name
        member.command = true
        member.sideEffect = "Draws " .. demo[1]:sub(1, 1):lower() .. demo[1]:sub(2, -2) .. " every update for 8 seconds."
        member.example = "-- every update:\n" .. examples[member.id]
    end
end
ApiExplorerRegistry.Register(group)

local OverlayApiExplorer = {}

local function format3(x, y, z)
    if x == nil then return "nil" end
    return string.format("%.2f, %.2f, %.2f", x, y, z)
end

-- How long a frame demo keeps drawing.
local FRAME_DEMO_MS = 8000

function OverlayApiExplorer.Create(app, state)
    state.lastResult = ""
    state.shapeId = "explorer.circle"
    state.red, state.green, state.blue, state.alpha = 255, 128, 0, 255
    state.frameDemo = nil
    state.frameDemoUntil = 0
    local limits = Overlay.Limits
    app.live["overlay.limits"] = string.format("%d frame, %d timed, %d text bytes",
        limits.FrameShapesPerAddon, limits.TimedShapesPerAddon, limits.TextBytes)
end

local function clampChannel(value)
    return math.max(0, math.min(255, value))
end

function OverlayApiExplorer.Apply(app, state, pending)
    if pending.shapeId ~= nil then state.shapeId = pending.shapeId end
    for _, key in ipairs({ "red", "green", "blue", "alpha" }) do
        if pending[key] ~= nil then state[key] = clampChannel(pending[key]) end
    end
end

function OverlayApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Overlay" then return end
    local ok, frame, timed = app:CheckedCall("Overlay", "Overlay.GetShapeCounts", Overlay.GetShapeCounts)
    app.live["overlay.counts"] = ok and (tostring(frame) .. " frame, " .. tostring(timed) .. " timed") or App.FormatResult(frame)
    if app.selectedTabId ~= "projection" then return end
    local player = Entities.GetPlayer()
    local x, y, z
    if player then
        x, y, z = player:GetPosition()
    end
    if x then
        local projected, sx, sy, visible = app:CheckedCall("Overlay", "Overlay.WorldToScreen", Overlay.WorldToScreen, x, y, z)
        app.live["overlay.worldToScreen"] = projected and (sx and string.format("%.0f, %.0f, visible %s", sx, sy, App.Display(visible)) or "No camera") or App.FormatResult(sx)
        -- Round trip: the pixel under your character back into the world.
        if projected and sx then
            local hit, hx, hy, hz = app:CheckedCall("Overlay", "Overlay.ScreenToWorld", Overlay.ScreenToWorld, sx, sy)
            app.live["overlay.screenCenter"] = hit and ("Pixel under you: " .. format3(hx, hy, hz)) or App.FormatResult(hx)
        end
    else
        app.live["overlay.worldToScreen"] = "No player"
    end
    local mouseOk, mx, my = app:CheckedCall("Overlay", "Overlay.GetMouseScreenPosition", Overlay.GetMouseScreenPosition)
    app.live["overlay.mouseScreen"] = mouseOk and (mx and string.format("%.0f, %.0f", mx, my) or "nil") or App.FormatResult(mx)
    local worldOk, wx, wy, wz = app:CheckedCall("Overlay", "Overlay.GetMouseWorldPosition", Overlay.GetMouseWorldPosition)
    app.live["overlay.mouseWorld"] = worldOk and format3(wx, wy, wz) or App.FormatResult(wx)
end

-- Runs the open frame demo once on you; returns what the call returned.
local function drawFrameDemo(app, name)
    local player = Entities.GetPlayer()
    local x, y, z
    if player then
        x, y, z = player:GetPosition()
    end
    if not x then
        return false, nil, "No player."
    end
    local ok, drawn, failure = app:CheckedCall("Overlay", "Overlay." .. name, frameDemos[name][2], player, x, y, z, player.Rotation or 0)
    return ok, drawn, failure
end

-- Frame shapes last one update, so the open demo draws again every update.
function OverlayApiExplorer.Update(app, state)
    local name = state.frameDemo
    if not name then return end
    if MonotonicNow() > state.frameDemoUntil then
        state.frameDemo = nil
        return
    end
    local ok = drawFrameDemo(app, name)
    if not ok then
        state.frameDemo = nil
    end
end

function OverlayApiExplorer.Execute(app, state, action)
    local frameName = action:match("^frame%.(%w+)$")
    if frameName and frameDemos[frameName] then
        local ok, drawn, message = drawFrameDemo(app, frameName)
        if not ok then
            state.lastResult = App.FormatResult(drawn)
        elseif message then
            state.lastResult = message
        else
            state.frameDemo = frameName
            state.frameDemoUntil = MonotonicNow() + FRAME_DEMO_MS
            state.lastResult = app:ReturnsResult("Overlay", action, drawn)
        end
        return
    end

    local player = Entities.GetPlayer()
    local ok, result
    if action == "demoCircle" then
        if not player then state.lastResult = "No player." return end
        ok, result = app:CheckedCall("Overlay", "Overlay.SetShape", Overlay.SetShape, "explorer.circle", {
            kind = Overlay.Kind.Circle, anchor = player, radius = 3, color = Overlay.Color(80, 200, 255),
            fillColor = Overlay.Color(80, 200, 255, 50), terrain = true,
        }, 8)
    elseif action == "demoCone" then
        if not player then state.lastResult = "No player." return end
        ok, result = app:CheckedCall("Overlay", "Overlay.SetShape", Overlay.SetShape, "explorer.cone", {
            kind = Overlay.Kind.Cone, anchor = player, followHeading = true, radius = 10, halfAngle = math.pi / 6,
            color = Overlay.Color(255, 180, 60), fillColor = Overlay.Color(255, 180, 60, 40),
        }, 8)
    elseif action == "demoText" then
        local anchor = Target.Get() or player
        if not anchor then state.lastResult = "No player." return end
        ok, result = app:CheckedCall("Overlay", "Overlay.SetShape", Overlay.SetShape, "explorer.text", {
            kind = Overlay.Kind.Text, anchor = anchor, position = { x = 0, y = (anchor.Height or 2) + 0.8, z = 0 },
            text = "API-Explorer", color = Overlay.Color(255, 255, 255),
        }, 8)
    elseif action == "demoLabels" then
        local anchor = Target.Get() or player
        if not anchor then state.lastResult = "No player." return end
        local height = (anchor.Height or 2) + 0.8
        local color = Overlay.Color(80, 200, 255)
        local labels = App.TableResult({ "id", "level", "added" })
        for name, level in pairs(Overlay.LabelLevel) do
            local id = "explorer.label." .. name
            local added, value = app:CheckedCall("Overlay", "Overlay.SetShape", Overlay.SetShape, id, {
                kind = Overlay.Kind.Text, anchor = anchor, position = { x = 0, y = height, z = 0 }, text = name, color = color, level = level,
            }, 8)
            App.AddRow(labels, id, tostring(level) .. " (" .. name .. ")", added and value or App.FormatResult(value))
        end
        state.lastResult = labels
        return
    elseif action == "removeShape" then
        ok, result = app:CheckedCall("Overlay", "Overlay.RemoveShape", Overlay.RemoveShape, state.shapeId)
    elseif action == "clear" then
        ok, result = app:CheckedCall("Overlay", "Overlay.ClearShapes", Overlay.ClearShapes)
        state.lastResult = ok and "Removed every timed shape of this addon." or App.FormatResult(result)
        return
    elseif action == "color" then
        ok, result = app:CheckedCall("Overlay", "Overlay.Color", Overlay.Color, state.red, state.green, state.blue, state.alpha)
        if ok and type(result) == "number" then
            result = string.format("0x%08X", result)
        end
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Overlay", action, result) or App.FormatResult(result)
end

local function channel(key, label)
    return { key = key, label = label, type = "int", tooltip = "0 to 255" }
end
group.inputs = {
    removeShape = { { key = "shapeId", label = "id", type = "text", hint = "explorer.circle", tooltip = "An ID given to SetShape" } },
    color = { channel("red", "red"), channel("green", "green"), channel("blue", "blue"), channel("alpha", "alpha") },
}

group.create = OverlayApiExplorer.Create
group.apply = OverlayApiExplorer.Apply
group.refresh = OverlayApiExplorer.Refresh
group.update = OverlayApiExplorer.Update
group.execute = OverlayApiExplorer.Execute
end
