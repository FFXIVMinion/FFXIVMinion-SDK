-- Cosmic Exploration: the current Stellar Mission and Mech Op, a mission's
-- static requirements, the offered missions and the mission windows' actions
-- (commands, run only on Run).
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
CosmicExplorationApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "CosmicExploration", icon = Icons.Rocket or Icons.Star or Icons.Info,
    source = "FFXIVMinion.d.lua / CosmicExploration",
    summary = "Current Stellar Mission and Mech Op (WKSManager).",
    members = {},
}

local objects = {
    {
        id = "CosmicExploration.GetMission", getter = "GetMission", type = "Api.CosmicExploration.Mission",
        summary = "Current Stellar Mission; reused handle, or nil without a mission.",
        fields = {
            { "MissionUnitRowId", "integer?", "WKSMissionUnit row ID." },
            { "EndTimestamp", "integer?", "Unix seconds." },
            { "Score", "integer?", "" }, { "Rank", "integer?", "" },
            { "CollectedTotal", "integer?", "" }, { "CollectedIndividual", "integer?", "" },
        },
    },
    {
        id = "CosmicExploration.GetMechaEvent", getter = "GetMechaEvent", type = "Api.CosmicExploration.MechaEvent",
        summary = "Current Mech Op; reused handle, or nil without one.",
        fields = {
            { "WKSMechaEventDataRowId", "integer?", "WKSMechaEventData row ID." },
            { "Flags", "integer?", "WKSMechaEventFlag bits." },
            { "ModuleFlags", "integer?", "WKSMechaEventModule flags." },
            { "EventStartTimestamp", "integer?", "" }, { "EventEndTimestamp", "integer?", "" },
            { "PilotRegistrationEndTimestamp", "integer?", "" }, { "TeleportStartTimestamp", "integer?", "" },
            { "EventProgress", "integer?", "" }, { "EventProgressMax", "integer?", "" }, { "Contribution", "integer?", "" },
            { "PersonalProgress", "integer?", "" }, { "PersonalProgressMax", "integer?", "" },
        },
    },
}
for _, object in ipairs(objects) do
    local member = {
        id = object.id, name = object.getter, kind = "function",
        signature = object.id .. "(): " .. object.type .. "?", summary = object.summary, children = {},
        returns = { row("handle", object.type .. "?", "Reused handle with the fields below; nil while there is none.") },
    }
    for _, spec in ipairs(object.fields) do
        member.children[#member.children + 1] = {
            id = object.id .. "." .. spec[1], name = spec[1], kind = spec[2] .. " property",
            signature = "handle." .. spec[1] .. ": " .. spec[2], summary = spec[3],
            returns = { row("value", spec[2], spec[3]) }, liveKey = object.id .. "." .. spec[1],
        }
    end
    group.members[#group.members + 1] = member
end
local commandResult = { row("submitted", "boolean", "Request sent."),
    row("status", "string", "Submitted, Rejected (the game refused), Unavailable or NativeFault.") }
group.members[#group.members + 1] = {
    id = "CosmicExploration.JoinMechaEvent", name = "JoinMechaEvent", kind = "function",
    signature = "CosmicExploration.JoinMechaEvent(): boolean, string",
    summary = "Join the current Mech Op; the game checks whether it accepts pilots.",
    returns = commandResult, action = "join", command = true,
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.LeaveMechaEvent", name = "LeaveMechaEvent", kind = "function",
    signature = "CosmicExploration.LeaveMechaEvent(): boolean, string",
    summary = "Leave the current Mech Op.",
    returns = commandResult, action = "leave", command = true,
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetMissionRequirements", name = "GetMissionRequirements", kind = "function",
    signature = "CosmicExploration.GetMissionRequirements(missionUnitId?: integer): Api.CosmicExploration.MissionRequirements?",
    summary = "A Stellar Mission's class, time limit, recipes, required items and quantities (with the to-do's mission type and map area), and supplied items from Data.bin, each with its Item row and the mission recipe that makes it. Static data; score and time left are not part of it. API-Lib.",
    parameters = { row("missionUnitId", "integer?", "WKSMissionUnit row; 0 here means the current mission.") },
    returns = { row("requirements", "Api.CosmicExploration.MissionRequirements?", "New table; nil without a mission or row.") },
    action = "requirements",
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetMissionList", name = "GetMissionList", kind = "function",
    signature = "CosmicExploration.GetMissionList(): integer[]?",
    summary = "The missions the open mission list offers for the current job, as WKSMissionUnit rows in window order. API-Lib.",
    returns = { row("missions", "integer[]?", "New list, empty while the window fills; nil while the list is not open.") },
    action = "list",
}
-- The mission windows' GameGUI actions: name, arguments, summary.
local windowActions = {
    { "OpenMissions", "", "Press the HUD's mission button: the mission list, or the current mission's window during one." },
    { "ChooseMission", "missionUnitId: integer", "Choose a listed mission; the game asks with SelectYesno before it starts." },
    { "CloseMissions", "", "Close the mission list." },
    { "ReportMission", "", "Press Report in the current mission's window." },
    { "AbandonMission", "", "Press Abandon in the current mission's window; the game asks with SelectYesno." },
    { "CloseMission", "", "Close the current mission's window." },
}
local guiResult = { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") }
for _, spec in ipairs(windowActions) do
    group.members[#group.members + 1] = {
        id = "CosmicExploration." .. spec[1], name = spec[1], kind = "function",
        signature = "CosmicExploration." .. spec[1] .. "(" .. spec[2] .. "): boolean, string",
        summary = spec[3] .. " GameGUI action. API-Lib.",
        parameters = spec[2] ~= "" and { row("missionUnitId", "integer", "WKSMissionUnit row, 1 to 65535.") } or nil,
        returns = guiResult, action = spec[1], command = true,
    }
end
ApiExplorerRegistry.Register(group)

local function display(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    return tostring(value)
end

local function readField(object, name)
    return object[name]
end

-- "5111 (Iron Ore)", or the bare ID when the item has no name.
local function itemText(itemId)
    local name = itemId and Items.GetItemName(itemId)
    return name and (tostring(itemId) .. " (" .. name .. ")") or display(itemId)
end

function CosmicExplorationApiExplorer.Create(app, state)
    state.nextRefreshAt = 0
    state.lastResult = ""
    state.missionUnitId = 0
end

function CosmicExplorationApiExplorer.Apply(app, state, pending)
    if pending.missionUnitId ~= nil then
        state.missionUnitId = math.max(0, math.min(65535, math.floor(tonumber(pending.missionUnitId) or 0)))
    end
end

-- One mission item in one line: "5 x 12345 (Name), info 7, recipe 9, type 1, area 10 20 r5".
local function itemLine(item)
    local area = item.Area and string.format(", area %.0f %.0f r%.0f", item.Area.X, item.Area.Z, item.Area.Radius) or ""
    return string.format("%d x %s, info %d%s%s%s", item.Quantity, itemText(item.ItemId), item.InfoId,
        item.RecipeId and (", recipe " .. item.RecipeId) or "", item.MissionType and (", type " .. item.MissionType) or "", area)
end

function CosmicExplorationApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "CosmicExploration" then return end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500
    for _, object in ipairs(objects) do
        local getterOk, handle = app:CheckedCall("CosmicExploration", object.id, CosmicExploration[object.getter])
        for _, spec in ipairs(object.fields) do
            local key = object.id .. "." .. spec[1]
            if getterOk and handle then
                local ok, value = app:CheckedCall("CosmicExploration", key, readField, handle, spec[1])
                app.live[key] = ok and display(value) or "Unavailable"
            else
                app.live[key] = getterOk and "nil" or "Unavailable"
            end
        end
    end
end

local function requirementsResult(requirements)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs({ "MissionUnitId", "Name", "LevelGroup", "TimeLimit", "SilverStarRequirement", "GoldStarRequirement" }) do
        App.AddRow(result, field, requirements[field])
    end
    App.AddRow(result, "Recipes", #requirements.Recipes > 0 and table.concat(requirements.Recipes, ", ") or "none")
    for index, item in ipairs(requirements.Required) do
        App.AddRow(result, "Required[" .. index .. "]", itemLine(item))
    end
    for index, item in ipairs(requirements.Supplied) do
        App.AddRow(result, "Supplied[" .. index .. "]", itemLine(item))
    end
    return result
end

function CosmicExplorationApiExplorer.Execute(app, state, action)
    if action == "requirements" then
        local id = state.missionUnitId > 0 and state.missionUnitId or nil
        local ok, value = app:CheckedCall("CosmicExploration", "CosmicExploration.GetMissionRequirements", function()
            local requirements = CosmicExploration.GetMissionRequirements(id)
            return requirements and requirementsResult(requirements) or nil
        end)
        if not ok then
            state.lastResult = App.FormatResult(value)
        else
            state.lastResult = value or app:ReturnsResult("CosmicExploration", action, nil)
        end
        return
    end
    if action == "list" then
        local ok, missions = app:CheckedCall("CosmicExploration", "CosmicExploration.GetMissionList", CosmicExploration.GetMissionList)
        if not ok then
            state.lastResult = App.FormatResult(missions)
        elseif not missions then
            state.lastResult = app:ReturnsResult("CosmicExploration", action, nil)
        else
            local result = App.TableResult({ "index", "missionUnitId" })
            result.empty = "The list is still filling."
            for index, missionUnitId in ipairs(missions) do
                App.AddRow(result, index, missionUnitId)
            end
            state.lastResult = result
        end
        return
    end
    local name = action == "join" and "JoinMechaEvent" or action == "leave" and "LeaveMechaEvent" or action
    if type(CosmicExploration[name]) ~= "function" then return end
    local argument = nil
    if name == "ChooseMission" then
        argument = state.missionUnitId
    end
    local ok, submitted, status = app:CheckedCall("CosmicExploration", "CosmicExploration." .. name, CosmicExploration[name], argument)
    state.lastResult = ok and app:ReturnsResult("CosmicExploration", action, submitted, status) or App.FormatResult(submitted)
end

group.inputs = {
    requirements = { { key = "missionUnitId", label = "missionUnitId", type = "int", tooltip = "WKSMissionUnit row; 0 is the current mission" } },
    ChooseMission = { { key = "missionUnitId", label = "missionUnitId", type = "int", tooltip = "WKSMissionUnit row, 1 to 65535" } },
}

group.create = CosmicExplorationApiExplorer.Create
group.apply = CosmicExplorationApiExplorer.Apply
group.refresh = CosmicExplorationApiExplorer.Refresh
group.execute = CosmicExplorationApiExplorer.Execute
end
