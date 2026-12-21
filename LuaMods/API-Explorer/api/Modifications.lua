-- Game modifications (opt-in, except NoMisdirection, which is on by default): a live getter and a setter command for each. A
-- setter turns its modification on with the entered values, or off when "On"
-- is cleared. Its Info shows the description and its Effect the risk, as every
-- UI offering a modification must.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ModificationsApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

-- What each modification does and its risk (from the SDK contract). Every UI
-- offering a modification must explain it.
local texts = {
    CameraZoomLimits = {
        "Sets the camera's minimum and maximum zoom distance in yalms. Mouse-wheel zoom keeps working inside the limits.",
        "Client-side view only; the server does not see it. The game resets the limit on every zone change; it is reapplied on the next update.",
    },
    CameraFoV = {
        "Sets the camera field of view in radians and widens the game's FoV limits to include it.",
        "Client-side view only. Wide angles distort the picture and can reduce frame rate.",
    },
    CameraPitchLimits = {
        "Sets how far the camera can tilt down and up, in radians (game default -85 to +45 degrees).",
        "Client-side view only; the server does not see it.",
    },
    MovementSpeed = {
        "Scales running, walking, backpedal and flight speed; 1 is normal and sprint still applies. Swimming and diving are not changed.",
        "Visible to the server: position updates show the changed speed. This breaks the game's terms of service and can lead to action against your account.",
    },
    NoKnockback = {
        "Keeps your character in place on knockbacks, draw-ins and launches into the air. Other characters' knockbacks are not animated either.",
        "Visible to the server: your character stays where the game expects it to be moved. This breaks the game's terms of service and can lead to action against your account.",
    },
    NoFloorFall = {
        "Keeps your character standing on floor a duty opens under you. Leaving the arena still kills.",
        "Visible to the server: your character stands where the game expects it to fall. This breaks the game's terms of service and can lead to action against your account.",
    },
    NoMisdirection = {
        "Keeps Temporary Misdirection from stopping your movement or turning it along the status heading. On by default.",
        "Visible to the server: your character moves where the game expects it to be turned. This breaks the game's terms of service and can lead to action against your account.",
    },
    PlayerPosition = {
        "Moves your character directly to a world position in the current zone.",
        "Visible to the server: the next position update reports the jump. Jumps through walls or across large distances break the game's terms of service and can lead to action against your account.",
    },
}

-- Value names and starting values of each modification's setter.
local settings = {
    { name = "CameraZoomLimits", values = { { "minimum", 1.5, "Yalms, 0.1 to 500." }, { "maximum", 30, "Yalms, 0.1 to 500." } } },
    { name = "CameraFoV", values = { { "fov", 0.9, "Radians, 0.35 to 1.75." } } },
    { name = "CameraPitchLimits", values = { { "minimum", -1.48, "Radians, from -1.55." }, { "maximum", 1.2, "Radians, up to 1.55." } } },
    { name = "MovementSpeed", values = { { "scale", 1.5, "0.1 to 5; 1 is normal speed." } },
      getReturns = { { "scale", "number", "The scale in effect; 1 while off." },
          { "runSpeed", "number?", "The game's current run speed including the scale; nil without a character." } } },
    -- A toggle: its setter takes the enabled input as the boolean.
    { name = "NoKnockback", values = {}, toggle = true,
      getReturns = { { "enabled", "boolean", "True while on." } } },
    { name = "NoFloorFall", values = {}, toggle = true,
      getReturns = { { "enabled", "boolean", "True while on." } } },
    { name = "NoMisdirection", values = {}, toggle = true,
      getReturns = { { "enabled", "boolean", "True while on (on by default)." } } },
}

local commandResult = {
    row("submitted", "boolean", "Request handled."),
    row("status", "string", "Submitted or NativeFault."),
}

local toggleResult = {
    row("submitted", "boolean", "Request handled."),
    row("status", "string", "Submitted, Unavailable or NativeFault."),
}

local members = {}
local settingByAction = {}

for _, setting in ipairs(settings) do
    local name = setting.name
    local parameters, names = {}, {}
    for _, value in ipairs(setting.values) do
        parameters[#parameters + 1] = row(value[1], "number?", value[3])
        names[#names + 1] = value[1] .. "?: number"
    end
    if setting.toggle then
        parameters[1] = row("enabled", "boolean?", "true: on; false or nil: off.")
        names[1] = "enabled?: boolean"
    end
    -- Getters read the game's current values, on or off.
    local returns, resultTypes = {}, {}
    local getReturns = setting.getReturns
    if not getReturns then
        getReturns = {}
        for _, value in ipairs(setting.values) do
            getReturns[#getReturns + 1] = { value[1], "number?", "The game's current value; nil while another camera is active." }
        end
    end
    for _, value in ipairs(getReturns) do
        returns[#returns + 1] = row(value[1], value[2], value[3])
        resultTypes[#resultTypes + 1] = value[2]
    end
    members[#members + 1] = {
        id = "Modifications.Get" .. name, name = "Get" .. name, kind = "function",
        signature = "Modifications.Get" .. name .. "(): " .. table.concat(resultTypes, ", "),
        summary = "The game's current values, whether the modification is on or off.",
        returns = returns,
        liveKey = "modifications." .. name,
    }
    local setter = {
        id = "Modifications.Set" .. name, name = "Set" .. name, kind = "function",
        signature = "Modifications.Set" .. name .. "(" .. table.concat(names, ", ") .. "): boolean, string",
        summary = texts[name][1] .. (setting.toggle and " false or nil turns it off." or " No values turns it off and restores the game's values."),
        parameters = parameters,
        returns = setting.toggle and toggleResult or commandResult,
        sideEffect = texts[name][2],
        action = "set" .. name, command = true,
    }
    members[#members + 1] = setter
    settingByAction[setter.action] = setting
end

local positionMember = {
    id = "Modifications.SetPlayerPosition", name = "SetPlayerPosition", kind = "function",
    signature = "Modifications.SetPlayerPosition(x: number, y: number, z: number): boolean, string",
    summary = texts.PlayerPosition[1],
    parameters = { row("x", "number", "World X."), row("y", "number", "World Y."), row("z", "number", "World Z.") },
    returns = { row("submitted", "boolean", "Call made."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    sideEffect = texts.PlayerPosition[2],
    action = "setPosition", command = true,
}
members[#members + 1] = positionMember

local group = {
    id = "Modifications",
    icon = Icons.Warning or Icons.Shield,
    source = "FFXIVMinion.d.lua / Modifications",
    summary = "Changes to game state, opt-in except NoMisdirection (on by default). Set with values turns one on, Set with no values turns it off.",
    members = members,
}

ApiExplorerRegistry.Register(group)

local function isFinite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

-- Flat state keys: "<Name>.on" and "<Name>.<value name>".
local function onKey(setting)
    return setting.name .. ".on"
end

local function valueKey(setting, index)
    return setting.name .. "." .. setting.values[index][1]
end

function ModificationsApiExplorer.Create(app, state)
    for _, setting in ipairs(settings) do
        state[onKey(setting)] = true
        for index, value in ipairs(setting.values) do
            state[valueKey(setting, index)] = value[2]
        end
    end
    state.x, state.y, state.z = 0, 0, 0
    state.lastResult = ""
end

function ModificationsApiExplorer.Apply(app, state, pending)
    for _, setting in ipairs(settings) do
        local key = onKey(setting)
        if pending[key] ~= nil then
            state[key] = pending[key] == true
        end
        for index = 1, #setting.values do
            key = valueKey(setting, index)
            if isFinite(pending[key]) then
                state[key] = pending[key]
            end
        end
    end
    if pending.x ~= nil and isFinite(pending.x) then state.x = pending.x end
    if pending.y ~= nil and isFinite(pending.y) then state.y = pending.y end
    if pending.z ~= nil and isFinite(pending.z) then state.z = pending.z end
end

function ModificationsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Modifications" then
        return
    end
    for _, setting in ipairs(settings) do
        local memberId = "Modifications.Get" .. setting.name
        local ok, first, second = app:CheckedCall("Modifications", memberId, Modifications["Get" .. setting.name])
        local text
        if not ok then
            text = "Unavailable"
        elseif first == nil then
            text = "nil"
        elseif type(first) == "boolean" then
            text = tostring(first)
        elseif second == nil then
            text = string.format("%.2f", first)
        else
            text = string.format("%.2f, %.2f", first, second)
        end
        app.live["modifications." .. setting.name] = text
    end
end

-- Fills the position inputs from the map flag, with the ground height under it.
local function fillFromFlag(app, state)
    local ok, territoryId, mapId, x, z = app:CheckedCall("Modifications", positionMember.id, Agent.Map.GetFlag)
    if not ok or not x then
        return "No map flag."
    end
    local hitOk, _, groundY = app:CheckedCall("Modifications", positionMember.id, World.Raycast, x, 1000, z, x, -1000, z)
    if not hitOk or not groundY then
        return "Flag found, but no ground under it."
    end
    state.x, state.y, state.z = x, groundY + 0.5, z
    return string.format("Flag in territory %s, map %s: %.2f, %.2f, %.2f",
        tostring(territoryId), tostring(mapId), state.x, state.y, state.z)
end

function ModificationsApiExplorer.Execute(app, state, action)
    local ok, submitted, status
    local setting = settingByAction[action]
    if setting then
        local name = setting.name
        local setter = Modifications["Set" .. name]
        if setting.toggle then
            ok, submitted, status = app:CheckedCall("Modifications", "Modifications.Set" .. name, setter, state[onKey(setting)])
        elseif state[onKey(setting)] then
            local first = state[valueKey(setting, 1)]
            local second = setting.values[2] and state[valueKey(setting, 2)] or nil
            ok, submitted, status = app:CheckedCall("Modifications", "Modifications.Set" .. name, setter, first, second)
        else
            ok, submitted, status = app:CheckedCall("Modifications", "Modifications.Set" .. name, setter)
        end
    elseif action == "fillFromFlag" then
        state.lastResult = fillFromFlag(app, state)
        return
    elseif action == "setPosition" then
        ok, submitted, status = app:CheckedCall("Modifications", positionMember.id,
            Modifications.SetPlayerPosition, state.x, state.y, state.z)
    else
        return
    end

    state.lastResult = ok and app:ReturnsResult("Modifications", action, submitted, status) or App.FormatResult(submitted)
    ModificationsApiExplorer.Refresh(app, state)
end

-- A setter's inputs: On (a toggle's enabled), then its values. Off passes no values.
group.inputs = {
    setPosition = {
        { key = "x", label = "x", type = "float" },
        { key = "y", label = "y", type = "float" },
        { key = "z", label = "z", type = "float" },
        { key = "fillFromFlag", label = "Use map flag", type = "button", action = "fillFromFlag",
            tooltip = "Fill x, y and z from the map flag and the ground height under it" },
    },
}
for _, setting in ipairs(settings) do
    local inputs = {}
    if setting.toggle then
        inputs[1] = { key = onKey(setting), label = "enabled", type = "bool" }
    else
        inputs[1] = { key = onKey(setting), label = "On", type = "bool", tooltip = "Off calls the setter without values" }
        for index, value in ipairs(setting.values) do
            inputs[#inputs + 1] = { key = valueKey(setting, index), label = value[1], type = "float", tooltip = value[3] }
        end
    end
    group.inputs["set" .. setting.name] = inputs
end

group.create = ModificationsApiExplorer.Create
group.apply = ModificationsApiExplorer.Apply
group.refresh = ModificationsApiExplorer.Refresh
group.execute = ModificationsApiExplorer.Execute
end
