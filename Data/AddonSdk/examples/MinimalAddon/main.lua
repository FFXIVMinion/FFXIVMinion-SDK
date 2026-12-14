-- The smallest useful addon: the four lifecycle callbacks, a timer in
-- OnUpdate and a diagnostic state an agent can read.

local REPORT_EVERY_MS = 5000

local loadedAt = 0
local nextReportAt = 0
local reports = 0

function OnLoad()
    loadedAt = MonotonicNow()
    nextReportAt = loadedAt + REPORT_EVERY_MS
    Alerts.Show("MinimalAddon loaded", Alerts.Severity.Success, 3)
end

-- Every game update, also while the game is minimized. Keep it cheap: no
-- tables per update, work on a timer.
function OnUpdate()
    local now = MonotonicNow()
    if now < nextReportAt then
        return
    end
    nextReportAt = now + REPORT_EVERY_MS
    reports = reports + 1
    local player = Entities.GetPlayer()
    local where = "no character"
    if player then
        local x, _, z = player:GetPosition()
        if x then
            where = string.format("%.1f, %.1f", x, z)
        end
    end
    -- Agents read this through the launcher (minion_addon_observations).
    Addon.SetState("status", "running", "alive", {
        seconds = tostring(math.floor((now - loadedAt) / 1000)),
        reports = tostring(reports),
        position = where,
    })
end

-- Drawn updates only, inside the UI frame. This addon draws nothing.
function OnRender()
end

-- reason: runtime_unload, lua_reload, addon_unload, addon_reload, disabled
-- or load_failed. Release what the addon started; alerts vanish by themselves.
function OnUnload(reason)
    reports = 0
end
