# Routines

Routines are the combat routines MinionCore runs beside the active mode: the user picks one
per job (and one for PvP areas), and it runs while MinionCore runs and the mode allows combat.
An addon registers a Lua routine with `Routines.Register` (OnUpdate, the jobs it covers and
toggle chips); data routines are JSON run by MinionCore's engine. Most tasks start with
`Routines.GetActive` and `Routines.List`; `Routines.Select` and `Routines.SetToggle` act like the
panel.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Choose a routine and set its toggle

Functions that select the routine for a job, as the panel's picker, and switch one of its toggles.

Changes game state. Uses `Routines.Select`, `Routines.SetToggle`.

```lua
-- Takes effect in the next update; nil routineId goes back to the default.
local function UseRoutine(classJobId, routineId)
    return Routines.Select(classJobId, routineId, false)
end

local function SetAoe(routineId, enabled)
    return Routines.SetToggle(routineId, "aoe", enabled)
end
```

### Copy a routine into the user's files

Duplicate a data routine into the CombatRoutines folder, read it back, and reread the folder after outside edits.

Changes game state. Uses `Routines.Duplicate`, `Routines.GetData`, `Routines.ReloadFiles`, `Routines.RegisterEngine`.

```lua
-- The copy is editable and appears in the next update as "user:<path>".
local function CopyRoutine(routineId, fileName)
    local copyId, reason = Routines.Duplicate(routineId, fileName)
    if not copyId then
        return nil, reason -- unknown, code (a Lua routine), protected or writeFailed
    end
    return copyId
end

-- Later: the JSON of the copy, or why it cannot be read.
local function ReadRoutine(copyId)
    return Routines.GetData(copyId)
end

-- After the player edited files in CombatRoutines outside the game.
local function RescanFiles()
    return Routines.ReloadFiles()
end

-- Only the addon named MinionCore may register the engine that runs data routines.
local function RegisterEngine(engine)
    return Routines.RegisterEngine(engine) -- engine: Describe and OnUpdate at least (Api.Routines.Engine)
end
```

### Protect a cast from danger avoidance

A caster's step that starts only casts which end before the dodge must walk, and lets one important cast end whatever comes.

Changes game state. Uses `Routines.SetAvoidance`, `Routines.GetAvoidance`.

```lua
local BIG_CAST = 162 -- Flare: worth a hit; every other cast may be cut
local castAction = nil

local function CasterStep()
    local player, target = Entities.GetPlayer(), Target.Get()
    if not player or not target then
        return
    end
    castAction = castAction or Actions.GetAction(ActionType.Action, BIG_CAST)
    local casting, actionId = player:GetCastInfo()
    Routines.SetAvoidance(casting and actionId == BIG_CAST and "finishCasts" or "on") -- "off": no dodging at all
    local _, dodge, castBudget = Routines.GetAvoidance()
    local castSeconds = (castAction and castAction.AdjustedCastTime or 0) / 1000
    local fits = dodge ~= "walking" and (not castBudget or castSeconds <= castBudget)
    if fits and castAction and castAction:GetUseStatus(target) == 0 then
        Actions.Use(ActionType.Action, BIG_CAST, target)
    end
end

function OnLoad()
    Routines.Register({ id = "myaddon.blm", name = "Black Mage", jobs = { 7, 25 }, OnUpdate = CasterStep })
end
```

### Read the routine for this job and its toggles

The routine the current job runs, whether it runs now, its toggle values, how many routines fit this job, and a readable routine's JSON size.

Read-only; needs a character in game. Uses `Routines.GetActive`, `Routines.IsActive`, `Routines.List`, `Routines.GetToggle`, `Routines.GetData`.

```lua
local activeId, owner = Routines.GetActive()
log(string.format("Routine for this job: %s from %s, running %s", tostring(activeId), tostring(owner),
    tostring(activeId and Routines.IsActive(activeId))))
local fits, toggles = 0, {}
for _, routine in ipairs(Routines.List()) do
    if routine.supportsCurrentJob then
        fits = fits + 1
    end
    if routine.id == activeId then
        for _, toggle in ipairs(routine.toggles) do
            toggles[#toggles + 1] = toggle.label .. "=" .. tostring(Routines.GetToggle(routine.id, toggle.id))
        end
        if routine.readable then
            local data = Routines.GetData(routine.id)
            log("Its JSON: " .. #(data or "") .. " bytes")
        end
    end
end
log(string.format("%d routines fit this job; toggles: %s", fits, table.concat(toggles, ", ")))
```

### Register a combat routine with a toggle

A Lua routine for one job with an AoE toggle chip, its update step, and removal on unload.

Changes game state. Uses `Routines.Register`, `Routines.GetToggle`, `Routines.Unregister`.

```lua
local ROUTINE = "myaddon.whm"

local function WhiteMageStep()
    local useAoe = Routines.GetToggle(ROUTINE, "aoe")
    local target = Target.Get()
    if not target then
        return
    end
    -- Choose and use one action per update (see the Combat and Actions recipes).
    local x, _, z = target:GetPosition()
    if useAoe and x and Combat.CountInCircle(x, z, 5) >= 3 then
        Actions.Use(ActionType.Action, 25860, target) -- Holy III
    end
end

function OnLoad()
    Routines.Register({
        id = ROUTINE, name = "White Mage basics", icon = "Heart", jobs = { 6, 24 }, -- Conjurer and White Mage
        tags = { "leveling" },
        toggles = { { id = "aoe", label = "AoE", tooltip = "Use area spells", default = true } },
        OnUpdate = WhiteMageStep,
    })
end

function OnUnload()
    Routines.Unregister(ROUTINE)
end
```

## Functions

### `Routines.CallEngine(surface, request)`

Asks the combat engine (MinionCore) one question of a public surface.

```lua
local reply, reason = Routines.CallEngine(
    "automatedReactions", { op = "get" })
```

### `Routines.Delete(id)`

Deletes a user file.

```lua
-- Ask the player first.
local deleted, reason = Routines.Delete("user:My routine")
```

### `Routines.Register(definition)`

Registers or refreshes one of the calling addon's routines.

```lua
Routines.Register({
    id = "my.routine", name = "My routine",
    OnUpdate = function()
        -- use actions here
    end,
})
```

### `Routines.SetData(id, data)`

Replaces the JSON of a user file.

```lua
local data = Routines.GetData("user:My routine")
local saved, reason =
    Routines.SetData("user:My routine", data)
```

## Shown in recipes

- `Routines.Unregister(id)`: See recipe "Register a combat routine with a toggle".
- `Routines.GetActive()`: The routine for the current job in the current PvE or PvP area: the user's choice, else MinionCore's own routine, else the first registered one. See recipe "Read the routine for this job and its toggles".
- `Routines.IsActive(id)`: True while MinionCore runs and this routine is started. See recipe "Read the routine for this job and its toggles".
- `Routines.Select(classJobId, routineId, pvp)`: Chooses the routine for a job and saves it, as the panel's routine picker does. See recipe "Choose a routine and set its toggle".
- `Routines.GetToggle(routineId, toggleId)`: See recipe "Read the routine for this job and its toggles".
- `Routines.SetToggle(routineId, toggleId, value)`: Sets and saves a toggle, as clicking its chip in the panel does. See recipe "Choose a routine and set its toggle".
- `Routines.SetAvoidance(avoidance)`: How MinionCore's danger avoidance moves the player while the calling addon's routine runs: "on" (the default) cuts a cast that would end too late, "finishCasts" lets every cast under way end first, "off" moves the player for no danger at all (no dodge, no fight plan place, no turn away from a gaze, no stop for Pyretic). See recipe "Protect a cast from danger avoidance".
- `Routines.GetAvoidance()`: The avoidance in force and what MinionCore's dodge does now. See recipe "Protect a cast from danger avoidance".
- `Routines.List()`: Metadata of every registered routine (never callbacks or another addon's data). See recipe "Read the routine for this job and its toggles".
- `Routines.RegisterEngine(engine)`: Registers the engine for data routines and user files. See recipe "Copy a routine into the user's files".
- `Routines.GetData(id)`: The JSON of a data routine the caller may read. See recipe "Copy a routine into the user's files".
- `Routines.Duplicate(id, fileName)`: Copies a data routine into the user's CombatRoutines folder, in the folder of its first job's abbreviation. See recipe "Copy a routine into the user's files".
- `Routines.ReloadFiles()`: Reads the CombatRoutines folder again in the next update, after the player changed files outside the game. See recipe "Copy a routine into the user's files".
