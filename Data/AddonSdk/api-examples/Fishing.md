# Fishing

Fishing covers rod fishing and spearfishing: the rod's state and mooch options, the bait, the
SpearFishing window's fish lanes, and static data on fish and fishing spots (fish lists, bite
records with bait, hookset, weather and time windows, standing positions). Casting and hooking are
actions (`Actions.Use(ActionType.Action, Fishing.Actions.Cast)`); bait changes and leaving
spearfishing are API-Lib helpers built on GameGUI. Most tasks start with `Fishing.FindSpotsByFish`
and `Fishing.GetFishSources`, then `Fishing.GetRod().State` while fishing.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Cast, hook and change bait

A rod step that sets the bait, casts, hooks on a bite and quits, using the fisher action IDs.

Changes game state. Uses `Fishing.GetRod`, `Fishing.GetBait`, `Fishing.SetBait`, `Fishing.SelectSwimBait`.

```lua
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
end
```

### Find where and how a fish bites

The first fishing spot with fish, its standing positions and unlock, then its first fish: every spot that lists it, its bite records, log state and sheet row.

Read-only; needs a character in game. Uses `Fishing.FindSpotsByFish`, `Fishing.GetSpot`, `Fishing.GetSpotFish`, `Fishing.GetSpotPositions`, `Fishing.IsSpotUnlocked`, `Fishing.GetFishSources`, `Fishing.GetSpotFishSources`, `Fishing.IsFishCaught`, `Fishing.GetFishParameter`.

```lua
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
end
```

### Read an ocean fishing voyage

The stop, the time left, the spectral current, points, missions and catches of the current voyage, and the bite on the line.

Changes game state. Uses `Fishing.GetVoyage`, `Api.OceanVoyage:GetMission`, `Api.OceanVoyage:GetCatch`, `Fishing.GetRod`.

```lua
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
end
```

### Read the rod and bait

The rod's fishing state, whether you stand at a fishing hole, mooch and release options, the bait and stored swim baits.

Read-only; needs a character in game. Uses `Fishing.GetRod`, `Fishing.GetBait`, `Api.FishingRod:GetSwimBait`.

```lua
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
    tostring(bait and Items.GetItemName(bait)), table.concat(swim, ", ")))
```

### Read the spearfishing lanes

Each lane's fish, size, speed and position, the wariness gauge, and the fish's expected window data.

Read-only; needs the spearfishing window. Uses `Fishing.GetSpearfishing`, `Api.Spearfishing:GetFish`, `Fishing.GetSpearfishData`, `Fishing.GetSpearfishingItem`.

```lua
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
end
```

### Throw at the right fish and leave

Functions that throw the Gig when a wanted fish's lane crosses the center band and leave spearfishing.

Changes game state. Uses `Fishing.GetSpearfishing`, `Api.Spearfishing:GetFish`, `Fishing.ExitSpearfishing`.

```lua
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
end
```

## Functions

### `Api.Spearfishing:SetHitWidth(index, width)`

Set the native hit width of a fish lane, which the game's Gig hit test reads.

```lua
local spear = Fishing.GetSpearfishing()
if spear then
    spear:SetHitWidth(1, 200)
end
```

## Shown in recipes

- `Fishing.GetVoyage()`: Returns the reused voyage handle, or nil outside an ocean fishing voyage. See recipe "Read an ocean fishing voyage".
- `Api.OceanVoyage:GetMission(index)`: See recipe "Read an ocean fishing voyage".
- `Api.OceanVoyage:GetCatch(index)`: What you caught of one fish: 20 per stop, its 10 normal fish first, then the 10 of the spectral current, each in FishingSpot order. See recipe "Read an ocean fishing voyage".
- `Fishing.GetRod()`: Returns the reused rod handle, or nil while the game has no fishing handler. See recipe "Cast, hook and change bait".
- `Fishing.GetBait()`: Returns the selected bait Item ID, or nil when character data is not loaded or no bait is set. See recipe "Cast, hook and change bait".
- `Fishing.GetSpearfishing()`: Returns the reused spearfishing handle, or nil unless the SpearFishing window is ready. See recipe "Read the spearfishing lanes".
- `Api.FishingRod:GetSwimBait(index)`: See recipe "Read the rod and bait".
- `Api.Spearfishing:GetFish(index)`: Returns the reused lane handle, or nil while no fish swims in that lane. See recipe "Read the spearfishing lanes".
- `Fishing.SetBait(itemId)`: Change the rod bait with GameGUI command Fishing, as the bait window does. See recipe "Cast, hook and change bait".
- `Fishing.SelectSwimBait(position)`: Select a stored swim bait with GameGUI command Fishing. See recipe "Cast, hook and change bait".
- `Fishing.ExitSpearfishing()`: Leave spearfishing through the SpearFishing window. See recipe "Throw at the right fish and leave".
- `Fishing.GetFishParameter(itemId)`: Return the FishParameter row of a rod fish. See recipe "Find where and how a fish bites".
- `Fishing.GetSpearfishingItem(itemId)`: Return the SpearfishingItem row of a spearfish. See recipe "Read the spearfishing lanes".
- `Fishing.GetSpearfishData(itemId)`: A spearfish's window size and speed and its Swimming Shadows predators. See recipe "Read the spearfishing lanes".
- `Fishing.IsFishCaught(itemId)`: Report whether the fish log records a catch of a rod fish or spearfish. See recipe "Find where and how a fish bites".
- `Fishing.IsSpotUnlocked(fishingSpotId)`: Report whether a fishing spot is unlocked in the fish log. See recipe "Find where and how a fish bites".
- `Fishing.GetSpot(fishingSpotId)`: See recipe "Find where and how a fish bites".
- `Fishing.GetSpotFish(fishingSpotId)`: See recipe "Find where and how a fish bites".
- `Fishing.FindSpotsByFish(itemId)`: Return the FishingSpot IDs that list a fish. See recipe "Find where and how a fish bites".
- `Fishing.GetFishSources(itemId)`: How a fish bites at each spot: bait, hookset, tug, weather and time windows, predators. See recipe "Find where and how a fish bites".
- `Fishing.GetSpotFishSources(fishingSpotId)`: Every observed bite record of a fishing spot. See recipe "Find where and how a fish bites".
- `Fishing.GetSpotPositions(fishingSpotId)`: Standing positions to cast from at a fishing spot. See recipe "Find where and how a fish bites".
