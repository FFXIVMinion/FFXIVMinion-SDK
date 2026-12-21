-- A custom bot mode in the MinionCore panel: a tile in the mode picker with
-- two choices, settings drawn in the panel with the built-in row style
-- (SettingRows), saved per character, and published for agents. Its tool row
-- opens the points window; the Laps row has an icon button.
local Settings = BotModeExample.Settings
local Walk = BotModeExample.Walk
local Points = BotModeExample.Points

local MODE_ID = "walk"
-- The host qualifies the mode's ID with the addon's name.
local QUALIFIED_ID = _ADDON .. ":" .. MODE_ID
local CHARACTER_CHECK_MS = 1000

local LABEL_PAUSE = "Pause at each point"
local LABEL_DISTANCE = "Distance (yalms)"
local LABEL_DIRECTION = "Direction"
local LABEL_STATE = "State"
local LABEL_LAPS = "Laps"
-- Every row's label, for one shared label column. Made once, not per frame.
local ROW_LABELS = { LABEL_PAUSE, LABEL_DISTANCE, LABEL_DIRECTION, LABEL_STATE, LABEL_LAPS }

local nextCharacterCheck = 0

local function isRunning()
    return Modes.IsRunning() and Modes.GetActive() == QUALIFIED_ID
end

-- The section under the mode card ("panel"), in its own window ("window") or
-- in the bar's drawer ("bar"). Widgets only, never GUI.Begin or GUI.End.
local function drawSection(view)
    local column = SettingRows.Column(ROW_LABELS)
    local status, laps = Walk.Status()
    if view == "bar" then
        SettingRows.Status("state", LABEL_STATE, status, column)
        return
    end
    -- Settings take effect at the next start, so they are locked while it runs.
    local editable = not isRunning() and Settings.HasCharacter()
    local changed, value = SettingRows.Switch("pause", LABEL_PAUSE, Settings.Get("pause"), column, editable)
    if changed then
        Settings.Set("pause", value)
    end
    changed, value = SettingRows.Number("distance", LABEL_DISTANCE, Settings.Get("distance"), column, Settings.MIN_DISTANCE, Settings.MAX_DISTANCE, 1, editable)
    if changed then
        Settings.Set("distance", value)
    end
    changed, value = SettingRows.Choice("direction", LABEL_DIRECTION, Settings.DIRECTIONS, Settings.Get("direction"), column, editable)
    if changed then
        Settings.Set("direction", value)
    end
    SettingRows.Status("state", LABEL_STATE, status, column)
    SettingRows.Status("laps", LABEL_LAPS, tostring(laps), column)
    -- One icon in the free slot at the row's right end.
    if SettingRows.IconButton(Icons.ArrowsRotate, "Reset laps") then
        Walk.ResetLaps()
    end
end

function OnLoad()
    if not (SettingRows and SettingRows.IconButton) then
        error("BotModeExample needs API-Lib's SettingRows; update the client")
    end
    Settings.Open()
    Points.Register()
    local registered = Modes.Register({
        id = MODE_ID,
        name = "Walk example",
        description = "Walks between points near where it starts.",
        icon = Icons.PersonRunning,
        -- The heading its tiles stand under in the picker; the choices below
        -- take it from here. Plans registered with the same group join them.
        group = "Walk example",
        -- It only walks; the combat routine never runs while it is active.
        allowsCombat = false,
        OnStart = function()
            Walk.Start(Modes.GetChoice(QUALIFIED_ID))
        end,
        OnUpdate = function()
            Walk.Update(MonotonicNow())
        end,
        OnStop = Walk.Stop,
        OnPause = Walk.Pause,
        OnResume = Walk.Resume,
        section = {
            title = "Walk example", icon = Icons.PersonRunning, bar = true, OnDraw = drawSection,
            -- The tool row above the section: the host shows or hides the
            -- addon's own window and lights the icon while it shows.
            tools = { { icon = Icons.Map, tooltip = "Walk points", panel = Points.PANEL_ID } },
        },
        -- Published for agents and other addons (Modes.GetSettings / SetSetting).
        settings = {
            { id = "pause", label = LABEL_PAUSE, type = "boolean" },
            { id = "distance", label = LABEL_DISTANCE, type = "number", min = Settings.MIN_DISTANCE, max = Settings.MAX_DISTANCE, step = 1 },
            { id = "direction", label = "Direction (1 North, 2 East, 3 South, 4 West)", type = "number", min = 1, max = #Settings.DIRECTIONS, step = 1 },
        },
        GetSetting = function(key)
            return Settings.Get(key)
        end,
        SetSetting = function(key, value)
            return not isRunning() and Settings.Set(key, value)
        end,
    })
    if not registered then
        Alerts.Show("Walk example: no free mode slot", Alerts.Severity.Error, nil, true)
        return
    end
    -- The picker shows these tiles instead of the mode's own; the host saves the
    -- choice. Each has its own glyph color (an IconColors name).
    Modes.SetChoices(MODE_ID, {
        { id = "line", name = "Back and forth", description = "Walks to one point and back.", icon = Icons.Route, color = "green" },
        { id = "square", name = "Square", description = "Walks around a square.", icon = Icons.ArrowsSpin, color = "blue" },
    })
end

-- Every update: which character the settings belong to, once a second.
function OnUpdate()
    local now = MonotonicNow()
    if now < nextCharacterCheck then
        return
    end
    nextCharacterCheck = now + CHARACTER_CHECK_MS
    local player = Entities.GetPlayer()
    Settings.UseCharacter(player and player.ContentId)
end

-- Drawn updates only: the points window, while it shows.
function OnRender()
    Points.Draw()
end

-- The host drops the mode without calling OnStop when the addon unloads, so
-- stop walking here.
function OnUnload(reason)
    Walk.Stop()
    Settings.Close()
end
