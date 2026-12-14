-- A window in the sidebar: the character's position and the target, a
-- switch saved in the addon's own database, and a button.

local PANEL_ID = "SidePanelExample"

local database = nil
local showTarget = true

-- One saved value: a key/value table in this addon's LocalDB. Read once in
-- OnLoad, written only when the value changes.
local function openSettings()
    database = LocalDB.Open("settings")
    database:Execute("CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
    local statement = database:Prepare("SELECT value FROM settings WHERE key = ?")
    statement:Bind(1, "showTarget")
    if statement:Step() then
        showTarget = statement:GetValue(1) == "true"
    end
    statement:Close()
end

local function saveShowTarget()
    database:Execute("INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)", "showTarget", tostring(showTarget))
end

function OnLoad()
    openSettings()
    -- The player opens the window from the sidebar entry.
    RegisterSidebarPanel({ id = PANEL_ID, title = "Side panel example", tooltip = "Position and target", icon = Icons.Compass })
end

local function drawBody()
    local player = Entities.GetPlayer()
    local x, y, z
    if player then
        x, y, z = player:GetPosition()
    end
    if x then
        GUI.Text(string.format("%s  %.1f, %.1f, %.1f", player.Name or "", x, y, z))
        if GUI.Button("Copy position") then
            GUI.SetClipboardText(string.format("%.2f, %.2f, %.2f", x, y, z))
        end
    else
        GUI.TextDisabled("No character")
    end

    GUI.Separator()
    local changed
    showTarget, changed = GUI.Checkbox("Show target", showTarget)
    if changed then
        saveShowTarget()
    end
    if showTarget then
        local target = Target.Get()
        local tx, ty, tz
        if target then
            tx, ty, tz = target:GetPosition()
        end
        if tx and x then
            local distance = math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2 + (tz - z) ^ 2)
            GUI.Text(string.format("%s  %.1f yalms", target.Name or "", distance))
        else
            GUI.TextDisabled("No target")
        end
    end
end

-- Drawn updates only. The window shows while the sidebar panel is visible.
function OnRender()
    if not IsSidebarPanelVisible(PANEL_ID) then
        return
    end
    local frame = GUI.GetFrameHeight()
    GUI.SetNextWindowSize(frame * 14, frame * 6, ImGuiCond.FirstUseEver)
    -- With a close button GUI.Begin returns open, visible. Closed: the
    -- binding already ended the window, so only hide the panel.
    local open, visible = GUI.Begin("Side panel example###" .. PANEL_ID, true)
    if not open then
        SetSidebarPanelVisible(PANEL_ID, false)
        return
    end
    if visible then
        drawBody()
    end
    GUI.End()
end

function OnUnload(reason)
    if database then
        database:Close()
        database = nil
    end
end
