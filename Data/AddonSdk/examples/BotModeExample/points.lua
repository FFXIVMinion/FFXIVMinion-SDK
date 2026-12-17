-- A tool window of the mode: the points of the current walk. The mode's tool
-- row (section.tools in main.lua) shows and hides it; the host lights the
-- tool while it shows. Registered as a sidebar panel, it is listed under the
-- sidebar's "All windows" but stays off the strip until the player pins it.
local Points = {}
BotModeExample.Points = Points

local Walk = BotModeExample.Walk

Points.PANEL_ID = "BotModeExample.points"

-- Row labels, made once: "Point 1" to "Point 4" (a square has four corners).
local LABELS = { "Point 1", "Point 2", "Point 3", "Point 4" }
local TITLE = Icons.Map .. "  Walk points###" .. Points.PANEL_ID
-- The point walked to, in the profile accent (ImGuiCol.CheckMark), as 0xAARRGGBB.
local function accent()
    local red, green, blue = GUI.GetStyleColorVec4(ImGuiCol.CheckMark)
    return 0xFF000000 + math.floor(red * 255 + 0.5) * 65536 + math.floor(green * 255 + 0.5) * 256 + math.floor(blue * 255 + 0.5)
end

function Points.Register()
    RegisterSidebarPanel({ id = Points.PANEL_ID, title = "Walk points", icon = Icons.Map })
end

-- Drawn updates only, while the panel shows.
function Points.Draw()
    if not IsSidebarPanelVisible(Points.PANEL_ID) then
        return
    end
    local frame = GUI.GetFrameHeight()
    GUI.SetNextWindowSize(frame * 14, frame * 7, ImGuiCond.FirstUseEver)
    -- Closed: the binding already ended the window, so only hide the panel.
    local open, visible = GUI.Begin(TITLE, true)
    if not open then
        SetSidebarPanelVisible(Points.PANEL_ID, false)
        return
    end
    if visible then
        local texts, count, target = Walk.Points()
        if count == 0 then
            GUI.TextDisabled("No points yet")
        else
            local column = SettingRows.Column(LABELS)
            for index = 1, count do
                SettingRows.Status(index, LABELS[index], texts[index], column, nil, index == target and accent() or nil)
            end
        end
    end
    GUI.End()
end
