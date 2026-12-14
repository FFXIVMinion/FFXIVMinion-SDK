-- Travel: the teleport list, aethernet and world visit, travel commands and
-- API-Lib's route graph. Live values refresh at the panel rate; commands run
-- only when their Run button is pressed.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
TravelApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Travel", icon = Icons.Route or Icons.Map or Icons.Compass,
    source = "FFXIVMinion.d.lua / Travel",
    summary = "Teleport list, aethernet, world visit, and routes between zones.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "commands", label = "Commands" },
        { id = "routes", label = "Routes" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind,
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

local function commandResult(statuses)
    return { row("submitted", "boolean", "Request sent."), row("status", "string", statuses) }
end

-- Live ------------------------------------------------------------------------
add("live", "Travel.IterateDestinations", "IterateDestinations", "function",
    "for index, destination in Travel.IterateDestinations() do ... end", "Destinations in the list the game last built.",
    nil, { row("index", "integer", "List position, as GetDestination takes it."), row("destination", "Api.TravelDestination", "Destination handle.") },
    nil, "Travel.IterateDestinations")
add("live", "Travel.GetDestination", "GetDestination", "function",
    "Travel.GetDestination(index: integer): Api.TravelDestination?",
    "Destination handle; the live value lists AetheryteId/SubIndex and gil cost per row.",
    { row("index", "integer", "1-based list position.") },
    { row("destination", "Api.TravelDestination?", "Nil past the end.") }, nil, "Travel.GetDestination")
add("live", "Travel.IsTicketPromptPending", "IsTicketPromptPending", "function",
    "Travel.IsTicketPromptPending(): boolean?", "The game waits for the ticket prompt.",
    nil, { row("pending", "boolean?", "Nil while unreadable.") }, nil, "Travel.IsTicketPromptPending")
add("live", "Travel.GetHomeAetheryteId", "GetHomeAetheryteId", "function",
    "Travel.GetHomeAetheryteId(): integer?", "Aetheryte of the Return point.",
    nil, { row("aetheryteId", "integer?", "Nil while none is set.") }, nil, "Travel.GetHomeAetheryteId")
add("live", "Agent.TelepotTown.GetAethernet", "GetAethernet", "function",
    "Agent.TelepotTown.GetAethernet(): Api.Agent.Aethernet?",
    "Aethernet nodes while the aetheryte window is shown.",
    nil, { row("aethernet", "Api.Agent.Aethernet?", "New table, or nil.") }, nil, "Agent.TelepotTown.GetAethernet")
add("live", "Agent.WorldTravel.GetState", "GetState", "function",
    "Agent.WorldTravel.GetState(): Api.Agent.WorldTravelState?",
    "World visit categories and worlds while the list is built.",
    nil, { row("state", "Api.Agent.WorldTravelState?", "New table, or nil.") }, nil, "Agent.WorldTravel.GetState")

-- Commands --------------------------------------------------------------------
add("commands", "Travel.IsAetheryteAttuned", "IsAetheryteAttuned", "function",
    "Travel.IsAetheryteAttuned(aetheryteId: integer): boolean?", "Attunement of an Aetheryte.",
    { row("aetheryteId", "integer", "Aetheryte row ID.") },
    { row("attuned", "boolean?", "Nil while unreadable.") }, "IsAetheryteAttuned")
add("commands", "Travel.IsChocoboPorterRegistered", "IsChocoboPorterRegistered", "function",
    "Travel.IsChocoboPorterRegistered(standId: integer): boolean?", "Registration at a chocobo porter stand.",
    { row("standId", "integer", "ChocoboTaxiStand row ID.") },
    { row("registered", "boolean?", "Nil while unreadable.") }, "IsChocoboPorterRegistered")
add("commands", "Travel.UpdateDestinations", "UpdateDestinations", "function",
    "Travel.UpdateDestinations(): boolean, string", "Rebuild the teleport list and costs.",
    nil, commandResult("Submitted, Unavailable or NativeFault."), "UpdateDestinations")
add("commands", "Travel.Teleport", "Teleport", "function",
    "Travel.Teleport(aetheryteId: integer, subIndex?: integer): boolean, string", "Teleport to a destination.",
    { row("aetheryteId", "integer", "Aetheryte row ID."), row("subIndex", "integer?", "Housing sub-index.") },
    commandResult("Submitted, Rejected, Unavailable or NativeFault."), "Teleport").sideEffect = "Teleports and costs gil."
add("commands", "Travel.TeleportAethernet", "TeleportAethernet", "function",
    "Travel.TeleportAethernet(aetheryteId: integer): boolean, string", "Use the aethernet to a node. API-Lib.",
    { row("aetheryteId", "integer", "Aetheryte row ID of the node.") },
    commandResult("Submitted, NotFound, Rejected, Unavailable or NativeFault."), "TeleportAethernet").sideEffect = "Moves the character."
add("commands", "Travel.SelectWorldTravelCategory", "SelectWorldTravelCategory", "function",
    "Travel.SelectWorldTravelCategory(position: integer): boolean, string", "Select a world visit category. API-Lib.",
    { row("position", "integer", "Position in Categories.") },
    commandResult("Submitted, Unavailable or NativeFault."), "SelectWorldTravelCategory")
add("commands", "Travel.SelectWorldTravelWorld", "SelectWorldTravelWorld", "function",
    "Travel.SelectWorldTravelWorld(position: integer): boolean, string", "Select a world; the game asks to confirm. API-Lib.",
    { row("position", "integer", "Position in Worlds.") },
    commandResult("Submitted, Rejected, Unavailable or NativeFault."), "SelectWorldTravelWorld")
add("commands", "Travel.CancelWorldTravel", "CancelWorldTravel", "function",
    "Travel.CancelWorldTravel(): boolean, string", "Decline the world visit confirmation. API-Lib.",
    nil, commandResult("Submitted, Unavailable or NativeFault."), "CancelWorldTravel")
add("commands", "Travel.VisitWorld", "VisitWorld", "function",
    "Travel.VisitWorld(worldId: integer): boolean, string",
    "One step of a world visit: selects the world or opens the next category. Run again after CategorySelected. API-Lib.",
    { row("worldId", "integer", "World row ID.") },
    commandResult("Submitted, CategorySelected, Pending, NotFound, Rejected, Unavailable or NativeFault."),
    "VisitWorld").sideEffect = "Clicks the world visit window; the game asks to confirm after Submitted."
add("commands", "Travel.FindDestination", "FindDestination", "function",
    "Travel.FindDestination(aetheryteId: integer, subIndex?: integer): Api.TravelDestination?",
    "Teleport list entry of an Aetheryte. API-Lib.",
    { row("aetheryteId", "integer", "Aetheryte row ID."), row("subIndex", "integer?", "Housing sub-index; default 0.") },
    { row("destination", "Api.TravelDestination?", "Nil when the list has no such entry.") }, "FindDestination")
add("commands", "Travel.GetWarpDestination", "GetWarpDestination", "function",
    "Travel.GetWarpDestination(warpId: integer): Api.Travel.WarpDestination?, string",
    "Where a Warp row leads (its Level row). Static data, not permission to travel. API-Lib.",
    { row("warpId", "integer", "Warp row ID.") },
    { row("destination", "Api.Travel.WarpDestination?", "Warp, Destination and Resolution."),
      row("status", "string", "Ready, NotFound or Unavailable.") }, "GetWarpDestination")
add("commands", "Travel.GetTerritoryExits", "GetTerritoryExits", "function",
    "Travel.GetTerritoryExits(territoryTypeId: integer): Api.Travel.TerritoryExit[]?, string, Api.GameData.CachedRow[]?",
    "Exported exits of a territory with their destination candidates. API-Lib.",
    { row("territoryTypeId", "integer", "TerritoryType row ID.") },
    { row("exits", "Api.Travel.TerritoryExit[]?", "Shared list; nil when unavailable."),
      row("status", "string", "Ready or Unavailable."),
      row("sources", "Api.GameData.CachedRow[]?", "Layout files the export read.") }, "GetTerritoryExits")

-- Routes ----------------------------------------------------------------------
-- The travel graph of API-Lib: connections between territories, route search
-- and journeys. Build it with PrepareRoutes before the other reads.
add("routes", "Travel.PrepareRoutes", "PrepareRoutes", "function",
    "Travel.PrepareRoutes(budgetMs?: number): string, number, string",
    "Build the travel graph in steps; call until Ready. API-Lib.",
    { row("budgetMs", "number?", "Time per call in milliseconds; default 6. This page uses 50.") },
    { row("status", "string", "Ready, Building or Unavailable."), row("progress", "number", "0 to 1."),
      row("detail", "string", "Current build step.") }, "PrepareRoutes")
add("routes", "Travel.GetRouteStatus", "GetRouteStatus", "function",
    "Travel.GetRouteStatus(): string, number, string", "Build state of the travel graph. API-Lib.",
    nil, { row("status", "string", "Idle, Building, Ready or Unavailable."), row("progress", "number", "0 to 1."),
      row("detail", "string", "Current build step.") }, nil, "Travel.GetRouteStatus")
add("routes", "Travel.GetRouteSummary", "GetRouteSummary", "function",
    "Travel.GetRouteSummary(): table?", "Connection counts of the built graph. API-Lib.",
    nil, { row("summary", "table?", "Edges, Exits, Warps, Scripted, Aethernet, Teleports, Gated, Unroutable, Territories, Problems; nil until Ready.") },
    nil, "Travel.GetRouteSummary")
add("routes", "Travel.GetRouteProblems", "GetRouteProblems", "function",
    "Travel.GetRouteProblems(): string[]?", "Build notes: corrections and data that could not be checked. API-Lib.",
    nil, { row("problems", "string[]?", "Nil until Ready.") }, "GetRouteProblems")
add("routes", "Travel.CanAttuneAetheryte", "CanAttuneAetheryte", "function",
    "Travel.CanAttuneAetheryte(aetheryteId: integer): boolean",
    "Whether the main story lets the crystal be attuned now. API-Lib.",
    { row("aetheryteId", "integer", "Aetheryte row ID.") },
    { row("allowed", "boolean", "False until its quest reaches the attuning step.") }, "CanAttuneAetheryte")
add("routes", "Travel.CanAttuneAetherCurrent", "CanAttuneAetherCurrent", "function",
    "Travel.CanAttuneAetherCurrent(aetherCurrentId: integer): boolean",
    "Whether the main story has reached the field aether current. API-Lib.",
    { row("aetherCurrentId", "integer", "AetherCurrent row ID.") },
    { row("allowed", "boolean", "False until its quest reaches the attuning step.") }, "CanAttuneAetherCurrent")
add("routes", "Travel.FindUnattunedAetheryte", "FindUnattunedAetheryte", "function",
    "Travel.FindUnattunedAetheryte(range?: number): Api.Travel.UnattunedAetheryte?",
    "The nearest loaded main aetheryte crystal that is not attuned. API-Lib.",
    { row("range", "number?", "Yalms; default and at most 100.") },
    { row("aetheryte", "Api.Travel.UnattunedAetheryte?", "New table: AetheryteId, Name, X, Y, Z, Distance; nil when none is near.") }, "FindUnattunedAetheryte")
add("routes", "Travel.FindRoute", "FindRoute", "function",
    "Travel.FindRoute(destination: table, options?: Api.Travel.RouteOptions): Api.Travel.Route",
    "Route from the player to a territory, with the steps and what blocks it. With options.Query, each target is sampled once by native navigation and walks in the player's zone are checked for connectivity. API-Lib.",
    { row("destination", "table", "TerritoryId and optional X, Y, Z, Radius. This page passes the territory ID."),
      row("options", "Api.Travel.RouteOptions?", "Teleports, aethernet, gil limit, drafts, avoided connections and the navmesh query for walk checks.") },
    { row("route", "Api.Travel.Route", "Status, Reason, Steps, Edges, Blockers, Cost and Gil.") }, "FindRoute")
add("routes", "Travel.GetZoneCosts", "GetZoneCosts", "function",
    "Travel.GetZoneCosts(options?: Api.Travel.RouteOptions): Api.Travel.ZoneCosts?, string",
    "Travel seconds from the player's zone to every zone, for many lookups without a route search each. Kept until the zone, the accepted quests, the options or the graph change; a new table is built in slices while the old one answers. API-Lib.",
    { row("options", "Api.Travel.RouteOptions?", "AllowTeleport, AllowAethernet, MaxGil and GilWeight choose the table.") },
    { row("zones", "Api.Travel.ZoneCosts?", "Territory, Costs (seconds by territory) and Blocked (zones past an unmet requirement); nil until the first is built."),
      row("status", "string", "Ready, Updating, Building or Unavailable.") }, "GetZoneCosts")
add("routes", "Travel.InvalidateZoneCosts", "InvalidateZoneCosts", "function",
    "Travel.InvalidateZoneCosts()",
    "Builds the zone tables anew at their next read, after a change they do not see (an attunement). API-Lib.",
    nil, nil, "InvalidateZoneCosts")
add("routes", "Travel.CreateJourney", "CreateJourney", "function",
    "Travel.CreateJourney(options: table): Api.Travel.Journey",
    "A journey that follows a route across zones; its Update acts from the owner's update. Each walk retains one native sampled endpoint and the C++ follower moves it. Start's destination may name an AetheryteId: arrival requires confirmed attunement. API-Lib.",
    { row("options", "table", "Controller (from Navigation.CreateController) is required; MaxReplans, StepTimeoutMs (default 90000: a walk fails after this long without coming 5 yalms closer), PauseInCombat (default true: wait in combat; false: walks go on, talks and teleports wait), AttuneOnTheWay (default true: attune unattuned main crystals passed within 6 yalms), AllowFlight (default true: fly where the aether currents are complete; flights under 30 yalms walk), AllowMount (default true; false: every walk on foot), AllowDiving (default true), WalkSlowly (default false; true: every walk on foot in the game's walk mode), RouteOptions.") },
    { row("journey", "Api.Travel.Journey", "Start, Update, Stop, SetPauseInCombat (changes PauseInCombat under way, no new plan), GetState, IsActive, IsAttuning, GetRoute, GetLog, GetAvoided, GetProblems (failed walks with start and target), GetTeleports (teleports that arrived). It pauses while the mesh builds or reconnects (Navigation.GetState) and plans again when the mesh changes.") }).sideEffect =
    "Moves, talks, teleports and attunes aetherytes while its Update runs: it walks to within 3 yalms of a crystal's edge, then up to 3 interactions in 30 seconds. MinionCore's Travel mode uses it."
add("routes", "Travel.GetTerritory", "GetTerritory", "function",
    "Travel.GetTerritory(id: integer): Api.Travel.Territory?", "One territory of the graph. API-Lib.",
    { row("id", "integer", "TerritoryType row ID.") },
    { row("territory", "Api.Travel.Territory?", "Nil when unknown or before Ready.") }, "GetTerritory")
add("routes", "Travel.GetTerritories", "GetTerritories", "function",
    "Travel.GetTerritories(): Api.Travel.Territory[]?", "Every territory of the graph, sorted by name. API-Lib.",
    nil, { row("territories", "Api.Travel.Territory[]?", "Nil until Ready.") }, "GetTerritories")
add("routes", "Travel.SearchTerritories", "SearchTerritories", "function",
    "Travel.SearchTerritories(text: string, limit?: integer): Api.Travel.Territory[]",
    "Territories whose name contains the text, or with that ID. API-Lib.",
    { row("text", "string", "Part of a name, or an exact ID."), row("limit", "integer?", "Default 20.") },
    { row("territories", "Api.Travel.Territory[]", "New list.") }, "SearchTerritories")
add("routes", "Travel.GetEdgesFrom", "GetEdgesFrom", "function",
    "Travel.GetEdgesFrom(territoryId: integer): Api.Travel.Edge[]?", "Connections that start in a territory, teleports excluded. In the player's zone also warps of NPCs the layout data does not place, where the game shows them. API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID.") },
    { row("edges", "Api.Travel.Edge[]?", "Nil until Ready.") }, "GetEdgesFrom")
add("routes", "Travel.GetEdgesTo", "GetEdgesTo", "function",
    "Travel.GetEdgesTo(territoryId: integer): Api.Travel.Edge[]?", "Connections that arrive in a territory, teleports included. API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID.") },
    { row("edges", "Api.Travel.Edge[]?", "Nil until Ready.") }, "GetEdgesTo")
add("routes", "Travel.GetTeleports", "GetTeleports", "function",
    "Travel.GetTeleports(): Api.Travel.Edge[]?", "Teleport connections; they start anywhere. API-Lib.",
    nil, { row("teleports", "Api.Travel.Edge[]?", "Nil until Ready.") }, "GetTeleports")
add("routes", "Travel.GetEdge", "GetEdge", "function",
    "Travel.GetEdge(id: string): Api.Travel.Edge?", "One connection by its ID, such as exit:132:7001. For an exit with a measured approach this page also shows its approach and push points. API-Lib.",
    { row("id", "string", "Edge ID.") },
    { row("edge", "Api.Travel.Edge?", "Nil when unknown or before Ready.") }, "GetEdge")
add("routes", "Travel.DescribeEdge", "DescribeEdge", "function",
    "Travel.DescribeEdge(edge: Api.Travel.Edge|table): string", "One-line text of a connection. The edge lists above use it. API-Lib.",
    { row("edge", "Api.Travel.Edge|table", "A graph or draft connection.") },
    { row("text", "string", "Such as \"Exit to Central Shroud\".") })
add("routes", "Travel.ToMapCoordinates", "ToMapCoordinates", "function",
    "Travel.ToMapCoordinates(territoryId: integer, x: number, z: number): number?, number?",
    "World X/Z to the map coordinates the game shows. API-Lib.",
    { row("territoryId", "integer", "TerritoryType row ID."), row("x", "number", "World X."), row("z", "number", "World Z.") },
    { row("mapX", "number?", "Nil until the travel graph is Ready, and for a territory without a map."),
        row("mapY", "number?", "Nil until the travel graph is Ready, and for a territory without a map.") })
add("routes", "Travel.ParseLegacyCondition", "ParseLegacyCondition", "function",
    "Travel.ParseLegacyCondition(text: string, source?: string): Api.Travel.Condition?",
    "Convert legacy profile requirement text into a condition; nothing runs. This page also describes, checks and evaluates it. API-Lib.",
    { row("text", "string", "Such as QuestCompleted(66045) and Player.level >= 15, In(Player.job,19,21), IsOnMap(129) or ItemCount(4868) < 1."), row("source", "string?", "Label kept in opaque conditions.") },
    { row("condition", "Api.Travel.Condition?", "Nil for empty text; unsupported parts become opaque.") }, "ParseLegacyCondition")
add("routes", "Travel.DescribeCondition", "DescribeCondition", "function",
    "Travel.DescribeCondition(condition?: Api.Travel.Condition): string", "Readable text of a condition. API-Lib.",
    { row("condition", "Api.Travel.Condition?", "Nil means always.") }, { row("text", "string", "Description.") })
add("routes", "Travel.ValidateCondition", "ValidateCondition", "function",
    "Travel.ValidateCondition(condition: Api.Travel.Condition): boolean, string[]?", "Check the shape of a condition. API-Lib.",
    { row("condition", "Api.Travel.Condition", "Condition table.") },
    { row("valid", "boolean", "Well formed."), row("problems", "string[]?", "What is wrong.") })
add("routes", "Travel.GetExpressionNames", "GetExpressionNames", "function",
    "Travel.GetExpressionNames(): { Name, Group, Arguments, Result, Description, Example }[]",
    "Names an expression condition can use; this page also checks and evaluates an expression. API-Lib.",
    {},
    { row("names", "table[]", "A new list in help order, grouped: Name, Group, Arguments (types, comma separated), Result (number, boolean or any), Description, Example.") },
    "GetExpressionNames")
add("routes", "Travel.EvaluateCondition", "EvaluateCondition", "function",
    "Travel.EvaluateCondition(condition?: Api.Travel.Condition, values?: table): boolean?, string?", "Check a condition against your character. API-Lib.",
    { row("condition", "Api.Travel.Condition?", "Nil is true."), row("values", "table<string, string|number|boolean>?", "What value conditions compare with; a missing value is unknown.") },
    { row("value", "boolean?", "Nil when it cannot be decided now."), row("reason", "string?", "Why.") },
    "EvaluateCondition")

-- Reads in the Commands section are functions; calls that change game or addon
-- state are commands.
local readIds = {
    ["Travel.IsAetheryteAttuned"] = true, ["Travel.IsChocoboPorterRegistered"] = true,
    ["Travel.FindDestination"] = true, ["Travel.GetWarpDestination"] = true, ["Travel.GetTerritoryExits"] = true,
}
local commandIds = {
    ["Travel.UpdateDestinations"] = true, ["Travel.Teleport"] = true, ["Travel.TeleportAethernet"] = true,
    ["Travel.SelectWorldTravelCategory"] = true, ["Travel.SelectWorldTravelWorld"] = true,
    ["Travel.CancelWorldTravel"] = true, ["Travel.VisitWorld"] = true, ["Travel.InvalidateZoneCosts"] = true,
}
for _, member in ipairs(group.members) do
    if readIds[member.id] then
        member.role = "functions"
    elseif commandIds[member.id] then
        member.command = true
    end
end

ApiExplorerRegistry.Register(group)

local function describeDestinations()
    local parts = {}
    local count = 0
    for _, destination in Travel.IterateDestinations() do
        count = count + 1
        if count <= 12 then
            parts[#parts + 1] = tostring(destination.AetheryteId) .. "/" .. tostring(destination.SubIndex) ..
                " " .. tostring(destination.GilCost) .. "g"
        end
    end
    if count > 12 then
        parts[#parts + 1] = "+" .. tostring(count - 12)
    end
    return #parts > 0 and table.concat(parts, " | ") or "empty"
end

local function describeAethernet(aethernet)
    if not aethernet then
        return "nil"
    end
    local parts = {}
    for position, node in ipairs(aethernet.Nodes) do
        parts[#parts + 1] = tostring(position) .. ": " .. tostring(node.AetheryteId) ..
            (node.IsLocked and " locked" or "") .. (position == aethernet.CurrentIndex and " here" or "")
    end
    return table.concat(parts, " | ")
end

local function describeWorldTravel(travelState)
    if not travelState then
        return "nil"
    end
    local worlds = {}
    for position, world in ipairs(travelState.Worlds) do
        if not world.IsSpecial then
            worlds[#worlds + 1] = tostring(position) .. ": " .. tostring(world.WorldId) .. (world.IsBlocked and " blocked" or "")
        end
    end
    return "category " .. App.Display(travelState.SelectedCategoryId) .. ", confirm " .. App.Display(travelState.HasPendingConfirmation) ..
        " | " .. table.concat(worlds, " | ")
end

local function describeSummary(summary)
    if not summary then
        return "nil"
    end
    return tostring(summary.Edges) .. " connections: " .. tostring(summary.Exits) .. " exits, " .. tostring(summary.Warps) ..
        " warps, " .. tostring(summary.Scripted) .. " scripted, " .. tostring(summary.Aethernet) .. " aethernet, " ..
        tostring(summary.Teleports) .. " teleports; " .. tostring(summary.Territories) .. " territories, " ..
        tostring(summary.Problems) .. " problems"
end

-- The named fields of a table as rows.
local function fieldsResult(value, names, prefix)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        App.AddRow(result, prefix .. name, value[name])
    end
    return result
end

local function territoryList(territories, empty)
    local result = App.TableResult({ "Id", "Name", "Code", "Shared", "ExitCount", "EntryCount" })
    result.empty = empty
    for _, territory in ipairs(territories) do
        App.AddRow(result, territory.Id, territory.Name, territory.Code, territory.Shared, territory.ExitCount, territory.EntryCount)
    end
    return result
end

local function edgeList(edges)
    local result = App.TableResult({ "Kind", "Routable", "Cost", "Id", "Text" })
    result.empty = "No connections."
    for _, edge in ipairs(edges) do
        App.AddRow(result, edge.Kind, edge.Routable, string.format("%.0f", edge.Cost or 0), edge.Id, Travel.DescribeEdge(edge))
    end
    return result
end

-- A condition's text, shape check and value now.
local function conditionRows(result, condition)
    local valid, problems = Travel.ValidateCondition(condition)
    local value, reason = Travel.EvaluateCondition(condition)
    App.AddRow(result, "DescribeCondition", Travel.DescribeCondition(condition))
    App.AddRow(result, "ValidateCondition", App.Display(valid) .. (problems and ("; " .. table.concat(problems, "; ")) or ""))
    App.AddRow(result, "EvaluateCondition", App.Display(value) .. (reason and ("; " .. reason) or ""))
end

-- Territory ID of the player's zone; the default for territory inputs.
local function currentTerritoryId()
    local context = World.GetContext()
    return context and context.TerritoryTypeId or 0
end

function TravelApiExplorer.Create(app, state)
    state.aetheryteId = 8
    state.porterStandId = 1179648
    state.aetherCurrentId = 0
    state.subIndex = 0
    state.position = 1
    state.worldId = 0
    state.warpId = 1
    state.territoryId = 129
    state.searchText = ""
    state.edgeId = ""
    state.conditionText = ""
    state.expressionText = ""
    state.lastResult = ""
end

function TravelApiExplorer.Apply(app, state, pending)
    if pending.porterStandId ~= nil then state.porterStandId = math.max(1179648, math.min(1179743, pending.porterStandId)) end
    if pending.aetheryteId ~= nil then state.aetheryteId = math.max(0, math.min(4294967295, pending.aetheryteId)) end
    if pending.aetherCurrentId ~= nil then state.aetherCurrentId = math.max(0, math.min(4294967295, pending.aetherCurrentId)) end
    if pending.subIndex ~= nil then state.subIndex = math.max(0, math.min(255, pending.subIndex)) end
    if pending.position ~= nil then state.position = math.max(1, math.min(512, pending.position)) end
    if pending.worldId ~= nil then state.worldId = math.max(0, math.min(65535, pending.worldId)) end
    if pending.warpId ~= nil then state.warpId = math.max(0, math.min(4294967295, pending.warpId)) end
    if pending.territoryId ~= nil then state.territoryId = math.max(0, math.min(4294967295, pending.territoryId)) end
    if type(pending.searchText) == "string" then state.searchText = pending.searchText end
    if type(pending.edgeId) == "string" then state.edgeId = pending.edgeId end
    if type(pending.conditionText) == "string" then state.conditionText = pending.conditionText end
    if type(pending.expressionText) == "string" then state.expressionText = pending.expressionText end
end

function TravelApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Travel" then return end
    if app.selectedTabId == "routes" then
        local statusOk, status, progress, detail = app:CheckedCall("Travel", "Travel.GetRouteStatus", Travel.GetRouteStatus)
        app.live["Travel.GetRouteStatus"] = statusOk and (App.Display(status) .. " " .. string.format("%.0f%%", (progress or 0) * 100) ..
            (detail ~= "" and (", " .. tostring(detail)) or "")) or "Unavailable"
        local summaryOk, summary = app:CheckedCall("Travel", "Travel.GetRouteSummary", Travel.GetRouteSummary)
        app.live["Travel.GetRouteSummary"] = summaryOk and describeSummary(summary) or "Unavailable"
        return
    end
    if app.selectedTabId ~= "live" then return end
    local countOk, count = app:CheckedCall("Travel", "Travel.IterateDestinations", function()
        local destinations = 0
        for _ in Travel.IterateDestinations() do destinations = destinations + 1 end
        return destinations
    end)
    app.live["Travel.IterateDestinations"] = countOk and (tostring(count) .. " destinations") or "Unavailable"
    local listOk, list = app:CheckedCall("Travel", "Travel.GetDestination", describeDestinations)
    app.live["Travel.GetDestination"] = listOk and list or "Unavailable"
    local ticketOk, ticket = app:CheckedCall("Travel", "Travel.IsTicketPromptPending", Travel.IsTicketPromptPending)
    app.live["Travel.IsTicketPromptPending"] = ticketOk and App.Display(ticket) or "Unavailable"
    local homeOk, home = app:CheckedCall("Travel", "Travel.GetHomeAetheryteId", Travel.GetHomeAetheryteId)
    app.live["Travel.GetHomeAetheryteId"] = homeOk and App.Display(home) or "Unavailable"
    local aetherOk, aethernet = app:CheckedCall("Travel", "Agent.TelepotTown.GetAethernet", Agent.TelepotTown.GetAethernet)
    app.live["Agent.TelepotTown.GetAethernet"] = aetherOk and describeAethernet(aethernet) or "Unavailable"
    local worldOk, worldState = app:CheckedCall("Travel", "Agent.WorldTravel.GetState", Agent.WorldTravel.GetState)
    app.live["Agent.WorldTravel.GetState"] = worldOk and describeWorldTravel(worldState) or "Unavailable"
end

-- Each run builds its result inside one protected call; a returned string is a message.
local runs = {}

-- A call without arguments whose return values are shown as they are.
local function returns(action)
    return function(app)
        return app:ReturnsResult("Travel", action, Travel[action]())
    end
end

function runs.IsAetheryteAttuned(app, state)
    return app:ReturnsResult("Travel", "IsAetheryteAttuned", Travel.IsAetheryteAttuned(state.aetheryteId))
end

function runs.IsChocoboPorterRegistered(app, state)
    return app:ReturnsResult("Travel", "IsChocoboPorterRegistered", Travel.IsChocoboPorterRegistered(state.porterStandId))
end

function runs.Teleport(app, state)
    return app:ReturnsResult("Travel", "Teleport", Travel.Teleport(state.aetheryteId, state.subIndex))
end

function runs.TeleportAethernet(app, state)
    return app:ReturnsResult("Travel", "TeleportAethernet", Travel.TeleportAethernet(state.aetheryteId))
end

function runs.SelectWorldTravelCategory(app, state)
    return app:ReturnsResult("Travel", "SelectWorldTravelCategory", Travel.SelectWorldTravelCategory(state.position))
end

function runs.SelectWorldTravelWorld(app, state)
    return app:ReturnsResult("Travel", "SelectWorldTravelWorld", Travel.SelectWorldTravelWorld(state.position))
end

function runs.VisitWorld(app, state)
    return app:ReturnsResult("Travel", "VisitWorld", Travel.VisitWorld(state.worldId))
end

runs.UpdateDestinations = returns("UpdateDestinations")
runs.CancelWorldTravel = returns("CancelWorldTravel")

function runs.FindDestination(app, state)
    local destination = Travel.FindDestination(state.aetheryteId, state.subIndex)
    if not destination then
        return app:ReturnsResult("Travel", "FindDestination", nil)
    end
    return fieldsResult(destination, { "Index", "AetheryteId", "SubIndex", "TerritoryId", "GilCost", "Ward", "Plot",
        "IsFavourite", "IsFreeAetheryte" }, "destination.")
end

function runs.GetWarpDestination(app, state)
    local destination, status = Travel.GetWarpDestination(state.warpId)
    local result = App.TableResult({ "Return", "Value" })
    App.AddRow(result, "status", status)
    if destination then
        local level = destination.Destination
        App.AddRow(result, "destination.Resolution", destination.Resolution)
        App.AddRow(result, "destination.Destination.Territory", level and level.Territory)
        App.AddRow(result, "destination.Destination X, Y, Z", level and string.format("%.1f, %.1f, %.1f", level.X or 0, level.Y or 0, level.Z or 0))
    else
        App.AddRow(result, "destination", nil)
    end
    return result
end

function runs.GetTerritoryExits(app, state)
    local exits, status, sources = Travel.GetTerritoryExits(state.territoryId)
    if not exits then
        return app:ReturnsResult("Travel", "GetTerritoryExits", nil, status)
    end
    local result = App.TableResult({ "index", "Exit row", "Links", "Resolutions" })
    result.note = tostring(status) .. ", " .. Theme.Count(sources and #sources or 0, "layout file") .. " read"
    result.empty = "No exported exits."
    for index, exit in ipairs(exits) do
        local resolutions = {}
        for _, link in ipairs(exit.Links) do
            resolutions[#resolutions + 1] = tostring(link.Resolution)
        end
        App.AddRow(result, index, exit.Exit and exit.Exit.RowId, #exit.Links, table.concat(resolutions, ", "))
    end
    return result
end

function runs.PrepareRoutes(app)
    return app:ReturnsResult("Travel", "PrepareRoutes", Travel.PrepareRoutes(50))
end

function runs.GetRouteProblems(app)
    local problems = Travel.GetRouteProblems()
    if not problems then
        return app:ReturnsResult("Travel", "GetRouteProblems", nil)
    end
    local result = App.TableResult({ "index", "problem" })
    result.empty = "No problems."
    for index, problem in ipairs(problems) do
        App.AddRow(result, index, problem)
    end
    return result
end

function runs.CanAttuneAetheryte(app, state)
    return app:ReturnsResult("Travel", "CanAttuneAetheryte", Travel.CanAttuneAetheryte(state.aetheryteId))
end

function runs.CanAttuneAetherCurrent(app, state)
    return app:ReturnsResult("Travel", "CanAttuneAetherCurrent", Travel.CanAttuneAetherCurrent(state.aetherCurrentId))
end

function runs.FindUnattunedAetheryte(app)
    local found = Travel.FindUnattunedAetheryte()
    if not found then
        return app:ReturnsResult("Travel", "FindUnattunedAetheryte", nil)
    end
    return fieldsResult(found, { "AetheryteId", "Name", "X", "Y", "Z", "Distance" }, "aetheryte.")
end

function runs.FindRoute(app, state)
    local route = Travel.FindRoute({ TerritoryId = state.territoryId })
    local result = App.TableResult({ "step", "Kind", "Text" })
    result.note = tostring(route.Status) .. (route.Reason and (": " .. route.Reason) or "") ..
        string.format("; cost %.0f s, %s gil", route.Cost or 0, tostring(route.Gil or 0)) ..
        (route.WalkFailed and "; the walk in the zone failed" or "")
    result.empty = "No steps."
    for index, step in ipairs(route.Steps or {}) do
        App.AddRow(result, index, step.Kind, step.Text)
    end
    for _, blocker in ipairs(route.Blockers or {}) do
        App.AddRow(result, "blocked", blocker.Edge.Kind, Travel.DescribeEdge(blocker.Edge) .. ": " .. tostring(blocker.Reason))
    end
    return result
end

function runs.GetZoneCosts(app)
    local zones, status = Travel.GetZoneCosts()
    if not zones then
        return app:ReturnsResult("Travel", "GetZoneCosts", nil, status)
    end
    local ids = {}
    for territoryId in pairs(zones.Costs) do ids[#ids + 1] = territoryId end
    table.sort(ids, function(left, right) return zones.Costs[left] < zones.Costs[right] end)
    local result = App.TableResult({ "TerritoryId", "Name", "Seconds", "Blocked" })
    result.note = tostring(status) .. "; from territory " .. tostring(zones.Territory)
    for _, territoryId in ipairs(ids) do
        local territory = Travel.GetTerritory(territoryId)
        App.AddRow(result, territoryId, territory and territory.Name, string.format("%.0f", zones.Costs[territoryId]),
            zones.Blocked[territoryId] == true)
    end
    return result
end

function runs.InvalidateZoneCosts()
    Travel.InvalidateZoneCosts()
    return "The zone tables are built anew at their next read."
end

function runs.GetTerritory(app, state)
    local territory = Travel.GetTerritory(state.territoryId)
    if not territory then
        return app:ReturnsResult("Travel", "GetTerritory", nil)
    end
    return fieldsResult(territory, { "Id", "Name", "Code", "Shared", "MapId", "IntendedUse", "AetheryteId",
        "ExitCount", "EntryCount" }, "territory.")
end

function runs.GetTerritories(app)
    local territories = Travel.GetTerritories()
    if not territories then
        return app:ReturnsResult("Travel", "GetTerritories", nil)
    end
    return territoryList(territories, "No territories.")
end

function runs.SearchTerritories(app, state)
    return territoryList(Travel.SearchTerritories(state.searchText), "No territory matches.")
end

local function edges(action)
    return function(app, state)
        local list = Travel[action](state.territoryId)
        if not list then
            return app:ReturnsResult("Travel", action, nil)
        end
        return edgeList(list)
    end
end
runs.GetEdgesFrom = edges("GetEdgesFrom")
runs.GetEdgesTo = edges("GetEdgesTo")

function runs.GetTeleports(app)
    local list = Travel.GetTeleports()
    if not list then
        return app:ReturnsResult("Travel", "GetTeleports", nil)
    end
    return edgeList(list)
end

function runs.GetEdge(app, state)
    local edge = Travel.GetEdge(state.edgeId)
    if not edge then
        return app:ReturnsResult("Travel", "GetEdge", nil)
    end
    local result = fieldsResult(edge, { "Id", "Kind", "From", "FromName", "To", "ToName", "X", "Y", "Z", "Radius",
        "EntityKind", "EntityId", "Name", "AetheryteId", "WarpId", "Gil", "Cost", "Routable", "Status", "Source",
        "ConditionText", "Note", "ApproachX", "ApproachY", "ApproachZ", "ApproachRadius", "PushX", "PushY", "PushZ" }, "edge.")
    App.AddRow(result, "DescribeEdge", Travel.DescribeEdge(edge))
    return result
end

function runs.ParseLegacyCondition(app, state)
    local condition = Travel.ParseLegacyCondition(state.conditionText, "API-Explorer")
    if condition == nil then
        return app:ReturnsResult("Travel", "ParseLegacyCondition", nil)
    end
    local result = App.TableResult({ "Call", "Value" })
    conditionRows(result, condition)
    return result
end

function runs.GetExpressionNames(app, state)
    local result = App.TableResult({ "Group", "Call", "Result", "Example", "Description" })
    for _, entry in ipairs(Travel.GetExpressionNames()) do
        local callText = entry.Arguments ~= "" and (entry.Name .. "(" .. entry.Arguments .. ")") or entry.Name
        App.AddRow(result, entry.Group, callText, entry.Result, entry.Example, entry.Description)
    end
    -- The expression entered is checked and evaluated above the list.
    if state.expressionText ~= "" then
        local condition = { type = "expression", text = state.expressionText }
        local valid, problems = Travel.ValidateCondition(condition)
        local value, reason = Travel.EvaluateCondition(condition)
        result.note = "Expression: valid " .. App.Display(valid) .. (problems and (" (" .. table.concat(problems, "; ") .. ")") or "") ..
            ", now " .. App.Display(value) .. (reason and (" (" .. reason .. ")") or "")
    end
    return result
end

-- Two sample conditions: health of the player and of the target, at most 50 percent.
function runs.EvaluateCondition(app)
    local result = App.TableResult({ "condition", "value", "reason" })
    for _, condition in ipairs({ { type = "health", who = "player", atMost = 50 }, { type = "health", who = "target", atMost = 50 } }) do
        local value, reason = Travel.EvaluateCondition(condition)
        App.AddRow(result, Travel.DescribeCondition(condition), value, reason)
    end
    return result
end

function TravelApiExplorer.Execute(app, state, action)
    if action == "territoryHere" then
        local ok, territoryId = app:CheckedCall("Travel", "Travel.GetTerritory", currentTerritoryId)
        if ok then
            state.territoryId = territoryId
        end
        return
    end
    local run = runs[action]
    if not run then
        state.lastResult = "Unknown Travel action."
        return
    end
    local ok, result = app:CheckedCall("Travel", "Travel." .. action, run, app, state)
    state.lastResult = ok and result or App.FormatResult(result)
end

-- The inputs of each call.
local aetheryteInput = { key = "aetheryteId", label = "aetheryteId", type = "int", tooltip = "Aetheryte row ID" }
local subIndexInput = { key = "subIndex", label = "subIndex", type = "int", tooltip = "Housing sub-index; 0 otherwise" }
local positionInput = { key = "position", label = "position", type = "int", tooltip = "Position from 1" }
local territoryInputs = {
    { key = "territoryId", label = "territoryTypeId", type = "int", tooltip = "TerritoryType row ID" },
    { key = "territoryHere", label = "Use this zone", type = "button", action = "territoryHere" },
}
group.inputs = {
    IsAetheryteAttuned = { aetheryteInput },
    IsChocoboPorterRegistered = { { key = "porterStandId", label = "standId", type = "int",
        tooltip = "ChocoboTaxiStand row ID, 1179648 to 1179743" } },
    Teleport = { aetheryteInput, subIndexInput },
    TeleportAethernet = { aetheryteInput },
    SelectWorldTravelCategory = { positionInput },
    SelectWorldTravelWorld = { positionInput },
    VisitWorld = { { key = "worldId", label = "worldId", type = "int", tooltip = "World row ID" } },
    FindDestination = { aetheryteInput, subIndexInput },
    GetWarpDestination = { { key = "warpId", label = "warpId", type = "int", tooltip = "Warp row ID" } },
    GetTerritoryExits = territoryInputs,
    CanAttuneAetheryte = { aetheryteInput },
    CanAttuneAetherCurrent = { { key = "aetherCurrentId", label = "aetherCurrentId", type = "int", tooltip = "AetherCurrent row ID" } },
    FindRoute = territoryInputs,
    GetTerritory = territoryInputs,
    GetEdgesFrom = territoryInputs,
    GetEdgesTo = territoryInputs,
    SearchTerritories = { { key = "searchText", label = "text", type = "text", hint = "Part of a name, or an ID" } },
    GetEdge = { { key = "edgeId", label = "id", type = "text", hint = "exit:132:7001" } },
    ParseLegacyCondition = { { key = "conditionText", label = "text", type = "text", hint = "QuestCompleted(66045)" } },
    GetExpressionNames = { { key = "expressionText", label = "expression", type = "text", hint = "GrandCompany == 2 and not InFate",
        tooltip = "Checked and evaluated above the list" } },
}

group.create = TravelApiExplorer.Create
group.apply = TravelApiExplorer.Apply
group.refresh = TravelApiExplorer.Refresh
group.execute = TravelApiExplorer.Execute
end
