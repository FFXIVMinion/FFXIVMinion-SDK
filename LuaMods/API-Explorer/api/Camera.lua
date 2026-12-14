-- Gameplay camera reads and one-shot commands.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
CameraApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local modeNames = {
    { "FirstPerson", "First person." },
    { "ThirdPersonLegacy", "Legacy controls; the game keeps the camera behind the character." },
    { "ThirdPersonFixed", "Standard controls; the only mode where SetDirection works." },
    { "LockonFirstPerson", "First person locked on a target." },
    { "FirstPersonUnk", "Unnamed first-person mode." },
    { "LockonThirdPerson", "Third person locked on a target." },
    { "LockonUnk6", "Unnamed lock-on mode." },
}
local modeText = {}
local modeChildren = {}
for _, entry in ipairs(modeNames) do
    local name, summary = entry[1], entry[2]
    local value = Camera.ControlMode[name]
    assert(type(value) == "number", "Camera.ControlMode is missing " .. name)
    modeText[value] = tostring(value) .. " (" .. name .. ")"
    modeChildren[#modeChildren + 1] = {
        id = "Camera.ControlMode." .. name, name = name, kind = "integer constant",
        signature = "Camera.ControlMode." .. name .. ": integer", summary = summary,
        returns = { row("value", "integer", "The game's CameraControlMode value.") },
        displayValue = tostring(value),
    }
end

local commandResult = {
    row("submitted", "boolean", "Command sent to the game."),
    row("status", "string", "Submitted, Rejected, Unavailable or NativeFault."),
}

local cameraGroup = {
    id = "Camera",
    icon = Icons.Eye,
    source = "FFXIVMinion.d.lua / Camera",
    summary = "The gameplay camera. Reads are nil in cutscenes, the lobby and other special cameras.",
    members = {
        {
            id = "Camera.ControlMode", name = "ControlMode", kind = "read-only table",
            signature = "Camera.ControlMode: Api.Camera.ControlMode",
            summary = "Named camera control modes.",
            children = modeChildren,
        },
        {
            id = "Camera.GetZoom", name = "GetZoom", kind = "function",
            signature = "Camera.GetZoom(): number?, number?, number?",
            summary = "Target zoom and its limits in yalms.",
            returns = {
                row("distance", "number?", "Target zoom; the view eases toward it."),
                row("minimum", "number?", "Lowest allowed zoom."),
                row("maximum", "number?", "Highest allowed zoom."),
            },
            liveKey = "camera.zoom",
        },
        {
            id = "Camera.GetFoV", name = "GetFoV", kind = "function",
            signature = "Camera.GetFoV(): number?, number?, number?",
            summary = "Target field of view and its limits in radians.",
            returns = {
                row("fov", "number?", "Target field of view."),
                row("minimum", "number?", "Lowest allowed field of view."),
                row("maximum", "number?", "Highest allowed field of view."),
            },
            liveKey = "camera.fov",
        },
        {
            id = "Camera.GetDirection", name = "GetDirection", kind = "function",
            signature = "Camera.GetDirection(): number?, number?, integer?",
            summary = "Camera heading and pitch. The camera is behind the player at heading = Rotation + pi.",
            returns = {
                row("heading", "number?", "Radians, -pi to pi, from the player to the camera."),
                row("pitch", "number?", "Radians; negative while looking down."),
                row("controlMode", "integer?", "A Camera.ControlMode value."),
            },
            liveKey = "camera.direction",
        },
        {
            id = "Camera.SetZoom", name = "SetZoom", kind = "function",
            signature = "Camera.SetZoom(distance: number): boolean, string",
            summary = "Set the target zoom once. Rejected outside the current limits.",
            parameters = { row("distance", "number", "Zoom in yalms.") },
            returns = commandResult,
            action = "setZoom", command = true,
        },
        {
            id = "Camera.SetDirection", name = "SetDirection", kind = "function",
            signature = "Camera.SetDirection(heading: number, pitch?: number): boolean, string",
            summary = "Turn the camera once. Standard controls only.",
            parameters = {
                row("heading", "number", "Radians; wrapped to -pi..pi."),
                row("pitch", "number?", "Radians; nil keeps the pitch. Clamped to the pitch limits."),
            },
            returns = commandResult,
            sideEffect = "Turns the camera, like mouse input. With behind player on, the heading entered here is replaced by the one behind your character.",
            action = "setDirection", command = true,
        },
    },
}

ApiExplorerRegistry.Register(cameraGroup)

local function isFinite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function number(value)
    if value == nil then return "nil" end
    return string.format("%.3f", value)
end

local function triple(ok, first, second, third)
    if not ok then return "Unavailable" end
    if first == nil then return "nil" end
    return number(first) .. ", " .. number(second) .. ", " .. number(third)
end

-- Heading that puts the camera behind the player, or nil.
local function behindPlayerHeading(app)
    local ok, player = app:CheckedCall("Camera", "Camera.GetDirection", Entities.GetPlayer)
    local rotation = ok and player and player.Rotation
    if not rotation then return nil end
    return (rotation + 2 * math.pi) % (2 * math.pi) - math.pi
end

function CameraApiExplorer.Create(app, state)
    state.distance = 20
    state.heading = 0
    state.pitch = -0.35
    state.usePitch = true
    state.behindPlayer = true
    state.lastResult = ""
end

function CameraApiExplorer.Apply(app, state, pending)
    if pending.distance ~= nil and isFinite(pending.distance) then state.distance = pending.distance end
    if pending.heading ~= nil and isFinite(pending.heading) then state.heading = pending.heading end
    if pending.pitch ~= nil and isFinite(pending.pitch) then state.pitch = pending.pitch end
    if pending.usePitch ~= nil then state.usePitch = pending.usePitch == true end
    if pending.behindPlayer ~= nil then state.behindPlayer = pending.behindPlayer == true end
end

function CameraApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Camera" then
        return
    end
    app.live["camera.zoom"] = triple(app:CheckedCall("Camera", "Camera.GetZoom", Camera.GetZoom))
    app.live["camera.fov"] = triple(app:CheckedCall("Camera", "Camera.GetFoV", Camera.GetFoV))

    local ok, heading, pitch, mode = app:CheckedCall("Camera", "Camera.GetDirection", Camera.GetDirection)
    if not ok then
        app.live["camera.direction"] = "Unavailable"
    elseif heading == nil then
        app.live["camera.direction"] = "nil"
    else
        local behind = behindPlayerHeading(app)
        app.live["camera.direction"] = number(heading) .. ", " .. number(pitch) .. ", " ..
            (modeText[mode] or tostring(mode)) .. "  |  behind player: " .. number(behind)
    end
end

function CameraApiExplorer.Execute(app, state, action)
    local ok, submitted, status
    if action == "setZoom" then
        if not isFinite(state.distance) then
            state.lastResult = "Enter a distance."
            return
        end
        ok, submitted, status = app:CheckedCall("Camera", "Camera.SetZoom", Camera.SetZoom, state.distance)
    elseif action == "setDirection" then
        local heading = state.heading
        if state.behindPlayer then
            heading = behindPlayerHeading(app)
            if not heading then
                state.lastResult = "No player rotation."
                return
            end
        end
        ok, submitted, status = app:CheckedCall("Camera", "Camera.SetDirection", Camera.SetDirection,
            heading, state.usePitch and state.pitch or nil)
    else
        return
    end

    if not ok then
        state.lastResult = App.FormatResult(submitted)
        return
    end
    local result = app:ReturnsResult("Camera", action, submitted, status)
    if action == "setZoom" and status == "Rejected" then
        local zoomOk, _, minimum, maximum = app:CheckedCall("Camera", "Camera.GetZoom", Camera.GetZoom)
        if zoomOk and minimum then
            result.note = string.format("Outside the current limits %.1f to %.1f. Modifications.SetCameraZoomLimits widens them.",
                minimum, maximum)
        end
    end
    state.lastResult = result
end

cameraGroup.inputs = {
    setZoom = { { key = "distance", label = "distance", type = "float", tooltip = "Yalms, inside the current limits" } },
    setDirection = {
        { key = "behindPlayer", label = "behind player", type = "bool", tooltip = "Use the heading behind your character instead of heading" },
        { key = "heading", label = "heading", type = "float", tooltip = "Radians; wrapped to -pi..pi" },
        { key = "usePitch", label = "set pitch", type = "bool", tooltip = "Off passes nil and keeps the pitch" },
        { key = "pitch", label = "pitch", type = "float", tooltip = "Radians; negative looks down" },
    },
}

cameraGroup.create = CameraApiExplorer.Create
cameraGroup.apply = CameraApiExplorer.Apply
cameraGroup.refresh = CameraApiExplorer.Refresh
cameraGroup.execute = CameraApiExplorer.Execute
end
