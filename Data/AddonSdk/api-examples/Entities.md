# Entities

Entities lists the game objects around the player (players, NPCs, enemies, objects) with
filtered queries, and reads one object's position, movement, cast and statuses. Most tasks
start with `Entities.GetPlayer`, `Entities.CreateQuery` with `Entities.Iterate`, and
`Entities.Get` to find a kept ObjectId again. Needs a character in game. Handles go stale:
keep the ObjectId, never the handle, across updates; properties read nil once the object
is gone, and fields are PascalCase.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Count what stands around the player

One query per kind of object within 30 yalms, and the nearest NPC in sight.

Read-only; needs a character in game. Uses `Entities.CreateQuery`, `Entities.Iterate`, `Entities.GetPlayer`, `Api.Entity:GetPosition`, `Api.Entity:IsInLineOfSight`.

```lua
local function count(kind)
    local query = Entities.CreateQuery()
    query:Add(EntityValue.ObjectKind, ValueCompare.Equal, kind)
    query:Add(EntityValue.Distance3D, ValueCompare.Less, 30)
    local total, nearest, nearestDistance = 0, nil, math.huge
    local px, _, pz = Entities.GetPlayer():GetPosition()
    for entity in Entities.Iterate(query) do
        total = total + 1
        local x, _, z = entity:GetPosition()
        local distance = x and ((x - px) ^ 2 + (z - pz) ^ 2) or math.huge
        if distance < nearestDistance and entity:IsInLineOfSight() then
            nearest, nearestDistance = entity, distance
        end
    end
    return total, nearest
end
local players = count(ObjectKind.Pc) -- the player is one of them
local npcs, npc = count(ObjectKind.EventNpc)
local enemies = count(ObjectKind.BattleNpc)
log(string.format("Nearby: %d players, %d NPCs, %d battle NPCs; nearest NPC in sight: %s", players, npcs, enemies,
    npc and npc.Name or "none"))
```

### Find a kept entity again on a later update

Keep the ObjectId, not the handle; Entities.Get returns the current handle or nil once the object is gone.

Read-only; needs a character in game. Uses `Entities.Get`, `Entities.GetPlayer`.

```lua
local keptId = Entities.GetPlayer().ObjectId -- in an addon: a file-level variable
-- ... on a later update:
local again = Entities.Get(keptId)
if again and again.IsValid then
    log("Found again: " .. tostring(again.Name) .. ", HP " .. tostring(again.Hp) .. "/" .. tostring(again.MaxHp))
else
    log("Gone: the object left or despawned")
end
```

### Read the enmity lists

The enemies that have you on their list with your enmity, and the party ranking on your target.

Read-only; needs a character in game. Uses `Api.EnmityCollection:GetAt`.

```lua
-- Live lists the game keeps; Count is nil while a list is unavailable.
local enemies = {}
for index = 1, Entities.PlayerEnmity.Count or 0 do
    local entityId, enmity = Entities.PlayerEnmity:GetAt(index)
    local entity = entityId and Entities.Get(entityId)
    enemies[#enemies + 1] = string.format("%s %s", entity and entity.Name or tostring(entityId), tostring(enmity))
end
log(string.format("Enmity: %s enemies have you on their list %s", tostring(Entities.PlayerEnmity.Count),
    table.concat(enemies, ", ")))
local onTarget = Entities.TargetEnmity
if onTarget.Count and onTarget.Count > 0 then
    local topId, topEnmity = onTarget:GetAt(1)
    log(string.format("Target %s: first %s with %s", tostring(onTarget.TargetId), tostring(topId), tostring(topEnmity)))
end
```

### Read the player's statuses

Every status with its time left and source, a check for one status, and one position of the list.

Read-only; needs a character in game. Uses `Api.Entity:IterateStatuses`, `Api.Entity:HasStatus`, `Api.Entity:GetStatus`, `Api.Entity:GetStatusAt`.

```lua
local player = Entities.GetPlayer()
local lines = {}
for index, statusId, parameter, remaining in player:IterateStatuses() do
    lines[#lines + 1] = string.format("%d (%.0f s, param %d)", statusId, remaining or 0, parameter or 0)
end
log("Statuses: " .. #lines .. " " .. table.concat(lines, ", "))
local WELL_FED = 48 -- Status row 48, Well Fed: a stable ID
if player:HasStatus(WELL_FED) then
    local _, _, remaining = player:GetStatus(WELL_FED)
    log(string.format("Well Fed for %.0f more seconds", remaining or 0))
end
local firstId = player:GetStatusAt(1)
log("First position: " .. tostring(firstId))
```

### Read what the target is casting and where it moves

The target's cast (action, progress, where it lands, whom it hits) and its movement, for a dodge or an interrupt.

Read-only; needs a target. Uses `Api.Entity:GetCastInfo`, `Api.Entity:GetCastTargetLocation`, `Api.Entity:GetCastResponseTargetIds`, `Api.Entity:GetMovementVelocity`, `Api.Entity:GetMovementDirection`, `Target.Get`.

```lua
local target = Target.Get()
local casting, actionId, _, _, elapsed, total, interruptible = target:GetCastInfo()
local vx, _, vz = target:GetMovementVelocity()
local dx, _, dz = target:GetMovementDirection()
local speed = vx and math.sqrt(vx * vx + vz * vz) or 0
if casting then
    local lx, _, lz = target:GetCastTargetLocation()
    local hits = select("#", target:GetCastResponseTargetIds()) -- separate results, not a table
    log(string.format("Target: %s casts action %d (%.1f of %.1f s%s), lands at %s, %d targets hit", tostring(target.Name),
        actionId, elapsed or 0, total or 0, interruptible and ", interruptible" or "",
        lx and string.format("%.0f, %.0f", lx, lz) or "-", hits))
else
    log(string.format("Target: %s is not casting; moving %.1f yalms/s toward %.2f, %.2f", tostring(target.Name), speed,
        dx or 0, dz or 0))
end
```

## Functions

### `Api.EntityQuery:Add(field, comparison, value)`

Adds one condition.

```lua
query:Add(EntityValue.ObjectKind, ValueCompare.Equal, ObjectKind.BattleNpc)
```

### `Api.EntityQuery:Clear()`

Removes every condition from this query.

```lua
query:Clear()
```

### `Entities.CreateQuery()`

Creates an empty reusable EntityQuery.

```lua
local query = Entities.CreateQuery()
query:Add(EntityValue.IsHostile, ValueCompare.Equal, true)
query:Add(EntityValue.Distance3D, ValueCompare.LessOrEqual, 30)
for entity in Entities.Iterate(query) do
    log(entity.Name, entity.ObjectId)
end
```

### `Api.EntityQuery:GetConditionCount()`

Returns the number of conditions currently held, from zero through 64.

```lua
local count = query:GetConditionCount()
```

### `Entities.Iterate(query)`

Use directly in a for loop to read matching entities without a result array. for entity in Entities.Iterate(query) do ... end Finish the loop in one callback.

```lua
local query = Entities.CreateQuery()
query:Add(EntityValue.IsHostile, ValueCompare.Equal, true)
query:Add(EntityValue.Distance3D, ValueCompare.LessOrEqual, 30)
for entity in Entities.Iterate(query) do
    log(entity.Name, entity.ObjectId)
end
```

### `Api.EntityQuery:Remove(field)`

Removes every condition for one EntityValue field.

```lua
query:Remove(EntityValue.Distance3D)
```

## Shown in recipes

- `Api.Entity:GetPosition()`: Returns the world position, or nothing while the handle is invalid. See recipe "Count what stands around the player".
- `Api.Entity:GetMovementVelocity()`: Returns position change per second in world units, or nothing while the handle is invalid. See recipe "Read what the target is casting and where it moves".
- `Api.Entity:GetMovementDirection()`: Returns the normalized movement direction, or nothing while the handle is invalid. See recipe "Read what the target is casting and where it moves".
- `Api.Entity:GetCastInfo()`: Returns the active cast observation, or nothing when none is available. See recipe "Read what the target is casting and where it moves".
- `Api.Entity:GetCastTargetLocation()`: Returns the active cast target location, or nothing when unavailable. See recipe "Read what the target is casting and where it moves".
- `Api.Entity:GetCastResponseTargetIds()`: Returns zero to 32 cast response target IDs as separate Lua results, not a table. See recipe "Read what the target is casting and where it moves".
- `Api.Entity:IsInLineOfSight(viewer)`: Whether nothing blocks the game's sight test from `viewer` to this object: the test the game runs before an action ("sight blocked", LogMessage 562), a ray from 2 yalms above the viewer's position to 2 yalms above this object's. See recipe "Count what stands around the player".
- `Api.Entity:HasStatus(statusId)`: Returns whether this entity currently has the given status, or nil while the handle is invalid. See recipe "Read the player's statuses".
- `Api.Entity:GetStatus(statusId)`: Returns the first matching status as four values, or nothing when absent. See recipe "Read the player's statuses".
- `Api.Entity:GetStatusAt(index)`: Returns the status at a position, or nothing when none exists. See recipe "Read the player's statuses".
- `Api.Entity:IterateStatuses()`: Use directly in a for loop to read current statuses without a result table. for index, statusId, parameter, remainingTime, sourceObjectId in entity:IterateStatuses() do ... end Finish the loop in one callback. See recipe "Read the player's statuses".
- `Api.EnmityCollection:GetAt(index)`: Returns one enmity entry or two nil values when unavailable or past Count. See recipe "Read the enmity lists".
- `Entities.Get(objectOrEntityId)`: Looks up the current entity by game object ID or 32-bit entity ID. See recipe "Find a kept entity again on a later update".
- `Entities.GetPlayer()`: Returns the current local-player entity, or nil when unavailable. See recipe "Count what stands around the player".

## No example yet

- `Api.Entity:GetTimeline(slot)`: The animation a character plays in one of its 14 timeline slots (ActionTimeline row IDs).
