# SpellGeometry

SpellGeometry reads the telegraphs around you, refreshed once per update: omens (the game's ground
markers), enemy casts, danger areas (observed, predicted from casts and scripted by addons) and
tethers. Handles are valid for the update they were read in. An addon can add its own scripted
areas and hide parts of the native drawing for as long as it runs; the user's saved settings never
change.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Hide parts of the telegraph drawing

Functions that thin out or hide the native drawing while your addon runs, and hand it back.

Changes game state. Uses `SpellGeometry.GetOptions`, `SpellGeometry.SetOptions`, `SpellGeometry.SetPredictionEnabled`, `SpellGeometry.SetDrawingEnabled`, `SpellGeometry.ResetOptions`.

```lua
-- Your layer can only hide: it never shows what the user turned off.
local function DrawLess()
    local options = SpellGeometry.GetOptions() -- the user's settings with every addon's layer
    SpellGeometry.SetPredictionEnabled(false) -- only areas the game shows
    return SpellGeometry.SetOptions({ drawLabels = false, drawDistance = math.min(options.drawDistance, 30) })
end

local function HideAll(hidden)
    return SpellGeometry.SetDrawingEnabled(not hidden)
end

local function DrawAsTheUserWants()
    SpellGeometry.ResetOptions() -- also happens when the addon unloads
end
```

### Mark your own danger area

Functions that mark a circle around an entity as danger for some seconds, check a point against it and remove it.

Changes game state. Uses `SpellGeometry.SetScriptedArea`, `SpellGeometry.ContainsXZ`, `SpellGeometry.RemoveScriptedArea`, `SpellGeometry.ClearScriptedAreas`.

```lua
local area = nil
-- The area joins SpellGeometry.IterateDangerAreas (and the dodging) and is drawn
-- like the game's; it ends after seconds, on a zone change or when the addon unloads.
local function MarkAround(entity, radius, seconds)
    local x, y, z = entity:GetPosition()
    area = { Shape = SpellGeometry.Shape.Circle, X = x, Y = y, Z = z, Radius = radius, Label = "Keep away" }
    return SpellGeometry.SetScriptedArea("keepAway", area, 0, seconds)
end

local function IsInMarked(x, z)
    return area ~= nil and SpellGeometry.ContainsXZ(area, x, z)
end

local function Unmark(all)
    area = nil
    if all then
        SpellGeometry.ClearScriptedAreas() -- every area of this addon
        return true
    end
    return SpellGeometry.RemoveScriptedArea("keepAway")
end
```

### Read an action's area shape

The cast type, range, width and omen of Holy III from the game data.

Read-only. Uses `SpellGeometry.GetActionGeometry`, `SpellGeometry.GetOmenGeometry`.

```lua
local HOLY_III = 25860 -- Action row
local action = SpellGeometry.GetActionGeometry(HOLY_III)
local omen = action and action.omenId ~= 0 and SpellGeometry.GetOmenGeometry(action.omenId)
log(string.format("Holy III: cast type %s, range %s, width %s, target area %s, omen %s", tostring(action and action.castType),
    tostring(action and action.effectRange), tostring(action and action.width), tostring(action and action.isTargetArea),
    omen and (omen.omenId .. " " .. omen.path) or "none"))
```

### Read the telegraphs around you

Omens, casts, danger areas (and whether you stand in one) and tethers in this update.

Read-only; needs a character in game. Uses `SpellGeometry.IterateOmens`, `SpellGeometry.IterateCasts`, `SpellGeometry.IterateDangerAreas`, `SpellGeometry.IterateTethers`, `SpellGeometry.ContainsXZ`, `Api.SpellGeometry.Omen:GetPosition`, `Api.SpellGeometry.Omen:GetAxis`, `Api.SpellGeometry.Omen:GetCastTargetPosition`, `Api.SpellGeometry.Cast:GetTargetPosition`, `Api.SpellGeometry.DangerArea:ContainsXZ`, `Api.SpellGeometry.Tether:GetSourcePosition`, `Api.SpellGeometry.Tether:GetTargetPosition`.

```lua
local px, _, pz = Entities.GetPlayer():GetPosition()
local lines = {}
local omens, casts, areas, onMe, nearMe, tethers = 0, 0, 0, 0, 0, 0
for _, omen in SpellGeometry.IterateOmens() do
    omens = omens + 1
    local x, _, z = omen:GetPosition()
    local axisX, _, axisZ = omen:GetAxis(3)
    local targetX, _, targetZ = omen:GetCastTargetPosition()
    lines[#lines + 1] = string.format("omen %s of action %s at %.1f, %.1f (Z axis %.2f, %.2f), aimed at %s",
        tostring(omen.OmenId), tostring(omen.ActionId), x or 0, z or 0, axisX or 0, axisZ or 0,
        targetX and string.format("%.1f, %.1f", targetX, targetZ) or "nothing")
end
for _, cast in SpellGeometry.IterateCasts() do
    casts = casts + 1
    local targetX, _, targetZ = cast:GetTargetPosition()
    lines[#lines + 1] = string.format("cast %s by %s, %.1f s left, at %s", tostring(cast.ActionId),
        tostring(cast.CasterId), cast.CastRemainingSeconds or 0,
        targetX and string.format("%.1f, %.1f", targetX, targetZ) or "a target")
end
for _, area in SpellGeometry.IterateDangerAreas() do
    areas = areas + 1
    if area:ContainsXZ(px, pz) then
        onMe = onMe + 1
    elseif SpellGeometry.ContainsXZ(area, px, pz, 3) then -- within 3 yalms of its edge
        nearMe = nearMe + 1
    end
end
for _, tether in SpellGeometry.IterateTethers() do
    tethers = tethers + 1
    local sx, _, sz = tether:GetSourcePosition()
    local tx, _, tz = tether:GetTargetPosition()
    if sx and tx then
        lines[#lines + 1] = string.format("tether %s, %.1f yalms long", tostring(tether.TetherId),
            math.sqrt((tx - sx) ^ 2 + (tz - sz) ^ 2))
    end
end
log(string.format("Telegraphs: %d omens, %d casts, %d danger areas (%d on you, %d within 3 yalms), %d tethers%s",
    omens, casts, areas, onMe, nearMe, tethers, #lines > 0 and ("; " .. table.concat(lines, "; ")) or ""))
```

## Functions

### `SpellGeometry.SetOptions(options)`

Changes the calling addon's drawing layer; omitted fields keep their layer value.

```lua
SpellGeometry.SetOptions({ drawLabels = false })
```

### `SpellGeometry.SetPredictionEnabled(enabled)`

Hides (false) or stops hiding (true) predicted areas in the drawing.

```lua
SpellGeometry.SetPredictionEnabled(false)
```

### `SpellGeometry.SetScriptedArea(id, area, delay, duration)`

Adds or replaces one of the calling addon's scripted areas by ID.

```lua
local x, y, z = Entities.GetPlayer():GetPosition()
SpellGeometry.SetScriptedArea("soak", {
    Shape = SpellGeometry.Shape.Circle,
    X = x, Y = y, Z = z, Radius = 5,
}, 2, 4)
```

## Shown in recipes

- `Api.SpellGeometry.Omen:GetPosition()`: World position of the omen in yalms; nil when it is gone. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.Omen:GetCastTargetPosition()`: Omen handles only. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.Omen:GetAxis(axis)`: One axis vector of the omen VFX. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.Cast:GetTargetPosition()`: World position the cast aims at in yalms; nil when the cast has none or is gone. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.DangerArea:ContainsXZ(x, z, padding)`: Whether an XZ point lies in the area (checked natively); false once the position is empty. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.Tether:GetSourcePosition()`: World position of the tether's source in yalms; nil when it is gone. See recipe "Read the telegraphs around you".
- `Api.SpellGeometry.Tether:GetTargetPosition()`: World position of the tether's target in yalms; nil when it is gone. See recipe "Read the telegraphs around you".
- `SpellGeometry.GetActionGeometry(actionId)`: See recipe "Read an action's area shape".
- `SpellGeometry.GetOmenGeometry(omenId)`: See recipe "Read an action's area shape".
- `SpellGeometry.IterateOmens()`: Use directly in a for loop: for index, omen in SpellGeometry.IterateOmens() do ... end. See recipe "Read the telegraphs around you".
- `SpellGeometry.IterateCasts()`: Use directly in a for loop: for index, cast in SpellGeometry.IterateCasts() do ... end. See recipe "Read the telegraphs around you".
- `SpellGeometry.IterateDangerAreas()`: Use directly in a for loop: for index, area in SpellGeometry.IterateDangerAreas() do ... end Scripted areas set in this update are included at once. See recipe "Read the telegraphs around you".
- `SpellGeometry.IterateTethers()`: Use directly in a for loop: for index, tether in SpellGeometry.IterateTethers() do ... end. See recipe "Read the telegraphs around you".
- `SpellGeometry.ContainsXZ(area, x, z, padding)`: Whether an XZ point lies in an area; false for an invalid area. See recipe "Mark your own danger area".
- `SpellGeometry.GetOptions()`: The options in effect: the user's World visuals settings combined with every running addon's drawing layer. See recipe "Hide parts of the telegraph drawing".
- `SpellGeometry.SetDrawingEnabled(enabled)`: Hides (false) or stops hiding (true) all native telegraph drawing for the calling addon's layer. See recipe "Hide parts of the telegraph drawing".
- `SpellGeometry.ResetOptions()`: Removes the calling addon's drawing layer. See recipe "Hide parts of the telegraph drawing".
- `SpellGeometry.RemoveScriptedArea(id)`: Removes one of the calling addon's scripted areas. See recipe "Mark your own danger area".
- `SpellGeometry.ClearScriptedAreas()`: Removes every scripted area of the calling addon. See recipe "Mark your own danger area".
