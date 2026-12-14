-- Reactions: API-Lib reaction engines. The demo reacts to enemy casts with an
-- alert and to your own statuses with a counter; the subscriptions belong to
-- API-Explorer.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Reactions", icon = Icons.Bolt or Icons.Play or Icons.Info,
    source = "FFXIVMinion.d.lua / Reactions (API-Lib)",
    summary = "Reactions to casts, resolved actions, tethers, statuses, spawns, map effects, chat lines and timeline entries.",
    members = {
        { id = "Reactions.Describe", name = "Describe", kind = "function", liveKey = "reactions.describe",
            signature = "Reactions.Describe(): table", summary = "Event kinds and allowed keys, for editors that build reactions.",
            returns = { row("description", "table", "kinds: keys per event kind; match, reaction and area: allowed keys.") } },
        { id = "Reactions.Validate", name = "Validate", kind = "function", liveKey = "reactions.validate",
            signature = "Reactions.Validate(definition): boolean, string[]?", summary = "Checks a reaction profile without creating it. Shown: a broken sample.",
            parameters = { row("definition", "table", "{ name?: string, reactions: Api.Reactions.Reaction[] }: what to react to and what to do.") },
            returns = { row("valid", "boolean", "No problems."), row("problems", "string[]?", "One line per problem.") } },
        { id = "Reactions.Create", name = "Create", kind = "function", action = "start", command = true,
            signature = "Reactions.Create(definition): Api.Reactions.Engine",
            summary = "Creates a reaction engine from selector and handler pairs.",
            sideEffect = "Starts an engine that alerts on enemy casts and counts statuses you gain.",
            parameters = { row("definition", "table", "{ name?: string, reactions: Api.Reactions.Reaction[] }: what to react to and what to do.") },
            returns = { row("engine", "Api.Reactions.Engine", "Subscribe its GetSubscriptions pairs and call Update every update.") },
            failure = "Raises for an invalid definition.",
            example = [[
local engine = Reactions.Create({
    name = "mine",
    reactions = {
        { id = "cast", on = "CastStarted",
          match = { hostile = true },
          alert = "Enemy casts" },
    },
})]] },
        { id = "Reactions.Engine.GetSubscriptions", name = "engine:GetSubscriptions", kind = "method",
            signature = "engine:GetSubscriptions(): table[]", summary = "Selector and handler pairs to pass to Event.On yourself.",
            returns = { row("pairs", "table[]", "Each { selector, handler }; the subscriptions then belong to your addon.") },
            example = [[
for _, pair in ipairs(engine:GetSubscriptions()) do
    Event.On(pair[1], pair[2])
end]] },
        { id = "Reactions.Engine.GetStats", name = "engine:GetStats", kind = "method", liveKey = "reactions.stats",
            signature = "engine:GetStats(): integer, integer", summary = "How often reactions ran and failed. Shown: the demo engine.",
            returns = { row("fired", "integer", "Reactions performed."), row("failures", "integer", "Reactions that raised.") } },
        { id = "Reactions.Engine.GetReactions", name = "engine:GetReactions", kind = "method", liveKey = "reactions.list",
            signature = "engine:GetReactions(): table[]", summary = "The engine's reactions. Shown: the demo engine.",
            returns = { row("reactions", "table[]", "Each { id, name?, on, enabled }.") } },
        { id = "Reactions.Engine.AttachTimeline", name = "engine:AttachTimeline", kind = "method", command = true,
            example = "engine:AttachTimeline(timeline)",
            signature = "engine:AttachTimeline(timeline)", summary = "Forwards a timeline's entries to the engine as Timeline events.",
            parameters = { row("timeline", "Api.Timeline.Instance", "A timeline from Timeline.Create.") } },
        { id = "Reactions.Engine.SetEnabled", name = "engine:SetEnabled", kind = "method", command = true,
            example = "local found = engine:SetEnabled(\"cast\", false)",
            signature = "engine:SetEnabled(id: string, enabled: boolean): boolean", summary = "Turns one reaction on or off.",
            parameters = { row("id", "string", "Reaction ID from GetReactions."), row("enabled", "boolean", "New state.") },
            returns = { row("found", "boolean", "False for an unknown ID.") } },
        { id = "Reactions.Engine.Update", name = "engine:Update", kind = "method",
            signature = "engine:Update()", summary = "Runs delayed and Update reactions; the demo calls it every update.",
            example = "-- in your OnUpdate:\nengine:Update()" },
        { id = "Reactions.Engine.Reset", name = "engine:Reset", kind = "method", action = "stop", command = true,
            signature = "engine:Reset()", summary = "Stops the engine and removes its subscriptions." },
    },
}
ApiExplorerRegistry.Register(group)

local ReactionsApiExplorer = {}

local function stop(app, state)
    for _, handle in ipairs(state.handles or {}) do
        app:CheckedCall("Reactions", "Reactions.Engine.Reset", Event.Off, handle)
    end
    state.handles = {}
    if state.engine then
        state.engine:Reset()
    end
    state.engine = nil
end

function ReactionsApiExplorer.Create(app, state)
    state.handles = {}
    state.statuses = 0
    state.lastResult = ""
    local description = Reactions.Describe()
    local kinds = {}
    for name in pairs(description.kinds) do kinds[#kinds + 1] = name end
    table.sort(kinds)
    app.live["reactions.describe"] = table.concat(kinds, ", ")
    local valid, problems = Reactions.Validate({ reactions = { { id = "x", on = "Nope" } } })
    app.live["reactions.validate"] = App.FormatBoolean(valid) .. (problems and (": " .. problems[1]) or "")
end

-- The demo engine runs its delayed and Update reactions every update, also
-- while another group is shown.
function ReactionsApiExplorer.Update(app, state)
    if state.engine then
        app:CheckedCall("Reactions", "Reactions.Engine.Update", state.engine.Update, state.engine)
    end
end

function ReactionsApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Reactions" then
        return
    end
    if not state.engine then
        app.live["reactions.stats"] = "Not started"
        app.live["reactions.list"] = "Not started"
        return
    end
    local fired, failures = state.engine:GetStats()
    app.live["reactions.stats"] = string.format("%d performed, %d failures, %d statuses gained", fired, failures, state.statuses)
    local names = {}
    for _, reaction in ipairs(state.engine:GetReactions()) do
        names[#names + 1] = reaction.id .. (reaction.enabled and "" or " (off)")
    end
    app.live["reactions.list"] = table.concat(names, ", ")
end

function ReactionsApiExplorer.Execute(app, state, action)
    if action == "stop" then
        stop(app, state)
        state.lastResult = "Stopped."
        return
    end
    if action ~= "start" then
        return
    end
    stop(app, state)
    local ok, engine = app:CheckedCall("Reactions", "Reactions.Create", Reactions.Create, {
        name = "explorer",
        reactions = {
            {
                id = "enemyCast", name = "Enemy cast", on = "CastStarted", match = { hostile = true }, cooldown = 2,
                alert = function(context)
                    local source = context:GetSource()
                    return (source and source.Name or "Enemy") .. " casts " .. tostring(context.actionId)
                end,
            },
            {
                id = "myStatus", name = "My statuses", on = "StatusGained", match = { onPlayer = true },
                run = function() state.statuses = state.statuses + 1 end,
            },
        },
    })
    if not ok then
        state.lastResult = App.FormatResult(engine)
        return
    end
    state.engine = engine
    state.statuses = 0
    for _, pair in ipairs(engine:GetSubscriptions()) do
        local subscribed, handle = app:CheckedCall("Reactions", "Reactions.Engine.GetSubscriptions", Event.On, pair[1], pair[2])
        if subscribed and handle then
            state.handles[#state.handles + 1] = handle
        end
    end
    state.lastResult = "Started with " .. #state.handles .. " subscriptions."
end

function ReactionsApiExplorer.Dispose(app, state)
    stop(app, state)
end

group.create = ReactionsApiExplorer.Create
group.update = ReactionsApiExplorer.Update
group.refresh = ReactionsApiExplorer.Refresh
group.execute = ReactionsApiExplorer.Execute
group.dispose = ReactionsApiExplorer.Dispose
end
