-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
EntitiesApiExplorer = {}

-- The member lists are reviewed against the native binding. These builders only
-- keep repeated Explorer presentation fields consistent.
local readers = {}
local function property(name, resultType, summary, lookup, shape)
    local id = "Entity." .. name
    readers[id] = { id = id, name = name, shape = shape or "scalar", lookup = lookup, property = true }
    return {
        id = id, name = name, kind = "property",
        signature = "entity." .. name .. ": " .. resultType,
        summary = summary,
        returns = { { name = "value", type = resultType, description = lookup and summary or "" } },
        liveKey = "entity." .. name,
    }
end

local function tuple(name, resultTypes, summary, returns, shape)
    local id = "Entity." .. name
    readers[id] = { id = id, name = name, shape = shape }
    return {
        id = id, name = name, kind = "function",
        signature = "entity:" .. name .. "(): " .. resultTypes,
        summary = summary, returns = returns, liveKey = "entity." .. name,
    }
end

local function actionMethod(name, signature, summary, action, parameters, returns, returnsLabel)
    return {
        id = "Entity." .. name, name = name, kind = "function",
        signature = signature, summary = summary, action = action,
        parameters = parameters, returns = returns, returnsLabel = returnsLabel,
    }
end

local function category(name, summary, children)
    return {
        id = "Entity." .. name, name = name, kind = "table",
        summary = summary, children = children, tab = "entity",
    }
end

local function addProperties(target, specs)
    for _, spec in ipairs(specs) do
        target[#target + 1] = property(spec[1], spec[2], spec[3], spec[4], spec[5])
    end
    return target
end

local entityGroup = {
    id = "Entities", icon = Icons.Users,
    source = "FFXIVMinion.d.lua / Entities",
    summary = "Live entities and queries. Entity properties are nil once the entity is gone.",
    tabs = {
        { id = "entities", label = "Entities" },
        { id = "entity", label = "Entity" },
        { id = "iterator", label = "Iterator" },
    },
    members = {},
}
local members = entityGroup.members
local function add(member)
    members[#members + 1] = member
end

add({
    id = "Entities.Count", name = "Count", kind = "integer property",
    tab = "entities", liveKey = "entityCount",
    signature = "Entities.Count: integer",
    summary = "Current entities (up to 1024).",
})
add({
    id = "Entities.Get", name = "Get", kind = "function",
    tab = "entities", action = "get",
    signature = "Entities.Get(objectOrEntityId: integer): Api.Entity?",
    summary = "Find an entity by object or entity ID.",
    parameters = { { name = "objectOrEntityId", type = "integer", description = "Object or entity ID." } },
    returns = { { name = "entity", type = "Api.Entity?", description = "Entity or nil." } },
})
add({
    id = "Entities.GetPlayer", name = "GetPlayer", kind = "function",
    tab = "entities", action = "getPlayer",
    signature = "Entities.GetPlayer(): Api.Entity?",
    summary = "Local player entity.",
    returns = { { name = "entity", type = "Api.Entity?", description = "Player entity or nil." } },
})

add(category("Identity", "Name and IDs.", addProperties({}, {
    { "Name", "string?", "Entity name." },
    { "ObjectId", "integer?", "64-bit object ID." },
    { "ObjectKind", "integer?", "ObjectKind value.", ObjectKindNames },
    { "ObjectType", "integer?", "ObjectType value.", ObjectTypeNames },
    { "TargetType", "integer?", "TargetType value.", TargetTypeNames },
    { "ObjectIndex", "integer?", "Object list index." },
    { "BaseId", "integer?", "Base ID." },
    { "OwnerId", "integer?", "Owner ID." },
    { "AccountId", "integer?", "Account ID (characters only)." },
    { "ContentId", "string?", "Exact decimal content ID; nil for non-player entities." },
    { "HomeWorldId", "integer?", "Home World row ID.", nil, "worldId" },
    { "CurrentWorldId", "integer?", "Current World row ID.", nil, "worldId" },
    { "ClassJobId", "integer?", "ClassJob row ID." },
    { "Level", "integer?", "Character level." },
    { "Battalion", "integer?", "Battalion value." },
    { "Role", "integer?", "Role value." },
    { "TransformationId", "integer?", "Transformation ID." },
    { "ModelId", "integer?", "ModelChara row a character shows; 0 for players and other kinds." },
    { "NameId", "integer?", "BNpcName row ID of a battle NPC; 0 for other kinds." },
    { "OnlineStatus", "integer?", "Online status." },
    { "LayoutId", "integer?", "Layout ID." },
    { "MountId", "integer?", "Mount ID." },
    { "IconId", "integer?", "Icon ID." },
})))

local spatial = addProperties({}, {
    { "Rotation", "number?", "Heading (radians)." },
    { "Height", "number?", "Visual height (world units)." },
    { "HitboxRadius", "number?", "Hitbox radius (world units)." },
    { "MovementState", "integer?", "MovementState value.", MovementStateNames },
    { "IsMoving", "boolean?", "Moving between recent samples." },
    { "IsJumping", "boolean?", "Currently jumping." },
})
spatial[#spatial + 1] = tuple("GetPosition", "number?, number?, number?",
    "World position.", {
        { name = "x", type = "number?", description = "World X." },
        { name = "y", type = "number?", description = "World Y." },
        { name = "z", type = "number?", description = "World Z." },
    }, "triple")
spatial[#spatial + 1] = tuple("GetMovementVelocity", "number?, number?, number?",
    "Velocity (world units per second).", {
        { name = "x", type = "number?", description = "X velocity." },
        { name = "y", type = "number?", description = "Y velocity." },
        { name = "z", type = "number?", description = "Z velocity." },
    }, "triple")
spatial[#spatial + 1] = tuple("GetMovementDirection", "number?, number?, number?",
    "Movement direction.", {
        { name = "x", type = "number?", description = "X direction." },
        { name = "y", type = "number?", description = "Y direction." },
        { name = "z", type = "number?", description = "Z direction." },
    }, "triple")
add(category("Spatial", "Position and movement.", spatial))

add(category("Combat", "Combat values and targets.", addProperties({}, {
    { "Hp", "integer?", "Current HP." },
    { "MaxHp", "integer?", "Maximum HP." },
    { "Mp", "integer?", "Current MP." },
    { "MaxMp", "integer?", "Maximum MP." },
    { "GatheringPoints", "integer?", "Current gathering points." },
    { "MaxGatheringPoints", "integer?", "Maximum gathering points." },
    { "CraftingPoints", "integer?", "Current crafting points." },
    { "MaxCraftingPoints", "integer?", "Maximum crafting points." },
    { "ShieldValue", "integer?", "Shield value." },
    { "IsHostile", "boolean?", "Hostile to the player." },
    { "InCombat", "boolean?", "In combat." },
    { "CombatTagType", "integer?", "Combat tag type." },
    { "CombatTaggerId", "integer?", "Combat tagger object ID." },
    { "Enmity", "integer?", "Enmity toward the player." },
    { "IsTargetable", "boolean?", "Can be targeted." },
    { "TargetId", "integer?", "Target entity ID." },
    { "SoftTargetId", "integer?", "Soft target ID." },
    { "ClaimedById", "integer?", "Claimant object ID." },
    { "TargetCategory", "integer?", "TargetCategory value.", TargetCategoryNames },
    { "CharacterMode", "integer?", "CharacterMode value.", CharacterModeNames },
    { "CharacterModeParam", "integer?", "CharacterMode parameter." },
})))

local casting = addProperties({}, {
    { "IsCasting", "boolean?", "Currently casting." },
    { "CastResponseActionId", "integer?", "Last response action ID." },
    { "CastResponseActionType", "integer?", "Last response ActionType.", ActionTypeNames },
    { "CastResponseFlags", "integer?", "Last response flags." },
})
casting[#casting + 1] = tuple("GetCastInfo",
    "boolean, integer, integer, integer, number, number, boolean, number, number, number",
    "Active cast details; nothing when unavailable.", {
        { name = "casting", type = "boolean", description = "Cast active." },
        { name = "actionId", type = "integer", description = "Action ID." },
        { name = "actionType", type = "integer", description = "ActionType value." },
        { name = "targetId", type = "integer", description = "Target object ID." },
        { name = "elapsedSeconds", type = "number", description = "Elapsed cast time in seconds." },
        { name = "totalSeconds", type = "number", description = "Total cast time in seconds." },
        { name = "interruptible", type = "boolean", description = "Can be interrupted." },
        { name = "targetX", type = "number", description = "Target world X." },
        { name = "targetY", type = "number", description = "Target world Y." },
        { name = "targetZ", type = "number", description = "Target world Z." },
    }, "cast")
casting[#casting + 1] = tuple("GetCastTargetLocation", "number?, number?, number?",
    "Cast target position.", {
        { name = "x", type = "number?", description = "World X." },
        { name = "y", type = "number?", description = "World Y." },
        { name = "z", type = "number?", description = "World Z." },
    }, "triple")
casting[#casting + 1] = actionMethod("GetCastResponseTargetIds",
    "entity:GetCastResponseTargetIds(): integer...",
    "Returns up to 32 target IDs as separate values.", "castTargets", nil,
    { { name = "targets", type = "integer...", description = "Target IDs." } })
add(category("Casting", "Cast and response data.", casting))

local statusIdParameter = {
    { name = "statusId", type = "integer", description = "Status ID from 0 through 65535." },
}
local statusTuple = {
    { name = "id", type = "integer?", description = "Status ID." },
    { name = "parameter", type = "integer?", description = "Stacks or other status data." },
    { name = "remainingTime", type = "number?", description = "Time left (unit unknown)." },
    { name = "sourceObjectId", type = "integer?", description = "Source object ID; 0 if unknown." },
}
add(category("Statuses", "Active statuses.", {
    property("StatusCount", "integer?", "Status count (0 to 60)."),
    actionMethod("HasStatus", "entity:HasStatus(statusId: integer): boolean?",
        "Has this status ID; nil when unavailable.", "hasStatus",
        statusIdParameter, { { name = "present", type = "boolean?", description = "True if present." } }),
    actionMethod("GetTimeline", "entity:GetTimeline(slot: integer): integer?, integer?",
        "The ActionTimeline rows a timeline slot (0 to 13) plays and played last.", "getTimeline",
        { { name = "slot", type = "integer", description = "0 is the base animation." } },
        { { name = "playing", type = "integer?", description = "0 while the slot plays nothing." }, { name = "last", type = "integer?", description = "The row it played last." } }),
    actionMethod("GetStatus", "entity:GetStatus(statusId: integer): integer?, integer?, number?, integer?",
        "Status by ID; four values or nil.", "getStatus",
        statusIdParameter, statusTuple),
    actionMethod("GetStatusAt", "entity:GetStatusAt(index: integer): integer?, integer?, number?, integer?",
        "Status by position (1 to 60).", "statusAt",
        { { name = "index", type = "integer", description = "Status position (1 to 60)." } }, statusTuple),
    actionMethod("IterateStatuses",
        "for index, statusId, parameter, timeLeft, sourceId in entity:IterateStatuses() do ... end",
        "Loop over statuses, including repeated IDs.", "iterateStatuses",
        nil, {
            { name = "index", type = "integer", description = "Status position (1 to 60)." },
            { name = "statusId", type = "integer", description = "Status ID." },
            { name = "parameter", type = "integer", description = "Stacks or status data." },
            { name = "timeLeft", type = "number", description = "Time left." },
            { name = "sourceId", type = "integer", description = "Source object ID." },
        }, "Yields"),
}))

local world = addProperties({}, {
    { "FateId", "integer?", "FATE ID." },
    { "EventId", "integer?", "Event handler: EventHandlerContent in the high 16 bits, its row in the low 16; 0 for none." },
    { "EventState", "integer?", "Event state." },
    { "NamePlateIconId", "integer?", "Icon over the name, such as a quest marker (EventIconType); 0 without one." },
    { "IsVisible", "boolean?", "The game draws the object." },
    { "TreasureState", "integer?", "Coffer state: 0 unopened, 1 opening, 2 opened, 3 changing, 4 fading out, 5 faded out. Nil for other objects." },
    { "IsOnScreen", "boolean?", "Visible on screen." },
    { "IsValid", "boolean", "The object still exists; the only check for a kept handle, because ObjectId is nil once stale." },
})
world[#world + 1] = actionMethod("IsInLineOfSight", "entity:IsInLineOfSight(viewer?: integer|Api.Entity): boolean?",
    "Nothing blocks the game's sight test from the viewer to this object, as before an action (2 yalms above both). Bushes and fences do not block.",
    "lineOfSight", { { name = "viewer", type = "integer|Api.Entity?", description = "Object ID or Entity; nil means you." } },
    { { name = "inSight", type = "boolean?", description = "Nil while either object is missing." } })
add(category("World", "FATE, event and visibility.", world))

-- key names the live values and the GetAt action of one collection.
local function enmityCollection(name, key, summary, includeTargetId)
    local children = {
        {
            id = "Entities." .. name .. ".Count", name = "Count",
            kind = "integer property", liveKey = key .. "Count",
            summary = "Entries in list; nil if unavailable.",
        },
        {
            id = "Entities." .. name .. ".GetAt", name = "GetAt",
            kind = "function", action = key .. "At",
            signature = "Entities." .. name .. ":GetAt(index: integer): integer?, integer?",
            summary = "Entry by index (1 to 32), highest enmity first.",
            parameters = { { name = "index", type = "integer", description = "Entry index (1 to 32)." } },
            returns = {
                { name = "entityId", type = "integer?", description = "Entity ID or nil." },
                { name = "enmity", type = "integer?", description = "Enmity or nil." },
            },
        },
    }
    if includeTargetId then
        children[#children + 1] = {
            id = "Entities." .. name .. ".TargetId", name = "TargetId",
            kind = "integer property", liveKey = "targetEnmityTargetId",
            summary = "Entity ID of the target the list belongs to.",
        }
    end
    return {
        id = "Entities." .. name, name = name,
        kind = "table", tab = "entity",
        signature = "Entities." .. name .. ": Api.EnmityCollection",
        summary = summary, children = children,
    }
end
add(enmityCollection("TargetEnmity", "targetEnmity", "Party members ranked by enmity on your current target.", true))
add(enmityCollection("PlayerEnmity", "playerEnmity", "Enemies that have you on their enmity list, with your enmity on each.", false))
local queryExample = [[
local query = Entities.CreateQuery()
query:Add(EntityValue.IsHostile, ValueCompare.Equal, true)
query:Add(EntityValue.Distance3D, ValueCompare.LessOrEqual, 30)
for entity in Entities.Iterate(query) do
    log(entity.Name, entity.ObjectId)
end]]
add({
    id = "Entities.CreateQuery", name = "CreateQuery",
    kind = "function", tab = "iterator",
    signature = "Entities.CreateQuery(): Api.EntityQuery",
    summary = "Create an empty AND query. Keep it and change it; do not build one per update.",
    returns = { { name = "query", type = "Api.EntityQuery", description = "Empty query." } },
    example = queryExample,
})
add({
    id = "EntityQuery.Add", name = "Add", kind = "function",
    tab = "iterator",
    signature = "query:Add(field: integer, comparison: integer, value: boolean|number|string)",
    summary = "Add an AND condition (up to 32).",
    parameters = {
        { name = "field", type = "integer", description = "EntityValue constant." },
        { name = "comparison", type = "integer", description = "ValueCompare constant. Boolean fields take Equal or NotEqual; HasStatus and MissingStatus take Equal." },
        { name = "value", type = "boolean|number|string", description = "Content ID as digits; other fields as a number or true/false." },
    },
    failure = "Invalid field, comparison or value raises an error.",
    example = "query:Add(EntityValue.ObjectKind, ValueCompare.Equal, ObjectKind.BattleNpc)",
})
add({
    id = "EntityQuery.Remove", name = "Remove", kind = "function",
    tab = "iterator",
    signature = "query:Remove(field: integer)",
    summary = "Remove all conditions for one field.",
    parameters = { { name = "field", type = "integer", description = "EntityValue constant." } },
    example = "query:Remove(EntityValue.Distance3D)",
})
add({
    id = "EntityQuery.Clear", name = "Clear", kind = "function",
    tab = "iterator",
    signature = "query:Clear()",
    summary = "Clear all conditions.",
    example = "query:Clear()",
})
add({
    id = "EntityQuery.GetConditionCount", name = "GetConditionCount",
    kind = "function", tab = "iterator",
    signature = "query:GetConditionCount(): integer",
    summary = "Condition count (0 to 32).",
    returns = { { name = "count", type = "integer", description = "" } },
    example = "local count = query:GetConditionCount()",
})
add({
    id = "Entities.Iterate", name = "Iterate", kind = "function",
    tab = "iterator", action = "iterate",
    signature = "for entity in Entities.Iterate(query) do ... end",
    summary = "Loop through matching entities (up to 1024).",
    sideEffect = "Runs the chosen example query and lists its entities.",
    parameters = { { name = "query", type = "Api.EntityQuery", description = "Entity query." } },
    returnsLabel = "Yields",
    returns = { { name = "entity", type = "Api.Entity", description = "Next matching entity." } },
    failure = "Invalid query raises an error.",
    example = queryExample,
})
ApiExplorerRegistry.Register(entityGroup)
-- The entity the rows of the Entity section describe.
local entitySources = { "Player", "Target", "Nearest", "Object ID" }

-- The example queries of Entities.Iterate, each with the conditions it adds.
local queryPresets = {
    { label = "All entities", conditions = {} },
    { label = "Hostile within 30", conditions = { { "IsHostile", "Equal", true }, { "Distance3D", "LessOrEqual", 30 } } },
    { label = "Targetable within 30", conditions = { { "IsTargetable", "Equal", true }, { "Distance3D", "LessOrEqual", 30 } } },
    { label = "Players", conditions = { { "ObjectKind", "Equal", ObjectKind.Pc } } },
    { label = "Battle NPCs", conditions = { { "ObjectKind", "Equal", ObjectKind.BattleNpc } } },
    { label = "Event NPCs and objects within 30", conditions = { { "ObjectKind", "GreaterOrEqual", ObjectKind.EventNpc },
        { "ObjectKind", "LessOrEqual", ObjectKind.EventObj }, { "Distance3D", "LessOrEqual", 30 } } },
    { label = "Casting", conditions = { { "IsCasting", "Equal", true } } },
}
local queryPresetLabels = {}
for index, preset in ipairs(queryPresets) do
    queryPresetLabels[index] = preset.label
end

local function isFinite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function exactInteger(text, minimum, maximum)
    local number = tonumber(text)
    if not isFinite(number) or number < minimum or number > maximum or number % 1 ~= 0 then
        return nil
    end
    return number
end

local function formatValue(value, lookup)
    if type(value) == "boolean" then
        return App.FormatBoolean(value)
    end
    if lookup and lookup[value] then
        return tostring(value) .. " (" .. lookup[value] .. ")"
    end
    return tostring(value)
end

local function selectedEntity(app, state)
    local source = state.entitySource
    if source == "Object ID" then
        local id = exactInteger(state.idText, 0, 9007199254740991)
        if not id then
            return nil, "Enter an object or entity ID."
        end
        local ok, entity = app:CheckedCall("Entities", "Entities.Get", Entities.Get, id)
        return ok and entity or nil, ok and "No entity with this ID." or App.FormatResult(entity)
    end
    if source == "Nearest" then
        if not state.nearestId then
            return nil, "No nearby entity is available."
        end
        local ok, entity = app:CheckedCall("Entities", "Entities.Get", Entities.Get, state.nearestId)
        return ok and entity or nil, ok and "Nearest entity left the current list." or App.FormatResult(entity)
    end

    local getter = source == "Target" and Target.Get or Entities.GetPlayer
    if type(getter) ~= "function" then
        return nil, source .. " getter is unavailable."
    end
    local ok, entity = app:CheckedCall(source == "Target" and "Target" or "Entities",
        source == "Target" and "Target.Get" or "Entities.GetPlayer", getter)
    return ok and entity or nil, ok and ("No current " .. string.lower(source) .. " entity.") or App.FormatResult(entity)
end

-- Nearest means the closest other entity in 3D world space to the local player.
-- It is sampled only while this source is visible; the entity handle is never retained.
local function updateNearest(app, state)
    state.nearestId = nil
    if not state.nearestQuery then
        return
    end
    local ok, nearestId = app:CheckedCall("Entities", "Entities.Iterate", function()
        local player = Entities.GetPlayer()
        if not player then return nil end
        local playerId = player.ObjectId
        local px, py, pz = player:GetPosition()
        if not px then return nil end
        local bestId, bestDistance
        for entity in Entities.Iterate(state.nearestQuery) do
            local id = entity.ObjectId
            local x, y, z = entity:GetPosition()
            if id and x and id ~= playerId and id ~= 0 then
                local dx, dy, dz = x - px, y - py, z - pz
                local distance = dx * dx + dy * dy + dz * dz
                if not bestDistance or distance < bestDistance then
                    bestId, bestDistance = id, distance
                end
            end
        end
        return bestId
    end)
    state.nearestId = ok and nearestId or nil
end

local function formatRead(app, info, entity)
    local ok, a, b, c, d, e, f, g, h, i, j
    if info.property then
        ok, a = app:CheckedCall("Entities", info.id, function() return entity[info.name] end)
    else
        ok, a, b, c, d, e, f, g, h, i, j = app:CheckedCall("Entities", info.id, entity[info.name], entity)
    end
    if not ok then
        return "Unavailable: " .. App.FormatResult(a)
    end
    if a == nil then
        return "nil"
    end
    if info.shape == "scalar" then
        return formatValue(a, info.lookup)
    end
    if info.shape == "worldId" then
        if type(a) == "number" and a > 0 then
            local rowOk, row = app:CheckedCall("Entities", info.id, GameData.GetCachedRow, "World", a)
            local name = rowOk and row and row.Name
            if name and name ~= "" then return tostring(a) .. " (" .. tostring(name) .. ")" end
        end
        return tostring(a)
    end
    if info.shape == "triple" then
        return "x=" .. tostring(a) .. ", y=" .. tostring(b) .. ", z=" .. tostring(c)
    end
    if info.shape == "cast" then
        return "casting=" .. App.FormatBoolean(a) .. ", actionId=" .. tostring(b) ..
            ", actionType=" .. formatValue(c, ActionTypeNames) .. ", targetId=" .. tostring(d) ..
            ", elapsed=" .. tostring(e) .. " s, total=" .. tostring(f) ..
            " s, interruptible=" .. App.FormatBoolean(g) ..
            ", position=(" .. tostring(h) .. ", " .. tostring(i) .. ", " .. tostring(j) .. ")"
    end
    return "Unavailable"
end

function EntitiesApiExplorer.Create(app, state)
    local queryOk, query = app:CheckedCall("Entities", "Entities.CreateQuery", Entities.CreateQuery)
    state.query = queryOk and query or nil
    state.queryPreset = 0
    state.idText = ""
    state.statusId = 1
    state.statusIndex = 1
    state.enmityIndex = 1
    state.entitySource = "Player"
    state.entityLabel = ""
    state.nearestId = nil
    state.nextEntityRefreshAt = 0
    local nearestOk, nearestQuery = app:CheckedCall("Entities", "Entities.CreateQuery", Entities.CreateQuery)
    state.nearestQuery = nearestOk and nearestQuery or nil
end

function EntitiesApiExplorer.Apply(app, state, pending)
    if pending.idText ~= nil then
        state.idText = pending.idText
        state.nextEntityRefreshAt = 0
    end
    if pending.queryPreset ~= nil then
        state.queryPreset = math.max(0, math.min(#queryPresets - 1, pending.queryPreset))
    end
    if pending.entitySource ~= nil and pending.entitySource ~= state.entitySource then
        state.entitySource = pending.entitySource
        state.nextEntityRefreshAt = 0
        EntitiesApiExplorer.Refresh(app, state)
    end
    if pending.statusId ~= nil then
        state.statusId = math.max(0, math.min(65535, pending.statusId))
    end
    if pending.statusIndex ~= nil then
        state.statusIndex = math.max(1, math.min(60, pending.statusIndex))
    end
    if pending.enmityIndex ~= nil then
        state.enmityIndex = math.max(1, math.min(32, pending.enmityIndex))
    end
end

function EntitiesApiExplorer.Refresh(app, state)
    local countOk, count = app:CheckedCall("Entities", "Entities.Count", function() return Entities.Count end)
    app.live.entityCount = countOk and tostring(count) or "Unavailable"

    if app.selectedGroupId == "Entities" and app.selectedTabId == "entity" then
        local now = MonotonicNow()
        if now >= state.nextEntityRefreshAt then
            state.nextEntityRefreshAt = now + 500
            if state.entitySource == "Nearest" then
                updateNearest(app, state)
            end
            local entity, failure = selectedEntity(app, state)
            if entity then
                local ok, name, id = app:CheckedCall("Entities", "Entity.GetName", function()
                    return entity.Name, entity.ObjectId
                end)
                state.entityLabel = ok and (state.entitySource .. ": " .. tostring(name) ..
                    " (object ID " .. tostring(id) .. ")") or state.entitySource .. ": unavailable"
            else
                state.entityLabel = failure
            end
            -- A selected source drives every Entity row. Cache only display text,
            -- never the frame-bound native entity handle.
            for _, info in pairs(readers) do
                app.live["entity." .. info.name] = entity and formatRead(app, info, entity) or failure
            end

            local targetEnmityOk, targetEnmityCount = app:CheckedCall("Entities", "Entities.TargetEnmity.Count", function()
                return Entities.TargetEnmity.Count
            end)
            local targetOk, enmityTargetId = app:CheckedCall("Entities", "Entities.TargetEnmity.TargetId", function()
                return Entities.TargetEnmity.TargetId
            end)
            local playerEnmityOk, playerEnmityCount = app:CheckedCall("Entities", "Entities.PlayerEnmity.Count", function()
                return Entities.PlayerEnmity.Count
            end)
            app.live.targetEnmityCount = targetEnmityOk and targetEnmityCount ~= nil and tostring(targetEnmityCount) or "Unavailable"
            app.live.targetEnmityTargetId = targetOk and enmityTargetId ~= nil and tostring(enmityTargetId) or "Unavailable"
            app.live.playerEnmityCount = playerEnmityOk and playerEnmityCount ~= nil and tostring(playerEnmityCount) or "Unavailable"
        end
    end
end
-- Runs the chosen example query and lists its entities.
local function runQuery(app, state)
    if not state.query then
        return "No query is available."
    end
    local preset = queryPresets[state.queryPreset + 1]
    local result = App.TableResult({ "ObjectId", "Name", "ObjectKind", "Distance" })
    -- Each iterator handle is used only inside this protected update callback.
    -- Publish the complete snapshot only after iteration succeeds.
    local ok, failure = app:CheckedCall("Entities", "Entities.Iterate", function()
        state.query:Clear()
        for _, condition in ipairs(preset.conditions) do
            state.query:Add(EntityValue[condition[1]], ValueCompare[condition[2]], condition[3])
        end
        local player = Entities.GetPlayer()
        local px, py, pz
        if player then
            px, py, pz = player:GetPosition()
        end
        for entity in Entities.Iterate(state.query) do
            local kind = entity.ObjectKind
            local x, y, z = entity:GetPosition()
            local distance = px and x and math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2) or nil
            local name = entity.Name
            App.AddRow(result, entity.ObjectId, name and name ~= "" and name or "(unnamed)",
                ObjectKindNames[kind] and (tostring(kind) .. " (" .. ObjectKindNames[kind] .. ")") or kind,
                distance and string.format("%.1f", distance) or nil)
        end
    end)
    if not ok then
        return "Iteration failed; discarded partial results: " .. App.FormatResult(failure)
    end
    result.note = preset.label .. ": " .. Theme.Count(#result.rows, "entity", "entities")
    result.empty = "No entity matches."
    return result
end

local statusColumns = { "index", "statusId", "parameter", "timeLeft", "sourceId" }

local function readEntityAction(app, state, action)
    local entity, failure = selectedEntity(app, state)
    if not entity then
        return failure
    end
    if action == "getTimeline" then
        local ok, playing, last = app:CheckedCall("Entities", "Entity.GetTimeline", entity.GetTimeline, entity, 0)
        return ok and string.format("slot 0: playing %s, last %s", tostring(playing), tostring(last)) or App.FormatResult(playing)
    end
    if action == "hasStatus" then
        local ok, value = app:CheckedCall("Entities", "Entity.HasStatus", entity.HasStatus, entity, state.statusId)
        return ok and app:ReturnsResult("Entities", action, value) or App.FormatResult(value)
    end
    if action == "getStatus" or action == "statusAt" then
        local method = action == "getStatus" and entity.GetStatus or entity.GetStatusAt
        local argument = action == "getStatus" and state.statusId or state.statusIndex
        local ok, id, parameter, remaining, source = app:CheckedCall("Entities", action == "getStatus" and "Entity.GetStatus" or "Entity.GetStatusAt", method, entity, argument)
        if not ok then return App.FormatResult(id) end
        return app:ReturnsResult("Entities", action, id, parameter, remaining, source)
    end
    if action == "iterateStatuses" then
        local result = App.TableResult(statusColumns)
        result.empty = "No statuses."
        local ok, message = app:CheckedCall("Entities", "Entity.IterateStatuses", function()
            for index, id, parameter, remaining, source in entity:IterateStatuses() do
                App.AddRow(result, index, id, parameter, remaining, source)
            end
        end)
        if not ok then return "Status read failed; discarded partial results: " .. App.FormatResult(message) end
        return result
    end
    if action == "lineOfSight" then
        local ok, value = app:CheckedCall("Entities", "Entity.IsInLineOfSight", entity.IsInLineOfSight, entity)
        return ok and app:ReturnsResult("Entities", action, value) or App.FormatResult(value)
    end
    if action == "castTargets" then
        local ok, targets = app:CheckedCall("Entities", "Entity.GetCastResponseTargetIds", function() return { entity:GetCastResponseTargetIds() } end)
        if not ok then return App.FormatResult(targets) end
        local result = App.TableResult({ "index", "targetId" })
        result.empty = "No response targets."
        for index, target in ipairs(targets) do
            App.AddRow(result, index, target)
        end
        return result
    end
    return "Unknown entity action."
end

function EntitiesApiExplorer.Execute(app, state, action)
    if action == "get" or action == "getPlayer" then
        local id = action == "get" and exactInteger(state.idText, 0, 9007199254740991) or nil
        if action == "get" and not id then
            state.lastResult = "Enter an object or entity ID."
            return
        end
        local ok, entity
        if action == "getPlayer" then
            ok, entity = app:CheckedCall("Entities", "Entities.GetPlayer", Entities.GetPlayer)
        else
            ok, entity = app:CheckedCall("Entities", "Entities.Get", Entities.Get, id)
        end
        if not ok then
            state.lastResult = App.FormatResult(entity)
        elseif not entity then
            state.lastResult = app:ReturnsResult("Entities", action, nil)
        else
            -- The handle itself is frame-bound; show what identifies the entity.
            local result = App.TableResult({ "Return", "Value" })
            App.AddRow(result, "entity.ObjectId", entity.ObjectId)
            App.AddRow(result, "entity.Name", entity.Name)
            state.lastResult = result
        end
        return
    end

    if action == "iterate" then
        state.lastResult = runQuery(app, state)
        return
    end
    if action == "targetEnmityAt" or action == "playerEnmityAt" then
        local onTarget = action == "targetEnmityAt"
        local collection = onTarget and Entities.TargetEnmity or Entities.PlayerEnmity
        local ok, id, enmity = app:CheckedCall("Entities", onTarget and "Entities.TargetEnmity.GetAt" or "Entities.PlayerEnmity.GetAt", collection.GetAt, collection, state.enmityIndex)
        state.lastResult = ok and app:ReturnsResult("Entities", action, id, enmity) or App.FormatResult(id)
        return
    end
    state.lastResult = readEntityAction(app, state, action)
end

-- What the rows of a section describe, and the inputs of each call.
local objectIdInput = { key = "idText", label = "Object ID", type = "text", hint = "Object or entity ID",
    tooltip = "Used by the Object ID entity and by Entities.Get" }
entityGroup.subjects = {
    entity = {
        { key = "entitySource", label = "Entity", type = "choice", options = entitySources, values = entitySources,
            tooltip = "Nearest is the closest other entity to you" },
        objectIdInput,
    },
}
entityGroup.subjectNote = "entityLabel"
entityGroup.inputs = {
    get = { { key = "idText", label = "objectOrEntityId", type = "text", hint = "Object or entity ID" } },
    hasStatus = { { key = "statusId", label = "statusId", type = "int", tooltip = "0 to 65535" } },
    getStatus = { { key = "statusId", label = "statusId", type = "int", tooltip = "0 to 65535" } },
    statusAt = { { key = "statusIndex", label = "index", type = "int", tooltip = "1 to 60" } },
    targetEnmityAt = { { key = "enmityIndex", label = "index", type = "int", tooltip = "1 to 32" } },
    playerEnmityAt = { { key = "enmityIndex", label = "index", type = "int", tooltip = "1 to 32" } },
    iterate = { { key = "queryPreset", label = "query", type = "choice", options = queryPresetLabels,
        tooltip = "An example query; the Example above shows how to build one" } },
}

entityGroup.create = EntitiesApiExplorer.Create
entityGroup.apply = EntitiesApiExplorer.Apply
entityGroup.refresh = EntitiesApiExplorer.Refresh
entityGroup.execute = EntitiesApiExplorer.Execute
end
