-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
MovementApiExplorer = {}

-- Read named values from the native enum so the explorer cannot drift from it.
local flightStatusNames = {
    { "CanFly", "Flight is allowed." },
    { "AreaNoFlight", "Mounted, but this area forbids flight, whatever the zone allows." },
    { "Dismounting", "A UIState check is true." },
    { "NotMounted", "The character is not mounted." },
    { "ZoneNoFlight", "Mounted, but this zone does not allow flight." },
    { "IncompleteFlyQuest", "The flight unlock quest is incomplete." },
    { "NoPlayerOrMount", "The game has no player or mount for this check." },
}
local flightStatusText = {}
local flightStatusChildren = {}

for _, entry in ipairs(flightStatusNames) do
    local name, summary = entry[1], entry[2]
    local value = Movement.FlightPermission[name]
    assert(type(value) == "number", "Movement.FlightPermission is missing " .. name)
    flightStatusText[value] = tostring(value) .. " (" .. name .. ")"
    flightStatusChildren[#flightStatusChildren + 1] = {
        id = "Movement.FlightPermission." .. name,
        name = name,
        kind = "integer constant",
        signature = "Movement.FlightPermission." .. name .. ": integer",
        summary = summary,
        returns = {
            { name = "value", type = "integer", description = "The game's flight permission code." },
        },
        displayValue = tostring(value),
    }
end

-- Every movement command returns submitted, status.
local commandResult = {
    { name = "submitted", type = "boolean", description = "Command sent to the game." },
    { name = "status", type = "string", description = "Submitted, Unavailable or NativeFault." },
}
local function coordinates(prefix)
    return {
        { name = "x", type = "number", description = prefix .. " world X coordinate." },
        { name = "y", type = "number", description = prefix .. " world Y coordinate." },
        { name = "z", type = "number", description = prefix .. " world Z coordinate." },
    }
end

local movementGroup = {
    id = "Movement",
    icon = Icons.Route,
    source = "FFXIVMinion.d.lua / Movement",
    summary = "Read movement and move your character. Reads are nil while unavailable.",
    members = {
        {
            id = "Movement.FlightPermission", name = "FlightPermission", kind = "read-only table",
            signature = "Movement.FlightPermission: Api.Movement.FlightPermission",
            summary = "Named flight permission codes. The game can also return unnamed codes.",
            children = flightStatusChildren,
        },
        {
            id = "Movement.GetFlightPermission", name = "GetFlightPermission", kind = "function",
            signature = "Movement.GetFlightPermission(): integer?",
            summary = "The game's current flight permission code; FlightPermission.CanFly means flight is allowed.",
            returns = {
                { name = "status", type = "integer?", description = "FlightPermission code, or nil if unavailable." },
            },
            liveKey = "movementFlightStatus",
        },
        {
            id = "Movement.IsAutoRun", name = "IsAutoRun", kind = "function",
            signature = "Movement.IsAutoRun(): boolean?",
            summary = "True while auto-run is on.",
            returns = {
                { name = "active", type = "boolean?", description = "Whether the auto-run movement mode is active." },
            },
            liveKey = "movementAutoRun",
        },
        {
            id = "Movement.IsWalking", name = "IsWalking", kind = "function",
            signature = "Movement.IsWalking(): boolean?",
            summary = "True while walking slowly.",
            returns = {
                { name = "walking", type = "boolean?", description = "Whether slow walking mode is enabled." },
            },
            liveKey = "movementWalking",
        },
        {
            id = "Movement.Land", name = "Land", kind = "function",
            signature = "Movement.Land(): boolean, string",
            summary = "Land from flight.", returns = commandResult,
            action = "land", command = true,
        },
        {
            id = "Movement.Mount", name = "Mount", kind = "function",
            signature = "Movement.Mount(mountId?: integer): boolean, string",
            summary = "Summon a mount on foot: the given one, or a random unlocked mount no larger than the company chocobo.",
            parameters = { { name = "mountId", type = "integer?", description = "Mount sheet row, 0 to 65535; 0 or nil for the random choice." } },
            returns = commandResult,
            failure = "False where mounts are not allowed, when mounted or when no mount is usable. Raises for an ID outside 0 to 65535.",
            action = "mount", command = true,
        },
        {
            id = "Movement.MoveTo", name = "MoveTo", kind = "function",
            signature = "Movement.MoveTo(x: number, y: number, z: number): boolean, string",
            summary = "Move to a world position.",
            parameters = coordinates("Destination"), returns = commandResult,
            action = "moveTo", command = true,
        },
        {
            id = "Movement.SetAutoRun", name = "SetAutoRun", kind = "function",
            signature = "Movement.SetAutoRun(enabled: boolean): boolean, string",
            summary = "Start or end auto-run; ending leaves follow and landing running.",
            parameters = {
                { name = "enabled", type = "boolean", description = "True starts auto-run; false ends it." },
            },
            returns = commandResult,
            action = "setAutoRun", command = true,
        },
        {
            id = "Movement.SetFacing", name = "SetFacing", kind = "function",
            signature = "Movement.SetFacing(x: number, y: number, z: number): boolean, string",
            summary = "Face a world position.",
            parameters = coordinates("Target"), returns = commandResult,
            action = "setFacing", command = true,
        },
        {
            id = "Movement.SetRotation", name = "SetRotation", kind = "function",
            signature = "Movement.SetRotation(angle: number): boolean, string",
            summary = "Face a heading in radians. API-Lib, on top of SetFacing.",
            parameters = {
                { name = "angle", type = "number", description = "Heading in radians: 0 north, pi/2 east." },
            },
            returns = commandResult,
            action = "setRotation", command = true,
        },
        {
            id = "Movement.SetWalking", name = "SetWalking", kind = "function",
            signature = "Movement.SetWalking(walking: boolean): boolean, string",
            summary = "Turn slow walking on or off.",
            parameters = {
                { name = "walking", type = "boolean", description = "True to walk slowly; false for normal movement." },
            },
            returns = commandResult,
            action = "setWalking", command = true,
        },
        {
            id = "Movement.Stop", name = "Stop", kind = "function",
            signature = "Movement.Stop(): boolean, string",
            summary = "Stop movement.", returns = commandResult,
            action = "stop", command = true,
        },
    },
}

ApiExplorerRegistry.Register(movementGroup)

local function isFinite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function display(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    return tostring(value)
end

function MovementApiExplorer.Create(app, state)
    state.x = 0
    state.y = 0
    state.z = 0
    state.angle = 0
    state.mountId = 0
    state.walking = false
    state.autoRun = true
    state.lastResult = ""
end

function MovementApiExplorer.Apply(app, state, pending)
    if pending.x ~= nil and isFinite(pending.x) then
        state.x = pending.x
    end
    if pending.y ~= nil and isFinite(pending.y) then
        state.y = pending.y
    end
    if pending.z ~= nil and isFinite(pending.z) then
        state.z = pending.z
    end
    if pending.angle ~= nil and isFinite(pending.angle) then
        state.angle = pending.angle
    end
    if pending.mountId ~= nil then
        state.mountId = math.max(0, math.min(65535, pending.mountId))
    end
    if pending.walking ~= nil then
        state.walking = pending.walking == true
    end
    if pending.autoRun ~= nil then
        state.autoRun = pending.autoRun == true
    end
end

function MovementApiExplorer.Refresh(app)
    if app.selectedGroupId ~= "Movement" then
        return
    end
    local ok, value = app:CheckedCall("Movement", "Movement.IsWalking", Movement.IsWalking)
    app.live.movementWalking = ok and display(value) or "Unavailable"

    ok, value = app:CheckedCall("Movement", "Movement.IsAutoRun", Movement.IsAutoRun)
    app.live.movementAutoRun = ok and display(value) or "Unavailable"

    ok, value = app:CheckedCall("Movement", "Movement.GetFlightPermission", Movement.GetFlightPermission)
    app.live.movementFlightStatus = ok and (flightStatusText[value] or display(value)) or "Unavailable"
end

-- The player's position, for the coordinate inputs.
local function fillFromPlayer(state)
    local player = Entities.GetPlayer()
    local x, y, z
    if player then
        x, y, z = player:GetPosition()
    end
    if not x then
        return "No player position."
    end
    state.x, state.y, state.z = x, y, z
    return string.format("Your position: %.2f, %.2f, %.2f", x, y, z)
end

function MovementApiExplorer.Execute(app, state, action)
    local ok, submitted, status

    if action == "fillFromPlayer" then
        local filled, message = app:CheckedCall("Movement", "Movement", fillFromPlayer, state)
        state.lastResult = filled and message or App.FormatResult(message)
        return
    elseif action == "moveTo" or action == "setFacing" then
        if not isFinite(state.x) or not isFinite(state.y) or not isFinite(state.z) then
            state.lastResult = "Enter world coordinates."
            return
        end
        local command = action == "moveTo" and Movement.MoveTo or Movement.SetFacing
        ok, submitted, status = app:CheckedCall("Movement", action == "moveTo" and "Movement.MoveTo" or "Movement.SetFacing",
            command, state.x, state.y, state.z)
    elseif action == "setRotation" then
        if not isFinite(state.angle) or state.angle < -math.pi or state.angle > math.pi then
            state.lastResult = "Enter an angle from -pi to pi."
            return
        end
        ok, submitted, status = app:CheckedCall("Movement", "Movement.SetRotation", Movement.SetRotation, state.angle)
    elseif action == "setWalking" then
        ok, submitted, status = app:CheckedCall("Movement", "Movement.SetWalking", Movement.SetWalking, state.walking)
    elseif action == "land" then
        ok, submitted, status = app:CheckedCall("Movement", "Movement.Land", Movement.Land)
    elseif action == "mount" then
        local mountId = state.mountId > 0 and state.mountId or nil
        ok, submitted, status = app:CheckedCall("Movement", "Movement.Mount", Movement.Mount, mountId)
    elseif action == "setAutoRun" then
        ok, submitted, status = app:CheckedCall("Movement", "Movement.SetAutoRun", Movement.SetAutoRun, state.autoRun)
    elseif action == "stop" then
        ok, submitted, status = app:CheckedCall("Movement", "Movement.Stop", Movement.Stop)
    else
        return
    end

    state.lastResult = ok and app:ReturnsResult("Movement", action, submitted, status) or App.FormatResult(submitted)
end

local coordinateInputs = {
    { key = "x", label = "x", type = "float" },
    { key = "y", label = "y", type = "float" },
    { key = "z", label = "z", type = "float" },
    { key = "fillFromPlayer", label = "Use my position", type = "button", action = "fillFromPlayer",
        tooltip = "Fill x, y and z with your character's position" },
}
movementGroup.inputs = {
    moveTo = coordinateInputs,
    setFacing = coordinateInputs,
    setRotation = { { key = "angle", label = "angle", type = "float", tooltip = "Radians, -pi to pi: 0 north, pi/2 east" } },
    setWalking = { { key = "walking", label = "walking", type = "bool" } },
    setAutoRun = { { key = "autoRun", label = "enabled", type = "bool" } },
    mount = { { key = "mountId", label = "mountId", type = "int", tooltip = "Mount sheet row; 0 passes nil for the random choice" } },
}

movementGroup.create = MovementApiExplorer.Create
movementGroup.apply = MovementApiExplorer.Apply
movementGroup.refresh = MovementApiExplorer.Refresh
movementGroup.execute = MovementApiExplorer.Execute
end
