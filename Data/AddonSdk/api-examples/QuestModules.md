# QuestModules

QuestModules are the quest catalog's module files in four folders: "official" (shipped), "mine"
(the player's), "community" (sent by the launcher) and "outbox" (actions waiting to be sent). List a
folder, read a file's text, or read every module's header fields on a worker thread.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Fetch new community modules

Functions that ask the launcher for new community modules and tell when the folder changed.

Changes game state. Uses `QuestModules.RequestCommunitySync`, `QuestModules.GetRevision`, `QuestModules.ReloadFiles`.

```lua
local revisionBefore = nil

local function RequestSync()
    revisionBefore = QuestModules.GetRevision()
    return QuestModules.RequestCommunitySync() -- the launcher checks at most once a minute
end

local function SyncArrived()
    return revisionBefore ~= nil and QuestModules.GetRevision() ~= revisionBefore
end

local function AfterExternalEdit()
    return QuestModules.ReloadFiles()
end
```

### List and read module files

The shipped module files, the first single module's size, whether packs can be read, and the revision.

Read-only. Uses `QuestModules.List`, `QuestModules.Read`, `QuestModules.ContentAccess`, `QuestModules.IsOfficialWritable`, `QuestModules.GetRevision`.

```lua
local files, reason = QuestModules.List("official")
local sample = "no single module"
for _, file in ipairs(files or {}) do
    if file.name:sub(-5) == ".json" then
        local text, failure = QuestModules.Read("official", file.name)
        sample = string.format("%s: %s", file.name, text and (#text .. " bytes") or tostring(failure))
        break
    end
end
log(string.format("Quest modules: %d official files (%s), packs %s, official writable %s, revision %d; %s",
    files and #files or 0, tostring(reason), QuestModules.ContentAccess(), tostring(QuestModules.IsOfficialWritable()),
    QuestModules.GetRevision(), sample))
```

### Read every module's header

A step function that reads the header fields of the player's modules on a worker thread and returns them when done.

Changes game state. Uses `QuestModules.ReadHeaders`, `QuestModules.TakeHeaders`.

```lua
local readId = nil

-- Call every update until it returns the headers or a reason.
local function ReadMyHeaders()
    if not readId then
        local reason
        readId, reason = QuestModules.ReadHeaders("mine")
        return nil, reason
    end
    local headers, reason = QuestModules.TakeHeaders(readId)
    if reason == "pending" then
        return nil
    end
    readId = nil
    return headers, reason -- each: name, parsed, id, kind, title, minLevel ...
end
```

## Functions

### `QuestModules.Delete(source, name)`

Removes one module file (.json).

```lua
-- Ask the player first.
local removed, reason = QuestModules.Delete(
    "mine", "my-quest.json")
```

### `QuestModules.Write(source, name, text)`

Writes one module file (.json, at most 256 KiB; an outbox action at most 16 KiB) through a temporary file, so a reader never sees half of it.

```lua
local json = QuestModules.Read("mine", "my-quest.json")
local written, reason = QuestModules.Write(
    "mine", "my-quest.json", json)
```

## Shown in recipes

- `QuestModules.List(source)`: Every module, pack and index file of a folder, sorted by name, at most 20000. See recipe "List and read module files".
- `QuestModules.Read(source, name)`: The whole text of one file, at most 8 MiB. See recipe "List and read module files".
- `QuestModules.ContentAccess()`: Whether protected packs can be read now. See recipe "List and read module files".
- `QuestModules.ReadHeaders(source)`: Starts reading the header fields of every module file (.json) of a folder on a worker thread, for a folder of single files (such as the player's folder). See recipe "Read every module's header".
- `QuestModules.TakeHeaders(id)`: The headers of a finished read, sorted by name, as a new list; the read is forgotten then. See recipe "Read every module's header".
- `QuestModules.IsOfficialWritable()`: Whether "official" may be written here; false in an installed client. See recipe "List and read module files".
- `QuestModules.ReloadFiles()`: Bumps the revision after files changed outside the game, so readers list them again. See recipe "Fetch new community modules".
- `QuestModules.RequestCommunitySync()`: Asks the launcher to send the queued actions and to look for new community modules. See recipe "Fetch new community modules".
- `QuestModules.GetRevision()`: Changes with every module write or removal, reload, Lua reload and launcher notice that the community folder changed. See recipe "Fetch new community modules".
