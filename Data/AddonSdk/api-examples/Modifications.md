# Modifications

Modifications change the game on this client: camera zoom, field of view and pitch limits (seen only
by you), and movement speed, knockback immunity, floor-fall protection and position (all visible to
the server). The server-visible ones break the game's terms of service and can lead to action
against the account; a call with no value turns a modification off.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Change movement (visible to the server)

Functions for speed, knockback, floor fall and moving to a point on the ground; each is seen by the server and breaks the game's terms.

Changes game state. Uses `Modifications.SetMovementSpeed`, `Modifications.SetNoKnockback`, `Modifications.SetNoFloorFall`, `World.Raycast`, `Modifications.SetPlayerPosition`.

```lua
-- Only with the user's explicit consent: these can lead to action against the account.
local function SetFast(enabled)
    return Modifications.SetMovementSpeed(enabled and 1.5 or nil) -- nil: off
end

local function HoldGround(enabled)
    Modifications.SetNoKnockback(enabled)
    return Modifications.SetNoFloorFall(enabled)
end

-- Moves onto the ground at x, z in this zone; the server may move you back.
local function PlaceOnGround(x, z)
    local _, groundY = World.Raycast(x, 1000, z, x, -1000, z)
    if not groundY then
        return false, "no ground"
    end
    return Modifications.SetPlayerPosition(x, groundY, z)
end
```

### Read the active modifications

Every modification's current value; nil or false where it is off.

Read-only; needs a character in game. Uses `Modifications.GetCameraZoomLimits`, `Modifications.GetCameraFoV`, `Modifications.GetCameraPitchLimits`, `Modifications.GetMovementSpeed`, `Modifications.GetNoKnockback`, `Modifications.GetNoFloorFall`, `Modifications.GetNoMisdirection`.

```lua
local minZoom, maxZoom = Modifications.GetCameraZoomLimits()
local minPitch, maxPitch = Modifications.GetCameraPitchLimits()
local scale, runSpeed = Modifications.GetMovementSpeed()
log(string.format("Modifications: zoom %s to %s, FoV %s, pitch %s to %s, speed x%.2f (run %s), no knockback %s, no floor fall %s, no misdirection %s",
    tostring(minZoom), tostring(maxZoom), tostring(Modifications.GetCameraFoV()), tostring(minPitch), tostring(maxPitch),
    scale, tostring(runSpeed), tostring(Modifications.GetNoKnockback()), tostring(Modifications.GetNoFloorFall()),
    tostring(Modifications.GetNoMisdirection())))
```

### Widen the camera

Functions that let the camera zoom out further, widen the view and tilt more, and turn all three off.

Changes game state. Uses `Modifications.SetCameraZoomLimits`, `Modifications.SetCameraFoV`, `Modifications.SetCameraPitchLimits`.

```lua
-- Client-side only. Each raises for values outside its documented range.
local function WideCamera()
    Modifications.SetCameraZoomLimits(1.5, 40)
    Modifications.SetCameraFoV(1.2)
    return Modifications.SetCameraPitchLimits(-1.5, 1.2)
end

local function NormalCamera()
    Modifications.SetCameraZoomLimits() -- no values: off
    Modifications.SetCameraFoV()
    return Modifications.SetCameraPitchLimits()
end
```

## Shown in recipes

- `Modifications.GetCameraZoomLimits()`: See recipe "Read the active modifications".
- `Modifications.SetCameraZoomLimits(minimum, maximum)`: Sets the camera zoom limits; mouse-wheel zoom keeps working inside them. See recipe "Widen the camera".
- `Modifications.GetCameraFoV()`: See recipe "Read the active modifications".
- `Modifications.SetCameraFoV(fov)`: Sets the camera field of view and widens the game's FoV limits to include it. See recipe "Widen the camera".
- `Modifications.GetCameraPitchLimits()`: See recipe "Read the active modifications".
- `Modifications.SetCameraPitchLimits(minimum, maximum)`: Sets how far the camera can tilt down (minimum) and up (maximum). See recipe "Widen the camera".
- `Modifications.GetMovementSpeed()`: See recipe "Read the active modifications".
- `Modifications.SetMovementSpeed(scale)`: Scales running, walking, backpedal and flight speed; 1 is normal and sprint still applies on top. See recipe "Change movement (visible to the server)".
- `Modifications.GetNoKnockback()`: See recipe "Read the active modifications".
- `Modifications.SetNoKnockback(enabled)`: Keeps the local player in place on knockbacks, draw-ins and launches into the air. See recipe "Change movement (visible to the server)".
- `Modifications.GetNoFloorFall()`: See recipe "Read the active modifications".
- `Modifications.SetNoFloorFall(enabled)`: Keeps the local player standing on floor that a duty opens under it (The Interphos tiles). See recipe "Change movement (visible to the server)".
- `Modifications.GetNoMisdirection()`: See recipe "Read the active modifications".
- `Modifications.SetPlayerPosition(x, y, z)`: Moves the local player to a world position in the current zone through the game's GameObject.SetPosition. See recipe "Change movement (visible to the server)".

## No example yet

- `Modifications.SetNoMisdirection(enabled)`: Keeps Temporary Misdirection (and the statuses that share its handler) from stopping the local player's movement and from forcing it along the status heading; the status, its timer and its arrow stay.
