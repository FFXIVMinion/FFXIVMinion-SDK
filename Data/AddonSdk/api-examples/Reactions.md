# Reactions

Reactions runs rules of the form "on this event, when this matches, show an alert, mark an area or
run a function", with delays and cooldowns. `Reactions.Describe()` lists the event kinds and keys.
Like a timeline, an engine subscribes nothing itself: pass its `GetSubscriptions` pairs to
`Event.On` and call `Update` every update.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### React to statuses and timeline entries

An engine fed by hand: Regen on you and a timeline entry, with one reaction turned off.

Read-only; needs a character in game. Uses `Reactions.Describe`, `Reactions.Validate`, `Reactions.Create`, `Api.Reactions.Context:GetTarget`, `Api.Reactions.Context:GetSource`, `Api.Reactions.Engine:Handle`, `Api.Reactions.Engine:AttachTimeline`, `Api.Reactions.Engine:SetEnabled`, `Api.Reactions.Engine:GetStats`, `Api.Reactions.Engine:GetReactions`, `Api.Reactions.Engine:GetSubscriptions`, `Api.Reactions.Engine:Reset`.

```lua
local REGEN = 158 -- Status row
local player = Entities.GetPlayer()
local seen = {}
local definition = {
    name = "example",
    reactions = {
        { id = "regen", on = "StatusGained", match = { statusId = REGEN, onPlayer = true },
          run = function(context)
              local target, source = context:GetTarget(), context:GetSource()
              seen[#seen + 1] = string.format("%s gained Regen from %s", target and target.Name or "?", source and source.Name or "nobody")
          end },
        { id = "phase", on = "Timeline", when = function(context) return context.entry == "Phase two" end,
          run = function(context) seen[#seen + 1] = "timeline reached " .. context.entry end },
    },
}
assert(Reactions.Validate(definition))
local engine = Reactions.Create(definition)
-- Arguments as Event.Entities.StatusGained passes them: targetId, statusId, param, sourceId.
engine:Handle("StatusGained", player.ObjectId, REGEN, 0, player.ObjectId)
engine:SetEnabled("regen", false)
engine:Handle("StatusGained", player.ObjectId, REGEN, 0, player.ObjectId) -- ignored now
local timeline = Timeline.Create({ start = "manual", entries = { { time = 0, name = "Phase two" } } })
engine:AttachTimeline(timeline)
timeline:Start(0)
timeline:Update()
local fired, failures = engine:GetStats()
local kinds = 0
for _ in pairs(Reactions.Describe().kinds) do
    kinds = kinds + 1
end
log(string.format("Reactions: fired %d, failures %d, %d reactions, %d subscriptions, %d event kinds; %s", fired, failures,
    #engine:GetReactions(), #engine:GetSubscriptions(), kinds, table.concat(seen, "; ")))
engine:Reset()
timeline:Reset()
```

## Functions

### `Reactions.Create(definition)`

Raises for an invalid definition.

Notes: Needs API-Lib.

```lua
local engine = Reactions.Create({
    name = "mine",
    reactions = {
        { id = "cast", on = "CastStarted",
          match = { hostile = true },
          alert = "Enemy casts" },
    },
})
```

### `Api.Reactions.Engine:AttachTimeline(timeline)`

Forwards a timeline's entries as "Timeline" events.

Notes: Needs API-Lib.

```lua
engine:AttachTimeline(timeline)
```

### `Api.Reactions.Engine:GetSubscriptions()`

Selector and handler pairs to pass to Event.On yourself.

Notes: Needs API-Lib.

```lua
for _, pair in ipairs(engine:GetSubscriptions()) do
    Event.On(pair[1], pair[2])
end
```

### `Api.Reactions.Engine:SetEnabled(id, enabled)`

Turns one reaction on or off by its ID; false for an unknown ID.

Notes: Needs API-Lib.

```lua
local found = engine:SetEnabled("cast", false)
```

### `Api.Reactions.Engine:Update()`

Runs delayed and "Update" reactions.

Notes: Needs API-Lib.

```lua
-- in your OnUpdate:
engine:Update()
```

## Shown in recipes

- `Api.Reactions.Context:GetSource()`: The entity that caused the event, looked up now; nil when it is gone or there is none. See recipe "React to statuses and timeline entries".
- `Api.Reactions.Context:GetTarget()`: The entity the event concerns, looked up now; nil when it is gone or there is none. See recipe "React to statuses and timeline entries".
- `Reactions.Describe()`: Event kinds with their context field names, and the allowed match, reaction and area keys. See recipe "React to statuses and timeline entries".
- `Reactions.Validate(definition)`: See recipe "React to statuses and timeline entries".
- `Api.Reactions.Engine:Handle(kind, ...)`: Feeds one event with the native callback arguments. See recipe "React to statuses and timeline entries".
- `Api.Reactions.Engine:GetReactions()`: See recipe "React to statuses and timeline entries".
- `Api.Reactions.Engine:GetStats()`: Counters since creation: reactions performed and failures. See recipe "React to statuses and timeline entries".
- `Api.Reactions.Engine:Reset()`: Drops delayed reactions and cooldowns and removes this engine's scripted areas. See recipe "React to statuses and timeline entries".
