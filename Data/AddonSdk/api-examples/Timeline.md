# Timeline

Timeline runs an encounter script: entries at seconds after the pull, each with an optional alert
and scripted area shown ahead of time, and syncs that jump the clock when a cast, a marker, a status
or a line of text is seen. Subscribe its `GetSubscriptions` pairs with `Event.On` and call
`Update` from your OnUpdate, so its alerts and areas belong to your addon.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Run a timeline and sync it

A manual timeline that a line of text jumps to its second phase, with the entries reached and those ahead.

Read-only; needs a character in game. Uses `Timeline.Validate`, `Timeline.Create`, `Api.Timeline.Instance:OnEntry`, `Api.Timeline.Instance:OnSync`, `Api.Timeline.Instance:Start`, `Api.Timeline.Instance:Feed`, `Api.Timeline.Instance:Update`, `Api.Timeline.Instance:IterateUpcoming`, `Api.Timeline.Instance:GetUpcoming`, `Api.Timeline.Instance:GetTime`, `Api.Timeline.Instance:IsRunning`, `Api.Timeline.Instance:GetEntries`, `Api.Timeline.Instance:Stop`, `Api.Timeline.Instance:Reset`.

```lua
local definition = {
    name = "example", start = "manual",
    entries = {
        { time = 5, name = "Opener" },
        { time = 20, name = "Phase two", sync = { event = "Text", text = "phase two", window = 30 } },
        { time = 30, name = "Enrage" },
    },
}
local valid, problems = Timeline.Validate(definition)
assert(valid, problems and problems[1])
local timeline = Timeline.Create(definition)
local reached, synced = {}, {}
timeline:OnEntry(function(entry) reached[#reached + 1] = entry.name end)
timeline:OnSync(function(entry, _, eventName) synced[#synced + 1] = entry.name .. " by " .. eventName end)
timeline:Start(0)
timeline:Feed("Text", "The boss begins phase two!") -- what its Event.Chat subscription would pass
timeline:Update()
local ahead = {}
for _, entry, remaining in timeline:IterateUpcoming(60) do
    ahead[#ahead + 1] = string.format("%s in %.0f s", entry.name, remaining)
end
log(string.format("Timeline at %.0f s, running %s: reached %s; synced %s; ahead %s (%d of %d entries)", timeline:GetTime() or -1,
    tostring(timeline:IsRunning()), table.concat(reached, ", "), table.concat(synced, ", "), table.concat(ahead, ", "),
    #timeline:GetUpcoming(60), #timeline:GetEntries()))
timeline:Stop()
timeline:Reset()
```

### Run an encounter timeline with reactions

Functions that start a timeline with a reaction engine on its entries, advance both every update and stop them.

Changes game state. Uses `Reactions.Create`, `Api.Reactions.Engine:AttachTimeline`, `Api.Timeline.Instance:GetSubscriptions`, `Api.Reactions.Engine:GetSubscriptions`, `Event.On`, `Api.Timeline.Instance:Update`, `Api.Reactions.Engine:Update`, `Event.Off`, `Api.Reactions.Engine:Reset`, `Api.Timeline.Instance:Reset`.

```lua
local running = nil

-- timeline: from Timeline.Create, for example a cactbot timeline (see Cactbot).
local function StartEncounter(timeline)
    local engine = Reactions.Create({
        name = "encounter",
        reactions = {
            { id = "buster", on = "Timeline", alert = "Tank buster",
              when = function(context) return context.entry:find("Buster", 1, true) ~= nil end },
        },
    })
    engine:AttachTimeline(timeline)
    local handles = {}
    for _, list in ipairs({ timeline:GetSubscriptions(), engine:GetSubscriptions() }) do
        for _, pair in ipairs(list) do
            handles[#handles + 1] = Event.On(pair[1], pair[2]) -- owned by your addon
        end
    end
    running = { timeline = timeline, engine = engine, handles = handles }
end

local function UpdateEncounter() -- from OnUpdate
    if running then
        running.timeline:Update()
        running.engine:Update()
    end
end

local function StopEncounter()
    if not running then
        return
    end
    for _, handle in ipairs(running.handles) do
        Event.Off(handle)
    end
    running.engine:Reset()
    running.timeline:Reset()
    running = nil
end
```

## Functions

### `Timeline.Create(definition)`

Raises for an invalid definition. start: "combat" (default) starts it with combat, "manual" only by Start, "sync" when an entry with startsTimeline syncs (combat alone starts nothing), { actionId } on that cast. resetOnCombatEnd (default true) stops it when combat ends.

Notes: Needs API-Lib.

```lua
local timeline = Timeline.Create({
    name = "mine", start = "combat",
    entries = {
        { time = 10, name = "Raidwide",
          alert = "Raidwide soon" },
    },
})
```

### `Api.Timeline.Instance:GetEntries()`

All entries of the timeline.

Notes: Needs API-Lib.

```lua
for _, entry in ipairs(timeline:GetEntries()) do
    log(entry.time .. " " .. entry.name)
end
```

### `Api.Timeline.Instance:GetSubscriptions()`

Selector and handler pairs for the syncs: the cast bars always, the other events only when an entry syncs on them.

Notes: Needs API-Lib.

```lua
for _, pair in ipairs(timeline:GetSubscriptions()) do
    Event.On(pair[1], pair[2])
end
```

### `Api.Timeline.Instance:OnEntry(callback)`

Calls a function when an entry is reached.

Notes: Needs API-Lib.

```lua
timeline:OnEntry(function(entry)
    log("reached " .. entry.name)
end)
```

### `Api.Timeline.Instance:OnSync(callback)`

Calls the callback with each entry an observed event synced to, right after the timeline jumped to it (a stopped "sync" timeline has just started there).

Notes: Needs API-Lib.

```lua
timeline:OnSync(function(entry, _, eventName)
    log(entry.name .. " synced by " .. eventName)
end)
```

### `Api.Timeline.Instance:Update()`

Advances time, combat start and end, alerts, areas and entry callbacks.

Notes: Needs API-Lib.

```lua
-- in your OnUpdate:
timeline:Update()
```

## Shown in recipes

- `Timeline.Validate(definition)`: See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:Start(at)`: See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:Stop()`: Stops the clock; entries already fired stay fired until Reset. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:Reset()`: Stops the clock and forgets which entries fired. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:IsRunning()`: True between Start and Stop or Reset. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:GetTime()`: Seconds since the timeline start; nil while it is not running. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:Feed(eventName, key, targetable)`: Feeds a sync event the timeline cannot see itself, such as an action that resolved: subscribe to Event.Combat.ActionEffect and pass "Ability", actionId. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:GetUpcoming(within, limit)`: Entries not reached yet and not hidden, nearest first. See recipe "Run a timeline and sync it".
- `Api.Timeline.Instance:IterateUpcoming(within)`: The entries of GetUpcoming without new tables, for every update: for index, entry, remaining in timeline:IterateUpcoming(30) do ... end. See recipe "Run a timeline and sync it".
