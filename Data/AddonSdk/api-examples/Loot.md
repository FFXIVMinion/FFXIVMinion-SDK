# Loot

Loot reads the need/greed window's slots (item, quantity, HQ, roll state and result, time left,
materia and dyes) and rolls on them. `Loot.CanRoll` applies the window's rules (Need only while
Need is offered); `Loot.Roll` sends the choice and the server's result arrives later in the slot.
Most tasks start with `Loot.GetItem(slot)` for slots 1 to `Loot.SlotCount`, or `Loot.FindItem`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Read the need/greed slots

Every slot with item, quantity, roll state, result and time left, its materia and dyes, and a lookup by item.

Read-only; needs a character in game. Uses `Loot.GetItem`, `Api.LootItem:GetMateria`, `Api.LootItem:GetStains`, `Loot.FindItem`, `Loot.CanRoll`.

```lua
local lines = {}
for slot = 1, Loot.SlotCount do
    local item = Loot.GetItem(slot)
    if item then
        local materiaId = item:GetMateria(1)
        local stain = item:GetStains()
        lines[#lines + 1] = string.format("%d: %s x%d%s, state %s, result %s, %.0f s left, need allowed %s, materia %s, dye %s",
            slot, Items.GetItemName(item.ItemId) or tostring(item.ItemId), item.Quantity or 0, item.IsHQ and " HQ" or "",
            tostring(item.RollState), tostring(item.RollResult), item.TimeRemaining or 0,
            tostring(Loot.CanRoll(slot, Loot.RollType.Need)), tostring(materiaId), tostring(stain))
    end
end
log(string.format("Loot: %d items %s", #lines, table.concat(lines, "; ")))
local first = Loot.GetItem(1)
if first then
    log("First item again by ID: slot " .. tostring((Loot.FindItem(first.ItemId) or {}).Index))
end
```

### Roll on every open slot

A function that needs what the job can wear, greeds the rest and passes when nothing else is offered.

Changes game state. Uses `Loot.GetItem`, `Loot.CanRoll`, `Loot.Roll`.

```lua
-- wants(itemId) -> true for items worth Need, such as gear the current job can wear.
local function RollOpenSlots(wants)
    for slot = 1, Loot.SlotCount do
        local item = Loot.GetItem(slot)
        if item and item.RollState ~= Loot.RollState.Rolled then
            local choice = Loot.RollType.Pass
            if wants(item.ItemId) and Loot.CanRoll(slot, Loot.RollType.Need) then
                choice = Loot.RollType.Need
            elseif Loot.CanRoll(slot, Loot.RollType.Greed) then
                choice = Loot.RollType.Greed
            end
            Loot.Roll(slot, choice) -- one slot per call; Stale when the slot changed this update
            return true
        end
    end
    return false
end
```

## Shown in recipes

- `Api.LootItem:GetMateria(index)`: Materia at one position. See recipe "Read the need/greed slots".
- `Api.LootItem:GetStains()`: See recipe "Read the need/greed slots".
- `Loot.GetItem(slot)`: Returns the reused slot handle, or nil while the slot is empty. See recipe "Read the need/greed slots".
- `Loot.CanRoll(slot, choice)`: Report whether the need/greed window accepts a choice for a slot: the item is unawarded and still open, Need only while Need is offered, Greed only while Greed is offered. See recipe "Read the need/greed slots".
- `Loot.Roll(slot, choice)`: Roll on a slot. See recipe "Roll on every open slot".
- `Loot.FindItem(itemId)`: Return the first slot handle holding an item. See recipe "Read the need/greed slots".
