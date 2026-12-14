-- Target reads and commands.

-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local group = {
    id = "Target",
    icon = Icons.Crosshairs or Icons.Bullseye or Icons.Info,
    source = "FFXIVMinion.d.lua / Target",
    summary = "Read, set and clear targets.",
    members = {
        {
            id = "Target.Clear", name = "Clear", kind = "function", action = "clear", command = true,
            signature = "Target.Clear(): boolean, string",
            summary = "Clear your target.",
            returns = {
                { name = "submitted", type = "boolean", description = "True if accepted." },
                { name = "status", type = "string", description = "Submitted, Rejected or Unavailable." },
            },
        },
        {
            id = "Target.Get", name = "Get", kind = "function",
            signature = "Target.Get(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "Your target; nil without one." } },
            summary = "Your target, or nil.",
            liveKey = "targetEntity",
        },
        {
            id = "Target.GetFocus", name = "GetFocus", kind = "function",
            signature = "Target.GetFocus(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "Your focus target; nil without one." } },
            summary = "Your focus target, or nil.",
            liveKey = "targetFocus",
        },
        {
            id = "Target.GetMouseOver", name = "GetMouseOver", kind = "function",
            signature = "Target.GetMouseOver(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "The object under the mouse; nil without one." } },
            summary = "Object under the mouse, or nil.",
            liveKey = "targetMouseOver",
        },
        {
            id = "Target.GetMouseOverNameplate", name = "GetMouseOverNameplate", kind = "function",
            signature = "Target.GetMouseOverNameplate(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "The nameplate under the mouse; nil without one." } },
            summary = "Nameplate under the mouse, or nil.",
            liveKey = "targetMouseOverNameplate",
        },
        {
            id = "Target.GetPartyListMouseOver", name = "GetPartyListMouseOver", kind = "function",
            signature = "Target.GetPartyListMouseOver(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "The party list member under the mouse; nil without one." } },
            summary = "Party list member under the mouse, or nil.",
            liveKey = "targetPartyListMouseOver",
        },
        {
            id = "Target.GetSoft", name = "GetSoft", kind = "function",
            signature = "Target.GetSoft(): Api.Entity?",
            returns = { { name = "entity", type = "Api.Entity?", description = "Your soft target; nil without one." } },
            summary = "Your soft target, or nil.",
            liveKey = "targetSoft",
        },
        {
            id = "Target.Interact", name = "Interact", kind = "function", action = "interact", command = true,
            signature = "Target.Interact(target: Api.Entity|integer, checkLineOfSight?: boolean): boolean, string",
            summary = "Interact with an object; it becomes the target first, as with the game's own input. With the sight check, an object off screen is first brought into view: the player and camera turn toward it and the call reports Turning; call again. While you jump, mount, dismount or change zones nothing is sent and it reports NotReady; call again.",
            parameters = {
                { name = "target", type = "Api.Entity|integer", description = "Entity or object ID." },
                { name = "checkLineOfSight", type = "boolean?", description = "Check line of sight; default true." },
            },
            returns = {
                { name = "submitted", type = "boolean", description = "True if accepted." },
                { name = "status", type = "string", description = "Submitted, Rejected, Unavailable, NativeFault, Turning or NotReady." },
            },
            failure = "Raises for an invalid target or option.",
        },
        {
            id = "Target.Set", name = "Set", kind = "function", action = "set", command = true,
            signature = "Target.Set(target: Api.Entity|integer, requireOnScreen?: boolean, requireOnScreenOrLineOfSight?: boolean): boolean, string",
            summary = "Set your target.",
            parameters = {
                { name = "target", type = "Api.Entity|integer", description = "Entity or object ID." },
                { name = "requireOnScreen", type = "boolean?", description = "Only target objects on screen." },
                { name = "requireOnScreenOrLineOfSight", type = "boolean?", description = "Require on screen or in sight." },
            },
            returns = {
                { name = "submitted", type = "boolean", description = "True if accepted." },
                { name = "status", type = "string", description = "Submitted, Rejected or Unavailable." },
            },
            failure = "Raises for an invalid target or option.",
        },
    },
}
ApiExplorerRegistry.Register(group)

local TargetApiExplorer = {}

local targetReads = {
    { "Target.Get", "targetEntity", Target.Get },
    { "Target.GetFocus", "targetFocus", Target.GetFocus },
    { "Target.GetMouseOver", "targetMouseOver", Target.GetMouseOver },
    { "Target.GetMouseOverNameplate", "targetMouseOverNameplate", Target.GetMouseOverNameplate },
    { "Target.GetPartyListMouseOver", "targetPartyListMouseOver", Target.GetPartyListMouseOver },
    { "Target.GetSoft", "targetSoft", Target.GetSoft },
}

local function validId(text)
    local value = tonumber(text)
    if not value or value ~= value or value < 0 or value > 9007199254740991 or value % 1 ~= 0 then
        return nil
    end
    return value
end

function TargetApiExplorer.Create(app, state)
    state.idText = ""
    state.requireOnScreen = false
    state.requireSight = false
    state.checkLineOfSight = true
    state.lastResult = ""
end

function TargetApiExplorer.Apply(app, state, pending)
    if pending.idText ~= nil then state.idText = pending.idText end
    if pending.requireOnScreen ~= nil then state.requireOnScreen = pending.requireOnScreen end
    if pending.requireSight ~= nil then state.requireSight = pending.requireSight end
    if pending.checkLineOfSight ~= nil then state.checkLineOfSight = pending.checkLineOfSight end
end

function TargetApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Target" then
        return
    end
    for _, read in ipairs(targetReads) do
        local ok, result = app:CheckedCall("Target", read[1], function()
            local entity = read[3]()
            if not entity then
                return "nil"
            end
            return tostring(entity.ObjectId) .. " (" .. tostring(entity.Name) .. ")"
        end)
        app.live[read[2]] = ok and result or "Unavailable"
    end
end

function TargetApiExplorer.Execute(app, state, action)
    local ok, submitted, status
    if action == "useTarget" then
        local targetOk, target = app:CheckedCall("Target", "Target.Get", Target.Get)
        local objectId = targetOk and target and target.ObjectId
        if objectId then
            state.idText = tostring(objectId)
        end
        state.lastResult = objectId and ("Your target: " .. state.idText) or "No target."
        return
    elseif action == "clear" then
        ok, submitted, status = app:CheckedCall("Target", "Target.Clear", Target.Clear)
    elseif action == "set" or action == "interact" then
        local id = validId(state.idText)
        if not id then
            state.lastResult = "Enter an object ID."
            return
        end
        if action == "set" then
            ok, submitted, status = app:CheckedCall("Target", "Target.Set", Target.Set, id,
                state.requireOnScreen, state.requireSight)
        else
            ok, submitted, status = app:CheckedCall("Target", "Target.Interact", Target.Interact, id,
                state.checkLineOfSight)
        end
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Target", action, submitted, status) or App.FormatResult(submitted)
end

local targetInputs = {
    { key = "idText", label = "target", type = "text", hint = "Object ID" },
    { key = "useTarget", label = "Use my target", type = "button", action = "useTarget",
        tooltip = "Fill target with your current target's object ID" },
}
group.inputs = {
    set = {
        targetInputs[1],
        targetInputs[2],
        { key = "requireOnScreen", label = "requireOnScreen", type = "bool" },
        { key = "requireSight", label = "requireOnScreenOrLineOfSight", type = "bool" },
    },
    interact = {
        targetInputs[1],
        targetInputs[2],
        { key = "checkLineOfSight", label = "checkLineOfSight", type = "bool" },
    },
}

group.create = TargetApiExplorer.Create
group.apply = TargetApiExplorer.Apply
group.refresh = TargetApiExplorer.Refresh
group.execute = TargetApiExplorer.Execute
end
