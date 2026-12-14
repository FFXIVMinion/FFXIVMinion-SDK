# Overlay

Overlay draws in the 3D world: lines, arrows, circles, donuts, cones, rectangles, text and labels
at world positions or on entities. Frame shapes (`Overlay.Circle` ...) last one update, so call
them every update; timed shapes (`Overlay.SetShape`) stay until they expire and follow uneven
ground. It also projects between the world and the screen and reads the world point under the
mouse. Colors are 0xAARRGGBB (`Overlay.Color`). A full per-addon budget returns false.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Place timed markers on the ground

Functions that place a circle that appears later and follows the ground, a label on an entity, and remove one or all of them.

Changes game state. Uses `Overlay.SetShape`, `Overlay.RemoveShape`, `Overlay.ClearShapes`, `Overlay.Color`.

```lua
-- A safe-spot marker for 8 s, shown after 2 s; replacing the same ID moves it.
local function MarkSpot(x, y, z)
    return Overlay.SetShape("safeSpot", { kind = Overlay.Kind.Circle, position = { x = x, y = y, z = z }, radius = 1.5,
        color = Overlay.Color(0, 255, 120, 255), fillColor = Overlay.Color(0, 255, 120, 60), terrain = true }, 8, 2)
end

-- A label that rides on an entity until removed or 30 s pass.
local function LabelEntity(entity, text)
    return Overlay.SetShape("label", { kind = Overlay.Kind.Text, anchor = entity, text = text,
        level = Overlay.LabelLevel.Alert }, 30)
end

local function ClearMarkers(all)
    if all then
        return Overlay.ClearShapes()
    end
    return Overlay.RemoveShape("safeSpot")
end
```

### Project between the world and the screen

Where the player appears on screen, the world point under the mouse and under the player's screen point, the shape budget used, and a packed color.

Read-only; needs a character in game. Uses `Overlay.WorldToScreen`, `Overlay.ScreenToWorld`, `Overlay.GetMouseScreenPosition`, `Overlay.GetMouseWorldPosition`, `Overlay.GetShapeCounts`, `Overlay.Color`.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
local screenX, screenY, visible = Overlay.WorldToScreen(x, y, z)
log(string.format("Player on screen: %s at %.0f, %.0f", tostring(visible), screenX or 0, screenY or 0))
local mouseX, mouseY = Overlay.GetMouseScreenPosition()
local wx, _, wz = Overlay.GetMouseWorldPosition() -- nil when the mouse points at the sky
local cx, _, cz = Overlay.ScreenToWorld(screenX or 0, screenY or 0) -- back to the world: near your feet
local frameShapes, timedShapes = Overlay.GetShapeCounts()
log(string.format("Mouse %s, %s over %s, %s; your screen point over %s, %s; shapes %d this frame, %d timed; orange %08X",
    tostring(mouseX), tostring(mouseY), tostring(wx), tostring(wz), tostring(cx), tostring(cz), frameShapes, timedShapes,
    Overlay.Color(255, 160, 0, 200)))
```

## Functions

### `Overlay.Arrow(x1, y1, z1, x2, y2, z2, color, thickness, flags)`

A line with an arrow head at the second point, for this update.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Arrow(x, y, z, x, y, z + 5,
    Overlay.Color(80, 200, 255))
```

### `Overlay.Circle(x, y, z, radius, color, fillColor, thickness, flags)`

A circle of radius yalms around a world point, for this update.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Circle(x, y, z, 3, Overlay.Color(80, 200, 255),
    Overlay.Color(80, 200, 255, 40))
```

### `Overlay.Cone(x, y, z, heading, halfAngle, radius, color, fillColor, thickness, flags)`

A cone from a world point along heading (radians), halfAngle radians wide on each side, radius yalms long, for this update.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Cone(x, y, z, player.Rotation, math.pi / 6,
    8, Overlay.Color(255, 180, 60))
```

### `Overlay.Donut(x, y, z, innerRadius, radius, color, fillColor, thickness, flags)`

A ring between innerRadius and radius yalms around a world point, for this update.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Donut(x, y, z, 2, 4,
    Overlay.Color(80, 200, 255))
```

### `Overlay.Draw(shape)`

Draws one shape table for this update; use it for anchored frame shapes.

```lua
-- every update:
Overlay.Draw({
    kind = Overlay.Kind.Circle,
    anchor = Entities.GetPlayer(),
    radius = 2,
})
```

### `Overlay.DrawArea(area, color, fillColor, thickness, flags)`

Draws a SpellGeometry area table for this update.

Notes: Needs API-Lib.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.DrawArea({ Shape = SpellGeometry.Shape.Circle,
    X = x, Y = y, Z = z, Radius = 4 },
    Overlay.Color(255, 80, 80))
```

### `Overlay.DrawCircleOn(entity, radius, color, fillColor, addHitbox)`

Draws a circle under an entity for this update; addHitbox adds its hitbox radius.

Notes: Needs API-Lib.

```lua
-- every update:
local target = Target.Get()
if target then
    Overlay.DrawCircleOn(target, 1,
        Overlay.Color(80, 200, 255), nil, true)
end
```

### `Overlay.DrawLabelOn(entity, text, color, level, height)`

Draws a label (see Overlay.Label) above an entity for this update.

Notes: Needs API-Lib.

```lua
-- every update:
local target = Target.Get()
if target then
    Overlay.DrawLabelOn(target, "Pull",
        Overlay.Color(80, 200, 255),
        Overlay.LabelLevel.Alert)
end
```

### `Overlay.DrawLineBetween(first, second, color, thickness, flags)`

Draws a line between two entities for this update.

Notes: Needs API-Lib.

```lua
-- every update:
local target = Target.Get()
if target then
    Overlay.DrawLineBetween(Entities.GetPlayer(), target,
        Overlay.Color(255, 180, 60))
end
```

### `Overlay.DrawTextOn(entity, text, color, height)`

Draws text above an entity for this update.

Notes: Needs API-Lib.

```lua
-- every update:
local target = Target.Get()
if target then
    Overlay.DrawTextOn(target, "Pull")
end
```

### `Overlay.Label(x, y, z, text, color, level)`

A label for messages the player must see in a busy scene: near-white text on a dark plate, with color as its accent.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Label(x, y + 2.5, z, "Here",
    Overlay.Color(80, 200, 255),
    Overlay.LabelLevel.Alert)
```

### `Overlay.Line(x1, y1, z1, x2, y2, z2, color, thickness, flags)`

A line between two world points for this update.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Line(x, y, z, x, y, z + 5,
    Overlay.Color(80, 200, 255))
```

### `Overlay.Rect(x, y, z, heading, length, halfWidth, color, fillColor, thickness, flags)`

A rectangle that starts at the point and extends length yalms along heading.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Rect(x, y, z, player.Rotation, 8, 1.5,
    Overlay.Color(255, 180, 60))
```

### `Overlay.Text(x, y, z, text, color)`

Text centered on a world position.

```lua
-- every update:
local player = Entities.GetPlayer()
local x, y, z = player:GetPosition()
Overlay.Text(x, y + 2.5, z, "Here")
```

### `Overlay.WithAlpha(color, alpha)`

Returns the color with another alpha (0 to 255).

Notes: Needs API-Lib.

```lua
local color = Overlay.Color(80, 200, 255)
local faded = Overlay.WithAlpha(color, 80)
```

## Shown in recipes

- `Overlay.SetShape(id, shape, duration, delay)`: Adds or replaces one of the calling addon's timed shapes by ID. See recipe "Place timed markers on the ground".
- `Overlay.RemoveShape(id)`: Removes one of the calling addon's timed shapes; false when no shape has that ID. See recipe "Place timed markers on the ground".
- `Overlay.ClearShapes()`: Removes every timed shape of the calling addon. See recipe "Place timed markers on the ground".
- `Overlay.GetShapeCounts()`: See recipe "Project between the world and the screen".
- `Overlay.WorldToScreen(x, y, z)`: Projects a world position with the active game camera. See recipe "Project between the world and the screen".
- `Overlay.ScreenToWorld(screenX, screenY)`: Casts a ray from a client-area pixel through the scene and returns the first collision hit. See recipe "Project between the world and the screen".
- `Overlay.GetMouseScreenPosition()`: See recipe "Project between the world and the screen".
- `Overlay.GetMouseWorldPosition()`: The world position under the mouse cursor, or nil when the ray hits nothing. See recipe "Project between the world and the screen".
- `Overlay.Color(red, green, blue, alpha)`: Packs red, green, blue and alpha (0 to 255) into a 0xAARRGGBB color. See recipe "Place timed markers on the ground".
