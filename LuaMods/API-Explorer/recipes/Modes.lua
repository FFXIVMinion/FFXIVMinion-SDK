-- Modes and Routines recipes: several calls doing one task, for the Recipes
-- sections and the generated api-examples files. Registering, selecting,
-- starting and stopping are functions you call.
do
ApiExplorerRegistry.AddRecipes("Modes", [[
Modes are the bot modes MinionCore runs: exactly one is active, the user picks it on the
panel's mode card and starts or stops MinionCore. An addon registers its own mode with
`Modes.Register` (an OnUpdate step, optional choices, settings and a section with its GUI)
and removes it in `OnUnload`. Any addon may read the state (`Modes.GetActive`,
`Modes.IsRunning`) and control it like the panel (`Modes.Select`, `Modes.Start`,
`Modes.Stop`); combat hints are only for the running mode's owner.]], {
    {
        id = "ModeStatus",
        title = "Read which mode runs and its settings",
        summary = "Every registered mode, the active one with its choice, run and pause state, combat permission, section visibility and published settings.",
        uses = { "Modes.List", "Modes.GetActive", "Modes.GetChoice", "Modes.IsRunning", "Modes.IsPaused",
            "Modes.IsCombatAllowed", "Modes.IsCombatHeld", "Modes.IsSectionShown", "Modes.GetSettings",
            "Modes.GetTargetHint" },
        safe = true,
        expect = "^Active mode: %S+",
        example = [[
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
end]],
    },
    {
        id = "BotMode",
        title = "Register a bot mode with choices",
        summary = "A mode with two picker choices, a setting, a section in the panel, a combat hold while it talks and an avoided target; removed on unload.",
        uses = { "Modes.Register", "Modes.SetChoices", "Modes.GetChoice", "Modes.HoldCombat", "Modes.SetTargetHint",
            "Modes.Unregister", "Items.GetItemIconId" },
        example = [[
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
end]],
    },
    {
        id = "ControlMode",
        title = "Choose, start and pause MinionCore",
        summary = "Functions that select a mode and a choice, start, pause and stop it, and change a published setting with its revision.",
        uses = { "Modes.Select", "Modes.Start", "Modes.Stop", "Modes.SetPaused", "Modes.IsPaused", "Modes.GetSettings",
            "Modes.SetSetting" },
        example = [[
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
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Routines", [[
Routines are the combat routines MinionCore runs beside the active mode: the user picks one
per job (and one for PvP areas), and it runs while MinionCore runs and the mode allows combat.
An addon registers a Lua routine with `Routines.Register` (OnUpdate, the jobs it covers and
toggle chips); data routines are JSON run by MinionCore's engine. Most tasks start with
`Routines.GetActive` and `Routines.List`; `Routines.Select` and `Routines.SetToggle` act like the
panel.]], {
    {
        id = "RoutineStatus",
        title = "Read the routine for this job and its toggles",
        summary = "The routine the current job runs, whether it runs now, its toggle values, how many routines fit this job, and a readable routine's JSON size.",
        uses = { "Routines.GetActive", "Routines.IsActive", "Routines.List", "Routines.GetToggle", "Routines.GetData" },
        safe = true,
        needs = "character",
        expect = "^Routine for this job: ",
        example = [[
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
log(string.format("%d routines fit this job; toggles: %s", fits, table.concat(toggles, ", ")))]],
    },
    {
        id = "LuaRoutine",
        title = "Register a combat routine with a toggle",
        summary = "A Lua routine for one job with an AoE toggle chip, its update step, and removal on unload.",
        uses = { "Routines.Register", "Routines.GetToggle", "Routines.Unregister" },
        example = [[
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
end]],
    },
    {
        id = "RoutineAvoidance",
        title = "Protect a cast from danger avoidance",
        summary = "A caster's step that starts only casts which end before the dodge must walk, and lets one important cast end whatever comes.",
        uses = { "Routines.SetAvoidance", "Routines.GetAvoidance" },
        example = [[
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
end]],
    },
    {
        id = "PickRoutine",
        title = "Choose a routine and set its toggle",
        summary = "Functions that select the routine for a job, as the panel's picker, and switch one of its toggles.",
        uses = { "Routines.Select", "Routines.SetToggle" },
        example = [[
-- Takes effect in the next update; nil routineId goes back to the default.
local function UseRoutine(classJobId, routineId)
    return Routines.Select(classJobId, routineId, false)
end

local function SetAoe(routineId, enabled)
    return Routines.SetToggle(routineId, "aoe", enabled)
end]],
    },
    {
        id = "UserFiles",
        title = "Copy a routine into the user's files",
        summary = "Duplicate a data routine into the CombatRoutines folder, read it back, and reread the folder after outside edits.",
        uses = { "Routines.Duplicate", "Routines.GetData", "Routines.ReloadFiles", "Routines.RegisterEngine" },
        example = [[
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
end]],
    },
})
end
