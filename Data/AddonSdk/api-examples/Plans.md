# Plans

Plans are MinionCore's fight plans: JSON documents per duty that addons register and the player
keeps as files in the FightPlans folder. `Plans.List` shows every plan with the caller's rights;
read the text with `GetData`, and decode again only when `GetRevision` changed.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### List the fight plans

Every plan with its owner and rights, the first readable plan's size and the revision.

Read-only. Uses `Plans.List`, `Plans.GetData`, `Plans.GetRevision`, `Plans.IsSourceWritable`.

```lua
local plans = Plans.List()
local readable, editable, sample = 0, 0, "none readable"
for _, plan in ipairs(plans) do
    if plan.editable then
        editable = editable + 1
    end
    if plan.readable then
        readable = readable + 1
        if readable == 1 then
            local json, reason = Plans.GetData(plan.id)
            sample = string.format("%s by %s: %s", plan.id, plan.owner, json and (#json .. " bytes") or tostring(reason))
        end
    end
end
log(string.format("Plans: %d plans (%d readable, %d editable), revision %d, shipped files writable %s; %s", #plans, readable,
    editable, Plans.GetRevision(), tostring(Plans.IsSourceWritable()), sample))
```

### Notice changed plans

A function that tells when plans changed, and one to call after the player edited plan files outside the game.

Changes game state. Uses `Plans.GetRevision`, `Plans.ReloadFiles`.

```lua
local seenRevision = nil

-- Call from OnUpdate; decode Plans.List and GetData again only when it returns true.
local function PlansChanged()
    local revision = Plans.GetRevision()
    if revision == seenRevision then
        return false
    end
    seenRevision = revision
    return true
end

local function AfterExternalEdit()
    return Plans.ReloadFiles() -- read again in the next update; the revision changes then
end
```

## Functions

### `Plans.Create(data, name)`

Saves text as a new plan file: a new plan, or one pasted from someone else.

```lua
local json = Plans.GetData("user:plan")
local id, reason = Plans.Create(json,
    "plan")
```

### `Plans.Delete(id)`

Deletes one of the player's plan files.

```lua
-- Ask the player first.
local deleted, reason = Plans.Delete("user:plan")
```

### `Plans.Duplicate(id, name)`

Copies a copyable plan into the player's FightPlans folder; protected text is copied without being handed to the caller.

```lua
local first = Plans.List()[1]
if first then
    local copyId, reason = Plans.Duplicate(first.id)
end
```

### `Plans.ListSource()`

The engine's shipped plan files (top-level ".lua" names, at most 256).

```lua
local names, reason = Plans.ListSource()
for _, name in ipairs(names or {}) do
    log(name)
end
```

### `Plans.ReadSource(name)`

The text of one shipped plan file, at most 8 MiB.

```lua
local names = Plans.ListSource() or {}
local text, reason = Plans.ReadSource(names[1] or "")
```

### `Plans.Register(definition)`

Registers or replaces one of the caller's plans.

```lua
local first = Plans.List()[1]
local json = first and Plans.GetData(first.id)
if json then
    Plans.Register({
        id = "myAddon.example",
        data = json,
        allowCopy = true,
    })
end
```

### `Plans.SetData(id, data)`

Replaces the JSON of one of the player's plan files.

```lua
local id = "user:plan"
local json = Plans.GetData(id)
local saved, reason = Plans.SetData(id, json)
```

### `Plans.Unregister(id)`

Removes one of the caller's fight plans.

```lua
Plans.Unregister("myAddon.example")
```

### `Plans.WriteSource(name, text)`

Replaces one existing shipped plan file (through a temporary file); no new files.

```lua
local name = (Plans.ListSource() or {})[1]
local text = name and Plans.ReadSource(name)
if text then
    local written, reason =
        Plans.WriteSource(name, text)
end
```

## Shown in recipes

- `Plans.List()`: Every plan, as metadata. See recipe "List the fight plans".
- `Plans.GetData(id)`: The JSON of a plan the caller may read. See recipe "List the fight plans".
- `Plans.ReloadFiles()`: Reads the FightPlans folder again in the next update, after the player changed files outside the game. See recipe "Notice changed plans".
- `Plans.IsSourceWritable()`: Whether the engine's shipped plan files can be written here. See recipe "List the fight plans".
- `Plans.GetRevision()`: Bumped by every registration and file change, and when MinionCore's engine registers or leaves (it changes who reads protected text), so readers decode plans again only then. See recipe "List the fight plans".
