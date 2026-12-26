-- Workshop: Free Company submarines. The vessels, the sector progress and the
-- parts are read inside the company's house; everything else is static data and
-- math of API-Lib.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
WorkshopApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Workshop", icon = Icons.Anchor or Icons.Ship or Icons.Cube,
    source = "FFXIVMinion.d.lua / Workshop",
    summary = "Registered submarines, sectors, builds, voyage routes and parts.",
    tabs = {
        { id = "data", label = "Data" },
    },
    members = {},
}

local function add(id, name, kind, signature, summary, parameters, returns, action)
    local member = {
        tab = "data", id = id, name = name, kind = kind,
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, staticData = true,
    }
    group.members[#group.members + 1] = member
    return member
end

-- Live state of the workshop, not sheet data.
local function addLive(...)
    local member = add(...)
    member.staticData = nil
    member.role = "functions"
end

addLive("Workshop.GetSubmarines", "GetSubmarines", "function", "Workshop.GetSubmarines(): Api.Workshop.Submarine[]?",
    "The company's registered submarines: rank, status, return time, exp, parts, voyage and stats.", nil,
    { row("submarines", "Api.Workshop.Submarine[]?", "New list; nil outside the company workshop and until the voyage control panel listed the vessels once.") }, "GetSubmarines")
addLive("Workshop.GetSectorProgress", "GetSectorProgress", "function",
    "Workshop.GetSectorProgress(): { Unlocked: table<integer, boolean>, Explored: table<integer, boolean> }?",
    "The sectors the company has unlocked and explored, by SubmarineExploration row ID.", nil,
    { row("progress", "{ Unlocked, Explored }?", "New sets; nil outside the company workshop.") }, "GetSectorProgress")

local buildInput = row("build", "Api.Workshop.Build", "Built here from the partIds and rank inputs with Workshop.GetBuild.")

add("Workshop.GetSector", "GetSector", "function", "Workshop.GetSector(sectorId: integer): Api.Workshop.Sector?",
    "A voyage sector with its sheet values, unlock parent and breakpoints. API-Lib.",
    { row("sectorId", "integer", "SubmarineExploration row ID.") },
    { row("sector", "Api.Workshop.Sector?", "New table; nil for an unknown sector or a starting point.") }, "GetSector")
add("Workshop.GetSectors", "GetSectors", "function", "Workshop.GetSectors(mapId: integer): Api.Workshop.Sector[]",
    "The sectors of a map in row order. API-Lib.",
    { row("mapId", "integer", "SubmarineMap row ID.") },
    { row("sectors", "Api.Workshop.Sector[]", "New list; empty for an unknown map.") }, "GetSectors")
add("Workshop.GetMaxRank", "GetMaxRank", "function", "Workshop.GetMaxRank(): integer?",
    "The submarine rank cap. API-Lib.", nil,
    { row("rank", "integer?", "Last SubmarineRank row with a capacity.") }, "GetMaxRank")
add("Workshop.GetBuild", "GetBuild", "function", "Workshop.GetBuild(partIds: integer[], rank: integer): Api.Workshop.Build?",
    "Stats of four parts plus the rank's bonuses. API-Lib.",
    { row("partIds", "integer[]", "Four SubmarinePart row IDs."), row("rank", "integer", "Submarine rank.") },
    { row("build", "Api.Workshop.Build?", "Rank, Surveillance, Retrieval, Speed, Range, Favor; nil when a row is missing.") }, "GetBuild")
add("Workshop.GetRoute", "GetRoute", "function", "Workshop.GetRoute(sectorIds: integer[], build: Api.Workshop.Build): Api.Workshop.Route?, string?",
    "Shortest visiting order of 1 to 5 sectors of one map with distance, duration, fuel and exp. The same values as the game's voyage planner. API-Lib.",
    { row("sectorIds", "integer[]", "Sector IDs of one map."), buildInput },
    { row("route", "Api.Workshop.Route?", "Map, Sectors, Distance, Duration (s), Fuel, Exp, InRange."), row("reason", "string?", "Why the set is invalid.") }, "GetRoute")
add("Workshop.GetSectorValue", "GetSectorValue", "function", "Workshop.GetSectorValue(sectorId: integer, build: Api.Workshop.Build): number, boolean",
    "Expected gil of one visit from the community loot table and the known prices. API-Lib.",
    { row("sectorId", "integer", "SubmarineExploration row ID."), buildInput },
    { row("value", "number", "Expected gil."), row("known", "boolean", "An item of it has a market price.") }, "GetSectorValue")
add("Workshop.ChooseRoute", "ChooseRoute", "function", "Workshop.ChooseRoute(vessel: Api.Workshop.Vessel): Api.Workshop.Route?, string?",
    "The next voyage without settings: unlock, exp, value or salvage. The panel passes the Unlocked input as the unlocked sectors. API-Lib.",
    { row("vessel", "Api.Workshop.Vessel", "Rank, Build, Unlocked, optional Maps and Fuel.") },
    { row("route", "Api.Workshop.Route?", "With Reason and, for value, Value."), row("reason", "string?", "Why none fits.") }, "ChooseRoute")
addLive("Workshop.GetParts", "GetParts", "function", "Workshop.GetParts(vessel: integer): Api.Workshop.Part[]?",
    "A registered submarine's four parts from the house inventory; only inside the company's house. API-Lib.",
    { row("vessel", "integer", "Registration slot, 1 to 4.") },
    { row("parts", "Api.Workshop.Part[]?", "ItemId, PartId, Slot, Condition (0 to 1), RepairMaterials; nil while a part is missing.") }, "GetParts")
add("Workshop.FuelItemId", "FuelItemId", "property", "Workshop.FuelItemId: integer",
    "Ceruleum tank Item ID. API-Lib.", nil, { row("itemId", "integer", "10155.") }, "FuelItemId")
add("Workshop.RepairItemId", "RepairItemId", "property", "Workshop.RepairItemId: integer",
    "Magitek repair materials Item ID. API-Lib.", nil, { row("itemId", "integer", "10373.") }, "RepairItemId")

ApiExplorerRegistry.Register(group)

-- "1, 2, 3" -> { 1, 2, 3 }
local function parseIds(text)
    local ids = {}
    for number in tostring(text or ""):gmatch("%d+") do
        ids[#ids + 1] = tonumber(number)
    end
    return ids
end

-- "5111 (Iron Ore)", or the bare ID when the item has no name.
local function itemText(itemId)
    local name = itemId and Items.GetItemName(itemId)
    return name and (tostring(itemId) .. " (" .. name .. ")") or itemId
end

function WorkshopApiExplorer.Create(app, state)
    state.sectorId = 1
    state.mapId = 1
    state.vessel = 1
    state.rank = 1
    -- Shark-class hull, stern, bow and bridge.
    state.partsText = "1, 2, 3, 4"
    state.sectorsText = "1, 2"
    state.lastResult = ""
end

function WorkshopApiExplorer.Apply(app, state, pending)
    if pending.sectorId ~= nil then
        state.sectorId = math.max(0, math.min(65535, pending.sectorId))
    end
    if pending.mapId ~= nil then
        state.mapId = math.max(0, math.min(255, pending.mapId))
    end
    if pending.vessel ~= nil then
        state.vessel = math.max(1, math.min(4, pending.vessel))
    end
    if pending.rank ~= nil then
        state.rank = math.max(1, math.min(255, pending.rank))
    end
    if type(pending.partsText) == "string" then
        state.partsText = pending.partsText:sub(1, 64)
    end
    if type(pending.sectorsText) == "string" then
        state.sectorsText = pending.sectorsText:sub(1, 128)
    end
end

local function stateBuild(state)
    local build = Workshop.GetBuild(parseIds(state.partsText), state.rank)
    if not build then
        error("Workshop.GetBuild: no build for these parts and rank", 0)
    end
    return build
end

local sectorFields = { "Id", "Map", "Letter", "Name", "Rank", "Exp", "SurveyMinutes", "SurveyDistance", "Fuel",
    "X", "Y", "Z", "UnlockedBy" }
local buildFields = { "Rank", "Surveillance", "Retrieval", "Speed", "Range", "Favor" }
local routeFields = { "Map", "Sectors", "Distance", "Duration", "Fuel", "Exp", "InRange", "Reason", "Value" }

-- A field as shown in a cell: a list of IDs joined, a record as its fields.
local function cell(value)
    if type(value) ~= "table" then
        return value
    end
    local parts = {}
    if #value > 0 then
        for index, entry in ipairs(value) do
            parts[index] = App.Display(entry)
        end
    else
        for name, entry in pairs(value) do
            parts[#parts + 1] = tostring(name) .. "=" .. App.Display(entry)
        end
        table.sort(parts)
    end
    return table.concat(parts, ", ")
end

local function recordResult(record, fields)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(fields) do
        App.AddRow(result, field, cell(record[field]))
    end
    return result
end

local function routeResult(route, reason)
    local result = route and recordResult(route, routeFields) or App.TableResult({ "Field", "Value" })
    if not route then
        App.AddRow(result, "route", nil)
    end
    App.AddRow(result, "reason", reason)
    return result
end

local function countSet(set)
    local count = 0
    for _ in pairs(set) do
        count = count + 1
    end
    return count
end

-- Each call with the state's inputs, and how its return values are shown.
local calls = {
    GetSubmarines = function(state, app)
        local submarines = Workshop.GetSubmarines()
        if not submarines then
            return app:ReturnsResult("Workshop", "GetSubmarines", nil)
        end
        local fields = { "Slot", "Name", "Rank", "Status", "ReturnTime", "Exp", "NextExp", "Parts", "Sectors", "Build" }
        local result = App.TableResult(fields)
        result.empty = "No registered submarine."
        for _, submarine in ipairs(submarines) do
            local row = App.AddRow(result)
            for index, field in ipairs(fields) do
                row[index] = App.Display(cell(submarine[field]))
            end
        end
        return result
    end,
    GetSectorProgress = function(state, app)
        local progress = Workshop.GetSectorProgress()
        if not progress then
            return app:ReturnsResult("Workshop", "GetSectorProgress", nil)
        end
        local result = App.TableResult({ "Field", "Sectors" })
        App.AddRow(result, "Unlocked", countSet(progress.Unlocked))
        App.AddRow(result, "Explored", countSet(progress.Explored))
        return result
    end,
    GetSector = function(state)
        local sector = Workshop.GetSector(state.sectorId)
        if not sector then
            return nil
        end
        local fields = {}
        for index, field in ipairs(sectorFields) do
            fields[index] = field
        end
        fields[#fields + 1] = "Breakpoints"
        return recordResult(sector, fields)
    end,
    GetSectors = function(state)
        local result = App.TableResult(sectorFields)
        result.empty = "No sectors on this map."
        for _, sector in ipairs(Workshop.GetSectors(state.mapId)) do
            local row = App.AddRow(result)
            for index, field in ipairs(sectorFields) do
                row[index] = App.Display(sector[field])
            end
        end
        return result
    end,
    GetMaxRank = function(state, app)
        return app:ReturnsResult("Workshop", "GetMaxRank", Workshop.GetMaxRank())
    end,
    GetBuild = function(state, app)
        local build = Workshop.GetBuild(parseIds(state.partsText), state.rank)
        return build and recordResult(build, buildFields) or app:ReturnsResult("Workshop", "GetBuild", nil)
    end,
    GetRoute = function(state)
        return routeResult(Workshop.GetRoute(parseIds(state.sectorsText), stateBuild(state)))
    end,
    GetSectorValue = function(state, app)
        return app:ReturnsResult("Workshop", "GetSectorValue", Workshop.GetSectorValue(state.sectorId, stateBuild(state)))
    end,
    ChooseRoute = function(state)
        return routeResult(Workshop.ChooseRoute({ Rank = state.rank, Build = stateBuild(state), Unlocked = parseIds(state.sectorsText) }))
    end,
    GetParts = function(state, app)
        local parts = Workshop.GetParts(state.vessel)
        if not parts then
            return app:ReturnsResult("Workshop", "GetParts", nil)
        end
        local result = App.TableResult({ "Slot", "PartId", "ItemId", "Condition", "RepairMaterials" })
        for _, part in ipairs(parts) do
            App.AddRow(result, part.Slot, part.PartId, itemText(part.ItemId), part.Condition, part.RepairMaterials)
        end
        return result
    end,
    FuelItemId = function(state, app)
        return app:ReturnsResult("Workshop", "FuelItemId", itemText(Workshop.FuelItemId))
    end,
    RepairItemId = function(state, app)
        return app:ReturnsResult("Workshop", "RepairItemId", itemText(Workshop.RepairItemId))
    end,
}

function WorkshopApiExplorer.Execute(app, state, action)
    local call = calls[action]
    if not call then
        return
    end
    local ok, result = app:CheckedCall("Workshop", "Workshop." .. action, call, state, app)
    if not ok then
        state.lastResult = App.FormatResult(result)
    else
        state.lastResult = result or app:ReturnsResult("Workshop", action, nil)
    end
end

local inputs = {
    sector = { key = "sectorId", label = "sectorId", type = "int", tooltip = "SubmarineExploration row ID" },
    map = { key = "mapId", label = "mapId", type = "int", tooltip = "SubmarineMap row ID" },
    vessel = { key = "vessel", label = "vessel", type = "int", tooltip = "Registration slot, 1 to 4" },
    parts = { key = "partsText", label = "partIds", type = "text", hint = "1, 2, 3, 4",
        tooltip = "Four SubmarinePart row IDs: hull, stern, bow, bridge" },
    rank = { key = "rank", label = "rank", type = "int", tooltip = "Submarine rank" },
    sectors = { key = "sectorsText", label = "sectorIds", type = "text", hint = "1, 2", tooltip = "1 to 5 sector IDs of one map" },
    unlocked = { key = "sectorsText", label = "Unlocked", type = "text", hint = "1, 2", tooltip = "Unlocked sector IDs" },
}
group.inputs = {
    GetSector = { inputs.sector },
    GetSectors = { inputs.map },
    GetParts = { inputs.vessel },
    GetBuild = { inputs.parts, inputs.rank },
    GetRoute = { inputs.sectors, inputs.parts, inputs.rank },
    GetSectorValue = { inputs.sector, inputs.parts, inputs.rank },
    ChooseRoute = { inputs.unlocked, inputs.parts, inputs.rank },
}

group.create = WorkshopApiExplorer.Create
group.apply = WorkshopApiExplorer.Apply
group.execute = WorkshopApiExplorer.Execute
end
