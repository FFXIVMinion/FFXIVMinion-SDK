# World

World describes where and when the player is: zone, map, world and instance, server time and
Eorzea time, weather now and forecast, active FATEs, event ranges of the loaded layouts and a
collision raycast. Static helpers (API-Lib) tell where NPCs stand, where enemies were seen, which
zones suit a level, and the aether currents of a zone. Most tasks start with `World.GetContext()`
(TerritoryTypeId, MapId; nil while loading) and `World.IterateFates()`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check for a wall or the ground

A collision ray from the player's chest forward 10 yalms, and one straight down to find the ground.

Read-only; needs a character in game. Uses `World.Raycast`.

```lua
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
local heading = player.Rotation -- forward is (sin, cos) in X and Z
local ahead = { x + math.sin(heading) * 10, y + 1, z + math.cos(heading) * 10 }
local _, _, _, wallDistance = World.Raycast(x, y + 1, z, ahead[1], ahead[2], ahead[3])
local _, groundY = World.Raycast(x, y + 2, z, x, y - 50, z)
log(string.format("Raycast: wall %s yalms ahead, ground at %s (feet %.1f)", tostring(wallDistance and string.format("%.1f",
    wallDistance)), tostring(groundY and string.format("%.1f", groundY)), y))
```

### Describe the zone, time and weather

The zone, map, world, data center and region names, server and Eorzea time, the weather now and the next periods, and an Eorzea time window.

Read-only; needs a character in game. Uses `World.GetContext`, `World.GetServerTime`, `World.GetWeatherId`, `World.GetTerritoryName`, `World.GetMapName`, `World.GetWorldDataCenterName`, `World.GetWorldRegionName`, `World.GetEorzeaTime`, `World.GetEorzeaWindow`, `World.GetWeatherAt`, `World.GetWeatherForecast`.

```lua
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
    tostring(World.GetWeatherAt(territoryId, now)), table.concat(forecast, ", ")))
```

### Find enemies and zones for a level

Observed enemy areas in this zone for your level, where the target's kind was seen, hunt marks, and the zones that suit your level.

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `World.FindEnemySpawns`, `World.GetMapEnemySpawns`, `World.GetEnemySpawns`, `World.GetEnemyNameId`, `World.IsNotoriousMonster`, `World.FindLevelZones`.

```lua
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
    tostring(first and World.GetTerritoryName(first.TerritoryId)), tostring(first and first.TravelSeconds)))
```

### Find the event ranges around you

The loaded event ranges, the nearest active one by ID, whether you stand in it, and a reachable point inside to walk to.

Read-only; needs a character in game. Uses `World.GetEventRanges`, `World.GetEventRange`, `World.IsInEventRange`.

```lua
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
end
```

### Find where NPCs stand and the aether currents

Where the nearest event NPC with placement data stands, whether it has a curated shop placement, and this zone's aether currents.

Read-only; needs a character in game. Uses `World.GetNpcPlacements`, `World.GetCuratedNpcPlacement`, `World.GetAetherCurrents`.

```lua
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
log(string.format("Aether currents in territory %d: %d", territoryId, #World.GetAetherCurrents(territoryId)))
```

### Level sync to the current FATE

A function that syncs to the FATE you stand in when the game offers it.

Changes game state. Uses `World.GetCurrentFate`, `World.SetFateLevelSync`.

```lua
local function SyncToFate()
    local fate = World.GetCurrentFate()
    if not fate or not fate.CanLevelSync or fate.IsLevelSynced then
        return false, "nothing to sync"
    end
    return World.SetFateLevelSync(fate.FateId, true)
end
```

### List the active FATEs

Each FATE with state, progress, position, radius and time left, and the one you are in with its level sync.

Read-only; needs a character in game. Uses `World.IterateFates`, `World.GetFate`, `World.GetCurrentFate`, `Api.World.Fate:GetPosition`, `Api.World.Fate:GetTime`.

```lua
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
    tostring(current and current.FateId), tostring(current and current.IsLevelSynced), tostring(current and current.CanLevelSync)))
```

### Walk into an event range

A function that finds a reachable point inside a range with your addon's navigation query and walks there.

Changes game state. Uses `World.GetEventRange`, `World.FindEventRangeWalkPoint`.

```lua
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
end
```

## Shown in recipes

- `Api.World.Fate:GetPosition()`: World position and radius; all nil while the game has no position. See recipe "List the active FATEs".
- `Api.World.Fate:GetTime()`: FATE timing in Unix seconds; all nil before it starts. See recipe "List the active FATEs".
- `World.GetContext()`: See recipe "Describe the zone, time and weather".
- `World.GetServerTime()`: See recipe "Describe the zone, time and weather".
- `World.GetWeatherId()`: See recipe "Describe the zone, time and weather".
- `World.IterateFates()`: Use directly in a for loop: for index, fate in World.IterateFates() do ... end The active FATEs; nothing while the list is unreadable. See recipe "List the active FATEs".
- `World.GetFate(index)`: Returns the reused handle of a list position, or nil past the list. See recipe "List the active FATEs".
- `World.GetCurrentFate()`: See recipe "Level sync to the current FATE".
- `World.SetFateLevelSync(fateId, enabled)`: Ask the game to level sync to a FATE, or to leave the sync. See recipe "Level sync to the current FATE".
- `World.Raycast(x1, y1, z1, x2, y2, z2)`: First collision hit on the segment from the start to the end point, using the game's simple collision raycast. See recipe "Check for a wall or the ground".
- `World.GetEventRange(id)`: The event range with a layout instance ID in the loaded layouts (the zone's and the global layout), as a new table. See recipe "Find the event ranges around you".
- `World.GetEventRanges()`: Every event range of the loaded layouts, inactive ones included, as a new list. See recipe "Find the event ranges around you".
- `World.GetTerritoryName(territoryId)`: Return the place name linked by a TerritoryType row. See recipe "List the teleport destinations with prices" in `Travel.md`.
- `World.GetMapName(mapId)`: Return the place name linked by a Map row. See recipe "Describe the zone, time and weather".
- `World.GetWorldDataCenterName(worldId)`: Return the data center name linked by a World row. See recipe "Describe the zone, time and weather".
- `World.GetWorldRegionName(worldId)`: Return the region name linked by a World row. See recipe "Describe the zone, time and weather".
- `World.GetEorzeaTime(serverTime)`: The Eorzea clock. See recipe "Describe the zone, time and weather".
- `World.GetEorzeaWindow(startHour, durationHours, serverTime)`: The daily Eorzea time window, from startHour for durationHours, that is open at the time, or else the next one (timed gathering points, fish time windows). See recipe "Describe the zone, time and weather".
- `World.GetWeatherAt(territoryId, serverTime)`: The weather a territory has at a time, computed like the game from its WeatherRate table. See recipe "Describe the zone, time and weather".
- `World.GetWeatherForecast(territoryId, count, serverTime)`: The weather of consecutive periods, starting with the one that contains the time. See recipe "Describe the zone, time and weather".
- `World.GetAetherCurrents(territoryId)`: The aether currents of a zone. See recipe "Read warps, exits, porters and currents" in `Travel.md`.
- `World.GetNpcPlacements(enpcBaseId)`: Where an event NPC stands: level markers first, then map layout places more than 2 yalms from those, then a hand-checked fallback when neither has one. See recipe "Find where NPCs stand and the aether currents".
- `World.GetCuratedNpcPlacement(enpcBaseId, usage)`: Return a curated shop or repair NPC fallback, in every region and build. See recipe "Find where NPCs stand and the aether currents".
- `World.GetEnemySpawns(bnpcNameId)`: Where players saw an enemy: one record per area. See recipe "Find enemies and zones for a level".
- `World.GetMapEnemySpawns(mapId)`: Every observed enemy spawn on a map. See recipe "Find enemies and zones for a level".
- `World.FindEnemySpawns(territoryId, minLevel, maxLevel)`: Observed enemy areas on a territory's main map (TerritoryType.Map) whose levels overlap a range; spawns without a BNpcName (players' companions and pets) are left out. See recipe "Find enemies and zones for a level".
- `World.IsNotoriousMonster(bnpcNameId)`: Whether an enemy is a hunt mark (NotoriousMonster sheet): a rare elite that is almost never at its observed spawn. See recipe "Find enemies and zones for a level".
- `World.FindLevelZones(minLevel, maxLevel, routeOptions, includeBlocked)`: Open-world zones (TerritoryIntendedUse 1) with enemies or FATEs of a level range, kept only when Travel.GetZoneCosts reaches them now, nearest first. See recipe "Find enemies and zones for a level".
- `World.GetEnemyNameId(bnpcBaseId)`: The BNpcName an enemy base was observed with, such as a live entity's BaseId. See recipe "Find enemies and zones for a level".
- `World.IsInEventRange(range, x, y, z, margin)`: Whether a world point lies in an event range; with `margin`, at least that many yalms from its side across the ground (well inside, not on the edge). See recipe "Find the event ranges around you".
- `World.FindEventRangeWalkPoint(range, query, fromX, fromY, fromZ, margin)`: The navigation mesh point inside an event range nearest to a walk start that the walk can reach, and the arrival radius within which a stop stays inside. See recipe "Walk into an event range".
