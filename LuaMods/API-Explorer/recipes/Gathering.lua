-- Gathering and Fishing recipes: several calls doing one task, for the Recipes
-- sections and the generated api-examples files. Gathering, collecting, bait
-- changes and leaving are functions you call.
do
ApiExplorerRegistry.AddRecipes("Gathering", [[
Gathering covers miner and botanist nodes: the open node and its slots (chance, yield, boon),
the collectable window, and static data on where an item grows (bases, points, locations, time
windows), its experience and whether it was gathered before. `Gathering.PlanGathering` picks the
next gatherer action and slot from a state you fill. Most tasks start with
`Gathering.FindBasesByItem` (where) and `Gathering.GetNode()` (nil until a node window is open).
Window actions are API-Lib helpers built on GameGUI.]], {
    {
        id = "WhereToGather",
        title = "Find where an item is gathered",
        summary = "The bases and points that yield Copper Ore, their level, zone, location candidates, time window and unlock, and the item's experience.",
        uses = { "Gathering.FindBasesByItem", "Gathering.GetBaseItems", "Gathering.FindPointsByBase", "Gathering.GetPoint",
            "Gathering.GetPointLocations", "Gathering.GetPointWindow", "Gathering.IsPointUnlocked",
            "Gathering.GetItemExperience", "Gathering.GetBaseExperience", "Gathering.IsRareFind",
            "Gathering.IsItemGathered" },
        safe = true,
        needs = "character",
        expect = "^Copper Ore: [1-9]%d* bases",
        example = [[
local COPPER_ORE = 5106 -- Item row 5106: a stable ID
local bases = Gathering.FindBasesByItem(COPPER_ORE) or {}
local experience, level = Gathering.GetItemExperience(COPPER_ORE)
log(string.format("Copper Ore: %d bases, gathering level %s, %s exp, rare %s, gathered before %s", #bases,
    tostring(level), tostring(experience), tostring(Gathering.IsRareFind(COPPER_ORE)),
    tostring(Gathering.IsItemGathered(COPPER_ORE))))
local baseId = bases[1]
if not baseId then
    return
end
local slots = Gathering.GetBaseItems(baseId) or {}
local bestExperience, bestItem = Gathering.GetBaseExperience(baseId)
log(string.format("Base %d: %d items, best %s exp from %s", baseId, #slots, tostring(bestExperience), tostring(bestItem)))
local pointId = (Gathering.FindPointsByBase(baseId) or {})[1]
local point = pointId and Gathering.GetPoint(pointId)
if point then
    local locations = Gathering.GetPointLocations(pointId)
    local opensAt = Gathering.GetPointWindow(pointId) -- nil for a point without a time window
    local first = locations[1]
    log(string.format("Point %d: level %d in territory %d, unlocked %s, %d locations (first %s at %.0f, %.0f), window %s",
        pointId, point.GatheringLevel, point.TerritoryTypeId, tostring(Gathering.IsPointUnlocked(pointId)), #locations,
        first and first.Source or "-", first and first.X or 0, first and first.Y or 0, tostring(opensAt)))
end]],
    },
    {
        id = "NodeSlots",
        title = "Read the open node",
        summary = "Attempts left and every slot's item, chance, boon and yield, or the collectable window's values.",
        uses = { "Gathering.GetNode", "Api.GatheringNode:GetSlot", "Gathering.GetSlotByItem",
            "Gathering.IsCollectableWindowOpen", "Gathering.GetCollectable" },
        safe = true,
        needs = "gathering",
        expect = "^Node %d+: %d+/%d+ attempts",
        example = [[
if Gathering.IsCollectableWindowOpen() then
    local piece = Gathering.GetCollectable()
    log(string.format("Node 0: %d/%d attempts, collectable %d at %d/%d", piece.Integrity, piece.MaxIntegrity, piece.ItemId,
        piece.Collectability, piece.MaxCollectability))
    return
end
local node = Gathering.GetNode()
log(string.format("Node %d: %d/%d attempts", node.GatheringPointId or 0, node.RemainingAttempts or 0, node.MaxAttempts or 0))
for index = 1, node.SlotCount do
    local slot = node:GetSlot(index)
    if slot then
        log(string.format("  %d: %s %s%% boon %s%% x%s%s", index, Items.GetItemName(slot.ItemId) or tostring(slot.ItemId),
            tostring(slot.Chance), tostring(slot.BoonChance), tostring(slot.Yield), slot.IsEligible == false and " (not eligible)" or ""))
    end
end
local copper = Gathering.GetSlotByItem(5106) -- Copper Ore
log("Copper Ore slot: " .. tostring(copper and copper.Index))]],
    },
    {
        id = "GatherItem",
        title = "Gather an item with the planner",
        summary = "A node step: plan the next action from the node's slots, use it or gather, forget per-attempt actions, collect a collectable, and leave.",
        uses = { "Gathering.GetNode", "Gathering.PlanGathering", "Gathering.GetGatherAction", "Gathering.GatherSlot",
            "Gathering.GatherItem", "Gathering.NextGatherAttempt", "Gathering.GetCollectable", "Gathering.Collect",
            "Gathering.ReturnToList", "Gathering.CloseNode" },
        example = [[
local used = {} -- actions used on this node, for the planner

-- Call once per update while a node is open; returns false once the node is done.
local function GatherStep(itemId)
    local player = Entities.GetPlayer()
    local collectable = Gathering.GetCollectable()
    if collectable then
        if collectable.Collectability >= collectable.MaxCollectability then
            return Gathering.Collect()
        end
        return Gathering.ReturnToList() -- or Scour with the planner's Goal "collectable"
    end
    local node = Gathering.GetNode()
    if not node or (node.RemainingAttempts or 0) == 0 then
        Gathering.CloseNode()
        used = {}
        return false
    end
    local slots = {}
    for index = 1, node.SlotCount do
        slots[#slots + 1] = node:GetSlot(index)
    end
    local name, slot = Gathering.PlanGathering({ ClassJobId = player.ClassJobId, Level = player.Level,
        Gp = player.GatheringPoints, MaxGp = player.MaxGatheringPoints, AttemptsLeft = node.RemainingAttempts,
        Goal = "items", ItemId = itemId, Slots = slots, Used = used })
    if name then
        local action = Gathering.GetGatherAction(name, player.ClassJobId)
        if action and Actions.Use(action.ActionType, action.ActionId) then
            used[name] = true
        end
        return true
    end
    local submitted = slot and Gathering.GatherSlot(slot) or Gathering.GatherItem(itemId)
    if submitted then
        Gathering.NextGatherAttempt(used) -- effects of this attempt end; node-long ones stay
    end
    return true
end]],
    },
    {
        id = "Inspections",
        title = "List the Firmament gatherer inspections",
        summary = "The Diadem materials a Miner hands in, with stars, level and rewards.",
        uses = { "Gathering.GetGathererInspections" },
        safe = true,
        expect = "^Miner inspections: [1-9]%d*",
        example = [[
local MINER = 16 -- ClassJob row 16
local inspections = Gathering.GetGathererInspections(MINER) or {}
local first = inspections[1]
log(string.format("Miner inspections: %d; first item %s, %d stars, level %d, %d scrips in phase %d", #inspections,
    tostring(first and first.ItemId), first and first.Stars or 0, first and first.Level or 0, first and first.Scrips or 0,
    first and first.Phase or 0))]],
    },
})

ApiExplorerRegistry.AddRecipes("Fishing", [[
Fishing covers rod fishing and spearfishing: the rod's state and mooch options, the bait, the
SpearFishing window's fish lanes, and static data on fish and fishing spots (fish lists, bite
records with bait, hookset, weather and time windows, standing positions). Casting and hooking are
actions (`Actions.Use(ActionType.Action, Fishing.Actions.Cast)`); bait changes and leaving
spearfishing are API-Lib helpers built on GameGUI. Most tasks start with `Fishing.FindSpotsByFish`
and `Fishing.GetFishSources`, then `Fishing.GetRod().State` while fishing.]], {
    {
        id = "WhereToFish",
        title = "Find where and how a fish bites",
        summary = "The first fishing spot with fish, its standing positions and unlock, then its first fish: every spot that lists it, its bite records, log state and sheet row.",
        uses = { "Fishing.FindSpotsByFish", "Fishing.GetSpot", "Fishing.GetSpotFish", "Fishing.GetSpotPositions",
            "Fishing.IsSpotUnlocked", "Fishing.GetFishSources", "Fishing.GetSpotFishSources", "Fishing.IsFishCaught",
            "Fishing.GetFishParameter" },
        safe = true,
        needs = "character",
        expect = "^Spot %d+ in territory %d+: [1-9]%d* fish",
        example = [[
-- The first FishingSpot row that lists fish; a real addon starts from its own spot or fish ID.
local spot, fish
for spotId = 1, 200 do
    fish = Fishing.GetSpotFish(spotId)
    if fish and #fish > 0 then
        spot = Fishing.GetSpot(spotId)
        break
    end
end
if not spot then
    log("No fishing spot data")
    return
end
log(string.format("Spot %d in territory %d: %d fish, %d bite records, %d standing positions, unlocked %s", spot.Id,
    spot.TerritoryTypeId, #fish, #(Fishing.GetSpotFishSources(spot.Id) or {}), #Fishing.GetSpotPositions(spot.Id),
    tostring(Fishing.IsSpotUnlocked(spot.Id))))
local fishId = fish[1]
log(string.format("%s: %d spots, caught %s, fish sheet row %s", Items.GetItemName(fishId) or tostring(fishId),
    #(Fishing.FindSpotsByFish(fishId) or {}), tostring(Fishing.IsFishCaught(fishId)),
    tostring((Fishing.GetFishParameter(fishId) or {}).RowId)))
for _, source in ipairs(Fishing.GetFishSources(fishId) or {}) do
    -- Hookset 0 normal, 1 Powerful, 2 Precision; tug 0 medium, 1 heavy, 2 light.
    log(string.format("At spot %d with bait %d: hookset %d, tug %d", source.SpotId, source.BaitItemId, source.Hookset, source.Tug))
    break
end]],
    },
    {
        id = "RodState",
        title = "Read the rod and bait",
        summary = "The rod's fishing state, whether you stand at a fishing hole, mooch and release options, the bait and stored swim baits.",
        uses = { "Fishing.GetRod", "Fishing.GetBait", "Api.FishingRod:GetSwimBait" },
        safe = true,
        needs = "character",
        expect = "^Rod: ",
        example = [[
local rod = Fishing.GetRod() -- nil while the game has no fishing handler
local bait = Fishing.GetBait()
if not rod then
    log("Rod: no fishing handler; bait " .. tostring(bait))
    return
end
local swim = {}
for index = 1, rod.SwimBaitCount do
    swim[#swim + 1] = tostring(rod:GetSwimBait(index))
end
-- Fishing.State: 0 None, 4 PoleReady, 5 Bite, 12 LineInWater.
log(string.format("Rod: state %s, at a hole %s, mooch %s, release %s, bait %s (%s), swim baits %s", tostring(rod.State),
    tostring(rod.IsAtFishingHole), tostring(rod.CanMooch), tostring(rod.CanRelease), tostring(bait),
    tostring(bait and Items.GetItemName(bait)), table.concat(swim, ", ")))]],
    },
    {
        id = "FishStep",
        title = "Cast, hook and change bait",
        summary = "A rod step that sets the bait, casts, hooks on a bite and quits, using the fisher action IDs.",
        uses = { "Fishing.GetRod", "Fishing.GetBait", "Fishing.SetBait", "Fishing.SelectSwimBait" },
        example = [[
-- Call once per update at a fishing hole.
local function FishStep(baitItemId)
    local rod = Fishing.GetRod()
    if not rod or not rod.IsAtFishingHole then
        return false, "not at a fishing hole"
    end
    local state = rod.State
    if state == Fishing.State.None or state == Fishing.State.PullingPoleIn then
        if Fishing.GetBait() ~= baitItemId then
            return Fishing.SetBait(baitItemId) -- through the bait window's command
        end
        return Actions.Use(ActionType.Action, Fishing.Actions.Cast)
    elseif state == Fishing.State.Bite then
        return Actions.Use(ActionType.Action, Fishing.Actions.Hook)
    end
    return true
end

local function UseSwimBait(position)
    return Fishing.SelectSwimBait(position) -- 1 to 3
end

local function StopFishing()
    return Actions.Use(ActionType.Action, Fishing.Actions.Quit)
end]],
    },
    {
        id = "Spearfishing",
        title = "Read the spearfishing lanes",
        summary = "Each lane's fish, size, speed and position, the wariness gauge, and the fish's expected window data.",
        uses = { "Fishing.GetSpearfishing", "Api.Spearfishing:GetFish", "Fishing.GetSpearfishData",
            "Fishing.GetSpearfishingItem" },
        safe = true,
        needs = "spearfishing",
        expect = "^Spearfishing: wariness ",
        example = [[
local window = Fishing.GetSpearfishing()
local lanes = {}
for index = 1, window.FishCount do
    local fish = window:GetFish(index)
    if fish then
        lanes[#lanes + 1] = string.format("lane %d size %s speed %s at %.0f", index, tostring(fish.Size), tostring(fish.Speed),
            fish.Position or 0)
    end
end
log(string.format("Spearfishing: wariness %s, point %s, %s", tostring(window.Wariness), tostring(window.GatheringPointId),
    #lanes > 0 and table.concat(lanes, "; ") or "no fish"))
-- The fish this node can hold, from its gathering base, with their expected lane values.
local point = window.GatheringPointId and Gathering.GetPoint(window.GatheringPointId)
for _, item in ipairs(point and Gathering.GetBaseItems(point.BaseId) or {}) do
    local data = Fishing.GetSpearfishData(item.ItemId)
    log(string.format("%s: size %s speed %s, sheet row %s", Items.GetItemName(item.ItemId) or tostring(item.ItemId),
        tostring(data and data.Size), tostring(data and data.Speed),
        tostring((Fishing.GetSpearfishingItem(item.ItemId) or {}).RowId)))
end]],
    },
    {
        id = "SpearfishThrow",
        title = "Throw at the right fish and leave",
        summary = "Functions that throw the Gig when a wanted fish's lane crosses the center band and leave spearfishing.",
        uses = { "Fishing.GetSpearfishing", "Api.Spearfishing:GetFish", "Fishing.ExitSpearfishing" },
        example = [[
-- A Gig catches when the lane's hit span, centered at the predicted position, touches 472 to 527.
local function ThrowIfAligned(wantedSize)
    local window = Fishing.GetSpearfishing()
    if not window then
        return false
    end
    for index = 1, window.FishCount do
        local fish = window:GetFish(index)
        if fish and fish.Size == wantedSize and fish.Position and fish.Speed then
            local center = fish.Position + fish.Speed * (100 * index - 50) / 1400
            local half = (fish.HitWidth or 0) / 2
            if center + half >= 472 and center - half <= 527 then
                return Actions.Use(ActionType.Action, Fishing.Actions.Gig)
            end
        end
    end
    return false
end

local function LeaveSpearfishing()
    return Fishing.ExitSpearfishing()
end]],
    },
    {
        id = "OceanVoyage",
        title = "Read an ocean fishing voyage",
        summary = "The stop, the time left, the spectral current, points, missions and catches of the current voyage, and the bite on the line.",
        uses = { "Fishing.GetVoyage", "Api.OceanVoyage:GetMission", "Api.OceanVoyage:GetCatch", "Fishing.GetRod" },
        example = [[
local voyage = Fishing.GetVoyage()
if not voyage then
    log("Not on an ocean fishing voyage")
    return
end
log(string.format("Route %d, stop %d, %s, %d points%s", voyage.RouteId, voyage.Stop,
    voyage.TimeLeft and string.format("%.0f s left", voyage.TimeLeft) or "not fishing", voyage.Points,
    voyage.IsSpectralCurrent and ", spectral current" or ""))
for index = 1, voyage.MissionCount do
    local mission, progress = voyage:GetMission(index)
    if mission then
        log(string.format("Mission %d: %d", mission, progress))
    end
end
for index = 1, voyage.CatchCount do
    local item, amount, large, points = voyage:GetCatch(index)
    if item then
        log(string.format("%s x%d, %d large, %d points", Items.GetItemName(item) or tostring(item), amount, large, points))
    end
end
-- The aim in a spectral current is worth Double Hook; its bite strength tells it from most other fish.
local strength = Fishing.GetRod() and Fishing.GetRod().BiteStrength
if strength then
    log(string.format("A fish bites, strength %d of %d", strength, Fishing.BiteStrength.Ferocious))
end]],
    },
})
end
