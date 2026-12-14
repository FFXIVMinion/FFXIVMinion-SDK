# Waymarks

Waymarks reads and places the field markers A, B, C, D and 1 to 4 (marker numbers 1 to 8 in that
order), alone or all at once as a preset, and reads and places the presets saved in the game's
Waymark window. The game allows presets only in some content (result 6: not here).

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Mark a spot and place a preset

Functions that put marker A at your feet, place A and B as a preset, place a saved preset, clear one and clear all.

Changes game state. Uses `Waymarks.Place`, `Waymarks.PlacePreset`, `Waymarks.PlaceSavedPreset`, `Waymarks.Clear`, `Waymarks.ClearAll`.

```lua
local function MarkHere()
    local x, y, z = Entities.GetPlayer():GetPosition()
    return Waymarks.Place(1, x, y, z) -- 1 is A
end

-- Missing numbers are removed; result 6 means presets are not allowed here.
local function PlaceTwo(a, b)
    return Waymarks.PlacePreset({ [1] = a, [2] = b })
end

local function PlaceSaved(slot)
    return Waymarks.PlaceSavedPreset(slot) -- only in the duty it was saved for
end

local function ClearMarks(marker)
    if marker then
        return Waymarks.Clear(marker)
    end
    return Waymarks.ClearAll()
end
```

### Read the placed waymarks and saved presets

Each placed marker with its position, and the saved presets with their duty.

Read-only; needs a character in game. Uses `Waymarks.Get`, `Waymarks.GetSavedPresets`.

```lua
local placed = {}
for marker = 1, Waymarks.Count do
    local active, x, _, z = Waymarks.Get(marker)
    if active then
        placed[#placed + 1] = string.format("%s at %.0f, %.0f", Waymarks.Names[marker], x, z)
    end
end
local presets = Waymarks.GetSavedPresets() or {}
log(string.format("Waymarks: %d placed %s; %d saved presets%s", #placed, table.concat(placed, ", "), #presets,
    presets[1] and (", first for duty " .. presets[1].contentFinderConditionId) or ""))
```

## Shown in recipes

- `Waymarks.Get(marker)`: Returns whether the marker is placed and its position. See recipe "Read the placed waymarks and saved presets".
- `Waymarks.Place(marker, x, y, z)`: Places or moves a marker. See recipe "Mark a spot and place a preset".
- `Waymarks.Clear(marker)`: Removes a marker. See recipe "Mark a spot and place a preset".
- `Waymarks.ClearAll()`: Removes every waymark with one game command. See recipe "Mark a spot and place a preset".
- `Waymarks.PlacePreset(markers)`: Places all eight waymarks with one game command, like the game's Waymark window. See recipe "Mark a spot and place a preset".
- `Waymarks.GetSavedPresets()`: The game's saved presets that hold at least one marker. See recipe "Read the placed waymarks and saved presets".
- `Waymarks.PlaceSavedPreset(slot)`: Places a saved preset. See recipe "Mark a spot and place a preset".
