-- Fishing: rod and spearfishing values, fish log data and bait/window commands.
-- Live values refresh at the panel rate while the Live section is open;
-- commands run only on Run.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
FishingApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Fishing", icon = Icons.Fish or Icons.Water or Icons.Cube,
    source = "FFXIVMinion.d.lua / Fishing, Agent.Catch",
    summary = "Rod and spearfishing values, fish log data and bait commands.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "data", label = "Data" },
        { id = "commands", label = "Commands" },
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

-- Live ------------------------------------------------------------------------
add("live", "Fishing.GetRod", "GetRod", "function",
    "Fishing.GetRod(): Api.FishingRod?", "Rod handle, or nil without a fishing handler.",
    nil, { row("rod", "Api.FishingRod?", "Reused handle.") }, nil, "Fishing.GetRod")
local rodProperties = {
    { "State", "integer?", "Fishing.State value." },
    { "BiteStrength", "integer?", "Fishing.BiteStrength value, only during a bite." },
    { "IsAtFishingHole", "boolean?", "At a fishing hole (native CanFish)." },
    { "CanMooch", "boolean?", "Mooch the previous catch." },
    { "CanMooch2", "boolean?", "Mooch II the previous catch." },
    { "CanRelease", "boolean?", "Release the previous catch." },
    { "CanIdenticalCast", "boolean?", "Identical Cast available." },
    { "CanSurfaceSlap", "boolean?", "Surface Slap available." },
    { "BaitFlags", "integer?", "Current cast bait flags." },
    { "SwimBaitIndex", "integer?", "Selected swim bait, 1-based." },
}
for _, spec in ipairs(rodProperties) do
    add("live", "FishingRod." .. spec[1], spec[1], "property",
        "rod." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "FishingRod." .. spec[1])
end
add("live", "FishingRod.GetSwimBait", "GetSwimBait", "function",
    "rod:GetSwimBait(index: integer): integer?", "Stored swim bait Item IDs 1-3.",
    { row("index", "integer", "1 to SwimBaitCount.") }, { row("itemId", "integer?", "Nil when empty.") },
    nil, "FishingRod.GetSwimBait")
add("live", "Fishing.GetVoyage", "GetVoyage", "function",
    "Fishing.GetVoyage(): Api.OceanVoyage?", "Ocean fishing voyage, or nil outside one.",
    nil, { row("voyage", "Api.OceanVoyage?", "Reused handle.") }, nil, "Fishing.GetVoyage")
local voyageProperties = {
    { "RouteId", "integer?", "IKDRoute row ID." },
    { "Status", "integer?", "Fishing.VoyageStatus value." },
    { "Stop", "integer?", "Current stop, 1 to 3." },
    { "StopDuration", "integer?", "Seconds of one stop." },
    { "TimeLeft", "number?", "Seconds left at the stop, only while fishing." },
    { "WeatherId", "integer?", "Weather row ID." },
    { "IsSpectralCurrent", "boolean?", "A spectral current is active." },
    { "Points", "integer?", "Points so far, without bonuses." },
    { "ResultPoints", "integer?", "Final points, only once finished." },
    { "MissionCount", "integer", "Number of missions (3)." },
    { "CatchCount", "integer", "Number of catch positions (60)." },
}
for _, spec in ipairs(voyageProperties) do
    add("live", "OceanVoyage." .. spec[1], "voyage." .. spec[1], "property",
        "voyage." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "OceanVoyage." .. spec[1])
end
add("live", "OceanVoyage.GetMission", "voyage.GetMission", "function",
    "voyage:GetMission(index: integer): integer?, integer?", "Missions 1-3 with their progress.",
    { row("index", "integer", "1 to MissionCount.") },
    { row("missionId", "integer?", "IKDPlayerMissionCondition row ID."), row("progress", "integer?", "Progress so far.") },
    nil, "OceanVoyage.GetMission")
add("live", "OceanVoyage.GetCatch", "voyage.GetCatch", "function",
    "voyage:GetCatch(index: integer): integer?, integer?, integer?, integer?", "Your catches: 20 per stop, normal fish first, then the spectral current's.",
    { row("index", "integer", "1 to CatchCount.") },
    { row("itemId", "integer?", "Nil while none was caught."), row("amount", "integer?", "Caught, large ones included."),
        row("large", "integer?", "Large ones; each pays twice."), row("points", "integer?", "Points of this fish.") },
    nil, "OceanVoyage.GetCatch")
add("live", "Fishing.GetBait", "GetBait", "function",
    "Fishing.GetBait(): integer?", "Selected bait Item ID.",
    nil, { row("itemId", "integer?", "Nil without bait or character data.") }, nil, "Fishing.GetBait")
add("live", "Agent.Catch.GetCatch", "Agent.Catch.GetCatch", "function",
    "Agent.Catch.GetCatch(): Api.Agent.CatchData?", "Most recent catch kept by the Catch agent.",
    nil, { row("catch", "Api.Agent.CatchData?", "New table or nil.") }, "getCatch", "Agent.Catch.GetCatch")
add("live", "Fishing.GetSpearfishing", "GetSpearfishing", "function",
    "Fishing.GetSpearfishing(): Api.Spearfishing?", "Spearfishing handle while the SpearFishing window is ready.",
    nil, { row("spearfishing", "Api.Spearfishing?", "Reused handle.") }, nil, "Fishing.GetSpearfishing")
add("live", "Spearfishing.GetFish", "GetFish", "function",
    "spearfishing:GetFish(index: integer): Api.SpearfishLane?",
    "Fish lanes; the live value lists Position, Speed, Size, HitWidth and FleeWidth per lane.",
    { row("index", "integer", "1 to FishCount.") }, { row("fish", "Api.SpearfishLane?", "Nil for an empty lane.") },
    nil, "Spearfishing.GetFish")
add("live", "Spearfishing.SetHitWidth", "SetHitWidth", "function",
    "spearfishing:SetHitWidth(index: integer, width: integer): boolean, string",
    "Native hit width of a lane, read by the game's Gig hit test.",
    { row("index", "integer", "1 to FishCount."), row("width", "integer", "0 to 65535.") },
    { row("written", "boolean", "False while the window or lane is empty."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    nil)
group.members[#group.members].sideEffect = "Changes the lane's hit width until the fish leaves."
group.members[#group.members].command = true
group.members[#group.members].example = [[
local spear = Fishing.GetSpearfishing()
if spear then
    spear:SetHitWidth(1, 200)
end]]

-- Data ------------------------------------------------------------------------
local dataSpecs = {
    { "GetFishParameter", "itemId", "Api.GameData.CachedRow?", "FishParameter row of a rod fish.", "item" },
    { "GetSpearfishingItem", "itemId", "Api.GameData.CachedRow?", "SpearfishingItem row of a spearfish.", "item" },
    { "GetSpearfishData", "itemId", "Api.Fishing.SpearfishData?", "Window size, speed and Swimming Shadows predators of a spearfish.", "item" },
    { "IsFishCaught", "itemId", "boolean?", "Fish log catch for a rod fish or spearfish.", "item" },
    { "FindSpotsByFish", "itemId", "integer[]?", "FishingSpot IDs that list a fish.", "item" },
    { "GetFishSources", "itemId", "Api.Fishing.FishSource[]?", "Observed bait, hookset, tug, weather and time windows of a fish.", "item" },
    { "GetSpot", "fishingSpotId", "Api.Fishing.Spot?", "Spot with linked IDs and center.", "spot" },
    { "GetSpotFish", "fishingSpotId", "integer[]?", "Fish Item IDs listed for a spot.", "spot" },
    { "GetSpotFishSources", "fishingSpotId", "Api.Fishing.FishSource[]?", "Observed bite records of a spot.", "spot" },
    { "GetSpotPositions", "fishingSpotId", "Api.Fishing.StandingPosition[]", "Standing positions and headings to cast from; empty without data.", "spot" },
    { "IsSpotUnlocked", "fishingSpotId", "boolean?", "Fish log spot unlock.", "spot" },
}
local dataActions = {}
for _, spec in ipairs(dataSpecs) do
    dataActions[spec[1]] = spec
    add("data", "Fishing." .. spec[1], spec[1], "function",
        "Fishing." .. spec[1] .. "(" .. spec[2] .. ": integer): " .. spec[3],
        spec[4] .. " API-Lib.", { row(spec[2], "integer", "Row or Item ID.") },
        { row("result", spec[3], "Result or nil.") }, spec[1]).staticData = true
end
add("data", "Fishing.Actions", "Actions", "table",
    "Fishing.Actions: table<string, integer>",
    "Fisher Action IDs by name for Actions.Use: Cast, Hook, Mooch, MoochII, Quit, Release, Chum, Patience, PatienceII, PowerfulHookset, PrecisionHookset, ThaliaksFavor, Snagging, Collect, FishEyes, AmbitiousLure, ModestLure, DoubleHook, TripleHook, SurfaceSlap, IdenticalCast, MakeshiftBait, PrizeCatch, Gig, Fathom, SharkEye, SharkEyeII, VeteranTrade, NaturesBounty, Salvage, TruthOfOceans, VitalSight, BaitedBreath, ElectricCurrent. API-Lib.", nil,
    { row("actions", "table<string, integer>", "Shared read-only table.") }, "listActions").staticData = true

-- Commands --------------------------------------------------------------------
add("commands", "Fishing.SetBait", "SetBait", "function",
    "Fishing.SetBait(itemId: integer): boolean, string", "Change the rod bait. API-Lib.",
    { row("itemId", "integer", "Bait Item row ID.") },
    { row("submitted", "boolean", "Command sent."), row("status", "string", "Submitted, Unchanged, Rejected, Unavailable or NativeFault.") },
    "SetBait").sideEffect = "Changes the equipped bait."
add("commands", "Fishing.SelectSwimBait", "SelectSwimBait", "function",
    "Fishing.SelectSwimBait(position: integer): boolean, string", "Select a stored swim bait. API-Lib.",
    { row("position", "integer", "1 to 3.") },
    { row("submitted", "boolean", "Command sent."), row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") },
    "SelectSwimBait").sideEffect = "Changes the next cast's bait."
add("commands", "Fishing.ExitSpearfishing", "ExitSpearfishing", "function",
    "Fishing.ExitSpearfishing(): boolean, string", "Leave spearfishing. API-Lib.", nil,
    { row("submitted", "boolean", "Callback sent."), row("status", "string", "Submitted, Unavailable or NativeFault.") },
    "ExitSpearfishing").sideEffect = "Ends the spearfishing session."

ApiExplorerRegistry.Register(group)

local stateNames = {}
for name, value in pairs(Fishing.State) do
    stateNames[value] = name
end

local function display(value)
    if value == nil then return "nil" end
    if type(value) == "boolean" then return App.FormatBoolean(value) end
    return tostring(value)
end

-- "5111 (Iron Ore)", or the bare ID when the item has no name.
local function itemText(itemId)
    local name = itemId and Items.GetItemName(itemId)
    return name and (tostring(itemId) .. " (" .. name .. ")") or display(itemId)
end

-- One line for a nested value: "Key=value, ..." in key order.
local function flat(value)
    if type(value) ~= "table" then
        return value
    end
    local names = {}
    for name in pairs(value) do
        names[#names + 1] = name
    end
    table.sort(names, function(left, right) return tostring(left) < tostring(right) end)
    local parts = {}
    for _, name in ipairs(names) do
        local field = value[name]
        local text = type(field) == "table" and ("{" .. flat(field) .. "}") or App.Display(field)
        parts[#parts + 1] = tostring(name) .. "=" .. text
    end
    return table.concat(parts, ", ")
end

-- A record as one row per field; a list as one row per entry, with a column
-- per field of its records. Nil for a value that is no table.
local function valueResult(value)
    value = App.CopyReadOnlyView(value)
    if type(value) ~= "table" then
        return nil
    end
    if type(value[1]) == "table" then
        local columns, seen = {}, {}
        for _, entry in ipairs(value) do
            for name in pairs(entry) do
                if not seen[name] then
                    seen[name] = true
                    columns[#columns + 1] = name
                end
            end
        end
        table.sort(columns, function(left, right) return tostring(left) < tostring(right) end)
        local result = App.TableResult({ "index" })
        for index, name in ipairs(columns) do
            result.columns[index + 1] = tostring(name)
        end
        for index, entry in ipairs(value) do
            local row = App.AddRow(result, index)
            for column, name in ipairs(columns) do
                row[column + 1] = App.Display(flat(entry[name]))
            end
        end
        return result
    end
    if #value > 0 then
        local result = App.TableResult({ "index", "value" })
        for index, entry in ipairs(value) do
            App.AddRow(result, index, entry)
        end
        return result
    end
    local names = {}
    for name in pairs(value) do
        names[#names + 1] = name
    end
    table.sort(names, function(left, right) return tostring(left) < tostring(right) end)
    local result = App.TableResult({ "Field", "Value" })
    result.empty = "Empty table."
    for _, name in ipairs(names) do
        App.AddRow(result, name, flat(value[name]))
    end
    return result
end

function FishingApiExplorer.Create(app, state)
    state.itemId = 0
    state.spotId = 0
    state.baitItemId = 0
    state.swimBaitPosition = 1
    state.lastResult = ""
end

function FishingApiExplorer.Apply(app, state, pending)
    if pending.itemId ~= nil then
        state.itemId = math.max(0, math.min(4294967295, pending.itemId))
    end
    if pending.spotId ~= nil then
        state.spotId = math.max(0, math.min(4294967295, pending.spotId))
    end
    if pending.baitItemId ~= nil then
        state.baitItemId = math.max(0, math.min(4294967295, pending.baitItemId))
    end
    if pending.swimBaitPosition ~= nil then
        state.swimBaitPosition = math.max(1, math.min(3, pending.swimBaitPosition))
    end
end

local function describeMissions(voyage)
    local parts = {}
    for index = 1, voyage.MissionCount do
        local id, progress = voyage:GetMission(index)
        if id then
            parts[#parts + 1] = display(id) .. ": " .. display(progress)
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or "none"
end

-- The first caught fish only: the list grows to 60.
local function describeCatches(voyage)
    local kinds, first = 0, nil
    for index = 1, voyage.CatchCount do
        local itemId, amount, large, points = voyage:GetCatch(index)
        if itemId then
            kinds = kinds + 1
            first = first or (itemText(itemId) .. " x" .. display(amount) .. " (" .. display(large) .. " large), " .. display(points) .. " points")
        end
    end
    return kinds > 0 and (kinds .. " kinds, first: " .. first) or "none"
end

local function describeLanes(spear)
    local parts = {}
    for index = 1, spear.FishCount do
        local fish = spear:GetFish(index)
        if fish then
            parts[#parts + 1] = tostring(index) .. ": pos " .. string.format("%.0f", fish.Position) ..
                " speed " .. tostring(fish.Speed) .. " size " .. tostring(fish.Size) ..
                " hit " .. tostring(fish.HitWidth) .. " flee " .. tostring(fish.FleeWidth) .. (fish.IsGuaranteedLarge and " large" or "")
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "no fish"
end

function FishingApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Fishing" or app.selectedTabId ~= "live" then return end
    local ok, rod = app:CheckedCall("Fishing", "Fishing.GetRod", Fishing.GetRod)
    rod = ok and rod or nil
    app.live["Fishing.GetRod"] = rod and "Available" or "nil"
    for _, spec in ipairs(rodProperties) do
        local id = "FishingRod." .. spec[1]
        local value = rod and rod[spec[1]]
        if spec[1] == "State" and value ~= nil then
            app.live[id] = tostring(value) .. " (" .. (stateNames[value] or "?") .. ")"
        else
            app.live[id] = rod and display(value) or "nil"
        end
    end
    if rod then
        app.live["FishingRod.GetSwimBait"] = display(rod:GetSwimBait(1)) .. ", " ..
            display(rod:GetSwimBait(2)) .. ", " .. display(rod:GetSwimBait(3))
    else
        app.live["FishingRod.GetSwimBait"] = "nil"
    end

    local voyageOk, voyage = app:CheckedCall("Fishing", "Fishing.GetVoyage", Fishing.GetVoyage)
    voyage = voyageOk and voyage or nil
    app.live["Fishing.GetVoyage"] = voyage and "Available" or "nil"
    for _, spec in ipairs(voyageProperties) do
        app.live["OceanVoyage." .. spec[1]] = voyage and display(voyage[spec[1]]) or "nil"
    end
    app.live["OceanVoyage.GetMission"] = voyage and describeMissions(voyage) or "nil"
    app.live["OceanVoyage.GetCatch"] = voyage and describeCatches(voyage) or "nil"

    local baitOk, bait = app:CheckedCall("Fishing", "Fishing.GetBait", Fishing.GetBait)
    app.live["Fishing.GetBait"] = baitOk and itemText(bait) or "Unavailable"

    local catchOk, catch = app:CheckedCall("Fishing", "Agent.Catch.GetCatch", Agent.Catch.GetCatch)
    if catchOk and catch then
        app.live["Agent.Catch.GetCatch"] = itemText(catch.ItemId) .. " " .. string.format("%.1f", catch.Size / 10) ..
            " ilm x" .. tostring(catch.Amount)
    else
        app.live["Agent.Catch.GetCatch"] = catchOk and "nil" or "Unavailable"
    end

    local spearOk, spear = app:CheckedCall("Fishing", "Fishing.GetSpearfishing", Fishing.GetSpearfishing)
    spear = spearOk and spear or nil
    app.live["Fishing.GetSpearfishing"] = spear and ("point " .. display(spear.GatheringPointId) ..
        ", wariness " .. display(spear.Wariness)) or "nil"
    local lanesOk, lanes = app:CheckedCall("Fishing", "Spearfishing.GetFish", function()
        return spear and describeLanes(spear) or "nil"
    end)
    app.live["Spearfishing.GetFish"] = lanesOk and lanes or "Unavailable"
end

function FishingApiExplorer.Execute(app, state, action)
    -- "Use last catch" copies the Catch agent's fish into itemId.
    if action == "useLastCatch" then
        local ok, catch = app:CheckedCall("Fishing", "Agent.Catch.GetCatch", Agent.Catch.GetCatch)
        if ok and catch then
            state.itemId = catch.ItemId
        end
        return
    end
    local spec = dataActions[action]
    if spec then
        local argument = spec[5] == "item" and state.itemId or state.spotId
        local ok, value = app:CheckedCall("Fishing", "Fishing." .. action, Fishing[action], argument)
        if not ok then
            state.lastResult = App.FormatResult(value)
            return
        end
        local result = valueResult(value)
        if not result then
            result = app:ReturnsResult("Fishing", action, value)
        elseif action == "FindSpotsByFish" or action == "GetSpotFish" then
            -- Lists of IDs: name each entry.
            local idResult = App.TableResult({ "index", action == "GetSpotFish" and "itemId" or "fishingSpotId" })
            for index, id in ipairs(value) do
                App.AddRow(idResult, index, action == "GetSpotFish" and itemText(id) or id)
            end
            result = idResult
        end
        result.empty = result.empty or "Empty list."
        state.lastResult = result
        return
    end
    if action == "listActions" then
        state.lastResult = valueResult(Fishing.Actions) or app:ReturnsResult("Fishing", action, Fishing.Actions)
        return
    end
    if action == "getCatch" then
        local ok, value = app:CheckedCall("Fishing", "Agent.Catch.GetCatch", Agent.Catch.GetCatch)
        if not ok then
            state.lastResult = App.FormatResult(value)
        else
            state.lastResult = valueResult(value) or app:ReturnsResult("Fishing", action, value)
        end
        return
    end
    local ok, submitted, status
    if action == "SetBait" then
        ok, submitted, status = app:CheckedCall("Fishing", "Fishing.SetBait", Fishing.SetBait, state.baitItemId)
    elseif action == "SelectSwimBait" then
        ok, submitted, status = app:CheckedCall("Fishing", "Fishing.SelectSwimBait", Fishing.SelectSwimBait, state.swimBaitPosition)
    elseif action == "ExitSpearfishing" then
        ok, submitted, status = app:CheckedCall("Fishing", "Fishing.ExitSpearfishing", Fishing.ExitSpearfishing)
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Fishing", action, submitted, status) or App.FormatResult(submitted)
end

-- The IDs the Data rows use, and the inputs of each call.
local itemInput = { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" }
local spotInput = { key = "spotId", label = "fishingSpotId", type = "int", tooltip = "FishingSpot row ID" }
local catchButton = { key = "useLastCatch", label = "Use last catch", type = "button", action = "useLastCatch",
    tooltip = "Copy the Item ID of the last catch into itemId" }
group.inputs = {
    SetBait = { { key = "baitItemId", label = "itemId", type = "int", tooltip = "Bait Item row ID" } },
    SelectSwimBait = { { key = "swimBaitPosition", label = "position", type = "int", tooltip = "1 to 3" } },
}
for action, spec in pairs(dataActions) do
    group.inputs[action] = spec[5] == "item" and { itemInput, catchButton } or { spotInput }
end

group.create = FishingApiExplorer.Create
group.apply = FishingApiExplorer.Apply
group.refresh = FishingApiExplorer.Refresh
group.execute = FishingApiExplorer.Execute
end
