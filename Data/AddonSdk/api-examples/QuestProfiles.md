# QuestProfiles

QuestProfiles are MinionCore's quest profiles: JSON documents that addons register and the player
keeps as files in the QuestProfiles folder. They work like Plans: List with rights, GetData for the
text, and GetRevision to decode again only after a change.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Leave the retainers to your addon while your plan runs

A plan that turns MinionCore's own retainer visits off, and only while it runs; started by the player's button.

Changes game state. Uses `QuestProfiles.Register`, `QuestProfiles.Unregister`, `Routines.CallEngine`.

```lua
local PLAN = "MyAddon.queue"

function OnLoad()
    -- globalOverwatchOff: what MinionCore does not do by itself while this plan
    -- runs. Nothing to restore: the next plan has every entry again. All IDs:
    -- MinionCore.md, "Turning Global overwatch off".
    QuestProfiles.Register({
        id = PLAN,
        data = [[
{ "schema": 2, "id": "MyAddon.queue", "name": "My queue",
  "globalOverwatchOff": [ "retainers" ],
  "parts": [ { "id": "work", "title": "Work",
    "steps": [ { "id": "rest", "action": "wait", "seconds": 5 } ] } ] }
]],
        icon = Icons.Route, color = "green", group = "My pack",
    })
end

-- Call it from your Start queue button only: it starts MinionCore.
local function StartQueue()
    local reply, reason = Routines.CallEngine("plans", { op = "start", id = PLAN })
    if not (reply and reply.ok) then
        log("The queue did not start: " .. tostring(reply and (reply.why or reply.reason) or reason))
    end
end

function OnUnload()
    QuestProfiles.Unregister(PLAN)
end
```

### List the quest profiles

Every profile with its owner and rights, the first readable profile's size and the revision.

Read-only. Uses `QuestProfiles.List`, `QuestProfiles.GetData`, `QuestProfiles.GetRevision`.

```lua
local profiles = QuestProfiles.List()
local readable, sample = 0, "none readable"
for _, profile in ipairs(profiles) do
    if profile.readable then
        readable = readable + 1
        if readable == 1 then
            local json, reason = QuestProfiles.GetData(profile.id)
            sample = string.format("%s by %s (%s): %s", profile.id, profile.owner, profile.origin,
                json and (#json .. " bytes") or tostring(reason))
        end
    end
end
log(string.format("Quest profiles: %d profiles (%d readable), revision %d; %s", #profiles, readable,
    QuestProfiles.GetRevision(), sample))
```

### Register a plan under your own heading

A plan whose tile has its own glyph, colors and section in the mode picker; removed on unload.

Changes game state. Uses `QuestProfiles.Register`, `QuestProfiles.Unregister`.

```lua
local PLAN = "MyAddon.walk"

function OnLoad()
    local registered = QuestProfiles.Register({
        id = PLAN,
        data = [[
{ "schema": 2, "id": "MyAddon.walk", "name": "Walk demo",
  "parts": [ { "id": "walk", "title": "Walk and wait",
    "steps": [ { "id": "rest", "action": "wait", "seconds": 5 } ] } ] }
]],
        icon = Icons.Route, color = "green", background = 0xFF1F2D24,
        group = "My pack", -- modes and choices with this group stand in the same section
    })
    log("Walk demo registered: " .. tostring(registered)) -- false: another addon owns the ID, or a limit
end

function OnUnload()
    QuestProfiles.Unregister(PLAN)
end
```

### Reload edited profile files

A function to call after the player changed profile files outside the game.

Changes game state. Uses `QuestProfiles.ReloadFiles`.

```lua
local function AfterExternalEdit()
    return QuestProfiles.ReloadFiles() -- read again in the next update; GetRevision changes then
end
```

## Functions

### `QuestProfiles.Create(data, name)`

Saves text as a new profile file: a new profile, or one pasted from someone else.

```lua
local json = QuestProfiles.GetData("user:profile")
local id, reason = QuestProfiles.Create(json,
    "profile")
```

### `QuestProfiles.Delete(id)`

Deletes one of the player's profile files.

```lua
-- Ask the player first.
local deleted, reason = QuestProfiles.Delete("user:profile")
```

### `QuestProfiles.Duplicate(id, name)`

Copies a copyable profile into the player's QuestProfiles folder; protected text is copied without being handed to the caller.

```lua
local first = QuestProfiles.List()[1]
if first then
    local copyId, reason = QuestProfiles.Duplicate(first.id)
end
```

### `QuestProfiles.Register(definition)`

Registers or replaces one of the caller's profiles.

```lua
local first = QuestProfiles.List()[1]
local json = first and QuestProfiles.GetData(first.id)
if json then
    QuestProfiles.Register({
        id = "myAddon.example",
        data = json,
        allowCopy = true,
        icon = Icons.Route,
        color = "green",
        group = "My pack",
    })
end
```

### `QuestProfiles.SetData(id, data)`

Replaces the JSON of one of the player's profile files.

```lua
local id = "user:profile"
local json = QuestProfiles.GetData(id)
local saved, reason = QuestProfiles.SetData(id, json)
```

### `QuestProfiles.Unregister(id)`

Removes one of the caller's quest profiles.

```lua
QuestProfiles.Unregister("myAddon.example")
```

## Shown in recipes

- `QuestProfiles.List()`: Every profile, as metadata. See recipe "List the quest profiles".
- `QuestProfiles.GetData(id)`: The JSON of a profile the caller may read. See recipe "List the quest profiles".
- `QuestProfiles.ReloadFiles()`: Reads the QuestProfiles folder again in the next update, after the player changed files outside the game. See recipe "Reload edited profile files".
- `QuestProfiles.GetRevision()`: Bumped by every registration and file change, and when MinionCore's engine registers or leaves (it changes who reads protected text), so readers decode profiles again only then. See recipe "List the quest profiles".
