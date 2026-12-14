# Event

Event delivers native events to callbacks: zone and weather changes, FATEs, chat lines, party
roster and ready checks, entities and statuses, casts and tethers, action effects, duty and
quest progress, navigation and input. Subscribe with `Event.On(Event.<Group>.<Name>, callback)`
from addon code (the developer console gets an inactive handle); the subscription ends with
`Event.Off`, when the addon unloads or when the callback raises. Events are compared only while
subscribed, and the first update after subscribing only sets the baseline.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### List the events something listens to

The native events that have at least one subscriber now, from any addon.

Read-only. Uses `Event.List`.

```lua
local names = Event.List()
log(string.format("Subscribed events: %d %s", #names, table.concat(names, ", ")))
```

### React to zone changes, a status and one key press

A subscription kept for the whole load, one ended by its own callback, and one that fires once.

Changes game state. Uses `Event.On`, `Event.Once`, `Event.Off`.

```lua
local statusHandle

-- Call from OnLoad. Callbacks run later on the game thread, never inside Event.On.
local function Subscribe()
    Event.On(Event.World.ContextChanged, function()
        local context = World.GetContext()
        log("Now in territory " .. tostring(context and context.TerritoryTypeId))
    end)
    local WELL_FED = 48 -- Status row 48: a stable ID
    statusHandle = Event.On(Event.Entities.StatusLost, function(objectId, statusId)
        local player = Entities.GetPlayer()
        if player and objectId == player.ObjectId and statusId == WELL_FED then
            log("Food wore off")
            Event.Off(statusHandle) -- once is enough here
        end
    end)
    Event.Once(Event.Input.KeyDown, function(virtualKey)
        log("First key after loading: " .. virtualKey)
    end)
end
```

## Functions

### `Event.Off(handle)`

Disconnects a subscription.

```lua
Event.Off(handle)
```

### `Event.On(selector, callback)`

Subscribes a callback until it is disconnected, its addon unloads, or the callback reports an error.

```lua
local handle = Event.On(Event.Entities.Added,
    function(objectId)
        log("added " .. objectId)
    end)
```

### `Event.Once(selector, callback)`

Subscribes a callback for the next matching event only.

```lua
Event.Once(Event.Entities.Removed,
    function(objectId)
        log("removed " .. objectId)
    end)
```

## Shown in recipes

- `Event.List()`: Returns the sorted names of native events that currently have at least one subscription. See recipe "List the events something listens to".
