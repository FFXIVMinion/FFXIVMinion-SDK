-- Waymarks and Markers: the eight field markers, the game's saved waymark
-- presets and the sign markers. Waymark commands call the game's own marker
-- functions, so they work only where the game allows markers.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local markerNames = { "A", "B", "C", "D", "1", "2", "3", "4" }

local commandReturns = {
    row("submitted", "boolean", "The game accepted the command."),
    row("status", "string", "Submitted, Rejected or Unavailable."),
    row("result", "integer?", "0 done, 1 bad index, 2 changed less than 500 ms ago, 3 limit reached, 4 not allowed here, 5 busy, 6 presets not allowed here."),
}

local group = {
    id = "Waymarks", icon = Icons.MapMarker or Icons.Flag or Icons.Info,
    source = "FFXIVMinion.d.lua / Waymarks",
    summary = "Read, place and clear the eight field markers A, B, C, D, 1, 2, 3 and 4, and the game's saved presets.",
    members = {
        {
            id = "Waymarks.Get", name = "Get", kind = "function", liveKey = "waymarks.all",
            action = "list", sideEffect = "Lists all 8 markers.",
            signature = "Waymarks.Get(marker: integer): boolean?, number?, number?, number?",
            summary = "Placed state and position of marker 1 to 8. Live: every marker.",
            parameters = { row("marker", "integer", "1 to 8 for A, B, C, D, 1, 2, 3, 4.") },
            returns = { row("active", "boolean?", "Nil while no character is loaded."), row("x, y, z", "number?", "Nil when not placed.") },
        },
        {
            id = "Waymarks.Place", name = "Place", kind = "function", action = "place", command = true,
            signature = "Waymarks.Place(marker: integer, x: number, y: number, z: number): boolean, string, integer?",
            summary = "Places a waymark at a position.",
            sideEffect = "Places the chosen marker at your position.",
            parameters = { row("marker", "integer", "1 to 8 for A, B, C, D, 1, 2, 3, 4."), row("x", "number", "World X."), row("y", "number", "World Y."), row("z", "number", "World Z.") },
            returns = commandReturns,
        },
        {
            id = "Waymarks.Clear", name = "Clear", kind = "function", action = "clear", command = true,
            signature = "Waymarks.Clear(marker: integer): boolean, string, integer?",
            summary = "Removes one waymark.",
            parameters = { row("marker", "integer", "1 to 8 for A, B, C, D, 1, 2, 3, 4.") },
            returns = commandReturns,
        },
        {
            id = "Waymarks.ClearAll", name = "ClearAll", kind = "function", action = "clearAll", command = true,
            signature = "Waymarks.ClearAll(): boolean, string, integer?",
            summary = "Removes every waymark with one game command.",
            returns = commandReturns,
        },
        {
            id = "Waymarks.PlacePreset", name = "PlacePreset", kind = "function", action = "placePreset", command = true,
            signature = "Waymarks.PlacePreset(markers: table<integer, Api.Waymarks.Position|false>): boolean, string, integer?",
            summary = "Places several waymarks with one game command (duties only).",
            sideEffect = "Places A, B, C and D 5 yalms around you.",
            parameters = { row("markers", "table", "Keyed 1 to 8 with { x, y, z }; missing numbers are removed.") },
            returns = commandReturns,
        },
        {
            id = "Waymarks.GetSavedPresets", name = "GetSavedPresets", kind = "function", liveKey = "waymarks.saved",
            action = "listSaved", sideEffect = "Lists every saved preset.",
            signature = "Waymarks.GetSavedPresets(): Api.Waymarks.SavedPreset[]?",
            summary = "Presets saved in the game's Waymark window. Live: slot, duty and marker count.",
            returns = { row("presets", "Api.Waymarks.SavedPreset[]?", "{ slot, contentFinderConditionId, markers }.") },
        },
        {
            id = "Waymarks.PlaceSavedPreset", name = "PlaceSavedPreset", kind = "function", action = "placeSaved", command = true,
            signature = "Waymarks.PlaceSavedPreset(slot: integer): boolean, string, integer?",
            summary = "Places a saved preset; only in the duty it was saved for.",
            parameters = { row("slot", "integer", "1 to 30.") },
            returns = commandReturns,
        },
        {
            id = "Waymarks.Count", name = "Count", kind = "integer constant", staticData = true,
            signature = "Waymarks.Count: integer", summary = "8.",
        },
        {
            id = "Waymarks.Names", name = "Names", kind = "read-only table", staticData = true,
            signature = "Waymarks.Names: string[]", summary = "A, B, C, D, 1, 2, 3, 4.",
        },
        {
            id = "Waymarks.SavedPresetCount", name = "SavedPresetCount", kind = "integer constant", staticData = true,
            signature = "Waymarks.SavedPresetCount: integer", summary = "30 saved preset slots.",
        },
    },
}
ApiExplorerRegistry.Register(group)

local signResult = {
    row("submitted", "boolean", "Sent to the server."),
    row("status", "string", "Submitted, Rejected, Unavailable or NativeFault."),
    row("result", "integer?", "0 done, 2 changed less than 500 ms ago, 3 limit reached, 4 not allowed now, 5 busy."),
}
local markersGroup = {
    id = "Markers", icon = Icons.Crosshairs or Icons.Flag or Icons.Info,
    source = "FFXIVMinion.d.lua / Markers",
    summary = "Sign markers (Attack, Bind, Ignore and the shapes) on enemies and players.",
    members = {
        {
            id = "Markers.Get", name = "Get", kind = "function", liveKey = "markers.all",
            action = "list", sideEffect = "Lists all 17 sign slots.",
            signature = "Markers.Get(slot: integer): integer?",
            summary = "Object ID with the sign in slot 1 to 17. Live: every used sign.",
            parameters = { row("slot", "integer", "1 to 17 in Markers.Names order.") },
            returns = { row("objectId", "integer?", "Nil when unused.") },
        },
        {
            id = "Markers.FindSlot", name = "FindSlot", kind = "function", liveKey = "markers.target",
            signature = "Markers.FindSlot(objectId: integer): integer?",
            summary = "Sign slot on an object. Live: your current target.",
            parameters = { row("objectId", "integer", "Game object ID.") },
            returns = { row("slot", "integer?", "Nil when it has none.") },
        },
        {
            id = "Markers.Set", name = "Set", kind = "function", command = true, action = "set", sideEffect = "Your party sees the sign.",
            signature = "Markers.Set(slot: integer, target: Api.Entity|integer): boolean, string, integer?",
            summary = "Put a sign on an object. This page marks your target.",
            parameters = { row("slot", "integer", "1 to 17 in Markers.Names order."), row("target", "Api.Entity|integer", "Entity handle or object ID.") },
            returns = signResult,
        },
        {
            id = "Markers.Clear", name = "Clear", kind = "function", command = true, action = "clear", sideEffect = "Removes the sign for your party.",
            signature = "Markers.Clear(slot: integer): boolean, string, integer?", summary = "Take a sign away.",
            parameters = { row("slot", "integer", "1 to 17 in Markers.Names order.") }, returns = signResult,
        },
        {
            id = "Markers.Count", name = "Count", kind = "integer constant", staticData = true,
            signature = "Markers.Count: integer", summary = "17.",
        },
        {
            id = "Markers.Names", name = "Names", kind = "read-only table", staticData = true,
            signature = "Markers.Names: string[]", summary = "Attack1-5, Bind1-3, Ignore1-2, Square, Circle, Cross, Triangle, Attack6-8.",
        },
    },
}
ApiExplorerRegistry.Register(markersGroup)

local WaymarksApiExplorer = {}

local markerNumbers = { 1, 2, 3, 4, 5, 6, 7, 8 }

function WaymarksApiExplorer.Create(app, state)
    state.marker = 1
    state.savedSlot = 1
    state.lastResult = ""
end

function WaymarksApiExplorer.Apply(app, state, pending)
    if pending.marker ~= nil then state.marker = math.max(1, math.min(#markerNames, pending.marker)) end
    if pending.savedSlot ~= nil then state.savedSlot = math.max(1, math.min(Waymarks.SavedPresetCount, pending.savedSlot)) end
end

function WaymarksApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Waymarks" then return end
    local parts = {}
    for number = 1, #markerNames do
        local ok, active, x, y, z = app:CheckedCall("Waymarks", "Waymarks.Get", Waymarks.Get, number)
        if not ok then
            app.live["waymarks.all"] = "Unavailable"
            parts = nil
            break
        end
        if active == nil then
            app.live["waymarks.all"] = "n/a: no character loaded"
            parts = nil
            break
        end
        if active then
            parts[#parts + 1] = string.format("%s (%.1f, %.1f, %.1f)", markerNames[number], x, y, z)
        end
    end
    if parts then
        app.live["waymarks.all"] = #parts == 0 and "None placed" or table.concat(parts, ", ")
    end

    local savedOk, presets = app:CheckedCall("Waymarks", "Waymarks.GetSavedPresets", Waymarks.GetSavedPresets)
    if not savedOk then
        app.live["waymarks.saved"] = "Unavailable"
    elseif not presets then
        app.live["waymarks.saved"] = "nil"
    else
        local lines = {}
        for _, preset in ipairs(presets) do
            local count = 0
            for _ in pairs(preset.markers) do count = count + 1 end
            lines[#lines + 1] = string.format("%d: duty %d, %d markers", preset.slot, preset.contentFinderConditionId, count)
        end
        app.live["waymarks.saved"] = #lines == 0 and "None saved" or table.concat(lines, "; ")
    end
end

-- The rows of a list built inside one protected call.
local function listResult(app, groupId, memberId, columns, empty, fill)
    local result = App.TableResult(columns)
    result.empty = empty
    local ok, failure = app:CheckedCall(groupId, memberId, fill, result)
    return ok and result or App.FormatResult(failure)
end

local function listMarkers(result)
    for number = 1, #markerNames do
        App.AddRow(result, number, markerNames[number], Waymarks.Get(number))
    end
end

-- The names of the saved markers, such as "A, B, 1".
local function savedMarkerNames(markers)
    local names = {}
    for number = 1, #markerNames do
        if markers[number] then
            names[#names + 1] = markerNames[number]
        end
    end
    return table.concat(names, ", ")
end

local function listSavedPresets(result)
    for _, preset in ipairs(Waymarks.GetSavedPresets() or {}) do
        local duty = preset.contentFinderConditionId
        local row = duty and duty > 0 and GameData.GetCachedRow("ContentFinderCondition", duty)
        local dutyText = row and row.Name and row.Name ~= "" and (tostring(duty) .. " (" .. tostring(row.Name) .. ")") or duty
        App.AddRow(result, preset.slot, dutyText, savedMarkerNames(preset.markers))
    end
end

function WaymarksApiExplorer.Execute(app, state, action)
    if action == "list" then
        state.lastResult = listResult(app, "Waymarks", "Waymarks.Get", { "marker", "name", "active", "x", "y", "z" },
            "No markers.", listMarkers)
        return
    end
    if action == "listSaved" then
        state.lastResult = listResult(app, "Waymarks", "Waymarks.GetSavedPresets", { "slot", "contentFinderConditionId", "markers" },
            "No saved presets.", listSavedPresets)
        return
    end
    local ok, submitted, status, gameResult
    if action == "clear" then
        ok, submitted, status, gameResult = app:CheckedCall("Waymarks", "Waymarks.Clear", Waymarks.Clear, state.marker)
    elseif action == "clearAll" then
        ok, submitted, status, gameResult = app:CheckedCall("Waymarks", "Waymarks.ClearAll", Waymarks.ClearAll)
    elseif action == "placeSaved" then
        ok, submitted, status, gameResult = app:CheckedCall("Waymarks", "Waymarks.PlaceSavedPreset", Waymarks.PlaceSavedPreset, state.savedSlot)
    elseif action == "place" or action == "placePreset" then
        local player = Entities.GetPlayer()
        local x, y, z
        if player then
            x, y, z = player:GetPosition()
        end
        if not x then
            state.lastResult = "No player position."
            return
        end
        if action == "place" then
            ok, submitted, status, gameResult = app:CheckedCall("Waymarks", "Waymarks.Place", Waymarks.Place, state.marker, x, y, z)
        else
            local square = {
                { x = x, y = y, z = z - 5 },
                { x = x + 5, y = y, z = z },
                { x = x, y = y, z = z + 5 },
                { x = x - 5, y = y, z = z },
            }
            ok, submitted, status, gameResult = app:CheckedCall("Waymarks", "Waymarks.PlacePreset", Waymarks.PlacePreset, square)
        end
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Waymarks", action, submitted, status, gameResult) or App.FormatResult(submitted)
end

local markerInput = { key = "marker", label = "marker", type = "choice", options = markerNames, values = markerNumbers }
group.inputs = {
    place = { markerInput },
    clear = { markerInput },
    placeSaved = { { key = "savedSlot", label = "slot", type = "int", tooltip = "1 to 30" } },
}

group.create = WaymarksApiExplorer.Create
group.apply = WaymarksApiExplorer.Apply
group.refresh = WaymarksApiExplorer.Refresh
group.execute = WaymarksApiExplorer.Execute

local MarkersApiExplorer = {}

function MarkersApiExplorer.Create(app, state)
    state.slot = 1
    state.lastResult = ""
end

function MarkersApiExplorer.Apply(app, state, pending)
    if pending.slot ~= nil then
        state.slot = math.max(1, math.min(Markers.Count, pending.slot))
    end
end

-- "1073741824 (Ifrit)", or the bare ID when no entity has it now.
local function objectText(objectId)
    local entity = objectId and Entities.Get(objectId)
    return entity and (tostring(objectId) .. " (" .. tostring(entity.Name) .. ")") or objectId
end

function MarkersApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Markers" then return end
    local parts = {}
    for slot = 1, Markers.Count do
        local ok, objectId = app:CheckedCall("Markers", "Markers.Get", Markers.Get, slot)
        if not ok then
            app.live["markers.all"] = "Unavailable"
            parts = nil
            break
        end
        if objectId then
            parts[#parts + 1] = Markers.Names[slot] .. " " .. tostring(objectId)
        end
    end
    if parts then
        app.live["markers.all"] = #parts == 0 and "None used" or table.concat(parts, ", ")
    end
    local target = Target.Get()
    local objectId = target and target.ObjectId
    if not objectId then
        app.live["markers.target"] = "n/a: no target"
        return
    end
    local ok, slot = app:CheckedCall("Markers", "Markers.FindSlot", Markers.FindSlot, objectId)
    app.live["markers.target"] = ok and (slot and (tostring(slot) .. " (" .. Markers.Names[slot] .. ")") or "nil") or "Unavailable"
end

function MarkersApiExplorer.Execute(app, state, action)
    if action == "set" or action == "clear" then
        local target = action == "set" and Target.Get()
        if action == "set" and not target then
            state.lastResult = "Select a target first."
            return
        end
        local name = action == "set" and "Set" or "Clear"
        local ok, submitted, status, code = app:CheckedCall("Markers", "Markers." .. name, Markers[name], state.slot, target or nil)
        state.lastResult = ok and app:ReturnsResult("Markers", action, submitted, status, code) or App.FormatResult(submitted)
        return
    end
    if action ~= "list" then
        return
    end
    state.lastResult = listResult(app, "Markers", "Markers.Get", { "slot", "name", "objectId" }, "No signs.", function(result)
        for slot = 1, Markers.Count do
            App.AddRow(result, slot, Markers.Names[slot], objectText(Markers.Get(slot)))
        end
    end)
end

local slotInput = { { key = "slot", label = "slot", type = "int", tooltip = "1 to 17 in Markers.Names order" } }
markersGroup.inputs = { set = slotInput, clear = slotInput }

markersGroup.create = MarkersApiExplorer.Create
markersGroup.apply = MarkersApiExplorer.Apply
markersGroup.refresh = MarkersApiExplorer.Refresh
markersGroup.execute = MarkersApiExplorer.Execute
end
