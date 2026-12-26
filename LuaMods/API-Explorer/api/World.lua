-- World context, FATEs, events, and the World join helpers. A name source is
-- either a World helper name or "@Sheet" for the Name field of a static row.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
WorldApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "World", icon = Icons.Map,
    source = "FFXIVMinion.d.lua / World, Event.World",
    summary = "Current zone, FATEs, and cached world data.",
    tabs = {
        { id = "world", label = "World" },
        { id = "data", label = "Data" },
        { id = "fates", label = "FATEs" },
        { id = "events", label = "Events" },
    },
    members = {},
}
local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind, signature = signature,
        summary = summary, parameters = parameters, returns = returns,
        action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

add("world", "World.GetServerTime", "GetServerTime", "function",
    "World.GetServerTime(): integer?", "Server Unix time.", nil,
    { row("unixSeconds", "integer?", "Seconds or nil.") }, nil, "world.serverTime")
add("world", "World.GetHousing", "GetHousing", "function",
    "World.GetHousing(): Api.World.Housing?", "The ward, house, room or company workshop you are in.", nil,
    { row("housing", "Api.World.Housing?", "TerritoryId, WorldId, Ward, Plot, Room, IsApartment, IsInWorkshop; Plot 0 on the street. Nil outside housing areas.") },
    "housing", "world.housing")
add("world", "World.GetGardenBeds", "GetGardenBeds", "function",
    "World.GetGardenBeds(): Api.World.GardenBed[]?", "The garden beds around you in a housing ward and what grows in them.", nil,
    { row("beds", "Api.World.GardenBed[]?", "EntityId, Plot, Patch, Bed, SeedId (GardeningSeed row, 0 empty), Stage (4 is ready to be harvested), NeedsTending. Nil outside a ward.") },
    "gardenBeds")
add("world", "World.GetFurniture", "GetFurniture", "function",
    "World.GetFurniture([plot]): Api.World.Furnishing[]?", "The furnishings placed in the house or on the plots of the ward you are in.",
    { row("plot?", "integer", "Only this plot, 1 to 60; all when omitted.") },
    { row("furniture", "Api.World.Furnishing[]?", "FurnitureId (HousingFurniture row when IsIndoor, else HousingYardObject row; its Item is the item), IsIndoor, IsUsable (also an entity with that BaseId; only while loaded), Plot, StainId, X, Y, Z, Rotation (radians). Nil outside housing areas.") },
    "furniture")
add("world", "World.GetPlanting", "GetPlanting", "function",
    "World.GetPlanting(): Api.World.Planting?", "The open planting window of a garden bed or flowerpot.", nil,
    { row("planting", "Api.World.Planting?", "Soil and Seed (ItemId, Container, Slot; nil while not chosen), IsFlowerpot and Choices (Container, Slot): what the open soil or seed menu offers. Nil while the window is closed.") },
    "planting")
add("world", "World.GetSelectedWard", "GetSelectedWard", "function",
    "World.GetSelectedWard(): Api.World.SelectedWard?", "The ward shown in a residential district's ward list and its free plots.", nil,
    { row("ward", "Api.World.SelectedWard?", "TerritoryId, Ward and FreePlots; nil while the ward list is closed.") },
    "selectedWard")
add("world", "World.GetPlacard", "GetPlacard", "function",
    "World.GetPlacard(): Api.World.Placard?", "The open placard of a residential plot: who may buy it, for how much, and its lottery.", nil,
    { row("placard", "Api.World.Placard?", "TerritoryId, Ward, Plot and Sale (Price, IsLottery, Buyers, Phase, PhaseEnds, Entries, WinningNumber, OwnEntry, Refund, RefundEnds); Sale is nil for a plot with an owner. Nil while no placard is open.") },
    "placard")
add("world", "World.GetSharedFates", "GetSharedFates", "function",
    "World.GetSharedFates(): Api.World.SharedFate[]?", "The Shared FATE rank of every zone that has one.", nil,
    { row("fates", "Api.World.SharedFate[]?", "TerritoryId, Rank, Completed, Needed and IsMaxRank; nil until the Shared FATE window was open once since login.") },
    "sharedFates")
add("world", "World.RequestSharedFates", "RequestSharedFates", "function",
    "World.RequestSharedFates(): boolean, string", "Ask the server for the current Shared FATE ranks.", nil,
    { row("submitted", "boolean", "Requests sent."), row("status", "string", "Submitted, Pending within one second of the last request, Unavailable or NativeFault.") },
    "requestSharedFates").sideEffect = "Sends one request per expansion."
add("world", "World.GetWeatherId", "GetWeatherId", "function",
    "World.GetWeatherId(): integer?", "Current weather ID.", nil,
    { row("weatherId", "integer?", "Weather row ID or nil.") }, nil, "world.weatherId")
add("world", "World.GetEorzeaTime", "GetEorzeaTime", "function",
    "World.GetEorzeaTime(serverTime?: integer): integer?, integer?", "Eorzea clock now, or at a server time. API-Lib.",
    { row("serverTime", "integer?", "Unix seconds; default the server clock.") },
    { row("hour", "integer?", "0 to 23; nil before the server clock is known."), row("minute", "integer?", "0 to 59.") },
    nil, "world.eorzeaTime")
add("world", "World.GetEorzeaWindow", "GetEorzeaWindow", "function",
    "World.GetEorzeaWindow(startHour: number, durationHours: number, serverTime?: integer): integer?, integer?",
    "The daily Eorzea time window that is open now, or else the next one. API-Lib.",
    { row("startHour", "number", "Eorzea hour it opens, 0 to 24."), row("durationHours", "number", "Eorzea hours it lasts, more than 0 and below 24."),
        row("serverTime", "integer?", "Unix seconds; default the server clock.") },
    { row("opensAt", "integer?", "Unix seconds; at or before now while open."), row("closesAt", "integer?", "Unix seconds.") },
    "eorzeaWindow")

add("world", "World.Raycast", "Raycast", "function",
    "World.Raycast(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number): number?, number?, number?, number?",
    "First collision hit on a segment. The value shows the ground under the player.",
    { row("x1, y1, z1", "number", "Start point."), row("x2, y2, z2", "number", "End point.") },
    { row("x, y, z", "number?", "Hit point, or nil when nothing is hit."),
      row("distance", "number?", "Distance from the start point.") }, "raycast", "world.raycast")

add("world", "World.GetEventRanges", "GetEventRanges", "function",
    "World.GetEventRanges(): Api.World.EventRange[]?",
    "Every trigger zone of the loaded layouts, such as quest objectives. A new list. The value shows the count and the nearest one.", nil,
    { row("ranges", "Api.World.EventRange[]?", "Id, Active, Shape, X, Y, Z, QX, QY, QZ, QW, ScaleX, ScaleY, ScaleZ; empty when none, nil when unreadable.") },
    nil, "world.eventRanges")
add("world", "World.GetEventRange", "GetEventRange", "function",
    "World.GetEventRange(id: integer): Api.World.EventRange?",
    "One trigger zone by its layout instance ID. The value reads the nearest one again by its ID.",
    { row("id", "integer", "Layout instance ID; a Level row ID of Type 49, such as a quest listener's condition value.") },
    { row("range", "Api.World.EventRange?", "A new table; nil when it is not loaded.") }, nil, "world.eventRange")
add("world", "World.IsInEventRange", "IsInEventRange", "function",
    "World.IsInEventRange(range: Api.World.EventRange, x: number, y: number, z: number, margin?: number): boolean?",
    "Whether a point lies in a trigger zone, with margin well inside it. The value lists the zones the player stands in. API-Lib.",
    { row("range", "Api.World.EventRange", "From GetEventRange or GetEventRanges."), row("x, y, z", "number", "World point."),
        row("margin", "number?", "Yalms from the side across the ground. Default 0.") },
    { row("inside", "boolean?", "Nil for a Board or Mesh shape.") }, nil, "world.inEventRange")
add("world", "World.FindEventRangeWalkPoint", "FindEventRangeWalkPoint", "function",
    "World.FindEventRangeWalkPoint(range: Api.World.EventRange, query: Api.Navigation.Query, fromX?: number, fromY?: number, fromZ?: number, margin?: number): number?, number?, number?, number?",
    "The nearest navigation mesh point inside a trigger zone that a walk from the start reaches, and the arrival radius that stays inside. The value shows them for the nearest zone, with a 1 yalm margin. API-Lib.",
    { row("range", "Api.World.EventRange", "From GetEventRange or GetEventRanges."), row("query", "Api.Navigation.Query", "A query on the player's zone."),
        row("fromX, fromY, fromZ", "number?", "Walk start; without it any navigable surface counts."),
        row("margin", "number?", "Yalms a stop stays inside the side: player size and stopping slack. Default 0.") },
    { row("x, y, z", "number?", "Nil when no sampled point lies inside."), row("arrival", "number?", "Yalms from the point within which a stop stays inside; at least 0.1.") }, nil, "world.eventRangeWalk")

local contextFields = {
    { "TerritoryTypeId", "integer?", "TerritoryType ID.", "GetTerritoryName" },
    { "MapId", "integer?", "Map ID.", "GetMapName" },
    { "EffectiveMapId", "integer?", "Effective map ID.", "GetMapName" },
    { "MapIdOverride", "integer?", "Map override ID.", "GetMapName" },
    { "AreaPlaceNameId", "integer?", "Area PlaceName ID.", "@PlaceName" },
    { "SubAreaPlaceNameId", "integer?", "Subarea PlaceName ID.", "@PlaceName" },
    { "ContentFinderConditionId", "integer?", "Duty; nil outside duties.", "@ContentFinderCondition" },
    { "CurrentWorldId", "integer?", "World the player is on.", "@World" },
    { "PublicInstanceId", "integer?", "Public instance ID." },
    { "InSanctuary", "boolean?", "Inside a sanctuary." },
    { "FlyingDisabled", "boolean?", "Flight disabled." },
    { "MountsAndOrnamentsDisabled", "boolean?", "Mounts and ornaments disabled." },
}
local context = add("world", "World.GetContext", "GetContext", "function",
    "World.GetContext(): Api.World.Context?", "The zone the player is in.", nil,
    { row("context", "Api.World.Context?", "Reused handle with the fields below; nil while no zone is ready.") })
context.children = {}
for _, spec in ipairs(contextFields) do
    context.children[#context.children + 1] = {
        id = "World.Context." .. spec[1], name = spec[1],
        kind = spec[2] .. " property", signature = "context." .. spec[1] .. ": " .. spec[2],
        summary = spec[3], returns = { row("value", spec[2], spec[3]) },
        liveKey = "world.context." .. spec[1],
    }
end

-- Only linked-row joins are helpers; plain rows use GameData.GetCachedRow.
local dataSpecs = {
    { "GetWorldDataCenterName", "worldId", "World", "string?", "name", "World's data center name." },
    { "GetWorldRegionName", "worldId", "World", "string?", "name", "World's region name." },
    { "GetTerritoryName", "territoryId", "TerritoryType", "string?", "name", "Territory place name." },
    { "GetMapName", "mapId", "Map", "string?", "name", "Map place name." },
    { "GetEnemySpawns", "bnpcNameId", "BNpcName", "Api.World.EnemySpawn[]?", "spawns", "Where players saw an enemy (observed data)." },
    { "GetMapEnemySpawns", "mapId", "Map", "Api.World.EnemySpawn[]?", "spawns", "Every observed enemy spawn on a map." },
    { "FindEnemySpawns", "territoryId", "TerritoryType", "Api.World.EnemySpawn[]?", "spawns", "Observed enemy areas on a territory's main map overlapping a level range." },
    { "GetEnemyNameId", "bnpcBaseId", "BNpcBase", "integer?", "bnpcNameId", "BNpcName an enemy base was observed with." },
}
-- The row ID argument of each data call; its run passes the rowId input.
local dataMethods = {}
local spawnMethods = { GetEnemySpawns = true, GetMapEnemySpawns = true, FindEnemySpawns = true }
for _, spec in ipairs(dataSpecs) do
    local method, argument, sheet, resultType, resultName, summary =
        spec[1], spec[2], spec[3], spec[4], spec[5], spec[6]
    dataMethods[method] = { argument = argument, sheet = sheet }
    add("data", "World." .. method, method, "function",
        "World." .. method .. "(" .. argument .. ": integer): " .. resultType,
        summary, { row(argument, "integer", sheet .. " row ID.") },
        { row(resultName, resultType, "Value or nil.") }, method).staticData = true
end

-- Weather and NPC placements; the run uses the row ID and the server clock.
dataMethods.GetWeatherAt = { argument = "territoryId", sheet = "TerritoryType" }
dataMethods.GetWeatherForecast = { argument = "territoryId", sheet = "TerritoryType" }
dataMethods.GetNpcPlacements = { argument = "enpcBaseId", sheet = "ENpcBase" }
dataMethods.GetAetherCurrents = { argument = "territoryId", sheet = "TerritoryType" }
dataMethods.IsNotoriousMonster = { argument = "bnpcNameId", sheet = "BNpcName" }
add("data", "World.GetWeatherAt", "GetWeatherAt", "function",
    "World.GetWeatherAt(territoryId: integer, serverTime?: integer): integer?",
    "Weather a territory has at a time, computed like the game. API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID."), row("serverTime", "integer?", "Unix seconds; default the server clock.") },
    { row("weatherId", "integer?", "Weather row ID; nil without a weather table or server clock.") }, "GetWeatherAt").staticData = true
add("data", "World.GetWeatherForecast", "GetWeatherForecast", "function",
    "World.GetWeatherForecast(territoryId: integer, count?: integer, serverTime?: integer): Api.World.WeatherPeriod[]?",
    "Weather of the next periods (8 Eorzea hours each). API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID."), row("count", "integer?", "Periods, 1 to 64; default 8."),
      row("serverTime", "integer?", "Unix seconds; default the server clock.") },
    { row("periods", "Api.World.WeatherPeriod[]?", "StartTime, EndTime, EorzeaHour, WeatherId; nil without a weather table or server clock.") },
    "GetWeatherForecast").staticData = true
add("data", "World.GetAetherCurrents", "GetAetherCurrents", "function",
    "World.GetAetherCurrents(territoryId: integer): Api.World.AetherCurrent[]",
    "The aether currents of a zone: quest rewards, and field currents with their place. API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID.") },
    { row("currents", "Api.World.AetherCurrent[]", "AetherCurrentId, QuestId (0 in the field), EObjId, X, Y, Z; empty for a zone without any.") },
    "GetAetherCurrents").staticData = true
add("data", "World.GetNpcPlacements", "GetNpcPlacements", "function",
    "World.GetNpcPlacements(enpcBaseId: integer): Api.World.NpcPlacement[]",
    "Where an event NPC stands; some places exist only during a quest or event. API-Lib.",
    { row("enpcBaseId", "integer", "ENpcBase row ID.") },
    { row("placements", "Api.World.NpcPlacement[]", "TerritoryTypeId, X, Y, Z, Yaw, Layer, Source, FestivalId (seasonal event layer); empty when unknown.") },
    "GetNpcPlacements").staticData = true
add("data", "World.IsNotoriousMonster", "IsNotoriousMonster", "function",
    "World.IsNotoriousMonster(bnpcNameId: integer): boolean",
    "Whether an enemy is a hunt mark: a rare elite, almost never at its observed spawn. API-Lib.",
    { row("bnpcNameId", "integer", "BNpcName row ID.") },
    { row("notorious", "boolean", "True for a row of the NotoriousMonster sheet.") },
    "IsNotoriousMonster").staticData = true
add("data", "World.FindLevelZones", "FindLevelZones", "function",
    "World.FindLevelZones(minLevel: integer, maxLevel: integer, routeOptions?: Api.Travel.RouteOptions, includeBlocked?: boolean): Api.World.LevelZone[]?, string?",
    "Open-world zones with enemies or known FATEs of a level range that the character can travel to, nearest first. API-Lib.",
    { row("minLevel", "integer", "Lowest level wanted."), row("maxLevel", "integer", "Highest level wanted."),
      row("routeOptions", "Api.Travel.RouteOptions?", "Passed to Travel.GetZoneCosts."),
      row("includeBlocked", "boolean?", "Also list zones behind an unmet requirement, after the others. Default false.") },
    { row("zones", "Api.World.LevelZone[]?", "TerritoryId, MapId, EnemyAreas, EnemyMaxLevel, FateIds, TravelSeconds (nil when blocked), Blocked; nil without spawn data or a ready zone table."),
      row("reason", "string?", "Why zones is nil; Building while the zone table is built.") },
    "FindLevelZones").staticData = true

add("fates", "World.IterateFates", "IterateFates", "function",
    "for index, fate in World.IterateFates() do ... end", "Active FATEs.", nil,
    { row("index", "integer", "List position, as GetFate takes it."), row("fate", "Api.World.Fate", "FATE handle.") }, nil, "world.fates.IterateFates")
add("fates", "World.GetFate", "GetFate", "function",
    "World.GetFate(index: integer): Api.World.Fate?", "FATE at a list position.",
    { row("index", "integer", "Position, starting at 1.") },
    { row("fate", "Api.World.Fate?", "FATE or nil.") }, "selectAt", "world.fates.GetFate")
add("fates", "World.GetCurrentFate", "GetCurrentFate", "function",
    "World.GetCurrentFate(): Api.World.Fate?", "The FATE the player is in.", nil,
    { row("fate", "Api.World.Fate?", "FATE or nil.") }, "selectCurrent", "world.fates.GetCurrentFate")

local fateFields = {
    { "Index", "integer", "List position." },
    { "FateId", "integer?", "Fate sheet ID.", "@Fate" },
    { "State", "integer?", "Game FATE state." },
    { "Progress", "integer?", "Completion percentage." },
    { "IsRunning", "boolean?", "FATE running." },
    { "IsCurrent", "boolean?", "Current player FATE." },
    { "IsLevelSynced", "boolean?", "Level sync active; current FATE only." },
    { "CanLevelSync", "boolean?", "Level sync allowed; current FATE only." },
}
local fate = add("fates", "World.Fate", "Fate", "object",
    "World.GetFate(index): Api.World.Fate?", "Selected FATE handle.")
fate.children = {}
for _, spec in ipairs(fateFields) do
    fate.children[#fate.children + 1] = {
        id = "World.Fate." .. spec[1], name = spec[1],
        kind = spec[2] .. " property", signature = "fate." .. spec[1] .. ": " .. spec[2],
        summary = spec[3], returns = { row("value", spec[2], spec[3]) },
        liveKey = "world.fate." .. spec[1],
    }
end
fate.children[#fate.children + 1] = {
    id = "World.Fate.GetPosition", name = "GetPosition", kind = "function",
    signature = "fate:GetPosition(): number?, number?, number?, number?",
    summary = "World position and radius.",
    returns = { row("x, y, z, radius", "number?", "Coordinates and radius, or nil values.") },
    liveKey = "world.fate.GetPosition",
}
fate.children[#fate.children + 1] = {
    id = "World.Fate.GetTime", name = "GetTime", kind = "function",
    signature = "fate:GetTime(): number?, number?, number?, number?",
    summary = "Start, duration, end and remaining time in seconds.",
    returns = { row("start, duration, end, remaining", "number?", "Unix start/end and seconds, or nil values.") },
    liveKey = "world.fate.GetTime",
}
add("fates", "World.SetFateLevelSync", "SetFateLevelSync", "function",
    "World.SetFateLevelSync(fateId: integer, enabled: boolean): boolean, string",
    "Level sync to the selected FATE, or leave the sync.",
    { row("fateId", "integer", "Fate row ID."), row("enabled", "boolean", "Enable or disable sync.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") }, "levelSync").command = true

local eventNames = {
    { "ContextChanged", "" },
    { "WeatherChanged", "previousWeatherId, weatherId" },
    { "FateAdded", "fateId" },
    { "FateRemoved", "fateId" },
    { "FateStateChanged", "fateId, previousState, state" },
}
local events = add("events", "Event.World", "World", "read-only table",
    "Event.World: Api.Event.World", "World event selectors.")
events.children = {}
for _, spec in ipairs(eventNames) do
    events.children[#events.children + 1] = {
        id = "Event.World." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.World." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = "Latest " .. spec[1] .. " event while monitoring.",
        liveKey = "Event.World." .. spec[1],
    }
end
ApiExplorerRegistry.Register(group)

local function readField(object, name)
    return object[name]
end

local function readFateField(app, handle, field)
    local ok, value = app:CheckedCall("World", "World.Fate." .. field, readField, handle, field)
    return ok and value or nil
end

-- "id (Name)" for an ID; the name comes from a World helper or, for "@Sheet",
-- the Name field of a static row.
local function withName(app, memberId, value, source)
    local result = App.Display(value)
    if not source or type(value) ~= "number" or value == 0 then return result end
    local ok, name
    if source:sub(1, 1) == "@" then
        local data
        ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, source:sub(2), value)
        name = ok and data and data.Name
    else
        ok, name = app:CheckedCall("World", memberId, World[source], value)
    end
    if ok and name and name ~= "" then return result .. " (" .. tostring(name) .. ")" end
    return result
end

function WorldApiExplorer.Create(app, state)
    state.rowId = 1
    state.minLevel = 0
    state.maxLevel = 0
    state.fateIndex = -1
    state.fateLabels = { "No FATEs" }
    state.fateIds = {}
    state.fateCount = 0
    state.currentIndex = -1
    state.syncEnabled = true
    state.subjectNote = ""
    state.nextRefreshAt = 0
    state.eventHandles = {}
    state.monitoring = false
    state.lastResult = ""
    state.rayFromPlayer = true
    state.windowStart, state.windowHours = 17, 2
    state.ray1, state.ray2, state.ray3 = 0, 0, 0
    state.ray4, state.ray5, state.ray6 = 0, -10, 0
end

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function WorldApiExplorer.Apply(app, state, pending)
    if pending.rayFromPlayer ~= nil then state.rayFromPlayer = pending.rayFromPlayer == true end
    for index = 1, 6 do
        local key = "ray" .. index
        if finite(pending[key]) then state[key] = pending[key] end
    end
    if pending.rowId ~= nil then state.rowId = math.max(0, math.min(4294967295, pending.rowId)) end
    if pending.minLevel ~= nil then state.minLevel = math.max(0, math.min(100, pending.minLevel)) end
    if pending.maxLevel ~= nil then state.maxLevel = math.max(0, math.min(100, pending.maxLevel)) end
    -- The FATE choice is 0-based; GetFate's index input is the same FATE from 1.
    if pending.fateNumber ~= nil then pending.fateIndex = pending.fateNumber - 1 end
    if pending.fateIndex ~= nil and pending.fateIndex >= 0 and pending.fateIndex < state.fateCount then
        state.fateIndex = pending.fateIndex
        state.nextRefreshAt = 0
    end
    if pending.syncEnabled ~= nil then state.syncEnabled = pending.syncEnabled == true end
    if finite(pending.windowStart) then state.windowStart = math.max(0, math.min(24, pending.windowStart)) end
    if finite(pending.windowHours) then state.windowHours = math.max(0.1, math.min(23.9, pending.windowHours)) end
end

local function selectedFate(app, state)
    if state.fateIndex < 0 or state.fateIndex >= state.fateCount then return nil end
    local ok, value = app:CheckedCall("World", "World.GetFate", World.GetFate, state.fateIndex + 1)
    return ok and value or nil
end

-- Ground under the player: a segment from 2 yalms above to 50 below.
local function groundUnderPlayer(app)
    local ok, player = app:CheckedCall("World", "World.Raycast", Entities.GetPlayer)
    if not ok or not player then return nil end
    local x, y, z = player:GetPosition()
    if not x then return nil end
    return x, y + 2, z, x, y - 50, z
end

local function formatHit(ok, x, y, z, distance)
    if not ok then return "Unavailable" end
    if x == nil then return "No hit" end
    return string.format("%.2f, %.2f, %.2f  (distance %.2f)", x, y, z, distance)
end

local function describeRange(range)
    return string.format("#%d %s%s at (%.1f, %.1f, %.1f) half (%.1f, %.1f, %.1f)", range.Id, range.Shape,
        range.Active and "" or " (off)", range.X, range.Y, range.Z, range.ScaleX, range.ScaleY, range.ScaleZ)
end

-- The event range values: the count and nearest zone, that zone read again by
-- its ID, the zones the player stands in and a walk point in the nearest one.
local eventRangeQuery = nil
local function refreshEventRanges(app)
    local ok, ranges = app:CheckedCall("World", "World.GetEventRanges", World.GetEventRanges)
    local playerOk, player = app:CheckedCall("World", "World.GetEventRanges", Entities.GetPlayer)
    local px, py, pz
    if playerOk and player then
        px, py, pz = player:GetPosition()
    end
    if not ok or ranges == nil or not px then
        local text = ok and (px and "nil" or "No player") or "Unavailable"
        app.live["world.eventRanges"], app.live["world.eventRange"] = text, text
        app.live["world.inEventRange"], app.live["world.eventRangeWalk"] = text, text
        return
    end
    local nearest, nearestDistance = nil, math.huge
    local inside = {}
    for _, range in ipairs(ranges) do
        local distance = math.sqrt((range.X - px) ^ 2 + (range.Y - py) ^ 2 + (range.Z - pz) ^ 2)
        if distance < nearestDistance then
            nearest, nearestDistance = range, distance
        end
        local inOk, isIn = app:CheckedCall("World", "World.IsInEventRange", World.IsInEventRange, range, px, py, pz)
        if inOk and isIn then
            inside[#inside + 1] = "#" .. range.Id
        end
    end
    app.live["world.eventRanges"] = tostring(#ranges) .. " ranges" .. (nearest and string.format("; nearest %s, %.1f yalms", describeRange(nearest), nearestDistance) or "")
    app.live["world.inEventRange"] = #inside > 0 and table.concat(inside, ", ") or "In none"
    if not nearest then
        app.live["world.eventRange"], app.live["world.eventRangeWalk"] = "No range", "No range"
        return
    end
    local byIdOk, byId = app:CheckedCall("World", "World.GetEventRange", World.GetEventRange, nearest.Id)
    app.live["world.eventRange"] = byIdOk and (byId and describeRange(byId) or "nil") or "Unavailable"
    -- Nil while the addon's navigation queries are all held: asked again next refresh.
    if eventRangeQuery == nil and Navigation and Navigation.CreateQuery then
        eventRangeQuery = Navigation.CreateQuery()
    end
    if not eventRangeQuery then
        app.live["world.eventRangeWalk"] = "No navigation query"
        return
    end
    local walkOk, wx, wy, wz, arrival = app:CheckedCall("World", "World.FindEventRangeWalkPoint", World.FindEventRangeWalkPoint, nearest, eventRangeQuery, px, py, pz, 1)
    app.live["world.eventRangeWalk"] = walkOk and (wx and string.format("%.2f, %.2f, %.2f  arrival %.2f", wx, wy, wz, arrival or 0) or "nil") or "Unavailable"
end

local function refreshContext(app)
    local ok, value = app:CheckedCall("World", "World.GetServerTime", World.GetServerTime)
    app.live["world.serverTime"] = ok and App.Display(value) or "Unavailable"
    ok, value = app:CheckedCall("World", "World.GetHousing", World.GetHousing)
    if ok and value then
        value = string.format("ward %d, plot %d%s", value.Ward, value.Plot, value.IsInWorkshop and ", workshop" or "")
    end
    app.live["world.housing"] = ok and App.Display(value) or "Unavailable"
    ok, value = app:CheckedCall("World", "World.GetWeatherId", World.GetWeatherId)
    app.live["world.weatherId"] = ok and withName(app, "World.GetWeatherId", value, "@Weather") or "Unavailable"
    local hour, minute
    ok, hour, minute = app:CheckedCall("World", "World.GetEorzeaTime", World.GetEorzeaTime)
    app.live["world.eorzeaTime"] = ok and (hour and string.format("%02d:%02d", hour, minute) or "nil") or "Unavailable"
    local x1, y1, z1, x2, y2, z2 = groundUnderPlayer(app)
    app.live["world.raycast"] = x1 and formatHit(app:CheckedCall("World", "World.Raycast",
        World.Raycast, x1, y1, z1, x2, y2, z2)) or "No player"
    refreshEventRanges(app)
    local contextOk, current = app:CheckedCall("World", "World.GetContext", World.GetContext)
    for _, spec in ipairs(contextFields) do
        local memberId = "World.Context." .. spec[1]
        if contextOk and current then
            local fieldOk, fieldValue = app:CheckedCall("World", memberId, readField, current, spec[1])
            app.live["world.context." .. spec[1]] = fieldOk and
                withName(app, memberId, fieldValue, spec[4]) or "Unavailable"
        else
            app.live["world.context." .. spec[1]] = "nil"
        end
    end
end

-- FATE handles name list positions; the selection follows its Fate row ID.
local function rebuildFates(app, state, count)
    local previousFateId = state.fateIds[state.fateIndex + 1]
    local labels, fateIds = {}, {}
    local selectedIndex = -1
    for index = 0, count - 1 do
        local ok, handle = app:CheckedCall("World", "World.GetFate", World.GetFate, index + 1)
        if ok and handle then
            local fateId = readFateField(app, handle, "FateId")
            fateIds[index + 1] = fateId
            labels[index + 1] = tostring(index + 1) .. "  " .. withName(app, "World.GetFate", fateId, "@Fate")
            if fateId == previousFateId then selectedIndex = index end
        else
            labels[index + 1] = tostring(index + 1) .. "  n/a"
        end
    end
    state.fateLabels = count > 0 and labels or { "No FATEs" }
    state.fateIds = fateIds
    state.fateCount = count
    state.fateIndex = selectedIndex >= 0 and selectedIndex or (count > 0 and 0 or -1)
end

local function refreshFates(app, state)
    local countOk, count = app:CheckedCall("World", "World.IterateFates", function()
        local fates = 0
        for _ in World.IterateFates() do fates = fates + 1 end
        return fates
    end)
    app.live["world.fates.IterateFates"] = countOk and (tostring(count) .. " FATEs") or "Unavailable"
    count = countOk and math.min(count, 256) or 0
    -- The list holds at most 256 FATEs and refreshes twice a second, so it is rebuilt each time.
    rebuildFates(app, state, count)
    state.sectionStatus = state.sectionStatus or {}
    state.sectionStatus.fates = count == 0 and "no FATEs here" or nil

    local currentOk, current = app:CheckedCall("World", "World.GetCurrentFate", World.GetCurrentFate)
    local currentFateId = currentOk and current and readFateField(app, current, "FateId") or nil
    app.live["world.fates.GetCurrentFate"] = currentFateId and
        withName(app, "World.GetCurrentFate", currentFateId, "@Fate") or "nil"
    state.subjectNote = currentFateId and ("You are in FATE " .. app.live["world.fates.GetCurrentFate"]) or "You are in no FATE."
    state.currentIndex = -1
    for index = 1, state.fateCount do
        if currentFateId and state.fateIds[index] == currentFateId then
            state.currentIndex = index - 1
            break
        end
    end

    local selected = selectedFate(app, state)
    app.live["world.fates.GetFate"] = selected and
        withName(app, "World.GetFate", readFateField(app, selected, "FateId"), "@Fate") or "nil"
    for _, spec in ipairs(fateFields) do
        local memberId = "World.Fate." .. spec[1]
        local value = "nil"
        if selected then
            local fieldOk, fieldValue = app:CheckedCall("World", memberId, readField, selected, spec[1])
            value = fieldOk and withName(app, memberId, fieldValue, spec[4]) or "Unavailable"
        end
        app.live["world.fate." .. spec[1]] = value
    end
    if selected then
        local positionOk, x, y, z, radius = app:CheckedCall("World", "World.Fate.GetPosition",
            selected.GetPosition, selected)
        app.live["world.fate.GetPosition"] = positionOk and
            (App.Display(x) .. ", " .. App.Display(y) .. ", " .. App.Display(z) .. ", r=" .. App.Display(radius)) or "Unavailable"
        local timeOk, start, duration, finish, remaining = app:CheckedCall("World", "World.Fate.GetTime",
            selected.GetTime, selected)
        app.live["world.fate.GetTime"] = timeOk and
            (App.Display(start) .. ", " .. App.Display(duration) .. ", " .. App.Display(finish) .. ", " ..
            App.Display(remaining)) or "Unavailable"
    else
        app.live["world.fate.GetPosition"] = "nil"
        app.live["world.fate.GetTime"] = "nil"
    end
end

function WorldApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "World" then return end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500
    if app.selectedTabId == "world" then
        refreshContext(app)
    elseif app.selectedTabId == "fates" then
        refreshFates(app, state)
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("World", "Event.World", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventNames) do
        local name = spec[1]
        local memberId = "Event.World." .. name
        local ok, handle = app:CheckedCall("World", memberId, Event.On, Event.World[name], function(...)
            local values = {}
            for index = 1, select("#", ...) do values[index] = App.Display(select(index, ...)) end
            app.live["Event.World." .. name] = #values > 0 and table.concat(values, ", ") or "fired"
        end)
        if not ok or not handle then
            stopMonitoring(app, state)
            return false
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
    return true
end

-- A FATE handle as rows: its fields, position and time.
local function fateResult(app, action, handle)
    if not handle then
        return app:ReturnsResult("World", action, nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, spec in ipairs(fateFields) do
        local memberId = "World.Fate." .. spec[1]
        local ok, value = app:CheckedCall("World", memberId, readField, handle, spec[1])
        App.AddRow(result, "fate." .. spec[1], ok and withName(app, memberId, value, spec[4]) or "n/a")
    end
    local positionOk, x, y, z, radius = app:CheckedCall("World", "World.Fate.GetPosition", handle.GetPosition, handle)
    App.AddRow(result, "fate:GetPosition()", positionOk and
        (App.Display(x) .. ", " .. App.Display(y) .. ", " .. App.Display(z) .. ", r=" .. App.Display(radius)) or "n/a")
    local timeOk, start, duration, finish, remaining = app:CheckedCall("World", "World.Fate.GetTime", handle.GetTime, handle)
    App.AddRow(result, "fate:GetTime()", timeOk and (App.Display(start) .. ", " .. App.Display(duration) .. ", " ..
        App.Display(finish) .. ", " .. App.Display(remaining)) or "n/a")
    return result
end

local function eorzeaWindowResult(app, state)
    local ok, opensAt, closesAt = app:CheckedCall("World", "World.GetEorzeaWindow", World.GetEorzeaWindow, state.windowStart, state.windowHours)
    if not ok then
        return App.FormatResult(opensAt)
    end
    local result = app:ReturnsResult("World", "eorzeaWindow", opensAt, closesAt)
    local serverTime = World.GetServerTime()
    if opensAt and closesAt and serverTime then
        if opensAt <= serverTime then
            App.AddRow(result, "open now", string.format("closes in %d s", closesAt - serverTime))
        else
            App.AddRow(result, "not open", string.format("opens in %d s", opensAt - serverTime))
        end
    end
    return result
end

local housingFields = { "TerritoryId", "WorldId", "Ward", "Plot", "Room", "IsApartment", "IsInWorkshop" }
local function housingResult(app)
    local ok, housing = app:CheckedCall("World", "World.GetHousing", World.GetHousing)
    if not ok then
        return App.FormatResult(housing)
    elseif not housing then
        return app:ReturnsResult("World", "housing", nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(housingFields) do
        App.AddRow(result, field, housing[field])
    end
    return result
end

local gardenBedFields = { "EntityId", "Plot", "Patch", "Bed", "SeedId", "Stage", "NeedsTending" }
local function gardenBedsResult(app)
    local ok, beds = app:CheckedCall("World", "World.GetGardenBeds", World.GetGardenBeds)
    if not ok then
        return App.FormatResult(beds)
    elseif not beds then
        return app:ReturnsResult("World", "gardenBeds", nil)
    end
    local result = App.TableResult(gardenBedFields)
    for _, bed in ipairs(beds) do
        App.AddRow(result, bed.EntityId, bed.Plot, bed.Patch, bed.Bed, bed.SeedId, bed.Stage, bed.NeedsTending)
    end
    return result
end

local furnishingFields = { "FurnitureId", "IsIndoor", "IsUsable", "Plot", "StainId", "X", "Y", "Z", "Rotation" }
local function furnitureResult(app)
    local ok, furniture = app:CheckedCall("World", "World.GetFurniture", World.GetFurniture)
    if not ok then
        return App.FormatResult(furniture)
    elseif not furniture then
        return app:ReturnsResult("World", "furniture", nil)
    end
    local result = App.TableResult(furnishingFields)
    for _, entry in ipairs(furniture) do
        App.AddRow(result, entry.FurnitureId, entry.IsIndoor, entry.IsUsable, entry.Plot, entry.StainId, entry.X, entry.Y, entry.Z, entry.Rotation)
    end
    return result
end

local function plantingResult(app)
    local ok, planting = app:CheckedCall("World", "World.GetPlanting", World.GetPlanting)
    if not ok then
        return App.FormatResult(planting)
    elseif not planting then
        return app:ReturnsResult("World", "planting", nil)
    end
    local result = App.TableResult({ "Field", "ItemId", "Container", "Slot" })
    for _, field in ipairs({ "Soil", "Seed" }) do
        local item = planting[field] or {}
        App.AddRow(result, field, item.ItemId, item.Container, item.Slot)
    end
    for position, choice in ipairs(planting.Choices) do
        local slot = Inventory.GetSlot(choice.Container, choice.Slot)
        App.AddRow(result, "Choice " .. position, slot and slot.ItemId, choice.Container, choice.Slot)
    end
    return result
end

local function selectedWardResult(app)
    local ok, ward = app:CheckedCall("World", "World.GetSelectedWard", World.GetSelectedWard)
    if not ok then
        return App.FormatResult(ward)
    elseif not ward then
        return app:ReturnsResult("World", "selectedWard", nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    App.AddRow(result, "TerritoryId", ward.TerritoryId)
    App.AddRow(result, "Ward", ward.Ward)
    App.AddRow(result, "FreePlots", table.concat(ward.FreePlots, ", "))
    return result
end

local placardFields = { "TerritoryId", "Ward", "Plot" }
local placardSaleFields = { "Price", "IsLottery", "Buyers", "Phase", "PhaseEnds", "Entries", "WinningNumber", "OwnEntry", "Refund", "RefundEnds" }
local function placardResult(app)
    local ok, placard = app:CheckedCall("World", "World.GetPlacard", World.GetPlacard)
    if not ok then
        return App.FormatResult(placard)
    elseif not placard then
        return app:ReturnsResult("World", "placard", nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(placardFields) do
        App.AddRow(result, field, placard[field])
    end
    for _, field in ipairs(placard.Sale and placardSaleFields or {}) do
        App.AddRow(result, "Sale." .. field, placard.Sale[field])
    end
    return result
end

local sharedFateFields = { "TerritoryId", "Rank", "Completed", "Needed", "IsMaxRank" }
local function sharedFatesResult(app)
    local ok, fates = app:CheckedCall("World", "World.GetSharedFates", World.GetSharedFates)
    if not ok then
        return App.FormatResult(fates)
    elseif not fates then
        return app:ReturnsResult("World", "sharedFates", nil)
    end
    local result = App.TableResult(sharedFateFields)
    for _, fate in ipairs(fates) do
        App.AddRow(result, fate.TerritoryId, fate.Rank, fate.Completed, fate.Needed, fate.IsMaxRank)
    end
    return result
end

local function raycastResult(app, state)
    local x1, y1, z1, x2, y2, z2 = state.ray1, state.ray2, state.ray3, state.ray4, state.ray5, state.ray6
    if state.rayFromPlayer then
        x1, y1, z1, x2, y2, z2 = groundUnderPlayer(app)
        if not x1 then
            return "No player position."
        end
    end
    local ok, x, y, z, distance = app:CheckedCall("World", "World.Raycast", World.Raycast, x1, y1, z1, x2, y2, z2)
    if not ok then
        return App.FormatResult(x)
    end
    local result = App.TableResult({ "Return", "Value" })
    App.AddRow(result, "x, y, z", x and string.format("%.2f, %.2f, %.2f", x, y, z) or nil)
    App.AddRow(result, "distance", distance)
    App.AddRow(result, "segment", string.format("%.2f, %.2f, %.2f to %.2f, %.2f, %.2f", x1, y1, z1, x2, y2, z2))
    return result
end

local function weatherForecast(app, periods)
    local result = App.TableResult({ "EorzeaHour", "WeatherId", "StartTime", "UTC" })
    result.empty = "No periods."
    for _, period in ipairs(periods) do
        local secondsOfDay = period.StartTime % 86400
        App.AddRow(result, period.EorzeaHour, withName(app, "World.GetWeatherForecast", period.WeatherId, "@Weather"),
            period.StartTime, string.format("%02d:%02d", math.floor(secondsOfDay / 3600), math.floor(secondsOfDay % 3600 / 60)))
    end
    return result
end

local function aetherCurrents(currents)
    local result = App.TableResult({ "AetherCurrentId", "QuestId", "EObjId", "X", "Y", "Z" })
    result.empty = "No aether currents."
    for _, current in ipairs(currents) do
        App.AddRow(result, current.AetherCurrentId, current.QuestId, current.EObjId, current.X, current.Y, current.Z)
    end
    return result
end

local function npcPlacements(app, placements)
    local result = App.TableResult({ "TerritoryTypeId", "X", "Y", "Z", "Yaw", "Source", "FestivalId", "Layer" })
    result.empty = "No known placements."
    for _, placement in ipairs(placements) do
        App.AddRow(result, withName(app, "World.GetNpcPlacements", placement.TerritoryTypeId, "GetTerritoryName"),
            placement.X, placement.Y, placement.Z, placement.Yaw, placement.Source, placement.FestivalId, placement.Layer)
    end
    return result
end

local function enemySpawns(spawns)
    local result = App.TableResult({ "BNpcNameId", "BNpcBaseId", "Level", "X", "Y", "Z", "Radius", "Observations" })
    result.empty = "No spawns."
    for _, spawn in ipairs(spawns) do
        App.AddRow(result, spawn.BNpcNameId, spawn.BNpcBaseId, tostring(spawn.MinLevel) .. "-" .. tostring(spawn.MaxLevel),
            spawn.X, spawn.Y, spawn.Z, spawn.Radius, spawn.Observations)
    end
    return result
end

local function levelZones(app, zones)
    local result = App.TableResult({ "TerritoryId", "MapId", "EnemyAreas", "EnemyMaxLevel", "FATEs", "TravelSeconds", "Blocked" })
    result.empty = "No zones."
    for _, zone in ipairs(zones) do
        App.AddRow(result, withName(app, "World.FindLevelZones", zone.TerritoryId, "GetTerritoryName"), zone.MapId,
            zone.EnemyAreas, zone.EnemyMaxLevel, #zone.FateIds, zone.TravelSeconds, zone.Blocked)
    end
    return result
end

-- Data calls with a list result, by action.
local listResults = {
    GetWeatherForecast = function(app, value) return weatherForecast(app, value) end,
    GetAetherCurrents = function(_, value) return aetherCurrents(value) end,
    GetNpcPlacements = function(app, value) return npcPlacements(app, value) end,
    GetEnemySpawns = function(_, value) return enemySpawns(value) end,
    GetMapEnemySpawns = function(_, value) return enemySpawns(value) end,
    FindEnemySpawns = function(_, value) return enemySpawns(value) end,
}

-- Names for the ID a data call returns.
local returnNames = { GetWeatherAt = "@Weather", GetEnemyNameId = "@BNpcName" }

local function runDataMethod(app, state, action)
    local ok, value
    if spawnMethods[action] then
        -- FindEnemySpawns also takes the level range; 0 leaves a bound open.
        local minLevel = state.minLevel > 0 and state.minLevel or nil
        local maxLevel = state.maxLevel > 0 and state.maxLevel or nil
        ok, value = app:CheckedCall("World", "World." .. action, World[action], state.rowId, minLevel, maxLevel)
    else
        ok, value = app:CheckedCall("World", "World." .. action, World[action], state.rowId)
    end
    if not ok then
        return App.FormatResult(value)
    end
    if listResults[action] and value then
        return listResults[action](app, value)
    end
    return app:ReturnsResult("World", action, withName(app, "World." .. action, value, returnNames[action]))
end

function WorldApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    if action == "eorzeaWindow" then
        state.lastResult = eorzeaWindowResult(app, state)
        return
    end
    -- The subject button only selects; GetCurrentFate's run also shows the FATE.
    if action == "selectCurrent" or action == "selectCurrentFate" then
        if state.currentIndex >= 0 then
            state.fateIndex = state.currentIndex
            state.nextRefreshAt = 0
        end
        if action == "selectCurrentFate" then
            return
        end
        local ok, current = app:CheckedCall("World", "World.GetCurrentFate", World.GetCurrentFate)
        state.lastResult = ok and fateResult(app, action, current) or App.FormatResult(current)
        return
    end
    if action == "selectAt" then
        state.lastResult = fateResult(app, action, selectedFate(app, state))
        return
    end
    if action == "housing" then
        state.lastResult = housingResult(app)
        return
    end
    if action == "planting" then
        state.lastResult = plantingResult(app)
        return
    end
    if action == "selectedWard" then
        state.lastResult = selectedWardResult(app)
        return
    end
    if action == "sharedFates" then
        state.lastResult = sharedFatesResult(app)
        return
    end
    if action == "requestSharedFates" then
        local ok, submitted, status = app:CheckedCall("World", "World.RequestSharedFates", World.RequestSharedFates)
        state.lastResult = ok and app:ReturnsResult("World", action, submitted, status) or App.FormatResult(submitted)
        return
    end
    if action == "gardenBeds" then
        state.lastResult = gardenBedsResult(app)
    elseif action == "furniture" then
        state.lastResult = furnitureResult(app)
        return
    end
    if action == "raycast" then
        state.lastResult = raycastResult(app, state)
        return
    end
    if action == "levelSync" then
        local selected = selectedFate(app, state)
        if not selected then
            state.lastResult = "Choose a FATE above."
            return
        end
        local ok, submitted, status = app:CheckedCall("World", "World.SetFateLevelSync",
            World.SetFateLevelSync, readFateField(app, selected, "FateId"), state.syncEnabled)
        state.lastResult = ok and app:ReturnsResult("World", action, submitted, status) or App.FormatResult(submitted)
        return
    end
    if action == "FindLevelZones" then
        -- 0 as the highest level: no upper bound.
        local maxLevel = state.maxLevel > 0 and state.maxLevel or 100
        local ok, zones, reason = app:CheckedCall("World", "World.FindLevelZones", World.FindLevelZones, state.minLevel, maxLevel, nil, true)
        if not ok then
            state.lastResult = App.FormatResult(zones)
        elseif not zones then
            state.lastResult = app:ReturnsResult("World", action, zones, reason)
        else
            state.lastResult = levelZones(app, zones)
        end
        return
    end
    if dataMethods[action] then
        state.lastResult = runDataMethod(app, state, action)
    end
end

-- What the rows of the FATEs section describe, and the inputs of each call.
group.subjects = {
    fates = {
        { key = "fateIndex", label = "FATE", type = "choice", optionsKey = "fateLabels",
            tooltip = "The FATE the rows below show" },
        { key = "selectCurrentFate", label = "Select current FATE", type = "button", action = "selectCurrentFate" },
    },
}
group.subjectNote = "subjectNote"
group.monitor = { action = "monitor", stateKey = "monitoring" }

local minLevelInput = { key = "minLevel", label = "minLevel", type = "int", tooltip = "0: no lower bound" }
local maxLevelInput = { key = "maxLevel", label = "maxLevel", type = "int", tooltip = "0: no upper bound" }
local rayInputs = { { key = "rayFromPlayer", label = "from player", type = "bool",
    tooltip = "Cast down from 2 yalms above you to 50 below; off uses the points below" } }
for index, label in ipairs({ "x1", "y1", "z1", "x2", "y2", "z2" }) do
    rayInputs[#rayInputs + 1] = { key = "ray" .. index, label = label, type = "float" }
end
group.inputs = {
    eorzeaWindow = {
        { key = "windowStart", label = "startHour", type = "float", tooltip = "0 to 24" },
        { key = "windowHours", label = "durationHours", type = "float", tooltip = "More than 0 and below 24" },
    },
    raycast = rayInputs,
    selectAt = { { key = "fateNumber", label = "index", type = "int", tooltip = "The FATE chosen above, from 1",
        get = function(state) return state.fateIndex + 1 end } },
    levelSync = { { key = "syncEnabled", label = "enabled", type = "bool" } },
    FindLevelZones = { minLevelInput, maxLevelInput },
}
for method, spec in pairs(dataMethods) do
    local inputs = { { key = "rowId", label = spec.argument, type = "int", tooltip = spec.sheet .. " row ID" } }
    if method == "FindEnemySpawns" then
        inputs[2] = minLevelInput
        inputs[3] = maxLevelInput
    end
    group.inputs[method] = inputs
end

function WorldApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.create = WorldApiExplorer.Create
group.apply = WorldApiExplorer.Apply
group.refresh = WorldApiExplorer.Refresh
group.execute = WorldApiExplorer.Execute
group.dispose = WorldApiExplorer.Dispose
end
