-- World recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Joining a FATE's level sync is a function you
-- call.
do
ApiExplorerRegistry.AddRecipes("World", [[
World describes where and when the player is: zone, map, world and instance, server time and
Eorzea time, weather now and forecast, active FATEs, event ranges of the loaded layouts and a
collision raycast. Static helpers (API-Lib) tell where NPCs stand, where enemies were seen, which
zones suit a level, and the aether currents of a zone. Most tasks start with `World.GetContext()`
(TerritoryTypeId, MapId; nil while loading) and `World.IterateFates()`.]], {
    {
        id = "WhereAndWhen",
        title = "Describe the zone, time and weather",
        summary = "The zone, map, world, data center and region names, server and Eorzea time, the weather now and the next periods, and an Eorzea time window.",
        uses = { "World.GetContext", "World.GetServerTime", "World.GetWeatherId", "World.GetTerritoryName", "World.GetMapName",
            "World.GetWorldDataCenterName", "World.GetWorldRegionName", "World.GetEorzeaTime", "World.GetEorzeaWindow",
            "World.GetWeatherAt", "World.GetWeatherForecast" },
        safe = true,
        needs = "character",
        expect = "^Territory %d+",
        example = [[
local context = World.GetContext()
local territoryId = context.TerritoryTypeId
log(string.format("Territory %d (%s), map %s (%s), world %s in %s, %s; sanctuary %s, flying off %s", territoryId,
    tostring(World.GetTerritoryName(territoryId)), tostring(context.MapId), tostring(World.GetMapName(context.MapId)),
    tostring(context.CurrentWorldId), tostring(World.GetWorldDataCenterName(context.CurrentWorldId)),
    tostring(World.GetWorldRegionName(context.CurrentWorldId)), tostring(context.InSanctuary),
    tostring(context.FlyingDisabled)))
local now = World.GetServerTime()
local hour, minute = World.GetEorzeaTime(now)
local opensAt, closesAt = World.GetEorzeaWindow(6, 4, now) -- 06:00 to 10:00 Eorzea time, every Eorzea day
log(string.format("Server %s, Eorzea %02d:%02d; the 6-10 window opens in %s s, closes in %s s", tostring(now), hour or 0,
    minute or 0, tostring(opensAt and opensAt - now), tostring(closesAt and closesAt - now)))
local forecast = {}
for _, period in ipairs(World.GetWeatherForecast(territoryId, 3, now) or {}) do
    forecast[#forecast + 1] = period.EorzeaHour .. ":00 weather " .. period.WeatherId
end
log(string.format("Weather %s (computed %s); next: %s", tostring(World.GetWeatherId()),
    tostring(World.GetWeatherAt(territoryId, now)), table.concat(forecast, ", ")))]],
    },
    {
        id = "Housing",
        title = "Tell the house you are in",
        summary = "The ward, plot and room, and whether it is your Free Company's estate or its workshop.",
        uses = { "World.GetHousing", "Player.GetFreeCompany" },
        safe = true,
        needs = "character",
        expect = "^Housing: ",
        example = [[
local housing = World.GetHousing() -- nil outside housing areas
local company = Player.GetFreeCompany()
local estate = company and company.Estate -- nil without one
local own = housing and estate and housing.TerritoryId == estate.TerritoryId and housing.Ward == estate.Ward
    and housing.Plot == estate.Plot or false
log("Housing: " .. (housing and string.format("ward %d, plot %d, room %d, workshop %s, own company's estate %s",
    housing.Ward, housing.Plot, housing.Room, tostring(housing.IsInWorkshop), tostring(own)) or "not in a housing area"))]],
    },
    {
        id = "GardenBeds",
        title = "Read the garden beds",
        summary = "The planted beds around you in a housing ward: plot, patch, bed, crop, and whether they are ready or need tending.",
        uses = { "World.GetGardenBeds" },
        safe = true,
        needs = "character",
        expect = "^Garden",
        example = [[
local RIPE = 4 -- the last growth stage
local beds = World.GetGardenBeds() -- nil outside a housing ward
if not beds then
    log("Garden beds: not in a housing ward")
    return
end
log(string.format("Garden beds: %d around", #beds))
for _, bed in ipairs(beds) do
    if bed.SeedId ~= 0 then
        local crop = GameData.GetCachedRow("GardeningSeed", bed.SeedId).Item
        log(string.format("Plot %d, patch %d, bed %d: %s, %s", bed.Plot, bed.Patch, bed.Bed, tostring(Items.GetItemName(crop)),
            bed.NeedsTending and "needs tending" or bed.Stage == RIPE and "ready to be harvested" or "growing, stage " .. bed.Stage))
    end
end]],
    },
    {
        id = "Furniture",
        title = "List the placed furniture",
        summary = "Counts the furnishings of the house, or of the plot you stand on, by item.",
        uses = { "World.GetFurniture", "World.GetHousing" },
        safe = true,
        needs = "character",
        expect = "^Furniture",
        example = [[
local housing = World.GetHousing()
local plot = housing and housing.Plot > 0 and housing.Plot or nil -- 0 on the street
local furniture = World.GetFurniture(plot)
if not furniture then
    log("Furniture: not in a housing area")
    return
end
local count = {}
for _, entry in ipairs(furniture) do
    local sheet = entry.IsIndoor and "HousingFurniture" or "HousingYardObject"
    local itemId = GameData.GetCachedRow(sheet, entry.FurnitureId).Item
    count[itemId] = (count[itemId] or 0) + 1
end
log(string.format("Furniture: %d placed", #furniture))
for itemId, number in pairs(count) do
    log(string.format("%d x %s", number, tostring(Items.GetItemName(itemId))))
end]],
    },
    {
        id = "Fates",
        title = "List the active FATEs",
        summary = "Each FATE with state, progress, position, radius and time left, and the one you are in with its level sync.",
        uses = { "World.IterateFates", "World.GetFate", "World.GetCurrentFate", "Api.World.Fate:GetPosition",
            "Api.World.Fate:GetTime" },
        safe = true,
        needs = "character",
        expect = "^FATEs: %d+",
        example = [[
local lines = {}
for _, fate in World.IterateFates() do
    local x, _, z, radius = fate:GetPosition()
    local _, _, _, remaining = fate:GetTime()
    lines[#lines + 1] = string.format("%d state %s %d%% at %.0f, %.0f r %.0f, %s s left", fate.FateId, tostring(fate.State),
        fate.Progress or 0, x or 0, z or 0, radius or 0, tostring(remaining and math.floor(remaining)))
end
log(string.format("FATEs: %d %s", #lines, table.concat(lines, "; ")))
local first, current = World.GetFate(1), World.GetCurrentFate()
log(string.format("First %s; mine %s, synced %s, can sync %s", tostring(first and first.FateId),
    tostring(current and current.FateId), tostring(current and current.IsLevelSynced), tostring(current and current.CanLevelSync)))]],
    },
    {
        id = "FateSync",
        title = "Level sync to the current FATE",
        summary = "A function that syncs to the FATE you stand in when the game offers it.",
        uses = { "World.GetCurrentFate", "World.SetFateLevelSync" },
        example = [[
local function SyncToFate()
    local fate = World.GetCurrentFate()
    if not fate or not fate.CanLevelSync or fate.IsLevelSynced then
        return false, "nothing to sync"
    end
    return World.SetFateLevelSync(fate.FateId, true)
end]],
    },
    {
        id = "Raycast",
        title = "Check for a wall or the ground",
        summary = "A collision ray from the player's chest forward 10 yalms, and one straight down to find the ground.",
        uses = { "World.Raycast" },
        safe = true,
        needs = "character",
        expect = "^Raycast: ",
        example = [[
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
local heading = player.Rotation -- forward is (sin, cos) in X and Z
local ahead = { x + math.sin(heading) * 10, y + 1, z + math.cos(heading) * 10 }
local _, _, _, wallDistance = World.Raycast(x, y + 1, z, ahead[1], ahead[2], ahead[3])
local _, groundY = World.Raycast(x, y + 2, z, x, y - 50, z)
log(string.format("Raycast: wall %s yalms ahead, ground at %s (feet %.1f)", tostring(wallDistance and string.format("%.1f",
    wallDistance)), tostring(groundY and string.format("%.1f", groundY)), y))]],
    },
    {
        id = "EventRanges",
        title = "Find the event ranges around you",
        summary = "The loaded event ranges, the nearest active one by ID, whether you stand in it, and a reachable point inside to walk to.",
        uses = { "World.GetEventRanges", "World.GetEventRange", "World.IsInEventRange" },
        safe = true,
        needs = "character",
        expect = "^Event ranges: %d+",
        example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
local ranges = World.GetEventRanges() or {}
local nearest, best
for _, range in ipairs(ranges) do
    local distance = math.sqrt((range.X - x) ^ 2 + (range.Z - z) ^ 2)
    if range.Active and (not best or distance < best) then
        nearest, best = range, distance
    end
end
log(string.format("Event ranges: %d, nearest active %s (%s) at %s yalms", #ranges, tostring(nearest and nearest.Id),
    tostring(nearest and nearest.Shape), tostring(best and math.floor(best))))
if nearest then
    local again = World.GetEventRange(nearest.Id) -- by its layout ID, as quest data names it
    log("Inside it: " .. tostring(World.IsInEventRange(again, x, y, z, 0.5)))
end]],
    },
    {
        id = "WalkIntoRange",
        title = "Walk into an event range",
        summary = "A function that finds a reachable point inside a range with your addon's navigation query and walks there.",
        uses = { "World.GetEventRange", "World.FindEventRangeWalkPoint" },
        example = [[
-- query: from Navigation.CreateQuery(); controller: Navigation.CreateController().
local function WalkIntoRange(rangeId, query, controller)
    local range = World.GetEventRange(rangeId)
    if not range then
        return false, "range not loaded"
    end
    local px, py, pz = Entities.GetPlayer():GetPosition()
    local x, y, z, arrival = World.FindEventRangeWalkPoint(range, query, px, py, pz, 0.5)
    if not x then
        return false, "no reachable point inside"
    end
    controller:GetQuery():SetArrivalRadius(arrival)
    return controller:NavigateTo(x, y, z)
end]],
    },
    {
        id = "EnemiesAndZones",
        title = "Find enemies and zones for a level",
        summary = "Observed enemy areas in this zone for your level, where the target's kind was seen, hunt marks, and the zones that suit your level.",
        uses = { "World.FindEnemySpawns", "World.GetMapEnemySpawns", "World.GetEnemySpawns", "World.GetEnemyNameId",
            "World.IsNotoriousMonster", "World.FindLevelZones" },
        safe = true,
        needs = "routes",
        expect = "^Enemy areas here: %d+",
        example = [[
local player = Entities.GetPlayer()
local context = World.GetContext()
local level = player.Level
local here = World.FindEnemySpawns(context.TerritoryTypeId, level - 2, level + 2) or {}
log(string.format("Enemy areas here: %d for levels %d-%d of %d on the map", #here, level - 2, level + 2,
    #(World.GetMapEnemySpawns(context.MapId) or {})))
local target = Target.Get()
local nameId = target and target.BaseId and World.GetEnemyNameId(target.BaseId)
if nameId then
    log(string.format("Target kind %d: %d areas, hunt mark %s", nameId, #(World.GetEnemySpawns(nameId) or {}),
        tostring(World.IsNotoriousMonster(nameId))))
end
local zones, reason = World.FindLevelZones(level - 2, level + 2)
local first = zones and zones[1]
log(string.format("Zones for my level: %s; first %s at %s s", zones and #zones or tostring(reason),
    tostring(first and World.GetTerritoryName(first.TerritoryId)), tostring(first and first.TravelSeconds)))]],
    },
    {
        id = "NpcsAndCurrents",
        title = "Find where NPCs stand and the aether currents",
        summary = "Where the nearest event NPC with placement data stands, whether it has a curated shop placement, and this zone's aether currents.",
        uses = { "World.GetNpcPlacements", "World.GetCuratedNpcPlacement", "World.GetAetherCurrents" },
        safe = true,
        needs = "character",
        expect = "^NPC %d+: %d+ placements",
        example = [[
-- The nearest event NPC (within 50 yalms) whose ENpcBase row has placement data.
local query = Entities.CreateQuery()
query:Add(EntityValue.ObjectKind, ValueCompare.Equal, ObjectKind.EventNpc)
query:Add(EntityValue.Distance3D, ValueCompare.Less, 50)
local npcId, placements, nearest = nil, nil, math.huge
local px, _, pz = Entities.GetPlayer():GetPosition()
for npc in Entities.Iterate(query) do
    local x, _, z = npc:GetPosition()
    local distance = x and ((x - px) ^ 2 + (z - pz) ^ 2) or math.huge
    local found = npc.BaseId and World.GetNpcPlacements(npc.BaseId)
    if found and #found > 0 and distance < nearest then
        npcId, placements, nearest = npc.BaseId, found, distance
    end
end
if not npcId then
    log("NPC 0: 0 placements (no event NPC with placement data nearby)")
else
    local curated = World.GetCuratedNpcPlacement(npcId, "shop") -- nil unless hand-maintained
    local first = placements[1]
    log(string.format("NPC %d: %d placements, first in territory %d at %.0f, %.0f (%s); curated shop %s", npcId,
        #placements, first.TerritoryTypeId, first.X, first.Z, first.Source, tostring(curated ~= nil)))
end
local territoryId = World.GetContext().TerritoryTypeId
log(string.format("Aether currents in territory %d: %d", territoryId, #World.GetAetherCurrents(territoryId)))]],
    },
    {
        id = "SharedFateRanks",
        title = "List the Shared FATE ranks",
        summary = "Lists the zones whose Shared FATE rank can still rise and asks the server for fresh values.",
        uses = { "World.GetSharedFates", "World.RequestSharedFates", "World.GetTerritoryName" },
        safe = true,
        expect = "^Shared FATEs: ",
        example = [[
-- Nil until the Shared FATE window was opened once after login:
-- GameGUI.RunMainCommand(84) opens it, GameGUI.CloseSharedFates() closes it.
local fates = World.GetSharedFates()
if not fates then
    log("Shared FATEs: not loaded")
else
    local open = {}
    for _, fate in ipairs(fates) do
        if not fate.IsMaxRank then
            open[#open + 1] = string.format("%s rank %d, %d of %d", World.GetTerritoryName(fate.TerritoryId),
                fate.Rank, fate.Completed, fate.Needed)
        end
    end
    log(string.format("Shared FATEs: %d of %d zones open. %s", #open, #fates, open[1] or ""))
    World.RequestSharedFates() -- the new values arrive about a second later
end]],
    },
    {
        id = "FreePlots",
        title = "Look for free plots in every ward",
        summary = "A step function that goes through a residential district's ward list and collects the plots without an owner.",
        uses = { "GameGUI.SelectWard", "World.GetSelectedWard", "GameGUI.CloseWardList" },
        example = [[
-- With the ward list open: a city aetheryte's "Residential District Aethernet",
-- then the choice to go to a specified ward.
local WARDS = 30
local ward, askedAt = 0, nil
local free = {} -- [ward] = plot numbers

-- Call it on every update. Returns the finished table, else nil.
local function ScanWards()
    if askedAt and MonotonicNow() - askedAt < 1000 then
        return nil -- the ward's plots follow the server's answer
    end
    if askedAt then
        local shown = World.GetSelectedWard()
        if not shown then
            return free -- the list was closed
        end
        if shown.Ward == ward and #shown.FreePlots > 0 then
            free[ward] = shown.FreePlots
        end
    end
    if ward == WARDS then
        GameGUI.CloseWardList()
        return free
    end
    ward, askedAt = ward + 1, MonotonicNow()
    GameGUI.SelectWard(ward)
    return nil
end]],
    },
    {
        id = "ReadPlacard",
        title = "Read a plot's placard",
        summary = "Price, buyers and lottery of the placard you have open, and the size of the plot.",
        uses = { "World.GetPlacard", "World.GetTerritoryName", "World.GetServerTime", "GameData.GetCachedRow" },
        safe = true,
        needs = "character",
        expect = "^Placard: ",
        example = [[
-- HousingLandSet row of each district, by its TerritoryType row.
local LAND_SETS = { [339] = 0, [340] = 1, [341] = 2, [641] = 3, [979] = 4 }
local SIZES = { [0] = "small", [1] = "medium", [2] = "large" }

local placard = World.GetPlacard()
if not placard then
    log("Placard: none open")
    return
end
local landSet = GameData.GetCachedRow("HousingLandSet", LAND_SETS[placard.TerritoryId])
local sizeId = landSet and landSet[string.format("LandSet[%d].PlotSize", placard.Plot - 1)]
local text = string.format("Placard: %s, ward %d, plot %d (%s)", World.GetTerritoryName(placard.TerritoryId),
    placard.Ward, placard.Plot, SIZES[sizeId] or "?")
local sale = placard.Sale
if not sale then
    log(text .. " has an owner")
    return
end
log(string.format("%s, %d gil, buyers %s, lottery %s with %d entries, %.1f hours left, own entry %s", text, sale.Price,
    sale.Buyers, sale.Phase, sale.Entries, math.max(0, sale.PhaseEnds - (World.GetServerTime() or 0)) / 3600, sale.OwnEntry))]],
    },
})
end
