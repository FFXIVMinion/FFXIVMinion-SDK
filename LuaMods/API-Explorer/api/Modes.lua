-- Modes: bot modes hosted by MinionCore. The demo mode only counts its updates;
-- it never moves or uses actions. Hints are accepted only while it runs,
-- because only the running mode's owner may write them. It exists only after a
-- click on Register and is removed when the page is left or the addon unloads.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local demoLocalId = "explorer-demo"
local demoId = "API-Explorer:" .. demoLocalId

local group = {
    id = "Modes", icon = Icons.Robot or Icons.Play or Icons.Info,
    source = "FFXIVMinion.d.lua / Modes",
    summary = "Register bot modes for MinionCore; the user picks one, then starts and stops MinionCore.",
    members = {
        {
            id = "Modes.Register", name = "Register", kind = "function", action = "register", command = true,
            signature = "Modes.Register(definition: Api.Modes.Definition): boolean",
            summary = "Registers a mode for the MinionCore panel, with its settings and optional section (its own GUI).",
            sideEffect = "Registers a demo mode that only counts updates; it shows on the mode card. Selected, its section shows under the mode card and in the bar, its button beside the card, and two tools above the section: one runs OnClick, the other is lit while the Explorer window shows (a click hides it). It is removed again when you leave this page or the addon unloads.",
            parameters = { row("definition", "Api.Modes.Definition", "id, name, description, the look (icon; iconId, a game icon instead of it; image, a PNG of the addon instead of both; color and background, an IconColors name or 0xAARRGGBB; group, the picker heading shared with every mode, choice and plan of the same text), allowsCombat, runsInLobby, callbacks (OnUpdate, OnStart?, OnStop?, OnPause?, OnResume?, OnChoicePicked?(choiceId): only a player's click on a choice tile), settings and section = { title?, icon?, bar?, OnDraw(view), button? = { icon, tooltip?, OnClick() }, tools? = up to 4 { icon, tooltip?, panel? (a sidebar panel of this addon) or OnClick?() } }.") },
            returns = { row("registered", "boolean", "False when the limit (8 per addon, 32 total) is reached.") },
            failure = "Raises for missing or invalid fields.",
            example = [[
Modes.Register({
    id = "mymode", name = "My mode",
    OnUpdate = function()
        -- one step of the mode
    end,
})]],
        },
        {
            id = "Modes.Unregister", name = "Unregister", kind = "function", action = "unregister", command = true,
            signature = "Modes.Unregister(id: string): boolean", summary = "Removes a registered mode.",
            parameters = { row("id", "string", "The local ID used in Register.") },
            returns = { row("removed", "boolean", "False for an unknown ID.") },
        },
        {
            id = "Modes.GetActive", name = "GetActive", kind = "function", liveKey = "modes.active",
            signature = "Modes.GetActive(): string, string?", summary = "The mode Start would run and its addon (nil for the built-in mode).",
            returns = { row("id", "string", "Qualified mode ID."), row("owner", "string?", "Addon name; nil for the built-in mode.") },
        },
        {
            id = "Modes.Select", name = "Select", kind = "function", action = "select", command = true,
            signature = "Modes.Select(id?: string, choice?: string): boolean", summary = "Makes a mode active, with one of its choices; nil returns to the default.",
            parameters = { row("id", "string?", "A qualified ID from Modes.List; nil or \"\" returns to the default."),
                row("choice", "string?", "One of the mode's listed choices (Modes.List choices), such as a MinionCore plan; a running mode starts again with it.") },
            returns = { row("saved", "boolean", "False for an unknown mode or a choice it does not list.") },
            sideEffect = "Selects the mode and choice entered here.",
        },
        {
            id = "Modes.SetChoices", name = "SetChoices", kind = "function", action = "setChoices", command = true,
            signature = "Modes.SetChoices(id: string, choices: Api.Modes.Choice[]): boolean",
            summary = "Lists your mode's entries in the mode picker instead of its own tile, such as MinionCore's plans. The card shows the chosen one.",
            parameters = { row("id", "string", "The local ID used in Register."),
                row("choices", "Api.Modes.Choice[]", "Up to 64 entries { id, name, description?, badge?, icon?, iconId?, image?, color?, background?, group? }. badge: small corner glyph such as Icons.Lock. The look fields (icon to group) are those of Register; one left out comes from the mode, and an own icon, iconId or image replaces its picture.") },
            returns = { row("set", "boolean", "False when the caller does not own the mode.") },
            failure = "Raises for invalid entries; the old list stays.",
            sideEffect = "Lists four choices for the demo mode under their own heading: a plain one, a glyph color with a lock badge, a background and a game icon; a pick in the mode picker shows here through OnChoicePicked.",
        },
        {
            id = "Modes.GetChoice", name = "GetChoice", kind = "function", liveKey = "modes.choice",
            signature = "Modes.GetChoice(id?: string): string?",
            summary = "The chosen entry of a mode with choices. Shown: the active mode's.",
            parameters = { row("id", "string?", "Qualified mode ID; nil: the active mode.") },
            returns = { row("choice", "string?", "The saved choice while listed, else the first listed one; nil for modes without choices.") },
        },
        {
            id = "Modes.IsRunning", name = "IsRunning", kind = "function", liveKey = "modes.running",
            signature = "Modes.IsRunning(): boolean", summary = "True while the user has MinionCore running, also while it is paused. Shown with the demo mode's update and pause counts.",
            returns = { row("running", "boolean", "MinionCore runs.") },
        },
        {
            id = "Modes.IsPaused", name = "IsPaused", kind = "function", liveKey = "modes.paused",
            signature = "Modes.IsPaused(): boolean", summary = "True while the running bot is paused: a right-click on the panel's running Start/Stop square, or an agent.",
            returns = { row("paused", "boolean", "Paused; false while MinionCore is stopped.") },
        },
        {
            id = "Modes.SetPaused", name = "SetPaused", kind = "function", action = "pause", command = true,
            signature = "Modes.SetPaused(paused: boolean): boolean", summary = "Pauses or continues the running bot, as the panel's pause does; no effect while it is stopped. Run: toggles it.",
            parameters = { row("paused", "boolean", "True pauses, false continues.") },
            returns = { row("paused", "boolean", "Paused now.") },
        },
        {
            id = "Modes.Start", name = "Start", kind = "function", action = "start", command = true,
            signature = "Modes.Start(): boolean", summary = "Starts MinionCore, as the Start button does.",
            returns = { row("started", "boolean", "False when nothing can start: no routine for this job in the built-in mode, or no character.") },
        },
        {
            id = "Modes.Stop", name = "Stop", kind = "function", action = "stop", command = true,
            signature = "Modes.Stop(): boolean", summary = "Stops MinionCore.",
            returns = { row("stopped", "boolean", "Always true.") },
        },
        {
            id = "Modes.IsCombatAllowed", name = "IsCombatAllowed", kind = "function", liveKey = "modes.combatAllowed",
            signature = "Modes.IsCombatAllowed(): boolean", summary = "MinionCore runs, its mode allows combat and does not hold it.",
            returns = { row("allowed", "boolean", "Combat routines may act.") },
        },
        {
            id = "Modes.HoldCombat", name = "HoldCombat", kind = "function", action = "hold", command = true,
            signature = "Modes.HoldCombat(held: boolean): boolean",
            parameters = { row("held", "boolean", "True holds combat, false releases it.") },
            returns = { row("accepted", "boolean", "False when the caller does not own the running mode.") },
            summary = "Holds or releases combat. Accepted only while your mode runs.",
            sideEffect = "Flips the hold; needs the demo mode running.",
        },
        {
            id = "Modes.IsSectionShown", name = "IsSectionShown", kind = "function", liveKey = "modes.sectionShown",
            signature = "Modes.IsSectionShown(modeId: string): boolean",
            summary = "True while the mode is chosen and its section shows: open in the panel, in its own window, or in the bar's drawer. Shown: the active mode.",
            parameters = { row("modeId", "string", "Qualified mode ID from Modes.List.") },
            returns = { row("shown", "boolean", "False for other modes and modes without a section.") },
        },
        {
            id = "Modes.IsCombatHeld", name = "IsCombatHeld", kind = "function", liveKey = "modes.held",
            signature = "Modes.IsCombatHeld(): boolean", summary = "True while the running mode holds combat.",
            returns = { row("held", "boolean", "The running mode holds combat.") },
        },
        {
            id = "Modes.SetTargetHint", name = "SetTargetHint", kind = "function", action = "avoidTarget", command = true,
            signature = "Modes.SetTargetHint(target: Api.Entity|integer, hint?: \"avoid\"|\"prefer\"): boolean",
            parameters = { row("target", "Api.Entity|integer", "Entity or game object ID."),
                row("hint", "string?", "\"avoid\" or \"prefer\"; nil removes the mark.") },
            returns = { row("accepted", "boolean", "False for another addon, or when 32 targets are marked.") },
            summary = "Marks a target \"avoid\" or \"prefer\"; nil clears the mark. Accepted only while your mode runs.",
            sideEffect = "Marks your target with the hint chosen here; needs the demo mode running.",
        },
        {
            id = "Modes.GetTargetHint", name = "GetTargetHint", kind = "function", liveKey = "modes.targetHint",
            signature = "Modes.GetTargetHint(target: Api.Entity|integer): string?", summary = "The mark of a target. Shown: your current target.",
            parameters = { row("target", "Api.Entity|integer", "Entity or game object ID.") },
            returns = { row("hint", "string?", "\"avoid\", \"prefer\" or nil.") },
        },
        {
            id = "Modes.GetSettings", name = "GetSettings", kind = "function", liveKey = "modes.settings", children = {},
            signature = "Modes.GetSettings(modeId: string): Api.Modes.SettingsSnapshot?, string?, string?",
            summary = "Copied public settings for the active mode, with its current state token. Expand the snapshot below. MinionCore's modes share their reaction settings, such as reactionHealBelow.",
            parameters = { row("modeId", "string", "Qualified mode ID from Modes.List.") },
            returns = { row("snapshot", "Api.Modes.SettingsSnapshot?", "Identity, definitions, values and settingsRevision."),
                row("reason", "string?", "Unavailable owner, no settings or a failed getter."), row("detail", "string?", "Local callback error only; protected errors are redacted.") },
        },
        {
            id = "Modes.SetSetting", name = "SetSetting", kind = "function", action = "toggleDemoSetting", command = true,
            signature = "Modes.SetSetting(modeId: string, key: string, value: boolean|number, expectedSettingsRevision: string): boolean, string, Api.Modes.SettingsSnapshot?, boolean, string?",
            summary = "Validates the current token and one published value, calls its private setter and reads back the actual state.",
            parameters = { row("modeId", "string", "Qualified mode ID."), row("key", "string", "Published setting ID."),
                row("value", "boolean|number", "Exact type and finite bounds/step."), row("expectedSettingsRevision", "string", "Fresh GetSettings state token, not a history counter.") },
            returns = { row("applied", "boolean", "Setter accepted and readback matched."), row("reason", "string", "Applied or refusal/failure reason."),
                row("observed", "Api.Modes.SettingsSnapshot?", "Actual state when readable."), row("actualSetterInvoked", "boolean", "The setter ran, even if it then failed."), row("detail", "string?", "Local callback error only.") },
            sideEffect = "Explicitly toggles only the registered Explorer demo's enabled setting. Failure after invocation may have side effects; no rollback or replay.",
        },
        {
            id = "Modes.List", name = "List", kind = "function", liveKey = "modes.list", action = "list",
            sideEffect = "Lists every mode with its choices.",
            signature = "Modes.List(): Api.Modes.Info[]", summary = "Registered modes and the built-in one, metadata only.",
            returns = { row("modes", "Api.Modes.Info[]", "Including the built-in mode; a mode with choices also lists them and its choice.") },
        },
    },
}
ApiExplorerRegistry.Register(group)

local ModesApiExplorer = {}

local hintValues = { "avoid", "prefer", "" }
local hintLabels = { "avoid", "prefer", "nil (clear)" }

function ModesApiExplorer.Create(app, state)
    state.updates = 0
    state.demoEnabled = true
    state.demoRegistered = false
    state.modeIds = { demoId }
    state.modeLabels = { "Explorer demo" }
    state.selectId = demoId
    state.selectChoice = ""
    state.hint = "avoid"
    state.settingsRevision = nil
    state.lastResult = ""
end

function ModesApiExplorer.Apply(app, state, pending)
    if pending.selectId ~= nil then state.selectId = pending.selectId end
    if pending.selectChoice ~= nil then state.selectChoice = pending.selectChoice end
    if pending.hint ~= nil then state.hint = pending.hint end
end

-- Prepared copied values become expandable member rows during the bounded
-- refresh, never while drawing. Settings snapshots have a small fixed shape.
local function snapshotRows(value, prefix)
    local rows = {}
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do
        local item = value[key]
        local id = prefix .. "." .. tostring(key)
        rows[#rows + 1] = {
            id = id, name = tostring(key), kind = "snapshot field",
            signature = tostring(key) .. ": " .. type(item),
            returns = { row("value", type(item), "Copied public snapshot value.") },
            displayValue = type(item) == "table" and (tostring(#item) .. " entries") or tostring(item),
            children = type(item) == "table" and snapshotRows(item, id) or nil,
        }
    end
    return rows
end

-- The snapshot rows change only with a new mode or settings revision; the
-- member list is rebuilt then and the view prepared again.
local function publishSnapshot(app, state, modeId, snapshot)
    local revision = snapshot and (tostring(modeId) .. "/" .. tostring(snapshot.settingsRevision)) or ""
    if revision == state.settingsRevision then
        return
    end
    state.settingsRevision = revision
    local children = snapshot and snapshotRows(snapshot, "Modes.GetSettings.snapshot") or {}
    ApiExplorerRegistry.PrepareMembers(children)
    for _, member in ipairs(group.members) do
        if member.id == "Modes.GetSettings" then
            member.children = children
            member.childCountText = tostring(#children) .. " entries"
        end
    end
    app.memberById = ApiExplorerRegistry.IndexMembers(group)
    app.view.dirty = true
end

function ModesApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Modes" then return end
    local ok, running = app:CheckedCall("Modes", "Modes.IsRunning", Modes.IsRunning)
    app.live["modes.running"] = ok and (App.FormatBoolean(running) .. ", demo " .. state.updates .. " updates, "
        .. (state.pauses or 0) .. " pauses, " .. (state.resumes or 0) .. " resumes") or "Unavailable"
    local activeOk, id, owner = app:CheckedCall("Modes", "Modes.GetActive", Modes.GetActive)
    app.live["modes.active"] = activeOk and (tostring(id) .. (owner and (" from " .. owner) or " (built-in)")) or "Unavailable"
    local settingsOk, snapshot, reason = app:CheckedCall("Modes", "Modes.GetSettings", Modes.GetSettings, activeOk and id or "combat")
    app.live["modes.settings"] = settingsOk and (snapshot and snapshot.settingsRevision or tostring(reason)) or "Unavailable"
    publishSnapshot(app, state, activeOk and id, settingsOk and snapshot or nil)
    local allowedOk, allowed = app:CheckedCall("Modes", "Modes.IsCombatAllowed", Modes.IsCombatAllowed)
    app.live["modes.combatAllowed"] = allowedOk and App.FormatBoolean(allowed) or "Unavailable"
    local pausedOk, paused = app:CheckedCall("Modes", "Modes.IsPaused", Modes.IsPaused)
    app.live["modes.paused"] = pausedOk and App.FormatBoolean(paused) or "Unavailable"
    local heldOk, held = app:CheckedCall("Modes", "Modes.IsCombatHeld", Modes.IsCombatHeld)
    app.live["modes.held"] = heldOk and App.FormatBoolean(held) or "Unavailable"
    local choiceOk, choice = app:CheckedCall("Modes", "Modes.GetChoice", Modes.GetChoice)
    app.live["modes.choice"] = choiceOk and tostring(choice) or "Unavailable"
    local shownOk, shown = app:CheckedCall("Modes", "Modes.IsSectionShown", Modes.IsSectionShown, activeOk and id or "combat")
    app.live["modes.sectionShown"] = shownOk and App.FormatBoolean(shown) or "Unavailable"
    local target = Target.Get()
    if target then
        local hintOk, hint = app:CheckedCall("Modes", "Modes.GetTargetHint", Modes.GetTargetHint, target)
        app.live["modes.targetHint"] = hintOk and tostring(hint) or "Unavailable"
    else
        app.live["modes.targetHint"] = "n/a: no target"
    end
    local listOk, list = app:CheckedCall("Modes", "Modes.List", Modes.List)
    if listOk then
        local names = {}
        local ids, labels = {}, {}
        for _, mode in ipairs(list) do
            names[#names + 1] = mode.name .. (mode.choices and (" (" .. #mode.choices .. " choices)") or "") .. (mode.active and " *" or "")
            ids[#ids + 1] = mode.id
            labels[#labels + 1] = mode.name
        end
        app.live["modes.list"] = table.concat(names, ", ")
        -- The Select choice lists the registered modes; a mode that is gone falls back to the first.
        if #ids > 0 then
            state.modeIds, state.modeLabels = ids, labels
            local listed = false
            for _, modeId in ipairs(ids) do
                listed = listed or modeId == state.selectId
            end
            if not listed then
                state.selectId = ids[1]
            end
        end
    else
        app.live["modes.list"] = "Unavailable"
    end
end

-- The demo mode lives only while its page is open: leaving the page, hiding
-- the panel or unloading the addon removes it.
local function removeDemo(app, state)
    if state.demoRegistered then
        state.demoRegistered = false
        app:CheckedCall("Modes", "Modes.Unregister", Modes.Unregister, demoLocalId)
    end
end

function ModesApiExplorer.Update(app, state)
    if state.demoRegistered and (app.selectedGroupId ~= "Modes" or not IsSidebarPanelVisible(app.name)) then
        removeDemo(app, state)
    end
end

function ModesApiExplorer.Dispose(app, state)
    removeDemo(app, state)
end

local function colorText(color)
    return color and string.format("0x%08X", color) or nil
end

local function listModes(app)
    local ok, list = app:CheckedCall("Modes", "Modes.List", Modes.List)
    if not ok then
        return App.FormatResult(list)
    end
    local result = App.TableResult({ "id", "name", "owner", "origin", "active", "running", "allowsCombat", "choice", "choices", "group", "iconId", "image", "color",
        "background", "description" })
    result.empty = "No modes."
    for _, mode in ipairs(list) do
        local choices = {}
        for _, entry in ipairs(mode.choices or {}) do
            choices[#choices + 1] = tostring(entry.id) .. (entry.group ~= "" and " [" .. entry.group .. "]" or "")
        end
        App.AddRow(result, mode.id, mode.name, mode.owner, mode.origin, mode.active, mode.running, mode.allowsCombat, mode.choice,
            mode.choices and table.concat(choices, ", ") or nil, mode.group, mode.iconId, mode.image, colorText(mode.color), colorText(mode.background),
            mode.description)
    end
    return result
end

function ModesApiExplorer.Execute(app, state, action)
    local ok, result
    if action == "register" then
        ok, result = app:CheckedCall("Modes", "Modes.Register", Modes.Register, {
            id = demoLocalId, name = "Explorer demo", description = "Counts its updates; never moves or acts.",
            icon = Icons.Flask, color = "purple", group = "Explorer demo",
            OnStart = function() state.updates = 0 end,
            OnUpdate = function() if state.demoEnabled then state.updates = state.updates + 1 end end,
            -- A right-click on the panel's running Start/Stop square pauses; a click continues.
            OnPause = function() state.pauses = (state.pauses or 0) + 1 end,
            OnResume = function() state.resumes = (state.resumes or 0) + 1 end,
            -- Only a player's click on a choice tile; Modes.Select and agent selects never call it.
            OnChoicePicked = function(choiceId) state.lastResult = "Picked in the mode picker: " .. tostring(choiceId) end,
            section = {
                title = "Explorer demo section",
                bar = true,
                OnDraw = function(view)
                    GUI.TextWrapped(view == "bar" and "The compact view in the bar's drawer." or "The mode's own GUI, drawn by its section's OnDraw.")
                    GUI.TextDisabled(view)
                end,
                button = { icon = Icons.Info, tooltip = "The demo's button", OnClick = function() state.lastResult = "The demo's button was clicked." end },
                -- The tool row above the section: an action, and a window of this addon that the host shows or hides.
                tools = {
                    { icon = Icons.Flask, tooltip = "The demo's tool", OnClick = function() state.lastResult = "The demo's tool was clicked." end },
                    { icon = Icons.Book, tooltip = "API Explorer", panel = app.name },
                },
            },
            settings = { { id = "enabled", label = "Count updates", type = "boolean" } },
            GetSetting = function() return state.demoEnabled end,
            SetSetting = function(_, value) state.demoEnabled = value return true end,
        })
        state.demoRegistered = state.demoRegistered or (ok and result == true)
    elseif action == "unregister" then
        ok, result = app:CheckedCall("Modes", "Modes.Unregister", Modes.Unregister, demoLocalId)
        state.demoRegistered = false
    elseif action == "toggleDemoSetting" then
        local readOk, snapshot, reason = app:CheckedCall("Modes", "Modes.GetSettings", Modes.GetSettings, demoId)
        if not readOk or not snapshot then
            state.lastResult = App.FormatResult(reason or snapshot)
            return
        end
        local applied, observed, invoked, detail
        ok, applied, reason, observed, invoked, detail = app:CheckedCall("Modes", "Modes.SetSetting", Modes.SetSetting,
            demoId, "enabled", not snapshot.settings[1].value, snapshot.settingsRevision)
        if not ok then
            state.lastResult = App.FormatResult(applied)
            return
        end
        local readback = App.TableResult({ "Return", "Value" })
        App.AddRow(readback, "applied", applied)
        App.AddRow(readback, "reason", reason)
        App.AddRow(readback, "observed: enabled", observed and observed.settings[1].value)
        App.AddRow(readback, "actualSetterInvoked", invoked)
        App.AddRow(readback, "detail", detail)
        state.lastResult = readback
        return
    elseif action == "setChoices" then
        ok, result = app:CheckedCall("Modes", "Modes.SetChoices", Modes.SetChoices, demoLocalId, {
            -- Icon, color and group it leaves out come from the demo mode.
            { id = "slow", name = "Demo: slow", description = "The demo mode's first choice." },
            { id = "fast", name = "Demo: fast", icon = Icons.Play, color = "green", badge = Icons.Lock },
            { id = "filled", name = "Demo: background", icon = Icons.Star, color = 0xFF1C2128, background = "yellow" },
            { id = "picture", name = "Demo: game icon", iconId = Items.GetItemIconId(5111), background = 0xFF24364A }, -- Iron Ore
            -- A PNG file of this addon; the bar's section button and the sidebar show it while it is chosen.
            { id = "image", name = "Demo: image", icon = Icons.Gem, image = "images/demo.png" },
        })
    elseif action == "select" then
        local choice = state.selectChoice ~= "" and state.selectChoice or nil
        ok, result = app:CheckedCall("Modes", "Modes.Select", Modes.Select, state.selectId, choice)
    elseif action == "start" then
        ok, result = app:CheckedCall("Modes", "Modes.Start", Modes.Start)
    elseif action == "stop" then
        ok, result = app:CheckedCall("Modes", "Modes.Stop", Modes.Stop)
    elseif action == "pause" then
        ok, result = app:CheckedCall("Modes", "Modes.SetPaused", Modes.SetPaused, not Modes.IsPaused())
    elseif action == "hold" then
        ok, result = app:CheckedCall("Modes", "Modes.HoldCombat", Modes.HoldCombat, not Modes.IsCombatHeld())
    elseif action == "avoidTarget" then
        local target = Target.Get()
        if not target then
            state.lastResult = "Target something first."
            return
        end
        local hint = state.hint ~= "" and state.hint or nil
        ok, result = app:CheckedCall("Modes", "Modes.SetTargetHint", Modes.SetTargetHint, target, hint)
    elseif action == "list" then
        state.lastResult = listModes(app)
        return
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Modes", action, result) or App.FormatResult(result)
end

group.inputs = {
    select = {
        { key = "selectId", label = "id", type = "choice", optionsKey = "modeLabels", valuesKey = "modeIds" },
        { key = "selectChoice", label = "choice", type = "text", hint = "nil", tooltip = "One of the mode's listed choices; empty passes nil" },
    },
    avoidTarget = { { key = "hint", label = "hint", type = "choice", options = hintLabels, values = hintValues } },
}

group.create = ModesApiExplorer.Create
group.apply = ModesApiExplorer.Apply
group.refresh = ModesApiExplorer.Refresh
group.execute = ModesApiExplorer.Execute
group.update = ModesApiExplorer.Update
group.dispose = ModesApiExplorer.Dispose
end
