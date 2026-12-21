-- Event: native event subscriptions, the entity events and the game's action
-- requests. Other event groups appear on their own API pages (World, Duty,
-- SpellGeometry and more).
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

-- The event tables the Events tab watches; one switch subscribes to all of them.
local monitoredGroups = {
    {
        name = "Entities", summary = "Entity events.",
        events = {
            { "Added", "objectId" },
            { "Removed", "objectId" },
            { "TargetableChanged", "objectId, targetable" },
            { "StatusGained", "objectId, statusId, param, sourceObjectId" },
            { "StatusLost", "objectId, statusId" },
            { "TransformationChanged", "objectId, previous, current" },
            { "ModelChanged", "objectId, previous, current" },
            { "VisibilityChanged", "objectId, visible" },
            { "EventStateChanged", "objectId, previous, current" },
            { "TimelineChanged", "objectId, slot, previous, current" },
        },
    },
    {
        name = "Actions", summary = "Your own hotbar, key and macro action requests.",
        events = {
            { "UseRequested", "actionType, actionId, targetId, mode, accepted" },
        },
    },
    {
        name = "GameGUI", summary = "Chosen item context menu entries of GameGUI.AddItemMenuEntry; {market} prices an item menu or tooltip showed as unknown or old; the entry the player chose in a game menu, Yes/No or input window.",
        events = {
            { "ItemMenuSelected", "entryId, containerType, slot" },
            { "ItemPriceWanted", "itemId" },
            { "MenuChosen", "addon, index, text, value" },
        },
    },
}

local group = {
    id = "Event", icon = Icons.Bolt or Icons.Info,
    source = "FFXIVMinion.d.lua / Event, Event.Entities, Event.Actions, Event.GameGUI",
    summary = "Subscribe callbacks to native events; subscriptions end when the addon unloads.",
    members = {
        { id = "Event.On", name = "On", kind = "function", command = true,
            signature = "Event.On(selector: Api.Event.Selector, callback: function): Api.Event.Handle",
            summary = "Subscribes until disconnected, the addon unloads or the callback raises.",
            parameters = { row("selector", "Api.Event.Selector", "Such as Event.Entities.Added."), row("callback", "function", "Called with the event arguments.") },
            returns = { row("handle", "Api.Event.Handle", "Pass to Event.Off to disconnect.") },
            example = [[
local handle = Event.On(Event.Entities.Added,
    function(objectId)
        log("added " .. objectId)
    end)]] },
        { id = "Event.Once", name = "Once", kind = "function", command = true,
            signature = "Event.Once(selector, callback): Api.Event.Handle", summary = "Subscribes for the next event only.",
            parameters = { row("selector", "Api.Event.Selector", "Such as Event.Entities.Added."), row("callback", "function", "Called once with the event arguments.") },
            returns = { row("handle", "Api.Event.Handle", "Pass to Event.Off to cancel before it fires.") },
            example = [[
Event.Once(Event.Entities.Removed,
    function(objectId)
        log("removed " .. objectId)
    end)]] },
        { id = "Event.Off", name = "Off", kind = "function", command = true,
            signature = "Event.Off(handle: Api.Event.Handle)", summary = "Disconnects a subscription.",
            parameters = { row("handle", "Api.Event.Handle", "What Event.On or Event.Once returned.") },
            example = "Event.Off(handle)" },
        { id = "Event.List", name = "List", kind = "function", liveKey = "event.list",
            signature = "Event.List(): string[]", summary = "Events that have at least one subscription.",
            returns = { row("names", "string[]", "Event names, such as Entities.Added.") } },
    },
}
for _, monitored in ipairs(monitoredGroups) do
    local member = {
        id = "Event." .. monitored.name, name = monitored.name, kind = "read-only table",
        signature = "Event." .. monitored.name .. ": Api.Event." .. monitored.name, summary = monitored.summary, children = {},
    }
    for _, spec in ipairs(monitored.events) do
        local id = "Event." .. monitored.name .. "." .. spec[1]
        member.children[#member.children + 1] = {
            id = id, name = spec[1], kind = "event",
            signature = "Event.On(" .. id .. ", function(" .. spec[2] .. ") ... end)",
            summary = "Count and latest event while monitoring.", liveKey = id,
        }
    end
    group.members[#group.members + 1] = member
end
ApiExplorerRegistry.Register(group)

local EventApiExplorer = {}

local function joinValues(...)
    local values = {}
    for index = 1, select("#", ...) do
        values[index] = App.Display((select(index, ...)))
    end
    return table.concat(values, ", ")
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.handles) do
        app:CheckedCall("Event", "Event.Off", Event.Off, handle)
    end
    state.handles = {}
    state.monitoring = false
end

-- Each payload starts with how many events of its kind arrived since the start.
local function startMonitoring(app, state)
    state.counts = {}
    for _, monitored in ipairs(monitoredGroups) do
        for _, spec in ipairs(monitored.events) do
            local key = "Event." .. monitored.name .. "." .. spec[1]
            local subscribed, handle = app:CheckedCall("Event", key, Event.On, Event[monitored.name][spec[1]], function(...)
                local count = (state.counts[key] or 0) + 1
                state.counts[key] = count
                app.live[key] = "#" .. tostring(count) .. ": " .. joinValues(...)
            end)
            if not subscribed or not handle then
                stopMonitoring(app, state)
                return
            end
            state.handles[#state.handles + 1] = handle
        end
    end
    state.monitoring = true
end

function EventApiExplorer.Create(app, state)
    state.handles = {}
    state.counts = {}
    state.monitoring = false
    state.lastResult = ""
end

function EventApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Event" then
        return
    end
    local ok, names = app:CheckedCall("Event", "Event.List", Event.List)
    if not ok then
        app.live["event.list"] = "Unavailable"
        return
    end
    local values = {}
    for index = 1, #names do
        values[index] = names[index]
    end
    app.live["event.list"] = #values == 0 and "None" or table.concat(values, ", ")
end

function EventApiExplorer.Execute(app, state, action)
    if action ~= "monitor" then
        return
    end
    if state.monitoring then
        stopMonitoring(app, state)
    else
        startMonitoring(app, state)
    end
end

function EventApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.monitor = { action = "monitor", stateKey = "monitoring" }

group.create = EventApiExplorer.Create
group.refresh = EventApiExplorer.Refresh
group.execute = EventApiExplorer.Execute
group.dispose = EventApiExplorer.Dispose
end
