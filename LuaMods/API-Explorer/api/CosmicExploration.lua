-- Cosmic Exploration: the current Stellar Mission and Mech Op, progress, missions
-- on offer and tool research, a mission's static requirements, the offered missions and planets and their windows'
-- actions (commands, run only on Run).
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
CosmicExplorationApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "CosmicExploration", icon = Icons.Rocket or Icons.Star or Icons.Info,
    source = "FFXIVMinion.d.lua / CosmicExploration",
    summary = "Stellar Missions, Mech Op, progress and tool research (WKSManager).",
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
local CLASS_PARAMETER = row("classJobId", "integer", "Crafter or gatherer, 8 to 18.")
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetProgress", name = "GetProgress", kind = "function",
    signature = "CosmicExploration.GetProgress(): Api.CosmicExploration.Progress?",
    summary = "The planet, its development grade, gold ratings in a row, the bait in use and every class's score.",
    returns = { row("progress", "Api.CosmicExploration.Progress?", "New table; nil outside Cosmic Exploration.") },
    action = "progress",
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetMissions", name = "GetMissions", kind = "function",
    signature = "CosmicExploration.GetMissions(classJobId: integer): Api.CosmicExploration.MissionOffer[]?",
    summary = "The missions on offer for any crafter or gatherer, without the mission window and whatever your job is.",
    parameters = { CLASS_PARAMETER },
    returns = { row("missions", "Api.CosmicExploration.MissionOffer[]?", "New list; nil outside Cosmic Exploration.") },
    failure = "Raises for another job.", action = "missions",
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.IsMissionCompleted", name = "IsMissionCompleted", kind = "function",
    signature = "CosmicExploration.IsMissionCompleted(missionUnitId: integer): boolean?, boolean?",
    summary = "Whether you completed a mission, and whether with gold.",
    parameters = { row("missionUnitId", "integer", "WKSMissionUnit row ID.") },
    returns = { row("completed", "boolean?", "Nil outside Cosmic Exploration."), row("gold", "boolean?", "Completed with gold.") },
    failure = "Raises for an ID out of range.", action = "completed",
}
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetResearch", name = "GetResearch", kind = "function",
    signature = "CosmicExploration.GetResearch(classJobId: integer): Api.CosmicExploration.Research?",
    summary = "A class's cosmic tool: its stage and the analysis data held and needed.",
    parameters = { CLASS_PARAMETER },
    returns = { row("research", "Api.CosmicExploration.Research?", "New table; nil outside Cosmic Exploration.") },
    failure = "Raises for another job.", action = "research",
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
group.members[#group.members + 1] = {
    id = "CosmicExploration.GetPlanetList", name = "GetPlanetList", kind = "function",
    signature = "CosmicExploration.GetPlanetList(): string[]?",
    summary = "The planets the open planet window offers, by name in window order; Drivingway opens it once more than one planet can be visited. API-Lib.",
    returns = { row("planets", "string[]?", "New list, empty while the window fills; nil while it is not open.") },
    action = "planets",
}
-- The windows' GameGUI actions: name, arguments, summary.
local MISSION_PARAMETER = row("missionUnitId", "integer", "WKSMissionUnit row, 1 to 65535.")
local PLANET_PARAMETER = row("position", "integer", "Position in GetPlanetList, 1 to 5.")
local windowActions = {
    { "OpenMissions", "", "Press the HUD's mission button: the mission list, or the current mission's window during one." },
    { "ChooseMission", "missionUnitId: integer", "Choose a listed mission; the game asks with SelectYesno before it starts.", MISSION_PARAMETER },
    { "CloseMissions", "", "Close the mission list." },
    { "ReportMission", "", "Press Report in the current mission's window." },
    { "AbandonMission", "", "Press Abandon in the current mission's window; the game asks with SelectYesno." },
    { "CloseMission", "", "Close the current mission's window." },
    { "ChoosePlanet", "position: integer", "Blast off to a listed planet; the game asks with SelectYesno.", PLANET_PARAMETER },
    { "ClosePlanets", "", "Close the planet window." },
}
local guiResult = { row("submitted", "boolean", "Request sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") }
for _, spec in ipairs(windowActions) do
    group.members[#group.members + 1] = {
        id = "CosmicExploration." .. spec[1], name = spec[1], kind = "function",
        signature = "CosmicExploration." .. spec[1] .. "(" .. spec[2] .. "): boolean, string",
        summary = spec[3] .. " GameGUI action. API-Lib.",
        parameters = spec[4] and { spec[4] } or nil,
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
    state.classJobId = 8
    state.planetPosition = 1
end

function CosmicExplorationApiExplorer.Apply(app, state, pending)
    if pending.missionUnitId ~= nil then
        state.missionUnitId = math.max(0, math.min(65535, math.floor(tonumber(pending.missionUnitId) or 0)))
    end
    if pending.classJobId ~= nil then
        state.classJobId = math.max(8, math.min(18, math.floor(tonumber(pending.classJobId) or 8)))
    end
    if pending.planetPosition ~= nil then
        state.planetPosition = math.max(1, math.min(5, math.floor(tonumber(pending.planetPosition) or 1)))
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

local function progressResult(progress)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs({ "PlanetId", "LatestPlanetId", "DevGradeId", "ConsecutiveGold", "FishingBaitId" }) do
        App.AddRow(result, field, progress[field])
    end
    for classJobId = 8, 18 do
        App.AddRow(result, "Scores[" .. classJobId .. "]", progress.Scores[classJobId])
    end
    return result
end

local function missionsResult(missions)
    local result = App.TableResult({ "MissionUnitRowId", "Name", "Group", "IsCompleted", "IsGold", "IsLocked" })
    for _, mission in ipairs(missions) do
        local data = GameData.GetCachedRow("WKSMissionUnit", mission.MissionUnitRowId)
        App.AddRow(result, mission.MissionUnitRowId, data and data.Name, mission.Group, mission.IsCompleted, mission.IsGold, mission.IsLocked)
    end
    return result
end

local function researchResult(research)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs({ "Stage", "UnlockedStage", "IsMaxStage" }) do
        App.AddRow(result, field, research[field])
    end
    for _, analysis in ipairs(research.Types) do
        App.AddRow(result, "Type " .. analysis.Type, string.format("%d, needs %d, at most %d", analysis.Current, analysis.Needed, analysis.Maximum))
    end
    return result
end

-- Readers that return one table or nil: function name, argument, formatter.
local tableReaders = {
    progress = { "GetProgress", nil, progressResult },
    missions = { "GetMissions", "classJobId", missionsResult },
    research = { "GetResearch", "classJobId", researchResult },
}

function CosmicExplorationApiExplorer.Execute(app, state, action)
    local reader = tableReaders[action]
    if reader then
        local ok, value = app:CheckedCall("CosmicExploration", "CosmicExploration." .. reader[1], CosmicExploration[reader[1]],
            reader[2] and state[reader[2]])
        if not ok then
            state.lastResult = App.FormatResult(value)
        else
            state.lastResult = value and reader[3](value) or app:ReturnsResult("CosmicExploration", action, nil)
        end
        return
    end
    if action == "completed" then
        local ok, completed, gold = app:CheckedCall("CosmicExploration", "CosmicExploration.IsMissionCompleted",
            CosmicExploration.IsMissionCompleted, state.missionUnitId)
        state.lastResult = ok and app:ReturnsResult("CosmicExploration", action, completed, gold) or App.FormatResult(completed)
        return
    end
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
    if action == "planets" then
        local ok, planets = app:CheckedCall("CosmicExploration", "CosmicExploration.GetPlanetList", CosmicExploration.GetPlanetList)
        if not ok then
            state.lastResult = App.FormatResult(planets)
        elseif not planets then
            state.lastResult = app:ReturnsResult("CosmicExploration", action, nil)
        else
            local result = App.TableResult({ "position", "planet" })
            result.empty = "The window is still filling."
            for position, planet in ipairs(planets) do
                App.AddRow(result, position, planet)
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
    elseif name == "ChoosePlanet" then
        argument = state.planetPosition
    end
    local ok, submitted, status = app:CheckedCall("CosmicExploration", "CosmicExploration." .. name, CosmicExploration[name], argument)
    state.lastResult = ok and app:ReturnsResult("CosmicExploration", action, submitted, status) or App.FormatResult(submitted)
end

local classInput = { key = "classJobId", label = "classJobId", type = "int", tooltip = "Crafter or gatherer, 8 to 18" }
group.inputs = {
    missions = { classInput },
    research = { classInput },
    completed = { { key = "missionUnitId", label = "missionUnitId", type = "int", tooltip = "WKSMissionUnit row ID" } },
    requirements = { { key = "missionUnitId", label = "missionUnitId", type = "int", tooltip = "WKSMissionUnit row; 0 is the current mission" } },
    ChooseMission = { { key = "missionUnitId", label = "missionUnitId", type = "int", tooltip = "WKSMissionUnit row, 1 to 65535" } },
    ChoosePlanet = { { key = "planetPosition", label = "position", type = "int", tooltip = "Position in GetPlanetList, 1 to 5" } },
}

group.create = CosmicExplorationApiExplorer.Create
group.apply = CosmicExplorationApiExplorer.Apply
group.refresh = CosmicExplorationApiExplorer.Refresh
group.execute = CosmicExplorationApiExplorer.Execute
end
