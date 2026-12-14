-- SpellGeometry: casts, omens, tethers, danger areas, the addon drawing layer,
-- scripted areas and the cast and tether events.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "SpellGeometry", icon = Icons.Warning or Icons.Info,
    source = "FFXIVMinion.d.lua / SpellGeometry, Event.SpellGeometry",
    summary = "Enemy casts and the danger areas inferred from them.",
    tabs = {
        { id = "observe", label = "Observe" },
        { id = "areas", label = "Scripted areas" },
        { id = "options", label = "Drawing" },
        { id = "events", label = "Events" },
    },
    members = {},
}
local function add(member)
    group.members[#group.members + 1] = member
    return member
end

-- Lists are iterators over reused position handles of this update's frame copy.
local function iterator(name, typeName, summary, liveKey, action, sideEffect)
    add({ tab = "observe", id = "SpellGeometry." .. name, name = name, kind = "function", liveKey = liveKey,
        action = action, sideEffect = sideEffect,
        signature = "for index, item in SpellGeometry." .. name .. "() do ... end", summary = summary,
        returns = { row("index", "integer", "Position in this update's list."), row("item", typeName, "Reused handle of that position.") },
        returnsLabel = "Yields" })
end
iterator("IterateCasts", "Api.SpellGeometry.Cast", "Current casts of all characters.", "sg.casts",
    "casts", "Lists every cast of this update.")
iterator("IterateOmens", "Api.SpellGeometry.Omen", "Ground marker VFX of current casts.", "sg.omens",
    "omens", "Lists every omen of this update.")
iterator("IterateDangerAreas", "Api.SpellGeometry.DangerArea", "Observed, predicted, ground hazard and scripted areas. area:ContainsXZ(x, z) is native.", "sg.areas",
    "areas", "Lists every danger area of this update.")
iterator("IterateTethers", "Api.SpellGeometry.Tether", "Current tethers with a target.", "sg.tethers",
    "tethers", "Lists every tether of this update.")
add({ tab = "observe", id = "SpellGeometry.GetActionGeometry", name = "GetActionGeometry", kind = "function", action = "actionGeometry",
    signature = "SpellGeometry.GetActionGeometry(actionId): table?", summary = "Geometry data of an Action row ID.",
    parameters = { row("actionId", "integer", "Action row ID.") },
    returns = { row("action", "table?", "actionId, castType, effectRange, width, omenId, alternateOmenId, isTargetArea; nil for an unknown action.") } })
add({ tab = "observe", id = "SpellGeometry.GetOmenGeometry", name = "GetOmenGeometry", kind = "function", action = "omenGeometry",
    signature = "SpellGeometry.GetOmenGeometry(omenId): table?", summary = "Type, VFX path and flags of an Omen row.",
    parameters = { row("omenId", "integer", "Omen row ID.") },
    returns = { row("omen", "table?", "omenId, castType, path, flags; nil for an unknown omen.") } })
add({ tab = "observe", id = "SpellGeometry.ContainsXZ", name = "ContainsXZ", kind = "function", liveKey = "sg.inDanger",
    signature = "SpellGeometry.ContainsXZ(area, x, z, padding?): boolean", summary = "Whether a point lies inside an area. Shown: whether you stand in a current area.",
    parameters = { row("area", "Api.SpellGeometry.AreaInput|DangerArea", "An area table such as { Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 5 }, or a danger area."),
        row("x", "number", "World X of the point."), row("z", "number", "World Z of the point."),
        row("padding", "number?", "Yalms added around the area; default 0.") },
    returns = { row("inside", "boolean", "The point is inside.") } })
add({ tab = "observe", id = "SpellGeometry.Shape", name = "Shape", kind = "read-only table", staticData = true,
    signature = "SpellGeometry.Shape", summary = "Unknown 0, Circle 1, Donut 2, Cone 3, Rectangle 4." })

add({ tab = "areas", id = "SpellGeometry.SetScriptedArea", name = "SetScriptedArea", kind = "function", action = "scriptedArea", command = true,
    example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
SpellGeometry.SetScriptedArea("soak", {
    Shape = SpellGeometry.Shape.Circle,
    X = x, Y = y, Z = z, Radius = 5,
}, 2, 4)]],
    signature = "SpellGeometry.SetScriptedArea(id, area, delay, duration): boolean",
    summary = "Adds or replaces a scripted danger area. IDs are scoped to the calling addon.",
    parameters = {
        row("id", "string", "Scoped to the calling addon."),
        row("area", "Api.SpellGeometry.AreaInput", "Shape, X, Y, Z and size fields, as on a DangerArea."),
        row("delay", "number", "Seconds until active, 0 to 300."),
        row("duration", "number", "Seconds active, up to 300."),
    }, returns = { row("added", "boolean", "False for an invalid area, a full budget or no character.") }, sideEffect = "Adds a 5 yalm soak area at your position, active after 2 s for 4 s; drawn when scripted areas are shown." })
add({ tab = "areas", id = "SpellGeometry.RemoveScriptedArea", name = "RemoveScriptedArea", kind = "function", action = "removeArea", command = true,
    signature = "SpellGeometry.RemoveScriptedArea(id): boolean", summary = "Removes one scripted area of this addon.",
    parameters = { row("id", "string", "The ID given to SetScriptedArea.") }, returns = { row("removed", "boolean", "False for an unknown ID.") } })
add({ tab = "areas", id = "SpellGeometry.ClearScriptedAreas", name = "ClearScriptedAreas", kind = "function", action = "clearAreas", command = true,
    signature = "SpellGeometry.ClearScriptedAreas()", summary = "Removes every scripted area of this addon." })

add({ tab = "options", id = "SpellGeometry.GetOptions", name = "GetOptions", kind = "function", liveKey = "sg.options",
    action = "options", sideEffect = "Lists every option in effect.",
    signature = "SpellGeometry.GetOptions(): Api.SpellGeometry.Options", summary = "Options in effect: user settings and addon layers.",
    returns = { row("options", "Api.SpellGeometry.Options", "Drawing and prediction settings.") } })
add({ tab = "options", id = "SpellGeometry.SetDrawingEnabled", name = "SetDrawingEnabled", kind = "function", action = "toggleDrawing", command = true,
    sideEffect = "Hides API-Explorer's drawing layer, or shows it again.",
    signature = "SpellGeometry.SetDrawingEnabled(enabled): boolean",
    summary = "Hides or shows telegraphs in this addon's drawing layer. The user's settings stay unchanged.",
    parameters = { row("enabled", "boolean", "False hides the drawing.") }, returns = { row("applied", "boolean", "The layer changed.") } })
add({ tab = "options", id = "SpellGeometry.SetOptions", name = "SetOptions", kind = "function", command = true,
    example = "SpellGeometry.SetOptions({ drawLabels = false })",
    signature = "SpellGeometry.SetOptions(options): boolean",
    summary = "Changes the calling addon's drawing layer; only drawing fields, which can only hide or shorten.",
    parameters = { row("options", "Api.SpellGeometry.Options", "Drawing fields to change.") },
    returns = { row("applied", "boolean", "False for an out-of-range distance; the layer is unchanged then.") },
    failure = "Other keys and wrong types raise." })
add({ tab = "options", id = "SpellGeometry.SetPredictionEnabled", name = "SetPredictionEnabled", kind = "function", command = true,
    example = "SpellGeometry.SetPredictionEnabled(false)",
    signature = "SpellGeometry.SetPredictionEnabled(enabled): boolean", summary = "Hides predicted areas in the drawing only.",
    parameters = { row("enabled", "boolean", "False hides predicted areas.") }, returns = { row("applied", "boolean", "The layer changed.") } })
add({ tab = "options", id = "SpellGeometry.ResetOptions", name = "ResetOptions", kind = "function", action = "resetOptions", command = true,
    signature = "SpellGeometry.ResetOptions()", summary = "Removes this addon's drawing layer." })

local eventNames = {
    { "CastStarted", "casterId, actionId, totalSeconds" },
    { "CastEnded", "casterId, actionId" },
    { "TetherChanged", "sourceId, slot, previousTetherId, previousTargetId, tetherId, targetId" },
    { "MarkerAdded", "objectId, lockOnId" },
}
local events = add({ tab = "events", id = "Event.SpellGeometry", name = "SpellGeometry", kind = "read-only table",
    signature = "Event.SpellGeometry: Api.Event.SpellGeometry", summary = "Cast, tether and marker events.", children = {} })
for _, spec in ipairs(eventNames) do
    events.children[#events.children + 1] = {
        id = "Event.SpellGeometry." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.SpellGeometry." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = "Latest " .. spec[1] .. " event while monitoring.", liveKey = "Event.SpellGeometry." .. spec[1],
    }
end
ApiExplorerRegistry.Register(group)

local SpellGeometryApiExplorer = {}

local function joinValues(...)
    local values = {}
    for index = 1, select("#", ...) do
        values[index] = App.Display((select(index, ...)))
    end
    return table.concat(values, ", ")
end

-- The fields each iterator's Run lists, one column per field.
local listColumns = {
    casts = { "Index", "CasterId", "ActionId", "ActionType", "IsHostile", "CastTargetId", "HasTarget",
        "CastRemainingSeconds", "ElapsedSeconds", "Heading", "HitboxRadius", "OmenId" },
    omens = { "Index", "CasterId", "OmenId", "ActionId", "ActionType", "IsHostile", "IsCasting",
        "CastTargetId", "CastRemainingSeconds", "Slot" },
    areas = { "Index", "Source", "Shape", "Label", "Mechanic", "X", "Y", "Z", "Heading", "Radius", "InnerRadius",
        "HalfAngle", "HalfWidth", "Length", "ActionId", "CasterId", "ActivatesIn", "ExpiresIn", "Validated", "Id", "Owner" },
    tethers = { "Index", "SourceId", "TargetId", "TetherId", "Slot", "HasTarget" },
}
local listIterators = {
    casts = { "SpellGeometry.IterateCasts", "IterateCasts", "No casts." },
    omens = { "SpellGeometry.IterateOmens", "IterateOmens", "No omens." },
    areas = { "SpellGeometry.IterateDangerAreas", "IterateDangerAreas", "No danger areas." },
    tethers = { "SpellGeometry.IterateTethers", "IterateTethers", "No tethers." },
}

local optionNames = { "enabled", "predictCasts", "observeOmens", "scriptedAreas", "includeUnclassifiedCasters",
    "drawEnabled", "drawObserved", "drawPredicted", "drawScripted", "drawLargeAreas", "drawLabels", "drawFill",
    "drawThroughGeometry", "trackTethers", "drawTethers", "drawDistance", "drawHorizon" }

function SpellGeometryApiExplorer.Create(app, state)
    state.actionId = 7
    state.omenId = 1
    state.drawingHidden = false
    state.eventHandles = {}
    state.monitoring = false
    state.lastResult = ""
end

function SpellGeometryApiExplorer.Apply(app, state, pending)
    if pending.actionId ~= nil then state.actionId = math.max(0, math.min(4294967295, pending.actionId)) end
    if pending.omenId ~= nil then state.omenId = math.max(0, math.min(4294967295, pending.omenId)) end
end

local function countOf(iterate)
    local count = 0
    for _ in iterate() do count = count + 1 end
    return count
end

local function refreshObserve(app)
    local castOk, castText = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateCasts", function()
        local count, firstAction = 0, nil
        for _, cast in SpellGeometry.IterateCasts() do
            count = count + 1
            firstAction = firstAction or cast.ActionId
        end
        return count .. " casts" .. (firstAction and (", first action " .. firstAction) or "")
    end)
    app.live["sg.casts"] = castOk and castText or "Unavailable"
    local omenOk, omens = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateOmens", countOf, SpellGeometry.IterateOmens)
    app.live["sg.omens"] = omenOk and (omens .. " omens") or "Unavailable"
    local areaOk, areaText, inDanger = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateDangerAreas", function()
        local player = Entities.GetPlayer()
        local x, _, z
        if player then x, _, z = player:GetPosition() end
        local count, first, inside = 0, nil, false
        for _, area in SpellGeometry.IterateDangerAreas() do
            count = count + 1
            first = first or area
            if x and area:ContainsXZ(x, z) then inside = true end
        end
        local text = count .. " areas" .. (first and string.format(", first %s shape %d from %s",
            first.Label ~= "" and first.Label or tostring(first.ActionId), first.Shape, first.Source) or "")
        return text, x and App.FormatBoolean(inside) or "n/a: no player"
    end)
    app.live["sg.areas"] = areaOk and areaText or "Unavailable"
    app.live["sg.inDanger"] = areaOk and inDanger or "Unavailable"
    local tetherOk, tethers = app:CheckedCall("SpellGeometry", "SpellGeometry.IterateTethers", countOf, SpellGeometry.IterateTethers)
    app.live["sg.tethers"] = tetherOk and (tethers .. " tethers") or "Unavailable"
end

function SpellGeometryApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "SpellGeometry" then
        return
    end
    local tab = app.selectedTabId
    if tab == "observe" then
        refreshObserve(app)
    elseif tab == "options" then
        local optionOk, options = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOptions", SpellGeometry.GetOptions)
        app.live["sg.options"] = optionOk and string.format("drawing %s, fill %s, labels %s, distance %.0f",
            App.FormatBoolean(options.drawEnabled), App.FormatBoolean(options.drawFill), App.FormatBoolean(options.drawLabels),
            options.drawDistance) or "Unavailable"
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("SpellGeometry", "Event.SpellGeometry", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventNames) do
        local name = spec[1]
        local key = "Event.SpellGeometry." .. name
        local subscribed, handle = app:CheckedCall("SpellGeometry", key, Event.On, Event.SpellGeometry[name], function(...)
            app.live[key] = joinValues(...)
        end)
        if not subscribed or not handle then
            stopMonitoring(app, state)
            return
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
end

-- One row per position of an iterator, built inside one protected call.
local function listIterator(app, action)
    local spec = listIterators[action]
    local columns = listColumns[action]
    local result = App.TableResult(columns)
    result.empty = spec[3]
    local ok, failure = app:CheckedCall("SpellGeometry", spec[1], function()
        for _, item in SpellGeometry[spec[2]]() do
            local row = App.AddRow(result)
            for index, field in ipairs(columns) do
                row[index] = App.Display(item[field])
            end
        end
    end)
    return ok and result or ("Iteration failed; discarded partial results: " .. App.FormatResult(failure))
end

-- A returned record as one row per named field.
local function fieldsResult(record, names)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        App.AddRow(result, name, record[name])
    end
    return result
end

function SpellGeometryApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    if listIterators[action] then
        state.lastResult = listIterator(app, action)
        return
    end
    local ok, result
    if action == "actionGeometry" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetActionGeometry", SpellGeometry.GetActionGeometry, state.actionId)
        if ok and result then
            result = fieldsResult(result, { "actionId", "castType", "effectRange", "width", "omenId", "alternateOmenId", "isTargetArea" })
        end
    elseif action == "omenGeometry" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOmenGeometry", SpellGeometry.GetOmenGeometry, state.omenId)
        if ok and result then
            result = fieldsResult(result, { "omenId", "castType", "path", "flags" })
        end
    elseif action == "options" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.GetOptions", SpellGeometry.GetOptions)
        if ok and result then
            result = fieldsResult(result, optionNames)
        end
    elseif action == "scriptedArea" then
        local player = Entities.GetPlayer()
        local x, y, z
        if player then x, y, z = player:GetPosition() end
        if not x then
            state.lastResult = "No player."
            return
        end
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetScriptedArea", SpellGeometry.SetScriptedArea, "explorer.soak", {
            Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = 5,
            Label = "Explorer soak", Mechanic = "soak", Validated = true,
        }, 2, 4)
    elseif action == "removeArea" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.RemoveScriptedArea", SpellGeometry.RemoveScriptedArea, "explorer.soak")
    elseif action == "clearAreas" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.ClearScriptedAreas", SpellGeometry.ClearScriptedAreas)
        state.lastResult = ok and "Cleared." or App.FormatResult(result)
        return
    elseif action == "toggleDrawing" then
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.SetDrawingEnabled", SpellGeometry.SetDrawingEnabled, state.drawingHidden)
        if ok then
            state.drawingHidden = not state.drawingHidden
            result = app:ReturnsResult("SpellGeometry", action, result)
            result.note = state.drawingHidden and "Hidden in API-Explorer's layer." or "No longer hidden."
        end
    elseif action == "resetOptions" then
        state.drawingHidden = false
        ok, result = app:CheckedCall("SpellGeometry", "SpellGeometry.ResetOptions", SpellGeometry.ResetOptions)
        state.lastResult = ok and "Layer removed." or App.FormatResult(result)
        return
    else
        return
    end
    if not ok then
        state.lastResult = App.FormatResult(result)
    elseif type(result) == "table" then
        state.lastResult = result
    else
        state.lastResult = app:ReturnsResult("SpellGeometry", action, result)
    end
end

function SpellGeometryApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.monitor = { action = "monitor", stateKey = "monitoring" }
group.inputs = {
    actionGeometry = { { key = "actionId", label = "actionId", type = "int", tooltip = "Action row ID" } },
    omenGeometry = { { key = "omenId", label = "omenId", type = "int", tooltip = "Omen row ID" } },
}

group.create = SpellGeometryApiExplorer.Create
group.apply = SpellGeometryApiExplorer.Apply
group.refresh = SpellGeometryApiExplorer.Refresh
group.execute = SpellGeometryApiExplorer.Execute
group.dispose = SpellGeometryApiExplorer.Dispose
end
