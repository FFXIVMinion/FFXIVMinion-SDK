# Navigation

Navigation plans and walks routes inside the current zone on its navigation mesh, and
answers spatial questions (nearest walkable point, reachability, random points). Most
tasks start with `Navigation.CreateController` (a walk that waits, retries and recovers),
`Navigation.GetState` and `Navigation.CreateQuery` for checks without moving. Needs a
character in game and a ready mesh; planning runs over several updates, so submit, return
and read the result on a later update. Other zones: Travel.CreateJourney.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check a point before walking there

Wait for a ready mesh, snap the point to the nearest walkable surface and ask whether the player can reach it; where not, find where the route breaks.

Read-only; needs a character in game. Uses `Navigation.GetState`, `Navigation.CreateQuery`, `Api.Navigation.Query:SamplePosition`, `Api.Navigation.Query:IsReachable`, `Api.Navigation.Query:FindRouteBreak`.

```lua
local ready, building, rebuilding = Navigation.GetState()
if not ready or building or rebuilding then
    log("Not reachable: the mesh is not ready; try again later")
    return
end
-- Keep one query per addon and reuse it; each costs one of 16.
local query, why = Navigation.CreateQuery()
if not query then
    log("No query: " .. tostring(why))
    return
end
local x, y, z = Entities.GetPlayer():GetPosition()
local tx, ty, tz = x + 20, y, z -- a point 20 yalms east
-- Snap it to the nearest walkable ground within 10 yalms (a wall or water there is common).
local found, sx, sy, sz = query:SamplePosition(tx, ty, tz, 10)
if not found then
    log("Not reachable: no walkable ground within 10 yalms of the point")
    return
end
if query:IsReachable(x, y, z, sx, sy, sz) then
    log(string.format("Reachable: %.1f, %.1f, %.1f", sx, sy, sz))
else
    local kind, bx, by, bz = query:FindRouteBreak(x, y, z, sx, sy, sz)
    log("Not reachable: " .. tostring(kind) .. " near " .. tostring(bx) .. ", " .. tostring(bz))
end
```

### Look at a route before following it

Plan a path without moving, check its points and segments (a swim, a jump link), then follow exactly that path and read its progress.

Changes game state. Uses `Api.Navigation.Query:FindPathAsync`, `Api.Navigation.Query:IteratePoints`, `Api.Navigation.Query:IterateSegments`, `Api.Navigation.Query:GetPoint`, `Api.Navigation.Query:GetSegment`, `Api.Navigation.Query:Follow`, `Api.Navigation.Query:GetFollowProgress`.

```lua
local path = Navigation.CreateQuery() -- nil at the query limit; one per addon is enough

local function PlanPath(tx, ty, tz)
    local x, y, z = Entities.GetPlayer():GetPosition()
    return path:FindPathAsync(x, y, z, tx, ty, tz) -- the result arrives on a later update
end

-- Call once IsPending is false: returns true when the route was followed.
local function FollowIfPlain()
    if path.IsPending or not path.IsCurrent then
        return false
    end
    for index, mode, startIndex, endIndex in path:IterateSegments() do
        local _, _, _, _, linkId = path:GetSegment(index)
        if linkId ~= 0 then
            log("Segment " .. index .. " uses link " .. linkId .. " (mode " .. mode .. ")")
        end
    end
    local count = 0
    for _ in path:IteratePoints() do
        count = count + 1
    end
    local lastX, _, lastZ = path:GetPoint(count) -- where the route really ends
    log(string.format("%d points, %.1f yalms, ends at %.1f, %.1f", count, path.Distance, lastX, lastZ))
    return path:Follow()
end

-- While following: share done (0 to 1) and yalms left.
local function Progress()
    local done, remaining = path:GetFollowProgress()
    return done, remaining
end
```

### Measure the walking distance to a point

Submit a distance search, return, and read Distance once IsPending clears on a later update.

Changes game state. Uses `Navigation.CreateQuery`, `Api.Navigation.Query:FindDistanceAsync`, `Api.Navigation.Query:Cancel`.

```lua
local measure = Navigation.CreateQuery() -- nil at the query limit

local function StartMeasure(tx, ty, tz)
    if not measure then
        return false
    end
    measure:Cancel() -- a query takes one request at a time
    local x, y, z = Entities.GetPlayer():GetPosition()
    return measure:FindDistanceAsync(x, y, z, tx, ty, tz)
end

-- Call on later updates: nil while searching, else the distance in yalms or false.
local function ReadMeasure()
    if not measure then
        return false
    end
    if measure.IsPending then
        return nil
    end
    if measure.Distance then
        return measure.Distance
    end
    log("No route: error " .. tostring(measure.Error) .. " " .. tostring(measure.ErrorDetail))
    return false
end
```

### Pick a random reachable spot nearby

For idling or spreading out: a random point the player can walk to, away from mesh edges.

Read-only; needs a character in game. Uses `Navigation.CreateQuery`, `Api.Navigation.Query:GetRandomReachablePoint`, `Api.Navigation.Query:GetDistanceToEdge`.

```lua
local query = Navigation.CreateQuery()
if not query then
    log("No query (limit reached)")
    return
end
local x, y, z = Entities.GetPlayer():GetPosition()
for _ = 1, 5 do
    local found, rx, ry, rz = query:GetRandomReachablePoint(x, y, z, 15)
    if not found then
        log("Spot: none reachable within 15 yalms (mesh not ready?)")
        return
    end
    local ok, edge = query:GetDistanceToEdge(rx, ry, rz, 5)
    if ok and edge >= 2 then
        log(string.format("Spot %.1f, %.1f, %.1f, %.1f yalms from an edge", rx, ry, rz, edge))
        return
    end
end
log("Spot: none 2 yalms from an edge in 5 tries (a narrow place)")
```

### Probe the ground around the player

Nearest mesh edge, a random navigable point, the size of the walkable region and a surface ray toward a point.

Read-only; needs a character in game. Uses `Navigation.IsReady`, `Api.Navigation.Query:FindClosestEdge`, `Api.Navigation.Query:GetRandomPoint`, `Api.Navigation.Query:GetLocalRegionVoxelCount`, `Api.Navigation.Query:Raycast`.

```lua
if not Navigation.IsReady() then
    log("Region: no mesh in this zone yet")
    return
end
local query = Navigation.CreateQuery()
if not query then
    log("No query (limit reached)")
    return
end
local x, y, z = Entities.GetPlayer():GetPosition()
local hasEdge, ex, _, ez, edgeDistance = query:FindClosestEdge(x, y, z, 20)
-- A small region count means the player stands on an island of the mesh.
log(string.format("Region: %s voxels; edge %s", tostring(query:GetLocalRegionVoxelCount(x, y, z)),
    hasEdge and string.format("%.1f yalms away at %.1f, %.1f", edgeDistance, ex, ez) or "none within 20"))
local found, rx, ry, rz = query:GetRandomPoint(x, y, z, 30)
if found then
    -- Follows the surface; the last value says whether the ray reached the point.
    local _, hx, _, hz, _, _, _, _, reached = query:Raycast(x, y, z, rx, ry, rz)
    log(string.format("Ray to a random point: %s (stopped at %.1f, %.1f)", reached and "clear" or "blocked", hx, hz))
end
```

### Ride or fly on long walks

Set the controller's query before the walk: mount on stretches over 40 yalms, and plan flight where the zone allows it.

Changes game state. Uses `Api.Navigation.Controller:GetQuery`, `Api.Navigation.Query:SetMount`, `Api.Navigation.Query:SetModes`, `Api.Navigation.Query:SetArrivalRadius`, `Movement.GetFlightPermission`.

```lua
-- Configure while the controller is idle (before NavigateTo or after Stop).
local function PrepareLongWalk(walk)
    local query = walk:GetQuery()
    query:SetMount(true)          -- 0 / nil mount: a random one no wider than the chocobo
    query:SetArrivalRadius(2)
    local zone = World.GetContext()
    local mayFly = zone and not zone.FlyingDisabled
        and Movement.GetFlightPermission() ~= Movement.FlightPermission.ZoneNoFlight
    -- walk, swim, fly, dive; flying needs the zone's aether currents.
    query:SetModes(true, true, mayFly == true, false)
end
```

### See why a walk stopped

The follower's last decisions explain a stuck or wandering walk; read them after a Failed state.

Read-only. Uses `Navigation.GetFollowerTrace`.

```lua
local events = Navigation.GetFollowerTrace()
local first = math.max(1, #events - 4)
if #events == 0 then
    log("Follower: no walk since the runtime started")
end
for index = first, #events do
    local event = events[index]
    log(string.format("Follower: %s at %.1f, %.1f: %s", event.Kind, event.X, event.Z, event.Text))
end
```

### Take interact links yourself

A traversal handler that talks to the object an Interact link names and completes once the player arrived at the far end.

Changes game state. Uses `Navigation.CreateQuery`, `Api.Navigation.Query:SetTraversalHandler`, `Entities.CreateQuery`, `Entities.Iterate`, `Target.Interact`.

```lua
-- Set it while the query is idle, before planning. Each update of the traversal calls the
-- handler until it returns Complete or Failed; nil as the handler restores the default.
local function CreateInteractQuery()
    local query = Navigation.CreateQuery()
    if not query then
        return nil
    end
    local startedAt, interactedAt = 0, 0
    query:SetTraversalHandler(NavigationTraversalType.Interact,
        function(_, _, starting, _, _, _, targetX, _, targetZ, targetDataId)
            if starting then
                startedAt = MonotonicNow()
            end
            local px, _, pz = Entities.GetPlayer():GetPosition()
            if (px - targetX) ^ 2 + (pz - targetZ) ^ 2 < 4 then
                return NavigationTraversalResult.Complete -- moved to the far end
            end
            if MonotonicNow() - startedAt > 15000 then
                return NavigationTraversalResult.Failed
            end
            if MonotonicNow() - interactedAt < 2000 then
                return NavigationTraversalResult.InProgress -- give the last try time
            end
            interactedAt = MonotonicNow()
            local objects = Entities.CreateQuery()
            objects:Add(EntityValue.BaseId, ValueCompare.Equal, targetDataId)
            objects:Add(EntityValue.Distance3D, ValueCompare.Less, 8)
            for object in Entities.Iterate(objects) do
                Target.Interact(object) -- the game may ask a question; answer it elsewhere
                break
            end
            return NavigationTraversalResult.InProgress
        end)
    return query
end
```

### Tune how routes are planned

Costs, snap radii and a search limit on the controller's query, set before a walk; each call clears its path.

Changes game state. Uses `Api.Navigation.Query:SetCosts`, `Api.Navigation.Query:SetTypeCost`, `Api.Navigation.Query:SetSnapRadii`, `Api.Navigation.Query:SetMaxExpansions`.

```lua
-- Configure while the controller is idle.
local function PreferDryGround(walk)
    local query = walk:GetQuery()
    -- edge, fly, dive, preferFlightDistance; each 0 to 10000.
    query:SetCosts(1, 1, 4, 30)
    query:SetTypeCost(3, 2)      -- voxel type 3 (NoLanding) costs double
    query:SetSnapRadii(3, 2)     -- surface, waypoint: how far ends snap to the mesh
    query:SetMaxExpansions(50000) -- fail fast instead of searching the whole zone
end
```

### Walk to a point and report the outcome

One controller per addon walks, waits for the mesh, re-plans when stuck and reports Arrived or Failed with a reason; stop it on unload.

Changes game state. Uses `Navigation.CreateController`, `Api.Navigation.Controller:NavigateTo`, `Api.Navigation.Controller:Update`, `Api.Navigation.Controller:IsActive`, `Api.Navigation.Controller:Stop`, `Api.Navigation.Controller:GetState`.

```lua
local walk = nil -- one controller, reused for every walk

local function WalkTo(x, y, z)
    if not walk then
        local why
        walk, why = Navigation.CreateController({ TimeoutMs = 120000 })
        if not walk then
            log("No controller: " .. tostring(why)) -- QueryLimit: 16 queries in use
            return false
        end
    end
    local active, state = walk:NavigateTo(x, y, z)
    return active or state == "Arrived"
end

function OnUpdate()
    if walk and walk:IsActive() then
        -- Waiting (mesh building, zone busy) is normal: keep calling Update.
        local state, reason = walk:Update()
        if state == "Arrived" then
            log("Arrived")
        elseif state == "Failed" then
            log("Walk failed: " .. tostring(reason)) -- Timeout, Stuck, Unavailable ...
        end
    end
end

function OnUnload()
    if walk then
        walk:Stop() -- dropping the object does not stop native movement
        log("Stopped in state " .. tostring(walk:GetState()))
    end
end
```

### Walk to the nearest aetheryte crystal

Let the mesh pick the closest of several entities by walking distance, then follow that route.

Changes game state. Uses `Api.Navigation.Query:FindEntityAsync`, `Api.Navigation.Query:GetEntity`, `Api.Navigation.Query:Follow`, `Entities.CreateQuery`.

```lua
local query = Navigation.CreateQuery()
local crystals = Entities.CreateQuery()
crystals:Add(EntityValue.ObjectKind, ValueCompare.Equal, ObjectKind.Aetheryte)
crystals:Add(EntityValue.Distance3D, ValueCompare.Less, 100)

local function FindCrystal()
    return query:FindEntityAsync(crystals, 4) -- up to 4 candidates; a later update has the answer
end

-- Call when query.IsPending is false.
local function WalkToCrystal()
    local crystal = query:GetEntity()
    if not crystal then
        log("No crystal reachable: error " .. tostring(query.Error))
        return false
    end
    log("Walking to " .. tostring(crystal.Name))
    return query:Follow()
end
```

## Functions

### `Api.Navigation.Controller:NavigateTo(x, y, z)`

Navigate to coordinates in the current territory.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local active, state = nav:NavigateTo(x + 20, y, z)
```

### `Api.Navigation.Controller:Stop()`

Cancel this controller's query.

```lua
local state, reason = nav:Stop()
```

### `Api.Navigation.Controller:Update()`

Advance waits/retries and inspect native progress.

```lua
local state, reason = nav:Update()
```

### `Navigation.CreateController(options)`

Create a Lua controller with its own query.

Notes: Needs API-Lib.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local nav = Navigation.CreateController()
nav:NavigateTo(x + 20, y, z)
-- in OnUpdate:
local state, reason = nav:Update()
if state == "Arrived" then nav:Stop() end
```

### `Navigation.CreateQuery()`

Advanced reusable search/filter/result.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local query = Navigation.CreateQuery()
query:FindPathAsync(x, y, z, x + 20, y, z)
-- on a later update:
if not query.IsPending then
    for i, px, py, pz in query:IteratePoints() do
        log(i .. ": " .. px .. ", " .. pz)
    end
end
```

### `Navigation.GetDefaultQuery()`

The query Navigation.NavigateTo uses, to read its progress or route.

```lua
local query = Navigation.GetDefaultQuery()
if not query.IsPending then
    log(query.Distance)
end
```

### `Navigation.NavigateTo(x, y, z)`

Submit the default query from the player position.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local submitted = Navigation.NavigateTo(x + 20, y, z)
```

### `Api.Navigation.Query:Cancel()`

Cancel the search and following owned by this query.

```lua
query:Cancel()
```

### `Api.Navigation.Query:FindPathAsync(x, y, z, tx, ty, tz)`

Async submission; publishes the optimized path.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
query:FindPathAsync(x, y, z, x + 20, y, z)
```

### `Api.Navigation.Query:FindRouteBreak(x, y, z, tx, ty, tz)`

Where a route ends under this query's modes.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local kind, bx, by, bz =
    query:FindRouteBreak(x, y, z, x + 20, y, z)
```

### `Api.Navigation.Query:Follow()`

Start following a complete current result.

```lua
local started = query:Follow()
```

### `Api.Navigation.Query:NavigateTo(x, y, z)`

Async route from current player position, followed automatically once it is complete and smoothed.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
query:NavigateTo(x + 20, y, z)
```

### `Api.Navigation.Query:SamplePosition(x, y, z, radius, fromX, fromY, fromZ)`

Nearest connected (reached) navigable surface within radius; collision-only geometry is skipped.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local found, px, py, pz =
    query:SamplePosition(x, y, z, 5)
```

### `Api.Navigation.Query:SetArrivalRadius(radius)`

0.1..10 yalms, default 0.5.

```lua
query:SetArrivalRadius(2)
```

### `Api.Navigation.Query:SetMount(ride, mountId)`

ride: mount for walking stretches with at least 40 yalms left where the zone allows it (the player stands for the cast; a refused mount walks on). mountId: Mount sheet row to use for riding and flight; 0 or nil picks a random unlocked mount no larger than the company chocobo.

```lua
query:SetMount(true)
```

### `Api.Navigation.Query:SetVariation(seed)`

0..4294967295; clears path.

```lua
query:SetVariation(0)
```

### `Api.Navigation.Query:SetWalkSlowly(walkSlowly)`

true: routes of this query are followed in the game's walk mode, without Sprint or running jumps (narrow stairs, ledges).

```lua
query:SetWalkSlowly(true)
```

### `Navigation.RebuildMesh()`

Builds the zone's mesh again from the game's geometry, for a zone whose rooms change such as a deep dungeon floor.

```lua
local started = Navigation.RebuildMesh()
```

### `Navigation.ReportFailure(reason, x, y, z, tx, ty, tz)`

Adds a place the addon found cut off on the mesh (for example a failed IsReachable) to the zone's navigation failure log, shown as a "Check" row on the navigation window's Failures page.

```lua
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
local target = Target.Get()
if target then
    local tx, ty, tz = target:GetPosition()
    Navigation.ReportFailure("NPC not reached",
        x, y, z, tx, ty, tz)
end
```

### `Navigation.SetAvoidedAreas(areas)`

Replaces the areas every new route keeps out of, for what the mesh does not know such as deep dungeon traps or an enemy's lasting attack area.

```lua
local player = Entities.GetPlayer()
if player then
    local x, y, z = player:GetPosition()
    Navigation.SetAvoidedAreas({
        -- a circle of 6 yalms, 10 yalms east of the player
        { Shape = SpellGeometry.Shape.Circle, X = x + 10, Y = y, Z = z, Radius = 6 },
        -- a 90 degree cone of 12 yalms pointing north (heading pi)
        { Shape = SpellGeometry.Shape.Cone, X = x, Y = y, Z = z - 5, Heading = math.pi, Radius = 12, HalfAngle = math.rad(45) },
        -- a 4 yalm wide strip, 20 yalms long, running south
        { Shape = SpellGeometry.Shape.Rectangle, X = x - 8, Y = y, Z = z, Heading = 0, HalfWidth = 2, Length = 20 },
    })
end
-- the danger areas standing now, as they are:
local areas = {}
for _, area in SpellGeometry.IterateDangerAreas() do
    if #areas < 8 then
        areas[#areas + 1] = area
    end
end
Navigation.SetAvoidedAreas(areas)
-- clear them again:
Navigation.SetAvoidedAreas(nil)
```

### `Navigation.Stop()`

Cancel this addon's default request.

```lua
Navigation.Stop()
```

## Shown in recipes

- `Api.Navigation.Controller:GetState()`: Read the last observed state without advancing the policy. See recipe "Walk to a point and report the outcome".
- `Api.Navigation.Controller:IsActive()`: True while the controller has work (waiting, planning or following); false once it is idle, arrived, failed or cancelled. See recipe "Walk to a point and report the outcome".
- `Api.Navigation.Controller:GetQuery()`: Advanced access to the owned native query. See recipe "Ride or fly on long walks".
- `Navigation.GetFollowerTrace()`: The native follower's last 64 decisions, oldest first, kept across follows: route starts, where the player was found on or off the route, steering target changes, repairs, jump presses with their reasons, mounts, mode waits, stalls, holds while the game takes no movement (a cutscene) and how each follow ended. See recipe "See why a walk stopped".
- `Navigation.IsReady()`: See recipe "Probe the ground around the player".
- `Navigation.GetState()`: The navigation mesh's state, as plain values (no table), cheap enough for every update. See recipe "Check a point before walking there".
- `Api.Navigation.Query:SetModes(walk, swim, fly, dive, offMesh)`: offMesh defaults true; clears path. See recipe "Ride or fly on long walks".
- `Api.Navigation.Query:SetCosts(edge, fly, dive, preferFlightDistance)`: Each 0..10000; clears path. See recipe "Tune how routes are planned".
- `Api.Navigation.Query:SetTypeCost(voxelType, cost)`: Voxel type 0..7, cost 0..10000; clears path. See recipe "Tune how routes are planned".
- `Api.Navigation.Query:SetSnapRadii(surface, waypoint)`: Each 0..100 yalms; clears path. See recipe "Tune how routes are planned".
- `Api.Navigation.Query:SetMaxExpansions(count)`: Explicit expansion limit, 1..100000; clears path. See recipe "Tune how routes are planned".
- `Api.Navigation.Query:FindDistanceAsync(x, y, z, tx, ty, tz)`: Distance-only async query; waits for optimization before publishing Distance. See recipe "Measure the walking distance to a point".
- `Api.Navigation.Query:FindEntityAsync(entities, limit)`: Shortest complete route among up to 1..16 nearby candidates; default 8. See recipe "Walk to the nearest aetheryte crystal".
- `Api.Navigation.Query:GetEntity()`: Selected candidate, if query is current and entity still available. See recipe "Walk to the nearest aetheryte crystal".
- `Api.Navigation.Query:FindClosestEdge(x, y, z, radius)`: Nearest walkable edge within radius (0..100 yalms), as SamplePosition returns; false when none or after 100 ms. See recipe "Probe the ground around the player".
- `Api.Navigation.Query:GetRandomPoint(x, y, z, radius)`: Random navigable point within radius (0..100 yalms), as SamplePosition returns; false when none or after 100 ms. See recipe "Probe the ground around the player".
- `Api.Navigation.Query:GetRandomReachablePoint(x, y, z, radius)`: As GetRandomPoint, reachable from (x, y, z); false when none or after 100 ms. See recipe "Pick a random reachable spot nearby".
- `Api.Navigation.Query:GetDistanceToEdge(x, y, z, radius)`: valid, distance. See recipe "Pick a random reachable spot nearby".
- `Api.Navigation.Query:GetLocalRegionVoxelCount(x, y, z)`: Nil while no navigation map is ready (as Navigation.GetState); 0 when the point is on no reached surface. See recipe "Probe the ground around the player".
- `Api.Navigation.Query:IsReachable(x, y, z, tx, ty, tz)`: Synchronous endpoint lookup and region reachability check; no time limit. See recipe "Check a point before walking there".
- `Api.Navigation.Query:Raycast(x, y, z, tx, ty, tz)`: Spatial hit tuple followed by reachedTarget. See recipe "Probe the ground around the player".
- `Api.Navigation.Query:GetFollowProgress()`: See recipe "Look at a route before following it".
- `Api.Navigation.Query:SetTraversalHandler(traversalType, handler)`: Override one action for this query. See recipe "Take interact links yourself".
- `Api.Navigation.Query:GetPoint(index)`: See recipe "Look at a route before following it".
- `Api.Navigation.Query:GetSegment(index)`: See recipe "Look at a route before following it".
- `Api.Navigation.Query:IteratePoints()`: Use in a generic for loop: `for index, x, y, z in query:IteratePoints() do`. See recipe "Look at a route before following it".
- `Api.Navigation.Query:IterateSegments()`: Use in a generic for loop: `for index, mode, startIndex, endIndex in query:IterateSegments() do`. See recipe "Look at a route before following it".

## No example yet

- `Api.Navigation.Query:FindPath(x, y, z, tx, ty, tz)`: Deprecated async submission alias of FindPathAsync; true means accepted, not completed.
- `Api.Navigation.Query:PathDistance(x, y, z, tx, ty, tz)`: Deprecated async submission alias of FindDistanceAsync; inspect Distance/Error after completion.
