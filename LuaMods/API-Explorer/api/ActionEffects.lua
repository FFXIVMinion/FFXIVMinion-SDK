-- ActionEffects: the effect and tick types of Event.Combat, and the effects
-- still pending on a character (sent by the server, not applied yet). Watching
-- subscribes to Event.Combat, which turns the native capture on, and counts
-- each type; it runs only after an explicit start.

-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

-- name, Event.Combat alias (nil: ActionEffect only), info, value meaning.
local effectTypeSpecs = {
    { "Miss", "Miss", "The action missed.", "Not used." },
    { "FullResist", "Miss", "Magic fully resisted; 0 damage.", "Not used." },
    { "Damage", "Damage", "Direct damage. isCritical and isDirectHit are set.", "Damage amount." },
    { "Heal", "Heal", "Direct heal. isCritical is set.", "Heal amount." },
    { "BlockedDamage", "Damage", "Blocked hit.", "Reduced damage amount." },
    { "ParriedDamage", "Damage", "Parried hit.", "Reduced damage amount." },
    { "Invulnerable", "Miss", "The target was invulnerable.", "Not used." },
    { "NoEffectText", nil, "The action had no visible effect.", "Not verified." },
    { "MpLoss", nil, "MP loss.", "Not verified." },
    { "MpGain", nil, "HP or MP gain, for example Lucid Dreaming.", "Not verified." },
    { "ApplyStatusTarget", "StatusApplied", "A status was applied to the target.", "Status row ID." },
    { "ApplyStatusSource", "StatusApplied", "A status was applied to the caster.", "Status row ID." },
    { "ApplyStatusSource2", "StatusApplied", "A status was applied to the caster.", "Status row ID." },
    { "LoseStatusSource", "StatusRemoved", "A status was removed.", "Status row ID." },
    { "LoseStatusSelf", "StatusRemoved", "A status was removed.", "Status row ID." },
    { "LoseStatus", "StatusRemoved", "A status was removed.", "Status row ID." },
    { "DoTDamage", "StatusApplied", "A DoT was applied. Ticks arrive through Event.Combat.HotDot.", "Not verified." },
    { "HoTHeal", "StatusApplied", "A HoT was applied. Ticks arrive through Event.Combat.HotDot.", "Not verified." },
    { "GpGain", nil, "GP gain.", "Not verified." },
    { "GpLoss", nil, "GP loss.", "Not verified." },
    { "StartActionCombo", nil, "The game highlights the next combo step.", "Action ID of the next combo step." },
    { "VfxEffect", nil, "Visual effect only.", "Not verified." },
    { "Knockback", nil, "The target is knocked back.", "Not verified." },
    { "PlaySound", nil, "Sound only.", "Not verified." },
    { "FullHeal", "Heal", "Full heal.", "Heal amount." },
    { "FullHeal2", "Heal", "Full heal.", "Heal amount." },
    { "ThreatIncrease", nil, "Enmity change.", "Not verified." },
    { "Interrupt", "Interrupt", "The target's cast was interrupted.", "Not verified." },
    { "BattleLog", nil, "Battle log text only.", "Not verified." },
    { "FullResistAlt", "Miss", "Same meaning as FullResist.", "Not used." },
    { "PetHeal", "Heal", "Heal credited to the pet's owner.", "Heal amount." },
}

-- name, info.
local tickTypeSpecs = {
    { "Damage", "DoT tick. amount is the damage." },
    { "Heal", "HoT tick. amount is the heal." },
}

local effectTypeNames = {}
local tickTypeNames = {}

local members = {
    {
        tab = "pending", id = "ActionEffects.GetPendingCount", name = "GetPendingCount", kind = "function",
        signature = "ActionEffects.GetPendingCount(target: Api.Entity|integer): integer?",
        summary = "Effects still pending on a character, at most 4 seconds old. Shown for your target.",
        liveKey = "actionEffects.pending",
        parameters = { row("target", "Api.Entity|integer", "Entity or object ID.") },
        returns = { row("count", "integer?", "Nil for a missing object or one that is not a player character or battle NPC.") },
    },
    {
        tab = "pending", id = "ActionEffects.IteratePending", name = "IteratePending", kind = "function", action = "listPending",
        signature = "for index, sourceId, actionId, value, actionType, effectType, isCritical, isDirectHit, appliesToSource, confirmed in ActionEffects.IteratePending(target) do ... end",
        summary = "List the effects still pending on your target, at most 4 seconds old. Finish the loop in the same update.",
        sideEffect = "Lists every effect pending on your target.",
        parameters = { row("target", "Api.Entity|integer", "Entity or object ID.") },
        returns = {
            row("index", "integer", "Position in this update's list."),
            row("sourceId", "integer", "Caster entity ID; 0 if none."),
            row("actionId", "integer", "Action ID."),
            row("value", "integer", "Amount, or Status row ID for status effects."),
            row("actionType", "integer", "ActionType value."),
            row("effectType", "integer", "ActionEffects.EffectType value."),
            row("isCritical", "boolean", "Critical hit."),
            row("isDirectHit", "boolean", "Direct hit."),
            row("appliesToSource", "boolean", "This part hits the caster instead."),
            row("confirmed", "boolean", "The server confirmed the result for this character."),
        },
        returnsLabel = "Yields",
    },
}

for _, spec in ipairs(effectTypeSpecs) do
    local name, alias, info, valueMeaning = spec[1], spec[2], spec[3], spec[4]
    local value = ActionEffects.EffectType[name]
    assert(type(value) == "number", "ActionEffects.EffectType is missing " .. name)
    effectTypeNames[value] = name
    local delivery = alias and ("Event.Combat." .. alias .. " and Event.Combat.ActionEffect.") or "Event.Combat.ActionEffect only."
    members[#members + 1] = {
        tab = "effectTypes", id = "ActionEffects.EffectType." .. name, name = name, kind = "integer constant",
        signature = "ActionEffects.EffectType." .. name .. ": integer",
        summary = info,
        liveKey = "actionEffects.type." .. name,
        returnsLabel = "Delivery",
        returns = {
            row("event", "Api.Event.Selector", delivery),
            row("value", "integer", valueMeaning),
        },
    }
end

for _, spec in ipairs(tickTypeSpecs) do
    local name, info = spec[1], spec[2]
    local value = ActionEffects.HotDotTickType[name]
    assert(type(value) == "number", "ActionEffects.HotDotTickType is missing " .. name)
    tickTypeNames[value] = name
    members[#members + 1] = {
        tab = "tickTypes", id = "ActionEffects.HotDotTickType." .. name, name = name, kind = "integer constant",
        signature = "ActionEffects.HotDotTickType." .. name .. ": integer",
        summary = info,
        liveKey = "actionEffects.tick." .. name,
        returnsLabel = "Delivery",
        returns = {
            row("event", "Api.Event.Selector", "Event.Combat.HotDot."),
            row("statusId", "integer", "Status row ID of the DoT or HoT."),
            row("amount", "integer", "Tick amount."),
        },
    }
end

local group = {
    id = "ActionEffects",
    icon = Icons.Bolt or Icons.Info,
    source = "FFXIVMinion.d.lua / ActionEffects",
    summary = "Effect and tick types of Event.Combat, and the effects still pending on a character.",
    tabs = {
        { id = "pending", label = "Pending" },
        { id = "effectTypes", label = "EffectType" },
        { id = "tickTypes", label = "HotDotTickType" },
    },
    members = members,
}
ApiExplorerRegistry.Register(group)

local ActionEffectsApiExplorer = {}

local function hex(value)
    return string.format("0x%02X", value)
end

local function named(value, names)
    return names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

local function resetStats(state)
    state.effectStats = {}
    state.tickStats = {}
    state.effectTotal = 0
    state.tickTotal = 0
end

local function stopWatching(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("ActionEffects", "Event.Combat", Event.Off, handle)
    end
    state.eventHandles = {}
    state.watching = false
end

-- The callbacks only count; Refresh builds the display strings at its own rate.
local function startWatching(app, state)
    resetStats(state)
    local okEffects, effectHandle = app:CheckedCall("ActionEffects", "Event.Combat.ActionEffect", Event.On, Event.Combat.ActionEffect,
        function(_, _, _, actionId, value, _, _, _, _, effectType)
            local stats = state.effectStats[effectType]
            if not stats then
                stats = { count = 0 }
                state.effectStats[effectType] = stats
            end
            stats.count = stats.count + 1
            stats.value = value
            stats.actionId = actionId
            state.effectTotal = state.effectTotal + 1
        end)
    if not okEffects or not effectHandle then
        return false
    end
    state.eventHandles[#state.eventHandles + 1] = effectHandle

    local okTicks, tickHandle = app:CheckedCall("ActionEffects", "Event.Combat.HotDot", Event.On, Event.Combat.HotDot,
        function(_, _, _, statusId, amount, tickType)
            local stats = state.tickStats[tickType]
            if not stats then
                stats = { count = 0 }
                state.tickStats[tickType] = stats
            end
            stats.count = stats.count + 1
            stats.amount = amount
            stats.statusId = statusId
            state.tickTotal = state.tickTotal + 1
        end)
    if not okTicks or not tickHandle then
        stopWatching(app, state)
        return false
    end
    state.eventHandles[#state.eventHandles + 1] = tickHandle
    state.watching = true
    return true
end

function ActionEffectsApiExplorer.Create(app, state)
    state.eventHandles = {}
    state.watching = false
    state.statusText = "Count Event.Combat effects and ticks by type."
    resetStats(state)
end

local function refreshEffectTypes(app, state)
    for _, spec in ipairs(effectTypeSpecs) do
        local name = spec[1]
        local value = ActionEffects.EffectType[name]
        local stats = state.effectStats[value]
        local text = tostring(value) .. " (" .. hex(value) .. ")"
        if stats then
            text = text .. " | seen " .. tostring(stats.count) .. ", last value " .. tostring(stats.value) .. ", action " .. tostring(stats.actionId)
        elseif state.watching then
            text = text .. " | not seen"
        end
        app.live["actionEffects.type." .. name] = text
    end
    for _, spec in ipairs(tickTypeSpecs) do
        local name = spec[1]
        local value = ActionEffects.HotDotTickType[name]
        local stats = state.tickStats[value]
        local text = tostring(value)
        if stats then
            text = text .. " | seen " .. tostring(stats.count) .. ", last amount " .. tostring(stats.amount) .. ", status " .. tostring(stats.statusId)
        elseif state.watching then
            text = text .. " | not seen"
        end
        app.live["actionEffects.tick." .. name] = text
    end

    -- Types the game sent that have no name in ActionEffects.EffectType.
    local unnamed = {}
    for value, stats in pairs(state.effectStats) do
        if not effectTypeNames[value] then
            unnamed[#unnamed + 1] = hex(value) .. " x" .. tostring(stats.count)
        end
    end
    for value, stats in pairs(state.tickStats) do
        if not tickTypeNames[value] then
            unnamed[#unnamed + 1] = "tick " .. tostring(value) .. " x" .. tostring(stats.count)
        end
    end
    table.sort(unnamed)
    if not state.watching and state.effectTotal == 0 and state.tickTotal == 0 then
        return
    end
    local summary = tostring(state.effectTotal) .. " effects, " .. tostring(state.tickTotal) .. " ticks"
    if #unnamed > 0 then
        summary = summary .. "; unnamed types: " .. table.concat(unnamed, ", ")
    end
    state.statusText = (state.watching and "Counting: " or "Stopped: ") .. summary
end

function ActionEffectsApiExplorer.Apply(app, state, pending)
    if pending.watching == nil or pending.watching == state.watching then
        return
    end
    if state.watching then
        stopWatching(app, state)
    elseif not startWatching(app, state) then
        state.statusText = "Subscription failed."
        return
    end
    refreshEffectTypes(app, state)
end

function ActionEffectsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "ActionEffects" then
        return
    end
    state.sectionStatus = state.sectionStatus or {}
    local tab = app.selectedTabId
    if tab == "effectTypes" or tab == "tickTypes" then
        refreshEffectTypes(app, state)
        return
    end
    local ok, pending = app:CheckedCall("ActionEffects", "ActionEffects.GetPendingCount", function()
        local target = Target.Get()
        if not target then
            return nil
        end
        return App.Display(ActionEffects.GetPendingCount(target))
    end)
    state.sectionStatus.pending = ok and not pending and "no target" or nil
    app.live["actionEffects.pending"] = ok and (pending or "n/a: no target") or "Unavailable"
end

local pendingColumns = { "index", "effectType", "value", "sourceId", "actionId", "actionType",
    "isCritical", "isDirectHit", "appliesToSource", "confirmed" }

function ActionEffectsApiExplorer.Execute(app, state, action)
    if action ~= "listPending" then
        return
    end
    local result = App.TableResult(pendingColumns)
    result.empty = "Nothing pending on your target."
    local ok, message = app:CheckedCall("ActionEffects", "ActionEffects.IteratePending", function()
        local target = Target.Get()
        if not target then
            return "No target."
        end
        for index, source, actionId, value, actionType, effectType, critical, directHit, toSource, confirmed in ActionEffects.IteratePending(target) do
            App.AddRow(result, index, named(effectType, effectTypeNames), value, source, actionId,
                named(actionType, ActionTypeNames), critical, directHit, toSource, confirmed)
        end
        return nil
    end)
    if not ok then
        state.lastResult = "Pending read failed; discarded partial results: " .. App.FormatResult(message)
    else
        state.lastResult = message or result
    end
end

function ActionEffectsApiExplorer.Dispose(app, state)
    stopWatching(app, state)
end

-- The counter switch of the type sections; its note is the running count.
local watchInput = { key = "watching", label = "Count events", type = "bool",
    tooltip = "Subscribe to Event.Combat and count effects and ticks by type" }
group.subjects = {
    effectTypes = { watchInput },
    tickTypes = { watchInput },
}
group.subjectNote = "statusText"

group.create = ActionEffectsApiExplorer.Create
group.apply = ActionEffectsApiExplorer.Apply
group.refresh = ActionEffectsApiExplorer.Refresh
group.execute = ActionEffectsApiExplorer.Execute
group.dispose = ActionEffectsApiExplorer.Dispose
end
