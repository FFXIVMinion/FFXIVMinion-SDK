# Gathering

Gathering covers miner and botanist nodes: the open node and its slots (chance, yield, boon),
the collectable window, and static data on where an item grows (bases, points, locations, time
windows), its experience and whether it was gathered before. `Gathering.PlanGathering` picks the
next gatherer action and slot from a state you fill. Most tasks start with
`Gathering.FindBasesByItem` (where) and `Gathering.GetNode()` (nil until a node window is open).
Window actions are API-Lib helpers built on GameGUI.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Find where an item is gathered

The bases and points that yield Copper Ore, their level, zone, location candidates, time window and unlock, and the item's experience.

Read-only; needs a character in game. Uses `Gathering.FindBasesByItem`, `Gathering.GetBaseItems`, `Gathering.FindPointsByBase`, `Gathering.GetPoint`, `Gathering.GetPointLocations`, `Gathering.GetPointWindow`, `Gathering.IsPointUnlocked`, `Gathering.GetItemExperience`, `Gathering.GetBaseExperience`, `Gathering.IsRareFind`, `Gathering.IsItemGathered`.

```lua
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
end
```

### Gather an item with the planner

A node step: plan the next action from the node's slots, use it or gather, forget per-attempt actions, collect a collectable, and leave.

Changes game state. Uses `Gathering.GetNode`, `Gathering.PlanGathering`, `Gathering.GetGatherAction`, `Gathering.GatherSlot`, `Gathering.GatherItem`, `Gathering.NextGatherAttempt`, `Gathering.GetCollectable`, `Gathering.Collect`, `Gathering.ReturnToList`, `Gathering.CloseNode`.

```lua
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
end
```

### List the Firmament gatherer inspections

The Diadem materials a Miner hands in, with stars, level and rewards.

Read-only. Uses `Gathering.GetGathererInspections`.

```lua
local MINER = 16 -- ClassJob row 16
local inspections = Gathering.GetGathererInspections(MINER) or {}
local first = inspections[1]
log(string.format("Miner inspections: %d; first item %s, %d stars, level %d, %d scrips in phase %d", #inspections,
    tostring(first and first.ItemId), first and first.Stars or 0, first and first.Level or 0, first and first.Scrips or 0,
    first and first.Phase or 0))
```

### Read the open node

Attempts left and every slot's item, chance, boon and yield, or the collectable window's values.

Read-only; needs an open gathering node. Uses `Gathering.GetNode`, `Api.GatheringNode:GetSlot`, `Gathering.GetSlotByItem`, `Gathering.IsCollectableWindowOpen`, `Gathering.GetCollectable`.

```lua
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
log("Copper Ore slot: " .. tostring(copper and copper.Index))
```

## Functions

### `Gathering.NextGatherAttempt(used)`

Forget the actions used for one attempt: effects that end with the attempt are removed from `used`, those that last for the node stay.

Notes: Needs API-Lib.

```lua
-- the actions used on this node, by name; kept until the node ends:
local used = {}
-- after each gathering attempt:
Gathering.NextGatherAttempt(used)
```

### `Gathering.PlanGathering(state)`

The next gatherer action before an attempt, or nil to gather now, and the slot to gather.

Notes: Needs API-Lib.

```lua
local node = Gathering.GetNode()
if node then
    local slots = {}
    for index = 1, node.SlotCount do
        slots[#slots + 1] = node:GetSlot(index)
    end
    local name, slot = Gathering.PlanGathering({
        ClassJobId = 16, Level = 50, Gp = 400,
        AttemptsLeft = node.RemainingAttempts,
        Slots = slots, Goal = "experience", Used = {},
    })
end
```

## Shown in recipes

- `Gathering.GetNode()`: Returns the reused node view, or nil while no gathering session with item slots is active. See recipe "Gather an item with the planner".
- `Api.GatheringNode:GetSlot(index)`: Returns the reused slot handle, or nil while the slot is empty. See recipe "Read the open node".
- `Gathering.GetSlotByItem(itemId)`: Return the slot handle that holds an item on the current node. See recipe "Read the open node".
- `Gathering.GatherSlot(index)`: Gather one slot through the Gathering window, as clicking it does. See recipe "Gather an item with the planner".
- `Gathering.CloseNode()`: Leave the node: close the Gathering window, as its close button does. See recipe "Gather an item with the planner".
- `Gathering.GatherItem(itemId)`: Gather the slot that holds an item. See recipe "Gather an item with the planner".
- `Gathering.IsCollectableWindowOpen()`: See recipe "Read the open node".
- `Gathering.GetCollectable()`: The collectable being gathered, as a new table; nil while the collectable window is not ready. See recipe "Gather an item with the planner".
- `Gathering.Collect()`: Collect the current collectable, as the Collect button does. See recipe "Gather an item with the planner".
- `Gathering.ReturnToList()`: Leave the collectable window and return to the item list. See recipe "Gather an item with the planner".
- `Gathering.GetPoint(gatheringPointId)`: Return a gathering point joined with its base row. See recipe "Find where an item is gathered".
- `Gathering.GetBaseItems(baseId)`: Return the items of a GatheringPointBase row in slot order. See recipe "Find where an item is gathered".
- `Gathering.FindBasesByItem(itemId)`: Return the GatheringPointBase IDs that can yield an item. See recipe "Find where an item is gathered".
- `Gathering.FindPointsByBase(baseId)`: Return the GatheringPoint IDs that use a base. See recipe "Find where an item is gathered".
- `Gathering.GetPointLocations(gatheringPointId)`: Return static location candidates for a gathering point: Level rows of type 14 whose Object is the point, then the ExportedGatheringPoint row of its base. See recipe "Find where an item is gathered".
- `Gathering.GetPointWindow(gatheringPointId, serverTime)`: The time window of a timed gathering point (unspoiled, legendary or ephemeral) that is open at the time, or else the next one, from GatheringPointTransient and GatheringRarePopTimeTable. See recipe "Find where an item is gathered".
- `Gathering.IsPointUnlocked(gatheringPointId)`: Whether the character may gather at a point. See recipe "Find where an item is gathered".
- `Gathering.GetGathererInspections(classJobId)`: The Diadem materials Miners, Botanists and Fishers hand in at the Firmament's gatherer inspection (HWDGathererInspection with HWDGathererInspectionReward), every phase. See recipe "List the Firmament gatherer inspections".
- `Gathering.GetGatherAction(name, classJobId)`: Return a gatherer action of a job with its level and GP cost. See recipe "Gather an item with the planner".
- `Gathering.GetItemExperience(itemId)`: The experience one gathered item gives at its gathering level (GatheringExp by GatheringItem.GatheringItemLevel), before level-gap and bonus factors. See recipe "Find where an item is gathered".
- `Gathering.GetBaseExperience(baseId)`: The most experience one of a gathering base's regular items gives (GetItemExperience; not hidden items, which need revealing, nor collectables), and that item. See recipe "Find where an item is gathered".
- `Gathering.IsRareFind(itemId)`: Whether an item is a rare find worth an attempt before anything else: a treasure map (TreasureHuntRank) or an item some gathering base hides (GatheringItem.IsHidden; Luck of the Mountaineer / Pioneer reveals it). See recipe "Find where an item is gathered".
- `Gathering.IsItemGathered(itemId)`: Whether the character has gathered an item before (its gathering log entry, Quest.IsGatheringItemGathered by the item's GatheringItem row); the first gather of an item gives extra experience. See recipe "Find where an item is gathered".
