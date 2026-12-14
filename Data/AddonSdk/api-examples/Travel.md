# Travel

Travel gets the player between zones: the teleport list and its gil costs, aetheryte
attunement, the aethernet, world visits, and a travel graph that plans routes over exits,
NPC warps and teleports and follows them as a journey. Most tasks start with
`Travel.CreateJourney` (go somewhere), `Travel.FindRoute` (plan without moving) and
`Travel.FindDestination` with `Travel.Teleport`. Needs a character in game; route
functions need `Travel.PrepareRoutes` to report Ready first (call it from OnUpdate).

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Attune the aetheryte nearby

Find an unattuned main crystal near the player that the story allows, and let a journey walk there and attune it.

Changes game state. Uses `Travel.FindUnattunedAetheryte`, `Travel.CanAttuneAetheryte`, `Travel.IsAetheryteAttuned`, `Api.Travel.Journey:Start`.

```lua
-- journey: from Travel.CreateJourney (see "Travel to a place in another zone").
local function AttuneNearby(journey)
    local crystal = Travel.FindUnattunedAetheryte(60) -- quest-gated crystals are left out
    if not crystal then
        return false, "no unattuned crystal within 60 yalms"
    end
    if not Travel.CanAttuneAetheryte(crystal.AetheryteId) then
        return false, "the story keeps it closed"
    end
    local zone = World.GetContext()
    if not zone then
        return false, "zone loading"
    end
    -- With AetheryteId the journey reports Arrived only once it is attuned.
    return journey:Start({ TerritoryId = zone.TerritoryTypeId, X = crystal.X, Y = crystal.Y, Z = crystal.Z,
        Radius = 3, AetheryteId = crystal.AetheryteId })
end

-- The attunement is done when the game says so, never by a Submitted status.
local function IsAttuned(aetheryteId)
    return Travel.IsAetheryteAttuned(aetheryteId) == true
end
```

### Check a travel requirement

Build a condition table, validate it, evaluate it for the character and describe it; legacy text and expressions convert to the same shape.

Read-only; needs a character in game. Uses `Travel.ValidateCondition`, `Travel.EvaluateCondition`, `Travel.DescribeCondition`, `Travel.ParseLegacyCondition`, `Travel.GetExpressionNames`.

```lua
local condition = { type = "all", of = {
    { type = "questComplete", quest = 68020 }, -- "In Soroban We Trust"
    { type = "level", atLeast = 50 },
} }
local valid, problems = Travel.ValidateCondition(condition)
if not valid then
    log("Invalid: " .. table.concat(problems or {}, "; "))
    return
end
-- true, false, or nil when it cannot be decided now.
local value, reason = Travel.EvaluateCondition(condition)
log(Travel.DescribeCondition(condition) .. ": " .. tostring(value) .. " " .. tostring(reason or ""))
-- Expressions read game state by name; each name comes with a valid example.
local name = Travel.GetExpressionNames()[1]
log(name.Name .. ": " .. tostring((Travel.EvaluateCondition({ type = "expression", text = name.Example }))))
local legacy = Travel.ParseLegacyCondition("QuestCompleted(68020)")
log("Legacy text: " .. Travel.DescribeCondition(legacy))
```

### Inspect the travel graph

Build state, size, the teleports and the ways into one zone, for a travel overview or a diagnosis.

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `Travel.GetRouteStatus`, `Travel.GetRouteSummary`, `Travel.GetRouteProblems`, `Travel.GetTerritories`, `Travel.GetTeleports`, `Travel.GetEdgesTo`, `Travel.GetEdge`.

```lua
-- The graph must be Ready (see "Wait for the travel graph"); GetRouteStatus reads its state.
local status, progress, detail = Travel.GetRouteStatus()
if status ~= "Ready" then
    log(string.format("Graph %s (%d%%): %s", status, math.floor(progress * 100), detail))
    return
end
local summary = Travel.GetRouteSummary()
log(string.format("%d connections in %d zones, %d teleports, %d build notes", summary.Edges,
    summary.Territories, #Travel.GetTeleports(), #(Travel.GetRouteProblems() or {})))
local zone = Travel.GetTerritories()[1]
local ways = Travel.GetEdgesTo(zone.Id) or {}
log(string.format("%s: %d ways in", zone.Name, #ways))
local way = ways[1] and Travel.GetEdge(ways[1].Id) -- stable IDs find a connection again
if way then
    log(Travel.DescribeEdge(way))
end
```

### List the teleport destinations with prices

The game builds its teleport list only when the teleport window opens; UpdateDestinations builds it without the window, and the list and prices are there on a later update.

Read-only; needs a character in game. Uses `Travel.IterateDestinations`, `Travel.UpdateDestinations`, `Travel.GetHomeAetheryteId`, `World.GetTerritoryName`, `Travel.GetDestination`.

```lua
-- Position 1 is nil while the game has not built the list this session (or since
-- a new attunement): ask for it and read it on a later update.
if not Travel.GetDestination(1) then
    local submitted, status = Travel.UpdateDestinations()
    log("Teleport list requested (" .. status .. "); it is filled on a later update")
    return
end
local home = Travel.GetHomeAetheryteId()
local count, unknown, lines = 0, 0, {}
for _, destination in Travel.IterateDestinations() do
    count = count + 1
    if destination.GilCost == nil then
        unknown = unknown + 1
    elseif #lines < 5 then
        lines[#lines + 1] = string.format("%s %d gil%s", World.GetTerritoryName(destination.TerritoryId) or "?",
            destination.GilCost, destination.AetheryteId == home and " (home)" or "")
    end
end
log(string.format("%d destinations, %d without a price: %s", count, unknown, table.concat(lines, ", ")))
```

### Pick a world in the world visit window

A step function that selects a data center category and then a world by ID in the open world visit window.

Changes game state. Uses `Api.Agent.WorldTravel.GetState`, `Travel.SelectWorldTravelCategory`, `Travel.SelectWorldTravelWorld`.

```lua
-- Travel.VisitWorld does all of this; this is the same by hand. Returns nil while working.
local function SelectWorldStep(worldId, categoryPosition)
    local state = Agent.WorldTravel.GetState()
    if not state then
        return nil -- the list is not built yet
    end
    if state.SelectedCategoryIndex ~= categoryPosition then
        Travel.SelectWorldTravelCategory(categoryPosition)
        return nil
    end
    for position, row in ipairs(state.Worlds) do
        if row.WorldId == worldId and not row.IsBlocked then
            return Travel.SelectWorldTravelWorld(position) -- the game then asks to confirm
        end
    end
    return false, "not in this category"
end
```

### Plan a route to another zone without moving

With the graph Ready (see "Wait for the travel graph"), find the zone by name and list the route's steps, cost and blockers.

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `Travel.SearchTerritories`, `Travel.FindRoute`, `Travel.DescribeEdge`.

```lua
local zone = Travel.SearchTerritories("Limsa Lominsa Lower", 1)[1]
if not zone then
    log("No such zone")
    return
end
local route = Travel.FindRoute({ TerritoryId = zone.Id })
if route.Status ~= "Reachable" and route.Status ~= "Here" then
    log(route.Status .. ": " .. tostring(route.Reason))
    for _, blocker in ipairs(route.Blockers) do
        log("Blocked: " .. Travel.DescribeEdge(blocker.Edge) .. " " .. tostring(blocker.Reason))
    end
    return
end
log(string.format("%s: %d steps, about %d s, %d gil", zone.Name, #route.Steps, math.floor(route.Cost), route.Gil))
for _, step in ipairs(route.Steps) do
    log(step.Kind .. ": " .. step.Text)
end
```

### Read warps, exits, porters and currents

The first resolved Warp destination, this zone's exported exits, porter stands registered, and whether the story allows this zone's first aether current.

Read-only; needs a character in game. Uses `Travel.GetWarpDestination`, `Travel.GetTerritoryExits`, `Travel.IsChocoboPorterRegistered`, `World.GetAetherCurrents`, `Travel.CanAttuneAetherCurrent`.

```lua
local territoryId = World.GetContext().TerritoryTypeId
local exits, exitStatus = Travel.GetTerritoryExits(territoryId)
local warp = "none resolved"
for warpId = 131073, 131200 do -- the first Warp rows
    local destination = Travel.GetWarpDestination(warpId)
    if destination and destination.Resolution == "Resolved" then
        warp = tostring(warpId) -- Destination is its Level row (X, Y, Z, Territory)
        break
    end
end
local registered = 0
for standId = 1179648, 1179743 do -- the ChocoboTaxiStand rows
    if Travel.IsChocoboPorterRegistered(standId) then
        registered = registered + 1
    end
end
local current = World.GetAetherCurrents(territoryId)[1]
log(string.format("Territory %d: %d exits (%s); warp %s; %d porter stands registered; current %s allowed %s", territoryId,
    exits and #exits or 0, exitStatus, warp, registered, tostring(current and current.AetherCurrentId),
    current and tostring(Travel.CanAttuneAetherCurrent(current.AetherCurrentId)) or "-"))
```

### Refresh route costs after a change

A function to call after something the zone cost tables cannot notice, such as a new attunement.

Changes game state. Uses `Travel.InvalidateZoneCosts`.

```lua
local function AfterAttuning()
    Travel.InvalidateZoneCosts() -- rebuilt at the next read; the old tables answer meanwhile
end
```

### Report a journey's progress

What a running journey does, its route position, the connections it avoids and the walks that failed, for a status line or a bug report.

Changes game state. Uses `Api.Travel.Journey:GetState`, `Api.Travel.Journey:GetRoute`, `Api.Travel.Journey:GetAvoided`, `Api.Travel.Journey:GetProblems`, `Api.Travel.Journey:GetTeleports`, `Api.Travel.Journey:SetPauseInCombat`.

```lua
-- journey: from Travel.CreateJourney (see "Travel to a place in another zone").
local function DescribeJourney(journey)
    local status, reason = journey:GetState() -- no step taken
    local route, stepIndex = journey:GetRoute()
    local step = route and route.Steps[stepIndex]
    local avoided = 0
    for _ in pairs(journey:GetAvoided()) do
        avoided = avoided + 1
    end
    return string.format("%s (%s), step %s: %s; %d avoided, %d failed walks, %d teleports", status,
        tostring(reason), tostring(stepIndex), step and step.Text or "-", avoided,
        #journey:GetProblems(), #journey:GetTeleports())
end

-- Let the mode's routine fight while the journey walks on.
local function KeepWalkingInCombat(journey)
    journey:SetPauseInCombat(false)
end
```

### Show the player's map coordinates and nearby zones

The map coordinates the game shows, and the zones that are fastest to reach from here; both read the travel graph, so wait for it first (see "Wait for the travel graph").

Read-only; needs the travel graph (Travel.PrepareRoutes Ready). Uses `Travel.ToMapCoordinates`, `Travel.GetZoneCosts`, `Travel.GetTerritory`.

```lua
local zone = World.GetContext()
if not zone or not zone.TerritoryTypeId then
    log("Zone loading")
    return
end
local x, _, z = Entities.GetPlayer():GetPosition()
-- Nil for a zone without a map, and until the travel graph is Ready.
local mapX, mapY = Travel.ToMapCoordinates(zone.TerritoryTypeId, x, z)
if not mapX then
    log("No map coordinates for this zone")
    return
end
log(string.format("Map position X %.1f, Y %.1f", mapX, mapY))
-- Built in slices after PrepareRoutes is Ready; nil until then.
local costs, status = Travel.GetZoneCosts()
if not costs then
    log("Zone costs: " .. status)
    return
end
local nearest = {}
for territoryId, seconds in pairs(costs.Costs) do
    if seconds > 0 then
        nearest[#nearest + 1] = { id = territoryId, seconds = seconds }
    end
end
table.sort(nearest, function(a, b) return a.seconds < b.seconds end)
for index = 1, math.min(3, #nearest) do
    local territory = Travel.GetTerritory(nearest[index].id)
    log(string.format("%s: %d s", territory and territory.Name or tostring(nearest[index].id), math.floor(nearest[index].seconds)))
end
```

### Take the aethernet to a city shard

Find the aethernet hops from this zone in the travel graph and ask for one while the aethernet window is open.

Changes game state. Uses `Travel.GetEdgesFrom`, `Travel.TeleportAethernet`.

```lua
-- Call while standing at a city aethernet crystal with its window open.
local function HopTo(shardName)
    local zone = World.GetContext()
    local edges = zone and Travel.GetEdgesFrom(zone.TerritoryTypeId)
    if not edges then
        return false, "travel graph not ready (Travel.PrepareRoutes)"
    end
    for _, edge in ipairs(edges) do
        if edge.Kind == "Aethernet" and edge.Name == shardName then
            -- Rejected for the shard you stand at, or one not attuned yet.
            return Travel.TeleportAethernet(edge.AetheryteId)
        end
    end
    return false, "no aethernet hop to " .. shardName
end
```

### Teleport to an aetheryte, guarded

Check attunement, the price and the Teleport action before asking; arrival is a zone change seen on a later update, not the Submitted status.

Changes game state. Uses `Travel.FindDestination`, `Travel.UpdateDestinations`, `Travel.Teleport`, `Travel.IsTicketPromptPending`, `Travel.IsAetheryteAttuned`, `Actions.GetAction`, `Player.HasCondition`.

```lua
local LIMSA_LOWER_DECKS = 8 -- Aetheryte row 8, Limsa Lominsa Lower Decks: a stable ID.
local TELEPORT_ACTION = 5   -- Action row 5, Teleport.

-- Returns true when the game took the request; then watch World.GetContext().TerritoryTypeId.
local function TeleportTo(aetheryteId, maxGil)
    if not Travel.IsAetheryteAttuned(aetheryteId) then
        return false, "not attuned"
    end
    if Player.HasCondition("InCombat") or Player.HasCondition("Carrying")
        or Player.HasCondition("BetweenAreas") then
        return false, "not now"
    end
    local destination = Travel.FindDestination(aetheryteId)
    if not destination or destination.GilCost == nil then
        Travel.UpdateDestinations() -- the price appears on a later update
        return false, "price not known yet"
    end
    if destination.GilCost > maxGil then
        return false, "costs " .. destination.GilCost
    end
    local teleport = Actions.GetAction(ActionType.Action, TELEPORT_ACTION)
    if not teleport or teleport:GetUseStatus() ~= 0 then
        return false, "Teleport not usable now"
    end
    local submitted, status = Travel.Teleport(aetheryteId)
    if Travel.IsTicketPromptPending() then
        log("The game asks about a teleport ticket")
    end
    return submitted, status
end
-- Example call: TeleportTo(LIMSA_LOWER_DECKS, 2000)
```

### Travel to a place in another zone

A journey owns a navigation controller and follows the route: walks, exits, NPC warps, teleports and attunements, pausing in combat.

Changes game state. Uses `Navigation.CreateController`, `Travel.CreateJourney`, `Api.Travel.Journey:Start`, `Api.Travel.Journey:Update`, `Api.Travel.Journey:IsActive`, `Api.Travel.Journey:Stop`, `Api.Travel.Journey:GetLog`, `Api.Travel.Journey:IsAttuning`, `Travel.PrepareRoutes`.

```lua
local journey = nil

-- territoryId: TerritoryType row; x, y, z: world yalms (World.GetNpcPlacements, a quest step).
local function TravelTo(territoryId, x, y, z)
    if not journey then
        local controller = Navigation.CreateController()
        if not controller then
            return false, "no navigation query left"
        end
        journey = Travel.CreateJourney({ Controller = controller, PauseInCombat = true })
    end
    return journey:Start({ TerritoryId = territoryId, X = x, Y = y, Z = z, Radius = 3 })
end

function OnUpdate()
    -- The journey needs the graph; building it costs a few ms per update.
    if journey and journey:IsActive() and Travel.PrepareRoutes(4) == "Ready" then
        local status, reason = journey:Update()
        if status == "Arrived" then
            log("Arrived")
        elseif status == "Failed" then
            log("Travel failed: " .. tostring(reason))
            for _, note in ipairs(journey:GetLog()) do
                log(note.Text)
            end
        end
    end
end

-- A stop the player asked for waits while a crystal is being attuned.
local function StopTravel()
    if journey and journey:IsAttuning() then
        return false
    end
    if journey then
        journey:Stop() -- an accepted teleport cannot be withdrawn
    end
    return true
end

function OnUnload()
    if journey then
        journey:Stop()
    end
end
```

### Visit another world

One step per update while the world visit window is open: the call searches the categories, selects the world, then the game asks for confirmation.

Changes game state. Uses `Travel.VisitWorld`, `Travel.CancelWorldTravel`, `GameGUI.AnswerYesNo`.

```lua
-- Open the world visit window at a main aetheryte first. Returns nil while working.
local function VisitWorldStep(worldId)
    local submitted, status = Travel.VisitWorld(worldId)
    if status == "Submitted" or status == "Pending" then
        GameGUI.AnswerYesNo(true) -- the confirmation; the transfer then takes a while
        return true
    end
    if status == "CategorySelected" then
        return nil -- the next category opens; call again on a later update
    end
    Travel.CancelWorldTravel()
    return false, status -- NotFound, Rejected (blocked world), Unavailable
end
```

### Wait for the travel graph

Route functions need the graph Ready. Build it a few milliseconds per update from OnUpdate, with a time limit, and run the route work once it is Ready.

Changes game state. Uses `Travel.PrepareRoutes`, `Travel.GetRouteStatus`.

```lua
local ROUTES_LIMIT_MS = 120000 -- a first build takes seconds; give up after two minutes
local waitingSince = nil

-- Call from OnUpdate. Returns true once Ready, nil while building, false when it cannot be built.
local function RoutesReady()
    local status, progress, detail = Travel.PrepareRoutes(4) -- 4 ms of work per update
    if status == "Ready" then
        waitingSince = nil
        return true
    end
    if status == "Unavailable" then
        log("No travel graph: " .. detail) -- no Data.bin travel data or no character
        return false
    end
    waitingSince = waitingSince or MonotonicNow()
    if MonotonicNow() - waitingSince > ROUTES_LIMIT_MS then
        log(string.format("Travel graph still %d%% after %d s", math.floor(progress * 100), ROUTES_LIMIT_MS / 1000))
        return false
    end
    return nil
end

-- Elsewhere (a status line), read the state without building:
local function RoutesProgress()
    local status, progress = Travel.GetRouteStatus()
    return status, math.floor(progress * 100)
end
```

## Shown in recipes

- `Travel.IterateDestinations()`: Use directly in a for loop: for index, destination in Travel.IterateDestinations() do ... end The list the game last built. See recipe "List the teleport destinations with prices".
- `Travel.GetDestination(index)`: Returns the reused handle for a list position, or nil past the end. See recipe "List the teleport destinations with prices".
- `Travel.IsTicketPromptPending()`: See recipe "Teleport to an aetheryte, guarded".
- `Travel.UpdateDestinations()`: Rebuild the teleport list and its gil costs, as opening the teleport window does. See recipe "List the teleport destinations with prices".
- `Travel.Teleport(aetheryteId, subIndex)`: Ask the game to teleport. See recipe "Teleport to an aetheryte, guarded".
- `Travel.GetHomeAetheryteId()`: See recipe "List the teleport destinations with prices".
- `Travel.IsAetheryteAttuned(aetheryteId)`: See recipe "Attune the aetheryte nearby".
- `Travel.IsChocoboPorterRegistered(standId)`: Whether the character registered a chocobo porter stand by talking there. See recipe "Read warps, exits, porters and currents".
- `Travel.FindDestination(aetheryteId, subIndex)`: Return the teleport list handle for an Aetheryte and sub-index. See recipe "Teleport to an aetheryte, guarded".
- `Travel.GetWarpDestination(warpId)`: Join Warp.PopRange to Level. See recipe "Read warps, exits, porters and currents".
- `Travel.GetTerritoryExits(territoryTypeId)`: Return all exported exits in one TerritoryType, joined with candidate PopRanges and points. See recipe "Read warps, exits, porters and currents".
- `Travel.TeleportAethernet(aetheryteId)`: Teleport through the aethernet window to the node of an Aetheryte. See recipe "Take the aethernet to a city shard".
- `Travel.SelectWorldTravelCategory(position)`: Select a data center category in the world visit window. See recipe "Pick a world in the world visit window".
- `Travel.SelectWorldTravelWorld(position)`: Select a world in the world visit window; the game then asks for confirmation. See recipe "Pick a world in the world visit window".
- `Travel.CancelWorldTravel()`: Decline the pending world visit confirmation. See recipe "Visit another world".
- `Travel.VisitWorld(worldId)`: One step of a world visit while the world visit window is open. See recipe "Visit another world".
- `Api.Travel.Journey:Start(destination, options)`: Plans a route and starts following it. See recipe "Attune the aetheryte nearby".
- `Api.Travel.Journey:Update()`: See recipe "Travel to a place in another zone".
- `Api.Travel.Journey:Stop()`: Stops movement and drops an attunement in progress. See recipe "Travel to a place in another zone".
- `Api.Travel.Journey:SetPauseInCombat(pause)`: Changes PauseInCombat (Travel.CreateJourney) while the journey runs; its route and walk go on without a new plan. See recipe "Report a journey's progress".
- `Api.Travel.Journey:GetState()`: The status and reason of the last Update, without advancing the journey. See recipe "Report a journey's progress".
- `Api.Travel.Journey:IsActive()`: True while the journey runs or is paused; false once it arrived, failed or stopped. See recipe "Travel to a place in another zone".
- `Api.Travel.Journey:IsAttuning()`: Whether an attunement is in progress: walking up to a crystal, interacting or waiting for the game to confirm it. See recipe "Travel to a place in another zone".
- `Api.Travel.Journey:GetRoute()`: The route being followed and the index of its current step; nil before a route was found. See recipe "Report a journey's progress".
- `Api.Travel.Journey:GetLog()`: See recipe "Travel to a place in another zone".
- `Api.Travel.Journey:GetAvoided()`: See recipe "Report a journey's progress".
- `Api.Travel.Journey:GetProblems()`: Walks that failed in this journey, oldest first, at most 16: where the walk started and its target on the mesh, so the spot can be shown and the mesh fixed. See recipe "Report a journey's progress".
- `Api.Travel.Journey:GetTeleports()`: Teleports of this journey that arrived, oldest first. See recipe "Report a journey's progress".
- `Travel.PrepareRoutes(budgetMs)`: Builds the travel graph for at most budgetMs (default 6). See recipe "Travel to a place in another zone".
- `Travel.GetRouteStatus()`: State of the travel graph build without doing any work; Travel.PrepareRoutes builds it. progress is 0 to 1. See recipe "Inspect the travel graph".
- `Travel.GetRouteSummary()`: See recipe "Inspect the travel graph".
- `Travel.GetRouteProblems()`: Build diagnostics: corrections, unmatched curated gates, unchecked legacy conditions. See recipe "Inspect the travel graph".
- `Travel.GetEdge(id)`: One connection by its stable ID; nil until Ready or for an unknown ID. See recipe "Inspect the travel graph".
- `Travel.GetEdgesFrom(territoryId)`: Connections that start in a territory (teleports excluded). See recipe "Take the aethernet to a city shard".
- `Travel.GetEdgesTo(territoryId)`: Connections that arrive in a territory, teleports included. See recipe "Inspect the travel graph".
- `Travel.GetTeleports()`: Every aetheryte teleport connection (From = 0). See recipe "Inspect the travel graph".
- `Travel.GetTerritory(id)`: One territory of the travel graph by TerritoryType row ID; nil until Ready or when unknown. See recipe "Show the player's map coordinates and nearby zones".
- `Travel.GetTerritories()`: See recipe "Inspect the travel graph".
- `Travel.SearchTerritories(text, limit)`: See recipe "Plan a route to another zone without moving".
- `Travel.ToMapCoordinates(territoryId, x, z)`: World X/Z to the map coordinates the game shows. See recipe "Show the player's map coordinates and nearby zones".
- `Travel.DescribeEdge(edge)`: One English line that names a connection's kind, ends and requirements, for logs and lists. See recipe "Plan a route to another zone without moving".
- `Travel.FindRoute(destination, options)`: Finds a route from the player (or options.From) to a destination. See recipe "Plan a route to another zone without moving".
- `Travel.GetZoneCosts(options)`: The zone table for the route options, for lookups of many places at once (vendors, gathering areas) without a route search each. See recipe "Show the player's map coordinates and nearby zones".
- `Travel.InvalidateZoneCosts()`: Builds the zone tables anew at their next read, for a change their fingerprint does not see (journeys call it after an attunement). See recipe "Refresh route costs after a change".
- `Travel.CreateJourney(options)`: Creates a journey. options.Controller is required: a controller from the calling addon's Navigation.CreateController(); the journey owns it while it runs. See recipe "Travel to a place in another zone".
- `Travel.CanAttuneAetheryte(aetheryteId)`: Whether the game lets the character attune this aetheryte or aethernet shard now. See recipe "Attune the aetheryte nearby".
- `Travel.CanAttuneAetherCurrent(aetherCurrentId)`: Whether the main story has reached this field aether current. See recipe "Read warps, exits, porters and currents".
- `Travel.FindUnattunedAetheryte(range)`: The nearest loaded main aetheryte crystal (one that has a teleport) that is not attuned, within `range` yalms. See recipe "Attune the aetheryte nearby".
- `Travel.EvaluateCondition(condition, values)`: Evaluates requirements against the current character. nil condition is true. See recipe "Check a travel requirement".
- `Travel.DescribeCondition(condition)`: One English sentence for a travel condition; empty text for nil. See recipe "Check a travel requirement".
- `Travel.ValidateCondition(condition)`: Checks a condition table's shape and values; problems lists what is wrong. See recipe "Check a travel requirement".
- `Travel.GetExpressionNames()`: The names an `expression { text }` condition can use. See recipe "Check a travel requirement".
- `Travel.ParseLegacyCondition(text, source)`: Converts legacy profile and travel-data text (QuestCompleted, HasQuest, GetQuestInfo(n,'step'), Player.level, CanUseAirship, HasAllCurrents, In(Player.job, ...), In(name, ...) as values, IsOnMap, HasBuff(Player.id, n), ItemCount(n) compared, ValidTable(EntityList('contentid=n,maxdistance=m,iconid=i')), == true / == false, and/or/not) into a condition. See recipe "Check a travel requirement".
