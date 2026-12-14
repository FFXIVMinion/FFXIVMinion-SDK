-- Entities recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file.
do
ApiExplorerRegistry.AddRecipes("Entities", [[
Entities lists the game objects around the player (players, NPCs, enemies, objects) with
filtered queries, and reads one object's position, movement, cast and statuses. Most tasks
start with `Entities.GetPlayer`, `Entities.CreateQuery` with `Entities.Iterate`, and
`Entities.Get` to find a kept ObjectId again. Needs a character in game. Handles go stale:
keep the ObjectId, never the handle, across updates; properties read nil once the object
is gone, and fields are PascalCase.]], {
    {
        id = "Nearby",
        title = "Count what stands around the player",
        summary = "One query per kind of object within 30 yalms, and the nearest NPC in sight.",
        uses = { "Entities.CreateQuery", "Entities.Iterate", "Entities.GetPlayer", "Entity.GetPosition",
            "Entity.IsInLineOfSight" },
        safe = true,
        needs = "character",
        expect = "^Nearby: %d+ players, %d+ NPCs",
        example = [[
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
    npc and npc.Name or "none"))]],
    },
    {
        id = "KeepAnEntity",
        title = "Find a kept entity again on a later update",
        summary = "Keep the ObjectId, not the handle; Entities.Get returns the current handle or nil once the object is gone.",
        uses = { "Entities.Get", "Entities.GetPlayer" },
        safe = true,
        needs = "character",
        expect = "^Found again: ",
        example = [[
local keptId = Entities.GetPlayer().ObjectId -- in an addon: a file-level variable
-- ... on a later update:
local again = Entities.Get(keptId)
if again and again.IsValid then
    log("Found again: " .. tostring(again.Name) .. ", HP " .. tostring(again.Hp) .. "/" .. tostring(again.MaxHp))
else
    log("Gone: the object left or despawned")
end]],
    },
    {
        id = "Statuses",
        title = "Read the player's statuses",
        summary = "Every status with its time left and source, a check for one status, and one position of the list.",
        uses = { "Entity.IterateStatuses", "Entity.HasStatus", "Entity.GetStatus", "Entity.GetStatusAt" },
        safe = true,
        needs = "character",
        expect = "^Statuses: %d+",
        example = [[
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
log("First position: " .. tostring(firstId))]],
    },
    {
        id = "TargetCast",
        title = "Read what the target is casting and where it moves",
        summary = "The target's cast (action, progress, where it lands, whom it hits) and its movement, for a dodge or an interrupt.",
        uses = { "Entity.GetCastInfo", "Entity.GetCastTargetLocation", "Entity.GetCastResponseTargetIds",
            "Entity.GetMovementVelocity", "Entity.GetMovementDirection", "Target.Get" },
        safe = true,
        needs = "target",
        expect = "^Target: ",
        example = [[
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
end]],
    },
    {
        id = "Enmity",
        title = "Read the enmity lists",
        summary = "The enemies that have you on their list with your enmity, and the party ranking on your target.",
        uses = { "Api.EnmityCollection:GetAt" },
        safe = true,
        needs = "character",
        expect = "^Enmity: %d+ enemies",
        example = [[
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
end]],
    },
})
end
