-- Routines: combat routines hosted by MinionCore. The demo
-- routine only counts its updates; it never uses actions.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local demoId = "api-explorer.demo"

local group = {
    id = "Routines", icon = Icons.Bolt or Icons.Play or Icons.Info,
    source = "FFXIVMinion.d.lua / Routines",
    summary = "Register combat routines for MinionCore; the user chooses one per job. Start and stop are in Modes.",
    members = {
        {
            id = "Routines.Register", name = "Register", kind = "function", action = "register", command = true,
            signature = "Routines.Register(definition: Api.Routines.Definition): boolean",
            summary = "Registers a combat routine for the MinionCore panel.",
            sideEffect = "Registers a demo routine for every job that only counts updates.",
            parameters = { row("definition", "Api.Routines.Definition", "id, name, icon and color, jobs, toggles and callbacks.") },
            returns = { row("registered", "boolean", "False when another addon owns the ID or the limit is reached.") },
            failure = "Raises for missing or invalid fields.",
            example = [[
Routines.Register({
    id = "my.routine", name = "My routine",
    OnUpdate = function()
        -- use actions here
    end,
})]],
        },
        {
            id = "Routines.Unregister", name = "Unregister", kind = "function", action = "unregister", command = true,
            signature = "Routines.Unregister(id: string): boolean", summary = "Removes a registered routine.",
            parameters = { row("id", "string", "The local ID used in Register.") },
            returns = { row("removed", "boolean", "False for an unknown ID or another addon's routine.") },
        },
        {
            id = "Routines.GetActive", name = "GetActive", kind = "function", liveKey = "routines.active",
            signature = "Routines.GetActive(): string?, string?", summary = "The routine for the current job and its addon.",
            returns = { row("id", "string?", "Routine ID; nil without one."), row("owner", "string?", "Addon name.") },
        },
        {
            id = "Routines.IsActive", name = "IsActive", kind = "function", liveKey = "routines.demoActive",
            signature = "Routines.IsActive(id: string): boolean", summary = "Whether a routine runs now. Shown: the demo routine and its update count.",
            parameters = { row("id", "string", "Routine ID.") },
            returns = { row("active", "boolean", "The routine runs.") },
        },
        {
            id = "Routines.Select", name = "Select", kind = "function", action = "select", command = true,
            signature = "Routines.Select(classJobId: integer, routineId?: string, pvp?: boolean): boolean",
            summary = "Chooses the routine of a job; the panel's picker shows it.",
            sideEffect = "Selects the routine entered here for the job entered here.",
            parameters = { row("classJobId", "integer", "ClassJob row ID."), row("routineId", "string?", "nil forgets the choice."),
                row("pvp", "boolean?", "The choice for PvP areas; default false.") },
            returns = { row("saved", "boolean", "False for an unknown routine or one that does not support the job and mode.") },
        },
        {
            id = "Routines.GetToggle", name = "GetToggle", kind = "function", liveKey = "routines.toggle",
            signature = "Routines.GetToggle(routineId: string, toggleId: string): boolean?", summary = "A routine toggle. Shown: the demo routine's AoE toggle.",
            parameters = { row("routineId", "string", "Routine ID."), row("toggleId", "string", "Toggle ID from the routine's definition.") },
            returns = { row("value", "boolean?", "Nil for an unknown routine or toggle.") },
        },
        {
            id = "Routines.SetToggle", name = "SetToggle", kind = "function", action = "flipToggle", command = true,
            signature = "Routines.SetToggle(routineId: string, toggleId: string, value: boolean): boolean",
            parameters = { row("routineId", "string", "Routine ID."), row("toggleId", "string", "Toggle ID."), row("value", "boolean", "New value.") },
            returns = { row("saved", "boolean", "False for an unknown routine or toggle.") },
            summary = "Sets a routine toggle; the panel shows the change.",
            sideEffect = "Flips the demo routine's AoE toggle.",
        },
        {
            id = "Routines.SetAvoidance", name = "SetAvoidance", kind = "function", action = "nextAvoidance", command = true,
            signature = "Routines.SetAvoidance(avoidance: \"on\"|\"finishCasts\"|\"off\"): boolean",
            summary = "How danger avoidance moves the player while your routine runs: on, casts under way end first, or off.",
            sideEffect = "Steps to the next setting: on, finishCasts, off. Needs the demo routine running.",
            parameters = { row("avoidance", "string", "on, finishCasts or off. Every start of a routine begins with on.") },
            returns = { row("set", "boolean", "False unless the calling addon's routine is the running one.") },
            failure = "Raises for another value.",
        },
        {
            id = "Routines.GetAvoidance", name = "GetAvoidance", kind = "function", liveKey = "routines.avoidance",
            signature = "Routines.GetAvoidance(): string, string, number?",
            summary = "The avoidance in force and what MinionCore's dodge does now.",
            returns = { row("avoidance", "string", "on, finishCasts or off."), row("state", "string", "idle, waiting, walking or holding."),
                row("castBudget", "number?", "The longest cast in seconds that still ends in time; nil while idle.") },
        },
        {
            id = "Routines.GetData", name = "GetData", kind = "function", liveKey = "routines.data",
            signature = "Routines.GetData(id: string): string?, string?",
            summary = "JSON of a data routine: user files and local data routines. Shown: the routine for your job.",
            parameters = { row("id", "string", "Routine ID.") },
            returns = { row("data", "string?", "The JSON, schema 1. MinionCore.md beside the SDK (Combat routines) lists every field and condition, such as enemiesInArea with an action area or a circle."),
                row("reason", "string?", "unknown, code or protected.") },
        },
        {
            id = "Routines.SetData", name = "SetData", kind = "function", command = true,
            example = [[
local data = Routines.GetData("user:My routine")
local saved, reason =
    Routines.SetData("user:My routine", data)]],
            signature = "Routines.SetData(id: string, data: string): boolean?, string?",
            summary = "Replaces the JSON of a user file; the engine reads it in the next update. Not available to community addons.",
            parameters = { row("id", "string", "A user: routine."), row("data", "string", "JSON, 1 byte to 256 KiB.") },
            returns = { row("saved", "boolean?", "True when written; invalid JSON keeps the file but marks the routine invalid."),
                row("reason", "string?", "unknown, readOnly, tooLarge, invalidName or writeFailed.") },
        },
        {
            id = "Routines.Delete", name = "Delete", kind = "function", command = true,
            example = "-- Ask the player first.\nlocal deleted, reason = Routines.Delete(\"user:My routine\")",
            signature = "Routines.Delete(id: string): boolean?, string?",
            summary = "Deletes a user file. Ask the player first; it cannot be undone. Not available to community addons.",
            parameters = { row("id", "string", "A user: routine.") },
            returns = { row("deleted", "boolean?", "True when removed."), row("reason", "string?", "unknown, readOnly or writeFailed.") },
        },
        {
            id = "Routines.Duplicate", name = "Duplicate", kind = "function", action = "duplicate", command = true,
            signature = "Routines.Duplicate(id: string, fileName?: string): string?, string?",
            parameters = { row("id", "string", "Routine ID."), row("fileName", "string?", "Wanted file name, made unique; default: the routine's name.") },
            summary = "Copies a routine into CombatRoutines. Only data routines can be copied.",
            sideEffect = "Copies the routine of your job.",
            returns = { row("copyId", "string?", "The new user: routine."), row("reason", "string?", "unknown, code, protected or writeFailed.") },
        },
        {
            id = "Routines.ReloadFiles", name = "ReloadFiles", kind = "function", action = "reload", command = true,
            signature = "Routines.ReloadFiles(): boolean", summary = "Reads the CombatRoutines folder again in the next update.",
            returns = { row("queued", "boolean", "Always true; the reload runs in the next update.") },
        },
        {
            id = "Routines.RegisterEngine", name = "RegisterEngine", kind = "function", command = true,
            signature = "Routines.RegisterEngine(engine: Api.Routines.Engine): boolean",
            parameters = { row("engine", "Api.Routines.Engine", "MinionCore's routine runner.") },
            returns = { row("registered", "boolean", "False for any addon other than MinionCore.") },
            summary = "Reserved for MinionCore: the runner of data routines and user files. Other addons get false.",
        },
        {
            id = "Routines.CallEngine", name = "CallEngine", kind = "function", liveKey = "routines.callEngine", action = "switchGoSound", command = true,
            example = [[
local reply, reason = Routines.CallEngine(
    "automatedReactions", { op = "get" })]],
            signature = "Routines.CallEngine(surface: string, request: table): table?, string?, boolean",
            summary = "Asks the combat engine one question of a public surface. Shown: the automated reactions' state; expand the reply below.",
            sideEffect = "Switches the fight guide's Go-now sound, with the tokens just read.",
            parameters = { row("surface", "string", "automatedReactions, plans, taskCatalog, routines, party, travel or fights (their operations: MinionCore.md beside the SDK)."),
                row("request", "table", "A plain table: op and its fields. automatedReactions: get, listRules, configure, reaction. "
                    .. "plans: list, get, steps, status, select, start, stop, setSetting, setSwitch, resume, test, open.") },
            returns = { row("reply", "table?", "A new table with the engine's answer; ok is false with a reason when the engine refused."),
                row("reason", "string?", "busy, unknown_surface, invalid_request, unavailable, engine_failed, stale_registration or invalid_reply."),
                row("invoked", "boolean", "The engine's callback ran.") },
            failure = "Never raises for a bad request; returns nil and a reason.",
        },
        {
            id = "Routines.List", name = "List", kind = "function", liveKey = "routines.list", action = "list",
            sideEffect = "Lists every registered routine.",
            signature = "Routines.List(): Api.Routines.Info[]", summary = "Registered routines with icon and color, owner, origin, editable, copyable and, for your files, the last change.",
            returns = { row("routines", "Api.Routines.Info[]", "Every registered routine.") },
        },
    },
}
ApiExplorerRegistry.Register(group)

local RoutinesApiExplorer = {}

-- Copied reply values become expandable rows during the bounded refresh,
-- never while drawing.
local function replyRows(value, prefix)
    local rows = {}
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do
        local item = value[key]
        local id = prefix .. "." .. tostring(key)
        rows[#rows + 1] = {
            id = id, name = tostring(key), kind = "reply field",
            signature = tostring(key) .. ": " .. type(item),
            returns = { row("value", type(item), "Copied reply value.") },
            displayValue = type(item) == "table" and (tostring(#item) .. " entries") or tostring(item),
            children = type(item) == "table" and replyRows(item, id) or nil,
        }
    end
    return rows
end

-- The reply rows change only with a new revision of the automated reactions;
-- the member list is rebuilt then and the view prepared again.
local function publishReply(app, state, reply)
    local revision = reply and tostring(reply.revision) or ""
    if revision == state.replyRevision then
        return
    end
    state.replyRevision = revision
    local children = reply and replyRows(reply, "Routines.CallEngine.reply") or nil
    if children then
        ApiExplorerRegistry.PrepareMembers(children)
    end
    for _, member in ipairs(group.members) do
        if member.id == "Routines.CallEngine" then
            -- The reply's rows; nothing to expand without a reply.
            member.children = children
            member.childCountText = children and (tostring(#children) .. " entries") or nil
        end
    end
    app.memberById = ApiExplorerRegistry.IndexMembers(group)
    app.view.dirty = true
end

function RoutinesApiExplorer.Create(app, state)
    state.updates = 0
    state.replyRevision = nil
    state.selectJobId = 0
    state.selectRoutineId = demoId
    state.selectPvp = false
    state.lastResult = ""
end

function RoutinesApiExplorer.Apply(app, state, pending)
    if pending.selectJobId ~= nil then state.selectJobId = math.max(0, math.min(255, pending.selectJobId)) end
    if pending.selectRoutineId ~= nil then state.selectRoutineId = pending.selectRoutineId end
    if pending.selectPvp ~= nil then state.selectPvp = pending.selectPvp == true end
end

function RoutinesApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Routines" then
        return
    end
    local activeOk, id, owner = app:CheckedCall("Routines", "Routines.GetActive", Routines.GetActive)
    app.live["routines.active"] = activeOk and (id and (id .. " from " .. tostring(owner)) or "nil") or "Unavailable"
    local demoOk, demoActive = app:CheckedCall("Routines", "Routines.IsActive", Routines.IsActive, demoId)
    app.live["routines.demoActive"] = demoOk and (App.FormatBoolean(demoActive) .. ", " .. state.updates .. " updates") or "Unavailable"
    local toggleOk, toggle = app:CheckedCall("Routines", "Routines.GetToggle", Routines.GetToggle, demoId, "aoe")
    app.live["routines.toggle"] = toggleOk and App.Display(toggle) or "Unavailable"
    local avoidanceOk, avoidance, dodge, castBudget = app:CheckedCall("Routines", "Routines.GetAvoidance", Routines.GetAvoidance)
    app.live["routines.avoidance"] = avoidanceOk
        and (avoidance .. ", " .. dodge .. ", cast budget " .. (castBudget and string.format("%.1f s", castBudget) or "nil")) or "Unavailable"
    if activeOk and id then
        local dataOk, data, reason = app:CheckedCall("Routines", "Routines.GetData", Routines.GetData, id)
        app.live["routines.data"] = dataOk and (data and (#data .. " bytes") or ("nil, " .. tostring(reason))) or "Unavailable"
    else
        app.live["routines.data"] = "n/a: no routine for this job"
    end
    local callOk, reply, reason, invoked = app:CheckedCall("Routines", "Routines.CallEngine", Routines.CallEngine,
        "automatedReactions", { op = "get" })
    if callOk and reply then
        app.live["routines.callEngine"] = "heal below " .. tostring(reply.selfHealBelow) .. "%, mitigate below " .. tostring(reply.mitigationBelow)
            .. "%, revision " .. tostring(reply.revision)
    else
        app.live["routines.callEngine"] = callOk and ("nil, " .. tostring(reason) .. ", invoked " .. tostring(invoked)) or "Unavailable"
    end
    publishReply(app, state, callOk and reply or nil)
    local listOk, list = app:CheckedCall("Routines", "Routines.List", Routines.List)
    if listOk then
        local names = {}
        for _, routine in ipairs(list) do
            names[#names + 1] = routine.name .. " (" .. routine.owner .. ")"
        end
        app.live["routines.list"] = #list == 0 and "None" or table.concat(names, ", ")
    else
        app.live["routines.list"] = "Unavailable"
    end
end

local listColumns = { "id", "name", "owner", "origin", "mode", "data", "valid", "icon", "color", "changed", "file", "error" }

local function listRoutines(app)
    local result = App.TableResult(listColumns)
    result.empty = "No routines."
    local ok, failure = app:CheckedCall("Routines", "Routines.List", function()
        for _, routine in ipairs(Routines.List()) do
            local changed = routine.modified > 0 and Core.GetLocalTime(routine.modified)
            local changedText = changed and string.format("%04d-%02d-%02d %02d:%02d", changed.year, changed.month, changed.day,
                changed.hour, changed.minute) or nil
            App.AddRow(result, routine.id, routine.name, routine.owner, routine.origin, routine.mode, routine.data, routine.valid,
                routine.icon, routine.color, changedText, routine.file, routine.error)
        end
    end)
    return ok and result or App.FormatResult(failure)
end

function RoutinesApiExplorer.Execute(app, state, action)
    local ok, first, second
    if action == "register" then
        ok, first = app:CheckedCall("Routines", "Routines.Register", Routines.Register, {
            id = demoId, name = "API-Explorer demo", description = "Counts its updates; uses no actions.", icon = "Flask", color = "teal",
            toggles = {
                { id = "aoe", label = "AoE", tooltip = "Demo toggle", default = true },
                { id = "burst", label = "Burst", tooltip = "Demo toggle" },
            },
            OnStart = function() state.updates = 0 end,
            OnUpdate = function() state.updates = state.updates + 1 end,
            OnSettings = function() GUI.TextWrapped("Routine settings are drawn by the routine's OnSettings.") end,
        })
    elseif action == "unregister" then
        ok, first = app:CheckedCall("Routines", "Routines.Unregister", Routines.Unregister, demoId)
    elseif action == "select" then
        local job = state.selectJobId
        if job == 0 then
            local player = Entities.GetPlayer()
            job = player and player.ClassJobId
        end
        if not job then
            state.lastResult = "No character."
            return
        end
        local routineId = state.selectRoutineId ~= "" and state.selectRoutineId or nil
        ok, first = app:CheckedCall("Routines", "Routines.Select", Routines.Select, job, routineId, state.selectPvp)
    elseif action == "duplicate" then
        local id = Routines.GetActive()
        if not id then
            state.lastResult = "No routine for this job."
            return
        end
        ok, first, second = app:CheckedCall("Routines", "Routines.Duplicate", Routines.Duplicate, id)
    elseif action == "reload" then
        ok, first = app:CheckedCall("Routines", "Routines.ReloadFiles", Routines.ReloadFiles)
    elseif action == "switchGoSound" then
        local readOk, current, reason = app:CheckedCall("Routines", "Routines.CallEngine", Routines.CallEngine, "automatedReactions", { op = "get" })
        if not readOk or not current then
            state.lastResult = App.FormatResult(reason or current)
            return
        end
        local reply, invoked
        ok, reply, reason, invoked = app:CheckedCall("Routines", "Routines.CallEngine", Routines.CallEngine, "automatedReactions", {
            op = "configure", expectedRegistration = current.registration, expectedRevision = current.revision,
            set = { goSound = not current.goSound },
        })
        if not ok then
            state.lastResult = App.FormatResult(reply)
            return
        end
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "reply.ok", reply and reply.ok)
        App.AddRow(result, "reply.reason", reply and reply.reason)
        App.AddRow(result, "reply.revision", reply and reply.revision)
        App.AddRow(result, "reason", reason)
        App.AddRow(result, "invoked", invoked)
        state.lastResult = result
        return
    elseif action == "nextAvoidance" then
        local following = { on = "finishCasts", finishCasts = "off", off = "on" }
        ok, first = app:CheckedCall("Routines", "Routines.SetAvoidance", Routines.SetAvoidance, following[Routines.GetAvoidance()])
    elseif action == "flipToggle" then
        local current = Routines.GetToggle(demoId, "aoe")
        if current == nil then
            state.lastResult = "Register the demo routine first."
            return
        end
        ok, first = app:CheckedCall("Routines", "Routines.SetToggle", Routines.SetToggle, demoId, "aoe", not current)
    elseif action == "list" then
        state.lastResult = listRoutines(app)
        return
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Routines", action, first, second) or App.FormatResult(first)
end

group.inputs = {
    select = {
        { key = "selectJobId", label = "classJobId", type = "int", tooltip = "ClassJob row ID; 0 is your current job" },
        { key = "selectRoutineId", label = "routineId", type = "text", hint = "nil", tooltip = "Empty passes nil and forgets the choice" },
        { key = "selectPvp", label = "pvp", type = "bool" },
    },
}

group.create = RoutinesApiExplorer.Create
group.apply = RoutinesApiExplorer.Apply
group.refresh = RoutinesApiExplorer.Refresh
group.execute = RoutinesApiExplorer.Execute
end
