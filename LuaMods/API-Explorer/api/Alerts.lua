-- Alerts: short on-screen messages owned by the calling addon.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local severityNames = { "Info", "Success", "Warning", "Error" }

local group = {
    id = "Alerts", icon = Icons.Info,
    source = "FFXIVMinion.d.lua / Alerts",
    summary = "On-screen messages. The user turns them off or moves them on the General page.",
    members = {
        {
            id = "Alerts.Show", name = "Show", kind = "function", action = "show", command = true,
            signature = "Alerts.Show(text: string, severity?: integer, seconds?: number, sticky?: boolean): integer?",
            summary = "Shows an on-screen alert and returns its ID. A sticky warning or error stays until closed, shows its time, scrolls past 5 rows and queues: the newest two are drawn, the same text again counts up.",
            parameters = {
                row("text", "string", "Up to 256 bytes, 1024 when sticky."),
                row("severity", "integer?", "Alerts.Severity value; default Info."),
                row("seconds", "number?", "0.5 to 30; default 4. Ignored when sticky."),
                row("sticky", "boolean?", "Stays until closed; Warning or Error only."),
            },
            returns = { row("id", "integer?", "Nil while the user turned alerts off, when the text is invalid or 8 timed alerts of this addon are shown.") },
        },
        {
            id = "Alerts.Dismiss", name = "Dismiss", kind = "function", action = "dismiss", command = true,
            signature = "Alerts.Dismiss(id: integer): boolean", summary = "Removes one alert of this addon.",
            parameters = { row("id", "integer", "ID that Alerts.Show returned.") },
            returns = { row("dismissed", "boolean", "False when this addon shows no alert with that ID.") },
            sideEffect = "Removes the alert with the ID entered here; Show fills in the ID it returned.",
        },
        {
            id = "Alerts.Clear", name = "Clear", kind = "function", action = "clear", command = true,
            signature = "Alerts.Clear()", summary = "Removes every alert of this addon.",
        },
        {
            id = "Alerts.PlaySound", name = "PlaySound", kind = "function", action = "playSound", command = true,
            signature = "Alerts.PlaySound(effectId: integer): boolean, string",
            summary = "Plays a game UI sound. Plugins use 37 to 52 for the <se.1> to <se.16> chat sounds.",
            parameters = { row("effectId", "integer", "UI sound below 13012 or zingle 1000000 to 1000178.") },
            returns = { row("submitted", "boolean", "Sent to the game."), row("status", "string", "Submitted or Unavailable.") },
        },
        {
            id = "Alerts.Severity", name = "Severity", kind = "read-only table", staticData = true,
            signature = "Alerts.Severity", summary = "Info 0, Success 1, Warning 2, Error 3.",
        },
        {
            id = "Alerts.Limits", name = "Limits", kind = "read-only table", liveKey = "alerts.limits",
            signature = "Alerts.Limits", summary = "Text bytes, alerts per addon and the seconds range.",
        },
    },
}
ApiExplorerRegistry.Register(group)

local AlertsApiExplorer = {}

function AlertsApiExplorer.Create(app, state)
    state.text = "Hello from API-Explorer"
    -- The 0-based choice index is the Alerts.Severity value.
    state.severity = 0
    state.seconds = 4
    state.sticky = false
    state.dismissId = 0
    state.soundId = 37
    state.lastResult = ""
    local limits = Alerts.Limits
    app.live["alerts.limits"] = string.format("%d bytes, %d per addon, %.1f to %.0f s", limits.TextBytes, limits.AlertsPerAddon, limits.MinSeconds, limits.MaxSeconds)
end

function AlertsApiExplorer.Apply(app, state, pending)
    if pending.text ~= nil then state.text = pending.text end
    if pending.severity ~= nil then state.severity = math.max(0, math.min(#severityNames - 1, pending.severity)) end
    if pending.seconds ~= nil then state.seconds = math.max(0.5, math.min(30, pending.seconds)) end
    if pending.sticky ~= nil then state.sticky = pending.sticky == true end
    if pending.dismissId ~= nil then state.dismissId = math.max(0, pending.dismissId) end
    if pending.soundId ~= nil then state.soundId = math.max(0, math.min(4294967295, pending.soundId)) end
end

function AlertsApiExplorer.Execute(app, state, action)
    local ok, first, second
    if action == "show" then
        ok, first = app:CheckedCall("Alerts", "Alerts.Show", Alerts.Show, state.text, state.severity, state.seconds, state.sticky)
        if ok and first then
            state.dismissId = first
        end
    elseif action == "dismiss" then
        ok, first = app:CheckedCall("Alerts", "Alerts.Dismiss", Alerts.Dismiss, state.dismissId)
    elseif action == "playSound" then
        ok, first, second = app:CheckedCall("Alerts", "Alerts.PlaySound", Alerts.PlaySound, state.soundId)
    elseif action == "clear" then
        ok, first = app:CheckedCall("Alerts", "Alerts.Clear", Alerts.Clear)
        state.lastResult = ok and "Cleared." or App.FormatResult(first)
        return
    else
        return
    end
    state.lastResult = ok and app:ReturnsResult("Alerts", action, first, second) or App.FormatResult(first)
end

group.inputs = {
    show = {
        { key = "text", label = "text", type = "text" },
        { key = "severity", label = "severity", type = "choice", options = severityNames },
        { key = "seconds", label = "seconds", type = "float", tooltip = "0.5 to 30" },
        { key = "sticky", label = "sticky", type = "bool" },
    },
    dismiss = { { key = "dismissId", label = "id", type = "int", tooltip = "Show fills in the ID it returned" } },
    playSound = { { key = "soundId", label = "effectId", type = "int", tooltip = "37 to 52 are the chat sounds" } },
}

group.create = AlertsApiExplorer.Create
group.apply = AlertsApiExplorer.Apply
group.execute = AlertsApiExplorer.Execute
end
