-- Navigation recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Walks are functions you call.
do
ApiExplorerRegistry.AddRecipes("Navigation", [[
Navigation plans and walks routes inside the current zone on its navigation mesh, and
answers spatial questions (nearest walkable point, reachability, random points). Most
tasks start with `Navigation.CreateController` (a walk that waits, retries and recovers),
`Navigation.GetState` and `Navigation.CreateQuery` for checks without moving. Needs a
character in game and a ready mesh; planning runs over several updates, so submit, return
and read the result on a later update. Other zones: Travel.CreateJourney.]], {
    {
        id = "WalkToPoint",
        title = "Walk to a point and report the outcome",
        summary = "One controller per addon walks, waits for the mesh, re-plans when stuck and reports Arrived or Failed with a reason; stop it on unload.",
        uses = { "Navigation.CreateController", "Navigation.Controller.NavigateTo", "Navigation.Controller.Update",
            "Navigation.Controller.IsActive", "Navigation.Controller.Stop", "Navigation.Controller.GetState" },
        example = [[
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
end]],
    },
    {
        id = "CheckReachable",
        title = "Check a point before walking there",
        summary = "Wait for a ready mesh, snap the point to the nearest walkable surface and ask whether the player can reach it; where not, find where the route breaks.",
        uses = { "Navigation.GetState", "Navigation.CreateQuery", "Navigation.Query.SamplePosition",
            "Navigation.Query.IsReachable", "Navigation.Query.FindRouteBreak" },
        safe = true,
        needs = "character",
        expect = "eachable: ",
        example = [[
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
end]],
    },
    {
        id = "MeasureWalk",
        title = "Measure the walking distance to a point",
        summary = "Submit a distance search, return, and read Distance once IsPending clears on a later update.",
        uses = { "Navigation.CreateQuery", "Navigation.Query.FindDistanceAsync", "Navigation.Query.Cancel" },
        example = [[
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
end]],
    },
    {
        id = "RideAndFly",
        title = "Ride or fly on long walks",
        summary = "Set the controller's query before the walk: mount on stretches over 40 yalms, and plan flight where the zone allows it.",
        uses = { "Navigation.Controller.GetQuery", "Navigation.Query.SetMount", "Navigation.Query.SetModes",
            "Navigation.Query.SetArrivalRadius", "Movement.GetFlightPermission" },
        example = [[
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
end]],
    },
    {
        id = "RandomSpot",
        title = "Pick a random reachable spot nearby",
        summary = "For idling or spreading out: a random point the player can walk to, away from mesh edges.",
        uses = { "Navigation.CreateQuery", "Navigation.Query.GetRandomReachablePoint", "Navigation.Query.GetDistanceToEdge" },
        safe = true,
        needs = "character",
        expect = "^Spot",
        example = [[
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
log("Spot: none 2 yalms from an edge in 5 tries (a narrow place)")]],
    },
    {
        id = "InspectThenFollow",
        title = "Look at a route before following it",
        summary = "Plan a path without moving, check its points and segments (a swim, a jump link), then follow exactly that path and read its progress.",
        uses = { "Navigation.Query.FindPathAsync", "Navigation.Query.IteratePoints", "Navigation.Query.IterateSegments",
            "Navigation.Query.GetPoint", "Navigation.Query.GetSegment", "Navigation.Query.Follow",
            "Navigation.Query.GetFollowProgress" },
        example = [[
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
end]],
    },
    {
        id = "NearestCrystal",
        title = "Walk to the nearest aetheryte crystal",
        summary = "Let the mesh pick the closest of several entities by walking distance, then follow that route.",
        uses = { "Navigation.Query.FindEntityAsync", "Navigation.Query.GetEntity", "Navigation.Query.Follow",
            "Entities.CreateQuery" },
        example = [[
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
end]],
    },
    {
        id = "ProbeGround",
        title = "Probe the ground around the player",
        summary = "Nearest mesh edge, a random navigable point, the size of the walkable region and a surface ray toward a point.",
        uses = { "Navigation.IsReady", "Navigation.Query.FindClosestEdge", "Navigation.Query.GetRandomPoint",
            "Navigation.Query.GetLocalRegionVoxelCount", "Navigation.Query.Raycast" },
        safe = true,
        needs = "character",
        expect = "^Region: ",
        example = [[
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
end]],
    },
    {
        id = "RouteCosts",
        title = "Tune how routes are planned",
        summary = "Costs, snap radii and a search limit on the controller's query, set before a walk; each call clears its path.",
        uses = { "Navigation.Query.SetCosts", "Navigation.Query.SetTypeCost", "Navigation.Query.SetSnapRadii",
            "Navigation.Query.SetMaxExpansions" },
        example = [[
-- Configure while the controller is idle.
local function PreferDryGround(walk)
    local query = walk:GetQuery()
    -- edge, fly, dive, preferFlightDistance; each 0 to 10000.
    query:SetCosts(1, 1, 4, 30)
    query:SetTypeCost(3, 2)      -- voxel type 3 (NoLanding) costs double
    query:SetSnapRadii(3, 2)     -- surface, waypoint: how far ends snap to the mesh
    query:SetMaxExpansions(50000) -- fail fast instead of searching the whole zone
end]],
    },
    {
        id = "WhyStuck",
        title = "See why a walk stopped",
        summary = "The follower's last decisions explain a stuck or wandering walk; read them after a Failed state.",
        uses = { "Navigation.GetFollowerTrace" },
        safe = true,
        expect = "^Follower: ",
        example = [[
local events = Navigation.GetFollowerTrace()
local first = math.max(1, #events - 4)
if #events == 0 then
    log("Follower: no walk since the runtime started")
end
for index = first, #events do
    local event = events[index]
    log(string.format("Follower: %s at %.1f, %.1f: %s", event.Kind, event.X, event.Z, event.Text))
end]],
    },
    {
        id = "InteractLinks",
        title = "Take interact links yourself",
        summary = "A traversal handler that talks to the object an Interact link names and completes once the player arrived at the far end.",
        uses = { "Navigation.CreateQuery", "Navigation.Query.SetTraversalHandler", "Entities.CreateQuery", "Entities.Iterate",
            "Target.Interact" },
        example = [[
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
end]],
    },
})
end
