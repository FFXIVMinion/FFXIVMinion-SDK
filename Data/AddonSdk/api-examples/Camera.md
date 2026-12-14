# Camera

Camera reads and sets the gameplay camera: zoom distance, field of view and direction (heading
and pitch) with their limits and the control mode. `Camera.SetDirection` works only with standard
controls (ControlMode.ThirdPersonFixed); the native follower already keeps the camera behind the
player while it walks a path.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Read the camera

Zoom, field of view and direction with their limits and the control mode.

Read-only; needs a character in game. Uses `Camera.GetZoom`, `Camera.GetFoV`, `Camera.GetDirection`.

```lua
local zoom, minZoom, maxZoom = Camera.GetZoom()
local fov = Camera.GetFoV()
local heading, pitch, mode = Camera.GetDirection()
log(string.format("Camera: zoom %.1f (%.1f to %.1f), FoV %.2f, heading %.0f degrees, pitch %.0f, mode %s", zoom or 0,
    minZoom or 0, maxZoom or 0, fov or 0, math.deg(heading or 0), math.deg(pitch or 0), tostring(mode)))
```

### Turn the camera toward a point

A function that turns the camera to look at a world point and zooms out, with standard controls only.

Changes game state. Uses `Camera.GetDirection`, `Camera.SetDirection`, `Camera.GetZoom`, `Camera.SetZoom`.

```lua
local function LookAt(x, z)
    local _, pitch, mode = Camera.GetDirection()
    if mode ~= Camera.ControlMode.ThirdPersonFixed then
        return false, "needs standard controls"
    end
    local px, _, pz = Entities.GetPlayer():GetPosition()
    local heading = math.atan2(x - px, z - pz) + math.pi -- heading points from you to the camera, opposite the view
    Camera.SetDirection(heading, pitch)
    local _, _, maxZoom = Camera.GetZoom()
    return Camera.SetZoom(maxZoom) -- the game eases toward it
end
```

## Shown in recipes

- `Camera.GetZoom()`: See recipe "Read the camera".
- `Camera.GetFoV()`: See recipe "Read the camera".
- `Camera.GetDirection()`: See recipe "Read the camera".
- `Camera.SetZoom(distance)`: Sets the target zoom once; the game eases the view toward it and mouse-wheel zoom keeps working. See recipe "Turn the camera toward a point".
- `Camera.SetDirection(heading, pitch)`: Turns the camera once. See recipe "Turn the camera toward a point".
