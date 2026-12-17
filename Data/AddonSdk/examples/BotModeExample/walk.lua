-- The mode's work: walks between points near where it started, with the
-- navigation controller, and reports what it does. Harmless: it only walks.
--   "line":   the start and one point `distance` yalms in the chosen direction.
--   "square": four corners, `distance` yalms a side, turning right.
-- Every point is taken from the navigation mesh and must be reachable from the
-- start. When the wanted direction is not (a wall, a bridge's edge), the other
-- three directions are tried, then half the distance. Without any reachable
-- point, and when a walk fails, the mode stops with a message.
-- Every exit stops the controller: Stop (the mode stops or another starts),
-- Pause, a failure and the addon's unload.
local Walk = {}
BotModeExample.Walk = Walk

local Settings = BotModeExample.Settings

local PAUSE_MS = 2000
-- A point may move this far (yalms, horizontally) to land on the mesh.
local MAX_SHIFT = 2
-- SamplePosition's search radius (yalms); larger than MAX_SHIFT for slopes.
local SNAP_RADIUS = 4
-- Consecutive points closer than this (yalms) are refused: nothing to walk.
local MIN_LEG = 2

-- North is -Z in the game's world coordinates.
local HEADINGS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

local controller = nil
local points = {}
local pointCount = 0
-- One "x, y, z" text per chosen point, made once when the points are chosen,
-- for the points window.
local pointTexts = {}
local choice = nil
local target = 0
local laps = 0
local running = false
-- The start position, until the points are chosen.
local startX, startY, startZ = nil, nil, nil
-- MonotonicNow time of the next walk while pausing at a point, else nil.
local resumeAt = nil
-- Why walking ended, shown after the stop; nil for a plain stop.
local stopNote = nil
local status = "Stopped"

-- Publishes the state for agents (minion_addon_observations).
local function publish()
    Addon.SetState("walk", running and "running" or "stopped", status, { lap = tostring(laps), point = tostring(target) })
end

local function setStatus(text)
    if text == status then
        return
    end
    status = text
    publish()
end

-- Ends walking and asks the host to stop the mode; OnStop follows next update.
local function fail(text)
    running, resumeAt, stopNote = false, nil, text
    if controller and controller:IsActive() then
        controller:Stop()
    end
    setStatus(text)
    Alerts.Show("Walk example: " .. text, Alerts.Severity.Warning, 8)
    Modes.Stop()
end

local function walkTo(index)
    target = index
    local point = points[index]
    controller:NavigateTo(point[1], point[2], point[3])
    setStatus(string.format("Walking to point %d", index))
end

local function nextPoint()
    return target % pointCount + 1
end

-- The mesh point near (x, y, z) that a route from the start reaches, or nil.
local function onMesh(query, x, y, z, fromX, fromY, fromZ)
    local found, meshX, meshY, meshZ = query:SamplePosition(x, y, z, SNAP_RADIUS, fromX, fromY, fromZ)
    if not found or (meshX - x) ^ 2 + (meshZ - z) ^ 2 > MAX_SHIFT * MAX_SHIFT then
        return nil
    end
    return { meshX, meshY, meshZ }
end

local function farEnough(first, second)
    return (first[1] - second[1]) ^ 2 + (first[3] - second[3]) ^ 2 >= MIN_LEG * MIN_LEG
end

-- Fills `points` for one heading and distance; false when a point is off the
-- mesh, unreachable from the start, or too close to the one before.
local function tryLayout(query, start, heading, distance)
    local dx, dz = heading[1] * distance, heading[2] * distance
    -- Right of the heading: (dx, dz) turned a quarter clockwise seen from above.
    local rx, rz = -dz, dx
    local x, y, z = start[1], start[2], start[3]
    local wanted
    if choice == "square" then
        wanted = { { x + dx, z + dz }, { x + dx + rx, z + dz + rz }, { x + rx, z + rz } }
    else
        wanted = { { x + dx, z + dz } }
    end
    points[1] = start
    for index, spot in ipairs(wanted) do
        local point = onMesh(query, spot[1], y, spot[2], x, y, z)
        if not point or not farEnough(point, points[index]) then
            return false
        end
        points[index + 1] = point
    end
    pointCount = #wanted + 1
    for index = 1, pointCount do
        pointTexts[index] = string.format("%.1f, %.1f, %.1f", points[index][1], points[index][2], points[index][3])
    end
    for index = pointCount + 1, #pointTexts do
        pointTexts[index] = nil
    end
    return true
end

-- Chooses the points from the start position: the wanted direction and
-- distance first, then the other directions, then half the distance.
local function choosePoints()
    local query = controller:GetQuery()
    local start = onMesh(query, startX, startY, startZ)
    if not start then
        return false
    end
    local distance = Settings.Get("distance")
    local shorter = math.max(Settings.MIN_DISTANCE, math.ceil(distance / 2))
    local direction = Settings.Get("direction")
    for _, length in ipairs({ distance, shorter }) do
        for turn = 0, 3 do
            if tryLayout(query, start, HEADINGS[(direction - 1 + turn) % 4 + 1], length) then
                return true
            end
        end
        if shorter == distance then
            break
        end
    end
    return false
end

---Starts walking from the player's position. The points are chosen in the
---next updates, once the navigation mesh is ready.
---@param picked string? "line" or "square" (Modes.GetChoice).
function Walk.Start(picked)
    running, laps, target, pointCount, resumeAt, stopNote = true, 0, 0, 0, nil, nil
    choice = picked
    local player = Entities.GetPlayer()
    startX, startY, startZ = nil, nil, nil
    if player then
        startX, startY, startZ = player:GetPosition()
    end
    if not startX then
        fail("No character position")
        return
    end
    setStatus("Waiting for navigation")
end

---Every update while the mode runs.
---@param now number MonotonicNow().
function Walk.Update(now)
    if not running then
        return
    end
    if not controller then
        -- Nil while every navigation query of this addon is in use; ask again.
        controller = Navigation.CreateController({ TimeoutMs = 30000 })
        if not controller then
            return
        end
    end
    if pointCount == 0 then
        local ready, building, rebuilding = Navigation.GetState()
        if not ready or building or rebuilding then
            return
        end
        if not choosePoints() then
            fail("No reachable point near here. Move to open ground.")
            return
        end
        walkTo(2)
        return
    end
    if resumeAt then
        if now >= resumeAt then
            resumeAt = nil
            walkTo(nextPoint())
        end
        return
    end
    local state, reason = controller:Update()
    if state == "Arrived" then
        -- A lap ends only when the character is back at the start.
        if target == 1 then
            laps = laps + 1
        end
        if Settings.Get("pause") then
            resumeAt = now + PAUSE_MS
            setStatus(string.format("Pausing at point %d", target))
        else
            walkTo(nextPoint())
        end
    elseif state == "Failed" or state == "Cancelled" then
        fail(string.format("No route to point %d (%s)", target, tostring(reason)))
    end
end

---Stops walking: the mode stopped, another mode started, or the addon unloads.
function Walk.Stop()
    running, resumeAt = false, nil
    if controller and controller:IsActive() then
        controller:Stop()
    end
    setStatus(stopNote or "Stopped")
end

---The player paused the bot: no OnUpdate runs until Resume, so stop moving now.
function Walk.Pause()
    if controller and controller:IsActive() then
        controller:Stop()
    end
    setStatus("Paused")
end

function Walk.Resume()
    if not (running and controller and pointCount > 0) then
        return
    end
    if resumeAt then
        -- It was pausing at a point; Update goes on from there.
        setStatus(string.format("Pausing at point %d", target))
    else
        walkTo(target)
    end
end

---@return string status
---@return integer laps
function Walk.Status()
    return status, laps
end

---Sets the lap count back to 0; the walk goes on.
function Walk.ResetLaps()
    laps = 0
    publish()
end

---The points of the current or last walk, for the points window.
---@return string[] texts "x, y, z" per point; point 1 is the start.
---@return integer count Points chosen (0 until the walk chose them).
---@return integer target The point walked to or paused at; 0 when none.
function Walk.Points()
    return pointTexts, pointCount, target
end
