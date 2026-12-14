-- Movement recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Each command is a function you call.
do
ApiExplorerRegistry.AddRecipes("Movement", [[
Movement reads and sets how the player moves right now: walk or run, auto-run, facing,
mount, landing, and a straight-line step without pathfinding. Most tasks start with
`Movement.GetFlightPermission`, `Movement.Mount` and `Movement.Stop`; to reach a place use
Navigation (in this zone) or Travel (other zones). Needs a character in game; commands
return `submitted, status`, and the game may still refuse later (check
`Player.HasCondition("Mounted")` and the position).]], {
    {
        id = "MovementState",
        title = "Read the movement state",
        summary = "Walk mode, auto-run and whether the player may fly here, with the permission's name.",
        uses = { "Movement.IsWalking", "Movement.IsAutoRun", "Movement.GetFlightPermission" },
        safe = true,
        needs = "character",
        expect = "^walking %a+, auto%-run %a+, flight %a+",
        example = [[
local permission = Movement.GetFlightPermission()
local permissionName = "unknown"
for name, value in pairs(Movement.FlightPermission) do
    if value == permission then
        permissionName = name
    end
end
log(string.format("walking %s, auto-run %s, flight %s (%s)",
    tostring(Movement.IsWalking()), tostring(Movement.IsAutoRun()), permissionName, tostring(permission)))]],
    },
    {
        id = "MountAndFly",
        title = "Mount, then land when done",
        summary = "Mount where the zone allows it and land from flight; the mount appears after its cast, so check the condition on a later update.",
        uses = { "Movement.Mount", "Movement.GetFlightPermission", "Movement.Land", "Player.HasCondition" },
        example = [[
-- Returns nil while mounting, true when mounted, false with a reason.
local function MountUp()
    if Player.HasCondition("Mounted") then
        return true
    end
    if Player.HasCondition("InCombat") or Player.HasCondition("Carrying") then
        return false, "cannot mount now"
    end
    local zone = World.GetContext() -- nil while a zone loads
    if not zone or zone.MountsAndOrnamentsDisabled then
        return false, "no mounts in this area"
    end
    -- 0 picks a random unlocked mount no wider than the company chocobo.
    local submitted, status = Movement.Mount(0)
    if not submitted and not Player.HasCondition("Casting") then
        return false, status
    end
    return nil
end

local function CanFlyHere()
    return Movement.GetFlightPermission() == Movement.FlightPermission.CanFly
end

local function LandNow()
    if not Player.HasCondition("Mounted") then
        return true
    end
    local submitted, status = Movement.Land()
    return submitted, status
end]],
    },
    {
        id = "StepStraight",
        title = "Step a few yalms in a straight line",
        summary = "Face a point, walk to it without pathfinding and stop when close; only for short open ground, Navigation for anything else.",
        uses = { "Movement.SetFacing", "Movement.MoveTo", "Movement.Stop", "Movement.SetRotation" },
        example = [[
local goal = nil

local function StartStep(x, y, z)
    goal = { x = x, y = y, z = z }
    Movement.SetFacing(x, y, z)
    local submitted, status = Movement.MoveTo(x, y, z)
    if not submitted then
        goal = nil
        log("MoveTo refused: " .. status)
    end
end

-- Call from OnUpdate; the game stops at its own arrival radius, this stops a stuck step.
local function UpdateStep()
    if not goal then
        return
    end
    local player = Entities.GetPlayer()
    if not player then
        return
    end
    local x, _, z = player:GetPosition()
    if not x then
        return
    end
    local dx, dz = goal.x - x, goal.z - z
    if dx * dx + dz * dz < 1 then
        Movement.Stop()
        Movement.SetRotation(0) -- face north
        goal = nil
    end
end]],
    },
    {
        id = "WalkModes",
        title = "Walk slowly or auto-run",
        summary = "Switch walk mode for a careful approach and auto-run for a long straight way; both stay until switched back.",
        uses = { "Movement.SetWalking", "Movement.SetAutoRun", "Movement.IsWalking", "Movement.IsAutoRun" },
        example = [[
local function SetCareful(careful)
    if Movement.IsWalking() ~= careful then
        local submitted, status = Movement.SetWalking(careful)
        if not submitted then
            log("Walk mode: " .. status)
        end
    end
end

local function SetAutoRun(on)
    if Movement.IsAutoRun() ~= on then
        Movement.SetAutoRun(on) -- false ends auto-run only; follow and landing go on
    end
end]],
    },
})
end
