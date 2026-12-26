# Gearsets

Gearsets reads the saved gearsets (name, job, item level and the item in each equipment position)
and the equipped one, equips a gearset with its glamour plate, and saves the worn gear into one.
Gearset numbers are the game's, 1 to `Gearsets.Capacity`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Change job by gearset

Functions that equip the first gearset of a job and save the worn gear into the current set.

Changes game state. Uses `Gearsets.Get`, `Gearsets.Equip`, `Gearsets.GetCurrent`, `Gearsets.Update`.

```lua
local function EquipJob(classJobId)
    for number = 1, Gearsets.Capacity do
        local gearset = Gearsets.Get(number)
        if gearset and gearset.ClassJobId == classJobId then
            return Gearsets.Equip(number) -- with its linked glamour plate
        end
    end
    return false, "no gearset for the job"
end

local function SaveWornGear()
    local current = Gearsets.GetCurrent()
    if not current then
        return false, "no gearset equipped"
    end
    return Gearsets.Update(current.Index)
end
```

### List the saved gearsets

Each saved gearset with job and item level, the equipped one, and its main hand.

Read-only; needs a character in game. Uses `Gearsets.Get`, `Gearsets.GetCurrent`, `Api.Gearset:GetItem`.

```lua
local saved = {}
for number = 1, Gearsets.Capacity do
    local gearset = Gearsets.Get(number)
    if gearset then
        saved[#saved + 1] = string.format("%d %s (job %s, item level %s)", number, tostring(gearset.Name),
            tostring(gearset.ClassJobId), tostring(gearset.ItemLevel))
    end
end
local current = Gearsets.GetCurrent()
local mainHand = current and current:GetItem(1) -- position 1: main hand
log(string.format("Gearsets: %d saved, equipped %s with main hand %s; %s", #saved, tostring(current and current.Index),
    tostring(mainHand and Items.GetItemName(mainHand)), table.concat(saved, "; ")))
```

## Shown in recipes

- `Api.Gearset:GetItem(position)`: Return one saved item by equipment position. See recipe "List the saved gearsets".
- `Gearsets.Get(gearset)`: Return the handle of a saved gearset, or nil while the slot is empty or unavailable. See recipe "Change job by gearset".
- `Gearsets.GetCurrent()`: Return the handle of the equipped gearset, or nil while none is equipped or unavailable. See recipe "Fill a glamour plate" in `Glamour.md`.
- `Gearsets.Equip(gearset)`: Equip one gearset with its linked glamour plate. See recipe "Change job by gearset".
- `Gearsets.Update(gearset)`: Save the currently worn gear into a gearset. See recipe "Change job by gearset".
- `Gearsets.SetGlamourPlate(gearset, plate)`: Link a glamour plate to a gearset; Gearsets.Equip then applies it where the game allows plates. See recipe "Fill a glamour plate" in `Glamour.md`.

## No example yet

- `Gearsets.Create()`: Save the currently worn gear as a new gearset, named after the job.
- `Gearsets.Delete(gearset)`: Delete a gearset and the hotbar slots that show it.
- `Gearsets.Rename(gearset, name)`
- `Gearsets.Move(gearset, to)`: Change a gearset's number.
