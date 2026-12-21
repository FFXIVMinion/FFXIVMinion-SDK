-- Navigation: map readiness, controllers and path queries. Reference rows with
-- examples; nothing here plans a route or moves the character. The mesh state
-- refreshes at the panel rate while this group is selected.
do
    local function row(name, valueType, description)
        return { name = name, type = valueType, description = description }
    end

    local coordinates = {
        row("x", "number", "World X, in yalms."),
        row("y", "number", "World Y, in yalms."),
        row("z", "number", "World Z, in yalms."),
    }

    local routeCoordinates = {
        row("x", "number", "Start world X, in yalms."),
        row("y", "number", "Start world Y, in yalms."),
        row("z", "number", "Start world Z, in yalms."),
        row("tx", "number", "End world X, in yalms."),
        row("ty", "number", "End world Y, in yalms."),
        row("tz", "number", "End world Z, in yalms."),
    }

    local controllerState = "Idle, Waiting, Planning, Following, WaitingForMode, Arrived, Failed or Cancelled."

    local group = {
        id = "Navigation", icon = Icons.Compass or Icons.Route,
        source = "FFXIVMinion.d.lua / Navigation",
        summary = "Walk to a position on the navigation mesh. Routes are planned over several frames and smoothed before the character moves.",
        members = {
            {
                id = "Navigation.IsReady", name = "IsReady", kind = "function",
                signature = "Navigation.IsReady(): boolean",
                summary = "A navigation map exists for this zone and its graph is ready.",
                returns = { row("ready", "boolean", "False while no map is loaded or the map is busy.") },
                liveKey = "Navigation.IsReady",
            },
            {
                id = "Navigation.RebuildMesh", name = "RebuildMesh", kind = "function",
                command = true,
                example = "local started = Navigation.RebuildMesh()",
                signature = "Navigation.RebuildMesh(): boolean",
                summary = "Build the zone's mesh again from the game's geometry, for a zone whose rooms change such as a deep dungeon floor. Replaces an automatic mesh that has not started. The new mesh is not saved.",
                returns = { row("started", "boolean", "False while another build runs or no mesh can be edited.") },
            },
            {
                id = "Navigation.SetAvoidedAreas", name = "SetAvoidedAreas", kind = "function",
                command = true,
                example = [[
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
Navigation.SetAvoidedAreas(nil)]],
                signature = "Navigation.SetAvoidedAreas(areas?: (Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea)[])",
                summary = "Replace the areas new routes keep out of: circles, donuts, cones and rectangles, 5 yalms above and below their Y. A route still crosses one when there is no other way; a change of mesh ends them. Drawn crossed out on the ground while the navigation path is shown.",
                parameters = { row("areas", "table?", "Up to 8 AreaInput tables (Y needed) or danger area handles, each at most 50 yalms from its origin; nil or empty clears.") },
            },
            {
                id = "Navigation.GetState", name = "GetState", kind = "function",
                signature = "Navigation.GetState(): boolean, boolean, boolean, boolean, number",
                summary = "The mesh's state: plan and walk only while it is ready and neither building nor rebuilding.",
                returns = {
                    row("ready", "boolean", "A map exists and its graph is ready."),
                    row("building", "boolean", "The mesh is being created: a scan, or a zone without a saved mesh until its new mesh is saved."),
                    row("rebuilding", "boolean", "Reachability is being rebuilt, also while connectivity is restored after a map load."),
                    row("failed", "boolean", "The last connectivity run failed; edit or Refresh in the navigation editor."),
                    row("revision", "number", "Changes with every change of the graph; plan again then."),
                },
                liveKey = "Navigation.GetState",
            },
            {
                id = "Navigation.GetFollowerTrace", name = "GetFollowerTrace", kind = "function",
                action = "followerTrace",
                sideEffect = "Lists the follower's last 64 decisions.",
                signature = "Navigation.GetFollowerTrace(): Api.Navigation.FollowerTraceEvent[]",
                summary = "The native follower's last 64 decisions, oldest first: route starts, localizing, steering targets, repairs, jumps, mounts, mode waits, stalls, holds while the game takes no movement and how each follow ended.",
                returns = { row("events", "Api.Navigation.FollowerTraceEvent[]", "Each with Time (ms), Kind, X, Y, Z and Text. A fresh copy; empty before the first follow.") },
            },
            {
                id = "Navigation.ReportFailure", name = "ReportFailure", kind = "function",
                command = true,
                example = [[
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
local target = Target.Get()
if target then
    local tx, ty, tz = target:GetPosition()
    Navigation.ReportFailure("NPC not reached",
        x, y, z, tx, ty, tz)
end]],
                signature = "Navigation.ReportFailure(reason: string, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean",
                summary = "Add a place the addon found cut off on the mesh to the zone's failure log, a Check row on the navigation window's Failures page. A repeat within 1 m and 60 s raises the row's count.",
                parameters = {
                    row("reason", "string", "What was not reached; cut to 200 bytes. Empty raises."),
                    row("x", "number", "Start world X, usually the player."),
                    row("y", "number", "Start world Y."),
                    row("z", "number", "Start world Z."),
                    row("tx", "number", "World X of the place not reached."),
                    row("ty", "number", "World Y of the place not reached."),
                    row("tz", "number", "World Z of the place not reached."),
                },
                returns = { row("recorded", "boolean", "False while no zone mesh is loaded.") },
            },
            {
                id = "Navigation.CreateController", name = "CreateController", kind = "function",
                example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
local nav = Navigation.CreateController()
nav:NavigateTo(x + 20, y, z)
-- in OnUpdate:
local state, reason = nav:Update()
if state == "Arrived" then nav:Stop() end]],
                signature = "Navigation.CreateController(options?: Api.Navigation.ControllerOptions): Api.Navigation.Controller?, string?",
                summary = "A walk with its own query that waits, retries and recovers. Call its Update from OnUpdate. Requires an API-Lib version with the controller helper.",
                parameters = { row("options", "Api.Navigation.ControllerOptions?", "TimeoutMs, RetryDelayMs and MaxRepaths. Unknown fields raise.") },
                returns = { row("controller", "Api.Navigation.Controller?", "Owned by the calling addon; addon unload cancels it. Nil while the addon holds 16 queries or all addons 64."),
                    row("why", "string?", "QueryLimit when there is no controller.") },
            },
            {
                id = "Navigation.Controller", name = "Controller", kind = "class",
                signature = "Api.Navigation.Controller",
                summary = "Walk policy object from CreateController. Native movement continues until Stop, even without Update calls.",
                children = {
                    {
                        id = "Navigation.Controller.NavigateTo", name = "NavigateTo", kind = "method",
                        command = true,
                        example = "local x, y, z = Entities.GetPlayer():GetPosition()\nlocal active, state = nav:NavigateTo(x + 20, y, z)",
                        signature = "controller:NavigateTo(x: number, y: number, z: number): boolean, Api.Navigation.ControllerState",
                        summary = "Walk to a position. Repeating the active destination keeps its search and deadline; a new one while Following keeps walking (retarget). While a retarget is planned, only the newest later destination goes next.",
                        parameters = coordinates,
                        returns = { row("active", "boolean", "The controller still has work; not proof of arrival."),
                            row("state", "Api.Navigation.ControllerState", controllerState) },
                    },
                    {
                        id = "Navigation.Controller.Update", name = "Update", kind = "method",
                        command = true,
                        example = "local state, reason = nav:Update()",
                        signature = "controller:Update(): Api.Navigation.ControllerState, string?",
                        summary = "Advance waits and retries and read progress. Call it every update, also while Waiting.",
                        returns = { row("state", "Api.Navigation.ControllerState", controllerState),
                            row("reason", "string?", "Error name, Unavailable, Timeout, Stuck, RepathRequired, PartialEnd, FollowFailed or Replaced; nil while progressing or arrived.") },
                    },
                    {
                        id = "Navigation.Controller.Stop", name = "Stop", kind = "method",
                        command = true,
                        example = "local state, reason = nav:Stop()",
                        signature = "controller:Stop(): Api.Navigation.ControllerState, string",
                        summary = "Cancel this controller's query and movement.",
                        returns = { row("state", "Api.Navigation.ControllerState", controllerState),
                            row("reason", "string", "Why it stopped.") },
                    },
                },
            },
            {
                id = "Navigation.NavigateTo", name = "NavigateTo", kind = "function",
                command = true,
                example = "local x, y, z = Entities.GetPlayer():GetPosition()\nlocal submitted = Navigation.NavigateTo(x + 20, y, z)",
                signature = "Navigation.NavigateTo(x: number, y: number, z: number): boolean",
                summary = "Follow this addon's default route. Jump narrow obstacles up to 1.5 yalms with clear width, headroom and landing ground: running on foot needs a straight 6.75-yalm runway; blocked on foot or mounted it jumps toward the route and carries about 4.4 yalms, a landing that must stay on the route. Flight routes stand while summoning a usable company chocobo, then take off. Walking routes on foot with at least 10 yalms left use Sprint whenever it is usable. Walking routes drop off ledges 1 to 6 yalms high and on foot jump up ledges up to 1.5 yalms. Open corners are turned early where the floor allows. A player who leaves the route's floor stops while a new route is planned from there; without one the follow ends with RepathRequired.",
                parameters = coordinates,
                returns = { row("submitted", "boolean", "False without a player or while another addon moves the character.") },
                failure = "Raises while the default query is still pending; cancel it first.",
            },
            {
                id = "Navigation.GetDefaultQuery", name = "GetDefaultQuery", kind = "function",
                example = [[
local query = Navigation.GetDefaultQuery()
if not query.IsPending then
    log(query.Distance)
end]],
                signature = "Navigation.GetDefaultQuery(): Api.Navigation.Query",
                summary = "The query Navigation.NavigateTo uses; read its progress and route here.",
                returns = { row("query", "Api.Navigation.Query", "This addon's default query, not a controller's query.") },
            },
            {
                id = "Navigation.Stop", name = "Stop", kind = "function",
                command = true,
                example = "Navigation.Stop()",
                signature = "Navigation.Stop()",
                summary = "Cancel this addon's default request. Controllers and other queries continue.",
            },
            {
                id = "Navigation.CreateQuery", name = "CreateQuery", kind = "function",
                example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
local query = Navigation.CreateQuery()
query:FindPathAsync(x, y, z, x + 20, y, z)
-- on a later update:
if not query.IsPending then
    for i, px, py, pz in query:IteratePoints() do
        log(i .. ": " .. px .. ", " .. pz)
    end
end]],
                signature = "Navigation.CreateQuery(): Api.Navigation.Query?, string?",
                summary = "A reusable query for path searches and distances. At most 16 per addon and 64 in total, controllers' and the default query included.",
                returns = { row("query", "Api.Navigation.Query?", "Owned by the calling addon. Nil at the limit; ask again later."),
                    row("why", "string?", "QueryLimit when there is no query.") },
            },
            {
                id = "Navigation.Query", name = "Query", kind = "class",
                signature = "Api.Navigation.Query",
                summary = "Search, result and follower of one request. Submit a request, return, and read IsPending on a later update.",
                children = {
                    {
                        id = "Navigation.Query.IsPending", name = "IsPending", kind = "property",
                        signature = "query.IsPending: boolean",
                        summary = "True until the complete, smoothed result or a failure is published, once per request.",
                        returns = { row("pending", "boolean", "Points, segments and Distance are unavailable while true.") },
                    },
                    {
                        id = "Navigation.Query.Status", name = "Status", kind = "property",
                        signature = "query.Status: integer",
                        summary = "Result of the last request.",
                        returns = { row("status", "integer", "NavigationStatus: Invalid, Complete, Partial or Failed.") },
                    },
                    {
                        id = "Navigation.Query.ErrorDetail", name = "ErrorDetail", kind = "property",
                        signature = "query.ErrorDetail: string?",
                        summary = "Which part of the search failed, such as no ground route between two route stops.",
                        returns = { row("detail", "string?", "English text; nil while pending, after success and for errors before the search. Compare Error, not this text.") },
                    },
                    {
                        id = "Navigation.Query.PointCount", name = "PointCount", kind = "property",
                        signature = "query.PointCount: integer?",
                        summary = "Number of route points.",
                        returns = { row("count", "integer?", "Nil while pending.") },
                    },
                    {
                        id = "Navigation.Query.Distance", name = "Distance", kind = "property",
                        signature = "query.Distance: number?",
                        summary = "Length of the smoothed route.",
                        returns = { row("distance", "number?", "Yalms; nil without a complete result.") },
                    },
                    {
                        id = "Navigation.Query.FindPathAsync", name = "FindPathAsync", kind = "method",
                        command = true,
                        example = "local x, y, z = Entities.GetPlayer():GetPosition()\nquery:FindPathAsync(x, y, z, x + 20, y, z)",
                        signature = "query:FindPathAsync(x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean",
                        summary = "Plan a route without moving. Read the result after IsPending clears. A target the start cannot reach exactly, such as an NPC on a cut-off patch or an aetheryte crystal, ends at the nearest reachable position within 4 yalms; the last point shows where.",
                        parameters = routeCoordinates,
                        returns = { row("submitted", "boolean", "True means accepted, not finished.") },
                        failure = "Raises while a request is pending or for coordinates that are not finite.",
                    },
                    {
                        id = "Navigation.Query.FindRouteBreak", name = "FindRouteBreak", kind = "method",
                        example = "local x, y, z = Entities.GetPlayer():GetPosition()\nlocal kind, bx, by, bz =\n    query:FindRouteBreak(x, y, z, x + 20, y, z)",
                        signature = "query:FindRouteBreak(x: number, y: number, z: number, tx: number, ty: number, tz: number): string?, number?, number?, number?",
                        summary = "Where a route ends under this query's modes, to within a few yalms. Waits for the answer, about 100 ms at most.",
                        parameters = routeCoordinates,
                        returns = {
                            row("kind", "string?", "Connected, Gap, OneWay or SearchLimit; nil when an end is not on the mesh."),
                            row("x", "number?", "Reachable position nearest to the target, world X."),
                            row("y", "number?", "World Y."),
                            row("z", "number?", "World Z."),
                        },
                    },
                    {
                        id = "Navigation.Query.SamplePosition", name = "SamplePosition", kind = "method",
                        example = "local x, y, z = Entities.GetPlayer():GetPosition()\nlocal found, px, py, pz =\n    query:SamplePosition(x, y, z, 5)",
                        signature = "query:SamplePosition(x: number, y: number, z: number, radius: number, fromX?: number, fromY?: number, fromZ?: number): boolean, number, number, number, number, integer, boolean, number",
                        summary = "The nearest navigable point within radius. With a from position, only points a route from there can reach count, so floor behind an exit or a wall is skipped.",
                        parameters = {
                            row("x", "number", "World X, in yalms."),
                            row("y", "number", "World Y, in yalms."),
                            row("z", "number", "World Z, in yalms."),
                            row("radius", "number", "Search radius, 0 to 100 yalms."),
                            row("fromX", "number?", "Start world X, in yalms; give all three from values or none."),
                            row("fromY", "number?", "Start world Y, in yalms."),
                            row("fromZ", "number?", "Start world Z, in yalms."),
                        },
                        returns = {
                            row("found", "boolean", "False when no point is in range, or the from position is not on the navmesh."),
                            row("x", "number", "Point world X, in yalms."),
                            row("y", "number", "Point world Y, in yalms."),
                            row("z", "number", "Point world Z, in yalms."),
                            row("distance", "number", "Yalms from (x, y, z)."),
                            row("voxelType", "integer", "Surface type of the point."),
                            row("edge", "boolean", "The point lies on a walkable edge."),
                            row("elapsed", "number", "Milliseconds the search took."),
                        },
                        failure = "Raises for a radius outside 0 to 100, coordinates that are not finite, or only some from values.",
                    },
                    {
                        id = "Navigation.Query.NavigateTo", name = "NavigateTo", kind = "method",
                        command = true,
                        example = "local x, y, z = Entities.GetPlayer():GetPosition()\nquery:NavigateTo(x + 20, y, z)",
                        signature = "query:NavigateTo(x: number, y: number, z: number): boolean",
                        summary = "Plan from the player and follow once the route is complete and smoothed. While this query moves the player, a new destination is joined on about 4 yalms ahead without stopping.",
                        parameters = coordinates,
                        returns = { row("submitted", "boolean", "False without a player or while another query moves the character.") },
                    },
                    {
                        id = "Navigation.Query.SetArrivalRadius", name = "SetArrivalRadius", kind = "method",
                        command = true,
                        example = "query:SetArrivalRadius(2)",
                        signature = "query:SetArrivalRadius(radius: number)",
                        summary = "How close following must come to the route's end.",
                        parameters = { row("radius", "number", "Yalms, 0.1 to 10; default 0.5.") },
                        failure = "Raises while a request is pending or for a radius outside 0.1 to 10.",
                    },
                    {
                        id = "Navigation.Query.SetMount", name = "SetMount", kind = "method",
                        command = true,
                        example = "query:SetMount(true)",
                        signature = "query:SetMount(ride: boolean, mountId?: integer)",
                        summary = "Mount for walking stretches with at least 40 yalms left where the zone allows it, and which mount to use for riding and flight.",
                        parameters = {
                            row("ride", "boolean", "True: summon a mount on such stretches; the player stands for the cast and walks on when the mount is refused."),
                            row("mountId", "integer?", "Mount sheet row; 0 or nil picks a random unlocked mount no larger than the company chocobo."),
                        },
                        failure = "Raises while a request is pending or for a mount ID outside 0 to 65535.",
                    },
                    {
                        id = "Navigation.Query.SetWalkSlowly", name = "SetWalkSlowly", kind = "method",
                        command = true,
                        example = "query:SetWalkSlowly(true)",
                        signature = "query:SetWalkSlowly(walkSlowly: boolean)",
                        summary = "Follow routes of this query in the game's walk mode, without Sprint or running jumps, for narrow stairs and ledges. Walk mode ends with the route.",
                        parameters = { row("walkSlowly", "boolean", "True: walk slowly; default false.") },
                        failure = "Raises while a request is pending.",
                    },
                    {
                        id = "Navigation.Query.SetVariation", name = "SetVariation", kind = "method",
                        command = true,
                        example = "query:SetVariation(0)",
                        signature = "query:SetVariation(seed: integer)",
                        summary = "Which line routes of this query take. Without a call, each character walks its own line from a seed of its own. Route ends, links, ledges, water and the ground near walls keep the exact route.",
                        parameters = { row("seed", "integer", "0 to 4294967295; 0 plans the exact route, other seeds move ground points up to about 1 yalm sideways.") },
                        failure = "Raises while a request is pending or for a seed that is not an integer from 0 to 4294967295.",
                    },
                    {
                        id = "Navigation.Query.Follow", name = "Follow", kind = "method",
                        command = true,
                        example = "local started = query:Follow()",
                        signature = "query:Follow(): boolean",
                        summary = "Follow the complete, current result. Uses the same checked running jumps, blocked short hops and automatic flight mounting as NavigateTo. A mounted short hop that automatically takes off lands before walking continues.",
                        returns = { row("started", "boolean", "False while another owner moves or plans movement, or the result is stale.") },
                    },
                    {
                        id = "Navigation.Query.IteratePoints", name = "IteratePoints", kind = "method",
                        signature = "for index, x, y, z in query:IteratePoints() do ... end",
                        summary = "The route points in order, with the values of GetPoint.",
                        returns = { row("index", "integer", "1-based point index."),
                            row("x", "number", "World X, in yalms."),
                            row("y", "number", "World Y, in yalms."),
                            row("z", "number", "World Z, in yalms.") },
                        failure = "Raises while pending, or when the query starts another request before the loop ends.",
                    },
                    {
                        id = "Navigation.Query.Cancel", name = "Cancel", kind = "method",
                        command = true,
                        example = "query:Cancel()",
                        signature = "query:Cancel()",
                        summary = "Cancel the search and following of this query. Another owner is not stopped.",
                    },
                },
            },
        },
    }

    ApiExplorerRegistry.Register(group)

    group.execute = function(app, state, action)
        if action ~= "followerTrace" then
            return
        end
        local ok, events = app:CheckedCall("Navigation", "Navigation.GetFollowerTrace", Navigation.GetFollowerTrace)
        if not ok then
            state.lastResult = App.FormatResult(events)
            return
        end
        local result = App.TableResult({ "Time", "Kind", "X", "Y", "Z", "Text" })
        result.empty = "No follow yet."
        for _, event in ipairs(events) do
            App.AddRow(result, event.Time, event.Kind, event.X, event.Y, event.Z, event.Text)
        end
        state.lastResult = result
    end

    group.refresh = function(app)
        if app.selectedGroupId ~= "Navigation" then
            return
        end
        local ok, ready = app:CheckedCall("Navigation", "Navigation.IsReady", Navigation.IsReady)
        app.live["Navigation.IsReady"] = ok and App.FormatBoolean(ready) or "Unavailable"
        local stateOk, stateReady, building, rebuilding, failed, revision = app:CheckedCall("Navigation", "Navigation.GetState", Navigation.GetState)
        app.live["Navigation.GetState"] = stateOk and string.format("ready %s, building %s, rebuilding %s, failed %s, revision %s",
            App.FormatBoolean(stateReady), App.FormatBoolean(building), App.FormatBoolean(rebuilding), App.FormatBoolean(failed), tostring(revision)) or "Unavailable"
    end
end
