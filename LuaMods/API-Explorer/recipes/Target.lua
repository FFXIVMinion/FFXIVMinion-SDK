-- Target recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Targeting and talking are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Target", [[
Target reads and sets the player's targets (hard, soft, focus, mouse-over) and interacts
with objects: talking to an NPC, opening a gathering point, using an aetheryte. Most tasks
start with `Target.Get`, `Target.Set` and `Target.Interact`; find the object first with
`Entities.CreateQuery` and `Entities.Iterate`. Needs a character in game. Interact on
foot and not in an event; it may answer Turning or NotReady, which means call again on a
later update, or OutOfRange, which means walk closer first.]], {
    {
        id = "TargetNearestNpc",
        title = "Target the nearest NPC with a name",
        summary = "Find the nearest event NPC whose name matches, set it as the target and clear it again.",
        uses = { "Target.Set", "Target.Get", "Target.Clear", "Entities.CreateQuery", "Entities.Iterate" },
        example = [[
local function TargetNearestNpc(name)
    local query = Entities.CreateQuery()
    query:Add(EntityValue.ObjectKind, ValueCompare.Equal, ObjectKind.EventNpc)
    query:Add(EntityValue.Distance3D, ValueCompare.Less, 30)
    local player = Entities.GetPlayer()
    local px, _, pz = player:GetPosition()
    local nearest, nearestDistance = nil, math.huge
    for entity in Entities.Iterate(query) do
        if entity.Name == name and entity.IsTargetable then
            local x, _, z = entity:GetPosition()
            local distance = (x - px) ^ 2 + (z - pz) ^ 2
            if distance < nearestDistance then
                nearest, nearestDistance = entity, distance
            end
        end
    end
    if not nearest then
        return false, "no " .. name .. " within 30 yalms"
    end
    -- true: only an NPC on screen; the game refuses others.
    local submitted, status = Target.Set(nearest, true)
    return submitted and Target.Get() ~= nil, status
end

local function ForgetTarget()
    return Target.Clear()
end]],
    },
    {
        id = "TalkToNpc",
        title = "Talk to an NPC",
        summary = "Interact with an NPC by object ID, on foot; Turning and NotReady mean the game is not done yet, so call again, and OutOfRange means walk closer.",
        uses = { "Target.Interact", "Entities.Get", "Player.HasCondition" },
        example = [[
-- npcObjectId: the ObjectId you kept from Entities.Iterate. Returns nil while working.
local function TalkStep(npcObjectId)
    local npc = Entities.Get(npcObjectId)
    if not npc then
        return false, "the NPC is gone"
    end
    if Player.HasCondition("Mounted") then
        return false, "dismount first: interactions are on foot"
    end
    if Player.HasCondition("OccupiedInEvent") or Player.HasCondition("OccupiedInQuestEvent") then
        return true -- the talk started
    end
    local submitted, status = Target.Interact(npc, true)
    if status == "Turning" or status == "NotReady" then
        return nil -- the player turns toward it or the game is busy; call again
    end
    if not submitted then
        return false, status -- OutOfRange: walk closer; Rejected: the game started nothing
    end
    return nil -- started: Player.GetInteractionState() is "Starting", then "Running"
end]],
    },
    {
        id = "WatchWithFocus",
        title = "Keep an eye on someone with the focus target",
        summary = "Functions that focus an object while your target stays free, read the cast of the focused one, and clear the focus.",
        uses = { "Target.SetFocus", "Target.GetFocus", "Target.ClearFocus" },
        example = [[
local function Watch(entity)
    return Target.SetFocus(entity) -- Rejected: the game does not let you target it now
end

-- The action the focused enemy casts, or nil. The focus empties when the object leaves.
local function WatchedCast()
    local focus = Target.GetFocus()
    local casting, actionId
    if focus then
        casting, actionId = focus:GetCastInfo()
    end
    return casting and actionId or nil
end

local function StopWatching()
    return Target.ClearFocus()
end]],
    },
    {
        id = "WhatPointsAt",
        title = "Show every kind of target",
        summary = "The hard, soft and focus targets and what the mouse points at, in the world, on a nameplate or in the party list.",
        uses = { "Target.Get", "Target.GetSoft", "Target.GetFocus", "Target.GetMouseOver", "Target.GetMouseOverNameplate",
            "Target.GetPartyListMouseOver" },
        safe = true,
        needs = "character",
        expect = "^Targets: target ",
        example = [[
local function nameOf(entity)
    return entity and entity.Name or "nothing"
end
log(string.format("Targets: target %s, soft %s, focus %s; mouse over %s, nameplate %s, party list %s",
    nameOf(Target.Get()), nameOf(Target.GetSoft()), nameOf(Target.GetFocus()), nameOf(Target.GetMouseOver()),
    nameOf(Target.GetMouseOverNameplate()), nameOf(Target.GetPartyListMouseOver())))]],
    },
})

end
