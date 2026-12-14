-- Timeline: API-Lib encounter timelines. The demo runs a 12 second timeline
-- with alerts, one scripted area at your position and a last entry that a
-- line of text (fed by the Feed command) syncs to; it starts on that line
-- too (start "sync").
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Timeline", icon = Icons.List or Icons.Info,
    source = "FFXIVMinion.d.lua / Timeline (API-Lib)",
    summary = "Encounter timelines synced to casts, actions, markers, tethers, statuses, enemies, arena changes and lines of text, with alerts and scripted areas ahead of time.",
    members = {
        { id = "Timeline.Validate", name = "Validate", kind = "function", liveKey = "timeline.validate",
            signature = "Timeline.Validate(definition): boolean, string[]?", summary = "Checks a timeline without creating it. Shown: a sample with a Text sync lacking its words.",
            parameters = { row("definition", "table", "{ name?, start?: \"combat\"|\"manual\"|\"sync\"|{ actionId }, resetOnCombatEnd?, entries: Api.Timeline.Entry[] }.") },
            returns = { row("valid", "boolean", "No problems."), row("problems", "string[]?", "One line per problem.") } },
        { id = "Timeline.Create", name = "Create", kind = "function", action = "start", command = true,
            signature = "Timeline.Create(definition): Api.Timeline.Instance",
            summary = "Creates a timeline from a definition.",
            sideEffect = "Starts a 12 second timeline with alerts and a scripted area.",
            parameters = { row("definition", "table", "{ name?, start?: \"combat\"|\"manual\"|\"sync\"|{ actionId }, resetOnCombatEnd?, entries: Api.Timeline.Entry[] }.") },
            returns = { row("timeline", "Api.Timeline.Instance", "Subscribe its GetSubscriptions pairs and call Update every update.") },
            failure = "Raises for an invalid definition.",
            example = [[
local timeline = Timeline.Create({
    name = "mine", start = "combat",
    entries = {
        { time = 10, name = "Raidwide",
          alert = "Raidwide soon" },
    },
})]] },
        { id = "Timeline.Instance.GetTime", name = "timeline:GetTime", kind = "method", liveKey = "timeline.time",
            signature = "timeline:GetTime(): number?", summary = "Seconds since the timeline started. Shown: the demo timeline.",
            returns = { row("seconds", "number?", "Nil before it started.") } },
        { id = "Timeline.Instance.GetUpcoming", name = "timeline:GetUpcoming", kind = "method", liveKey = "timeline.upcoming",
            signature = "timeline:GetUpcoming(within?, limit?): table[]", summary = "The next entries. Shown: the demo timeline.",
            parameters = { row("within", "number?", "Only entries due within this many seconds."), row("limit", "integer?", "At most this many.") },
            returns = { row("upcoming", "table[]", "Each { entry, remaining } with seconds until it is due.") } },
        { id = "Timeline.Instance.IterateUpcoming", name = "timeline:IterateUpcoming", kind = "method", liveKey = "timeline.iterate",
            signature = "timeline:IterateUpcoming(within?): iterator", summary = "The next entries without new tables, for every update. One loop at a time per timeline. Shown: the demo timeline.",
            parameters = { row("within", "number?", "Only entries due within this many seconds.") },
            returns = { row("index", "integer", "The entry's index in GetEntries."), row("entry", "Api.Timeline.Entry", "The entry."), row("remaining", "number", "Seconds until it is due.") } },
        { id = "Timeline.Instance.OnEntry", name = "timeline:OnEntry", kind = "method", liveKey = "timeline.reached", command = true,
            example = [[
timeline:OnEntry(function(entry)
    log("reached " .. entry.name)
end)]],
            signature = "timeline:OnEntry(callback)", summary = "Calls a function when an entry is reached. Shown: the demo's last entry.",
            parameters = { row("callback", "function", "Called with (entry, timeline).") } },
        { id = "Timeline.Instance.OnSync", name = "timeline:OnSync", kind = "method", liveKey = "timeline.synced", command = true,
            example = [[
timeline:OnSync(function(entry, _, eventName)
    log(entry.name .. " synced by " .. eventName)
end)]],
            signature = "timeline:OnSync(callback)", summary = "Calls a function when an observed event syncs an entry. Shown: the entry Feed synced.",
            parameters = { row("callback", "function", "Called with (entry, timeline, eventName) right after the jump.") } },
        { id = "Timeline.Instance.GetEntries", name = "timeline:GetEntries", kind = "method",
            signature = "timeline:GetEntries(): Api.Timeline.Entry[]", summary = "All entries of the timeline.",
            returns = { row("entries", "Api.Timeline.Entry[]", "The timeline's own list; do not change it.") },
            example = [[
for _, entry in ipairs(timeline:GetEntries()) do
    log(entry.time .. " " .. entry.name)
end]] },
        { id = "Timeline.Instance.Feed", name = "timeline:Feed", kind = "method", action = "feed", command = true,
            signature = "timeline:Feed(eventName, key, targetable?)",
            summary = "Feeds a sync event the timeline cannot see itself, such as an action from Event.Combat.ActionEffect.",
            sideEffect = "Feeds the demo the line \"Explorer sync\": it jumps to its End entry, and a stopped demo starts there.",
            parameters = { row("eventName", "string", "A sync event: CastStarted, CastEnded, Ability, MarkerAdded, TetherChanged, StatusGained, StatusLost, MapEffectChanged, Added, TargetableChanged or Text."),
                row("key", "integer|string", "The action ID, the ID, the object's name or the line of text."),
                row("targetable", "boolean?", "TargetableChanged: the new state.") } },
        { id = "Timeline.Instance.GetSubscriptions", name = "timeline:GetSubscriptions", kind = "method", liveKey = "timeline.subscriptions",
            signature = "timeline:GetSubscriptions(): table[]", summary = "Selector and handler pairs for its syncs, to pass to Event.On. Shown: the demo's count.",
            returns = { row("pairs", "table[]", "Each { selector, handler }: the cast bars always, other events only when an entry syncs on them.") },
            example = [[
for _, pair in ipairs(timeline:GetSubscriptions()) do
    Event.On(pair[1], pair[2])
end]] },
        { id = "Timeline.Instance.Update", name = "timeline:Update", kind = "method",
            signature = "timeline:Update()", summary = "Call once per update from the owning addon; the demo calls it every update.",
            example = "-- in your OnUpdate:\ntimeline:Update()" },
        { id = "Timeline.Instance.Stop", name = "timeline:Stop", kind = "method", action = "stop", command = true,
            signature = "timeline:Stop()", summary = "Stops the timeline." },
    },
}
ApiExplorerRegistry.Register(group)

local TimelineApiExplorer = {}

function TimelineApiExplorer.Create(app, state)
    state.lastResult = ""
    state.reached = "None"
    state.synced = "None"
    local valid, problems = Timeline.Validate({ entries = { { time = 1, name = "Seal", sync = { event = "Text" } } } })
    app.live["timeline.validate"] = App.FormatBoolean(valid) .. (problems and (": " .. problems[1]) or "")
end

-- The demo timeline advances every update, also while another group is shown.
function TimelineApiExplorer.Update(app, state)
    local timeline = state.timeline
    if not timeline then
        return
    end
    local ok, failure = app:CheckedCall("Timeline", "Timeline.Instance.Update", timeline.Update, timeline)
    if not ok then
        state.timeline = nil
        state.lastResult = App.FormatResult(failure)
    end
end

function TimelineApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Timeline" then
        return
    end
    app.live["timeline.reached"] = state.reached
    app.live["timeline.synced"] = state.synced
    local timeline = state.timeline
    if not timeline then
        app.live["timeline.time"] = "Not started"
        app.live["timeline.upcoming"] = "Not started"
        app.live["timeline.iterate"] = "Not started"
        app.live["timeline.subscriptions"] = "Not started"
        return
    end
    local time = timeline:GetTime()
    app.live["timeline.time"] = time and string.format("%.1f s", time) or "Stopped"
    local names = {}
    for _, upcoming in ipairs(timeline:GetUpcoming(30, 3)) do
        names[#names + 1] = string.format("%s in %.1f s", upcoming.entry.name, upcoming.remaining)
    end
    app.live["timeline.upcoming"] = #names > 0 and table.concat(names, ", ") or "Nothing ahead"
    local iterated = {}
    for _, entry, remaining in timeline:IterateUpcoming(30) do
        iterated[#iterated + 1] = string.format("%s in %.1f s", entry.name, remaining)
    end
    app.live["timeline.iterate"] = #iterated > 0 and table.concat(iterated, ", ") or "Nothing ahead"
    app.live["timeline.subscriptions"] = tostring(state.subscriptions or 0)
end

function TimelineApiExplorer.Execute(app, state, action)
    if action == "stop" then
        if state.timeline then
            state.timeline:Stop()
        end
        state.lastResult = "Stopped."
        return
    end
    if action == "feed" then
        if not state.timeline then
            state.lastResult = "Start the demo first."
            return
        end
        local ok, failure = app:CheckedCall("Timeline", "Timeline.Instance.Feed", state.timeline.Feed, state.timeline, "Text", "Explorer sync")
        state.lastResult = ok and "Fed \"Explorer sync\"." or App.FormatResult(failure)
        return
    end
    if action ~= "start" then
        return
    end
    local player = Entities.GetPlayer()
    local x, y, z
    if player then
        x, y, z = player:GetPosition()
    end
    local entries = {
        { time = 4, name = "Raidwide", alert = { text = "Raidwide soon", before = 3 } },
        { time = 8, name = "Stack", alert = "Stack together" },
        { time = 12, name = "End", sync = { event = "Text", text = "Explorer sync", window = 12 }, startsTimeline = true },
    }
    if x then
        entries[2].area = { shape = 1, position = { x = x, y = y, z = z }, radius = 4, mechanic = "stack", before = 3, duration = 2 }
    end
    local ok, timeline = app:CheckedCall("Timeline", "Timeline.Create", Timeline.Create, { name = "explorer", start = "sync", entries = entries })
    if not ok then
        state.lastResult = App.FormatResult(timeline)
        return
    end
    timeline:OnEntry(function(entry)
        state.reached = entry.name
    end)
    timeline:OnSync(function(entry, _, eventName)
        state.synced = entry.name .. " (" .. eventName .. ")"
    end)
    timeline:Start(0)
    state.timeline = timeline
    state.subscriptions = #timeline:GetSubscriptions()
    state.lastResult = "Started."
end

group.create = TimelineApiExplorer.Create
group.update = TimelineApiExplorer.Update
group.refresh = TimelineApiExplorer.Refresh
group.execute = TimelineApiExplorer.Execute
end
