# Movement

Movement reads and sets how the player moves right now: walk or run, auto-run, facing,
mount, landing, and a straight-line step without pathfinding. Most tasks start with
`Movement.GetFlightPermission`, `Movement.Mount` and `Movement.Stop`; to reach a place use
Navigation (in this zone) or Travel (other zones). Needs a character in game; commands
return `submitted, status`, and the game may still refuse later (check
`Player.HasCondition("Mounted")` and the position).

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Mount, then land when done

Mount where the zone allows it and land from flight; the mount appears after its cast, so check the condition on a later update.

Changes game state. Uses `Movement.Mount`, `Movement.GetFlightPermission`, `Movement.Land`, `Player.HasCondition`.

```lua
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
end
```

### Read the movement state

Walk mode, auto-run and whether the player may fly here, with the permission's name.

Read-only; needs a character in game. Uses `Movement.IsWalking`, `Movement.IsAutoRun`, `Movement.GetFlightPermission`.

```lua
local permission = Movement.GetFlightPermission()
local permissionName = "unknown"
for name, value in pairs(Movement.FlightPermission) do
    if value == permission then
        permissionName = name
    end
end
log(string.format("walking %s, auto-run %s, flight %s (%s)",
    tostring(Movement.IsWalking()), tostring(Movement.IsAutoRun()), permissionName, tostring(permission)))
```

### Step a few yalms in a straight line

Face a point, walk to it without pathfinding and stop when close; only for short open ground, Navigation for anything else.

Changes game state. Uses `Movement.SetFacing`, `Movement.MoveTo`, `Movement.Stop`, `Movement.SetRotation`.

```lua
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
end
```

### Walk slowly or auto-run

Switch walk mode for a careful approach and auto-run for a long straight way; both stay until switched back.

Changes game state. Uses `Movement.SetWalking`, `Movement.SetAutoRun`, `Movement.IsWalking`, `Movement.IsAutoRun`.

```lua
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
end
```

## Shown in recipes

- `Movement.IsWalking()`: See recipe "Read the movement state".
- `Movement.IsAutoRun()`: See recipe "Read the movement state".
- `Movement.GetFlightPermission()`: See recipe "Mount, then land when done".
- `Movement.MoveTo(x, y, z)`: Steers toward a world position through the game's follow mode, in a straight line without pathfinding (Navigation finds paths). See recipe "Step a few yalms in a straight line".
- `Movement.Stop()`: Ends programmatic movement (follow, auto-run or landing) without a chat message. See recipe "Step a few yalms in a straight line".
- `Movement.Land()`: Descends from flight. See recipe "Mount, then land when done".
- `Movement.Mount(mountId)`: Summons a mount on foot, as the navigation follower does: `mountId` when the game allows it, else a random unlocked mount no larger than the company chocobo (mounted hitbox radius for the player's race), so the rider fits where the chocobo fits. See recipe "Mount, then land when done".
- `Movement.SetAutoRun(enabled)`: Starts or ends auto-run. See recipe "Walk slowly or auto-run".
- `Movement.SetWalking(walking)`: See recipe "Walk slowly or auto-run".
- `Movement.SetFacing(x, y, z)`: Faces the local player toward a world position. See recipe "Step a few yalms in a straight line".
- `Movement.SetRotation(angle)`: Faces the local player toward a heading in radians: 0 is north (-Z), pi/2 east (+X), pi or -pi south, -pi/2 west. See recipe "Step a few yalms in a straight line".
