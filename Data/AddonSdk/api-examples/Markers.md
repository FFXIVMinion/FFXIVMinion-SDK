# Markers

Markers reads and sets the target signs (attack 1 to 8, bind, ignore, shapes) on objects: which
object carries a sign slot, and which slot an object carries. Slot names are in `Markers.Names`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Number the enemies that fight you

A function that puts Attack1 to Attack5 on the enemies of your enmity list, for your party to follow.

Changes game state. Uses `Markers.Set`, `Markers.Clear`.

```lua
local function MarkKillOrder()
    for slot = 1, 5 do
        local enemyId = Entities.PlayerEnmity:GetAt(slot)
        if enemyId then
            Markers.Set(slot, enemyId)
        elseif Markers.Get(slot) then
            Markers.Clear(slot)
        end
    end
end
```

### Read the target signs

Each used sign with the object that carries it, and the sign on your target.

Read-only; needs a character in game. Uses `Markers.Get`, `Markers.FindSlot`.

```lua
local used = {}
for slot = 1, Markers.Count do
    local objectId = Markers.Get(slot)
    if objectId then
        local entity = Entities.Get(objectId)
        used[#used + 1] = string.format("%s on %s", Markers.Names[slot] or slot, entity and entity.Name or tostring(objectId))
    end
end
local target = Target.Get()
local slot = target and Markers.FindSlot(target.ObjectId)
log(string.format("Signs: %d used %s; target sign %s", #used, table.concat(used, ", "),
    tostring(slot and Markers.Names[slot])))
```

## Shown in recipes

- `Markers.Get(slot)`: Object ID that carries a sign; nil when the sign is unused or no character is loaded. See recipe "Read the target signs".
- `Markers.FindSlot(objectId)`: Sign slot on an object; nil when it has none. See recipe "Read the target signs".
- `Markers.Set(slot, target)`: Puts a sign on an object, as /mk does. See recipe "Number the enemies that fight you".
- `Markers.Clear(slot)`: Takes a sign away. See recipe "Number the enemies that fight you".
