# Modes

Modes are the bot modes MinionCore runs: exactly one is active, the user picks it on the
panel's mode card and starts or stops MinionCore. An addon registers its own mode with
`Modes.Register` (an OnUpdate step, optional choices, settings and a section with its GUI)
and removes it in `OnUnload`. Any addon may read the state (`Modes.GetActive`,
`Modes.IsRunning`) and control it like the panel (`Modes.Select`, `Modes.Start`,
`Modes.Stop`); combat hints are only for the running mode's owner.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Choose, start and pause MinionCore

Functions that select a mode and a choice, start, pause and stop it, and change a published setting with its revision.

Changes game state. Uses `Modes.Select`, `Modes.Start`, `Modes.Stop`, `Modes.SetPaused`, `Modes.IsPaused`, `Modes.GetSettings`, `Modes.SetSetting`.

```lua
-- Select saves the choice like the picker; the request applies in the next update.
local function StartPlan(choiceId)
    if not Modes.Select("MinionCore:quest", choiceId) then -- such as "partyFollow"
        return false
    end
    return Modes.Start()
end

local function TogglePause()
    return Modes.SetPaused(not Modes.IsPaused())
end

local function StopBot()
    return Modes.Stop()
end

-- Settings change only against the revision just read; never replay a failed write.
local function SetModeSetting(modeId, key, value)
    local snapshot, reason = Modes.GetSettings(modeId)
    if not snapshot then
        return false, reason
    end
    local applied, why = Modes.SetSetting(modeId, key, value, snapshot.settingsRevision)
    return applied, why
end
```

### Read which mode runs and its settings

Every registered mode, the active one with its choice, run and pause state, combat permission, section visibility and published settings.

Read-only. Uses `Modes.List`, `Modes.GetActive`, `Modes.GetChoice`, `Modes.IsRunning`, `Modes.IsPaused`, `Modes.IsCombatAllowed`, `Modes.IsCombatHeld`, `Modes.IsSectionShown`, `Modes.GetSettings`, `Modes.GetTargetHint`.

```lua
local activeId, owner = Modes.GetActive()
log(string.format("Active mode: %s (%s), choice %s, running %s, paused %s, combat allowed %s, held %s, section shown %s",
    activeId, owner or "built-in", tostring(Modes.GetChoice()), tostring(Modes.IsRunning()), tostring(Modes.IsPaused()),
    tostring(Modes.IsCombatAllowed()), tostring(Modes.IsCombatHeld()), tostring(Modes.IsSectionShown(activeId))))
local names = {}
for _, mode in ipairs(Modes.List()) do
    names[#names + 1] = mode.name .. (mode.choices and (" (" .. #mode.choices .. " choices)") or "")
end
log("Modes: " .. table.concat(names, ", "))
local snapshot, reason = Modes.GetSettings(activeId) -- nil for a mode without settings
if snapshot then
    for _, setting in ipairs(snapshot.settings) do
        log(string.format("%s = %s", setting.label, tostring(setting.value)))
    end
else
    log("No settings: " .. tostring(reason))
end
local target = Target.Get()
if target then
    log("Hint on target: " .. tostring(Modes.GetTargetHint(target)))
end
```

### Register a bot mode with choices

A mode with two picker choices, a setting, a section in the panel, a combat hold while it talks and an avoided target; removed on unload.

Changes game state. Uses `Modes.Register`, `Modes.SetChoices`, `Modes.GetChoice`, `Modes.HoldCombat`, `Modes.SetTargetHint`, `Modes.Unregister`, `Items.GetItemIconId`.

```lua
local settings = { careful = true }

local function GatherStep()
    -- One step per update; return quickly. While talking, keep the routine from fighting.
    local talking = Player.HasCondition("OccupiedInEvent")
    Modes.HoldCombat(talking)
    local target = Target.Get()
    if target and settings.careful and target.Level and target.Level > Entities.GetPlayer().Level + 5 then
        Modes.SetTargetHint(target, "avoid") -- ended automatically when the mode stops
    end
    if Modes.GetChoice(_ADDON .. ":gather") == "fish" then
        -- fishing work
    end
end

function OnLoad()
    Modes.Register({
        id = "gather", name = "Gather", description = "Gathers what the list needs.", icon = Icons.Seedling,
        group = "My pack", -- the heading its tiles stand under in the picker
        OnUpdate = GatherStep,
        OnStop = function() log("Gather stopped") end,
        settings = { { id = "careful", label = "Avoid strong enemies", type = "boolean" } },
        GetSetting = function(key) return settings[key] end,
        SetSetting = function(key, value) settings[key] = value return true end,
        section = { title = "Gather", OnDraw = function() GUI.Text("List: 3 items") end },
    })
    -- Choices replace the mode's tile in the picker and take its group.
    -- image = "images/mine.png" would show a PNG of the addon (best 64 x 64) instead of icon and iconId.
    Modes.SetChoices("gather", {
        { id = "mine", name = "Mining", iconId = Items.GetItemIconId(5111), background = 0xFF24364A }, -- Iron Ore's picture
        { id = "fish", name = "Fishing", icon = Icons.Water, color = "blue" },
    })
end

function OnUnload()
    Modes.Unregister("gather") -- stops it when it runs
end
```

## Functions

### `Modes.Register(definition)`

Registers or refreshes one of the calling addon's modes.

```lua
Modes.Register({
    id = "mymode", name = "My mode",
    OnUpdate = function()
        -- one step of the mode
    end,
})
```

## Shown in recipes

- `Modes.Unregister(id)`: See recipe "Register a bot mode with choices".
- `Modes.List()`: See recipe "Read which mode runs and its settings".
- `Modes.GetSettings(modeId)`: Reads the mode's published settings through private owner callbacks. See recipe "Choose, start and pause MinionCore".
- `Modes.SetSetting(modeId, key, value, expectedSettingsRevision)`: Checks the current state token and validates type, finite bounds and step before calling the owner's setter. See recipe "Choose, start and pause MinionCore".
- `Modes.GetActive()`: The mode Start would run. See recipe "Read which mode runs and its settings".
- `Modes.Select(id, choice)`: Chooses the active mode and saves it, as the mode picker does; with `choice` also one of the mode's choices (a MinionCore plan, such as Modes.Select("MinionCore:quest", "partyFollow")). See recipe "Choose, start and pause MinionCore".
- `Modes.SetChoices(id, choices)`: Replaces the picker choices of the caller's own mode; the picker shows them instead of the mode's tile. See recipe "Register a bot mode with choices".
- `Modes.GetChoice(id)`: The chosen entry of a mode with choices: the saved one while it is listed (or while nothing is listed yet), else the first listed one. See recipe "Read which mode runs and its settings".
- `Modes.Start()`: Starts MinionCore, as the Start button does. See recipe "Choose, start and pause MinionCore".
- `Modes.Stop()`: Stops the running mode in the next update, like the player's Stop button. See recipe "Choose, start and pause MinionCore".
- `Modes.IsRunning()`: See recipe "Read which mode runs and its settings".
- `Modes.IsPaused()`: Whether the running bot is paused (the panel's debug pause, or an agent's). See recipe "Choose, start and pause MinionCore".
- `Modes.SetPaused(paused)`: Pauses or continues the running bot, as the panel's pause does (the mode's OnPause / OnResume follow). See recipe "Choose, start and pause MinionCore".
- `Modes.IsCombatAllowed()`: True while MinionCore runs, the running mode allows combat and does not hold it. See recipe "Read which mode runs and its settings".
- `Modes.IsSectionShown(modeId)`: Whether a mode's section shows now: the mode is chosen and its section is open in the panel, in its own window, or the compact view in the bar's drawer. See recipe "Read which mode runs and its settings".
- `Modes.HoldCombat(held)`: Pauses or resumes the combat routine's updates without stopping it, for example while the mode talks to an NPC. See recipe "Register a bot mode with choices".
- `Modes.IsCombatHeld()`: Whether the running mode holds the combat routine (Modes.HoldCombat). See recipe "Read which mode runs and its settings".
- `Modes.SetTargetHint(target, hint)`: Marks a target for combat: "avoid" (do not attack) or "prefer" (attack first); nil removes the mark. See recipe "Register a bot mode with choices".
- `Modes.GetTargetHint(target)`: See recipe "Read which mode runs and its settings".

## No example yet

- `Api.Modes.SectionTool.OnClick()`: Runs in the panel's draw, as OnDraw does.
