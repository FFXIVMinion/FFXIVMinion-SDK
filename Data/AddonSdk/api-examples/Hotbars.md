# Hotbars

Hotbars reads and changes the hotbar slots of the current job, Macros the character's macros and the
shared ones. The game saves every change, as if the player made it, so change only what the player asked
for and prefer an empty place.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### List the actions on the first hotbar

Names the actions in the slots of hotbar 1.

Read-only. Uses `Hotbars.Get`.

```lua
local names = {}
for slot, content in pairs(Hotbars.Get(1) or {}) do
    if content.Type == HotbarSlotType.Action then
        local action = GameData.GetRow("Action", content.Id)
        names[#names + 1] = slot .. " " .. tostring(action and action.Name)
    end
end
log("Hotbar 1: " .. table.concat(names, ", "))
```

### Put a macro on a hotbar

A function that writes a macro into the first empty place and shows it in the first empty slot of a hotbar.

Changes game state. Uses `Macros.Get`, `Macros.Set`, `Hotbars.GetSlot`, `Hotbars.Set`.

```lua
-- lines: a list of chat commands. Returns the macro's number, or nil without a free place.
local function AddMacro(hotbar, name, lines)
    for number = 0, 99 do
        if not Macros.Get(number) then
            if not Macros.Set(number, { Name = name, Lines = lines }) then
                return nil
            end
            for slot = 1, 12 do
                if Hotbars.GetSlot(hotbar, slot) == HotbarSlotType.Empty then
                    Hotbars.Set(hotbar, slot, HotbarSlotType.Macro, number) -- a shared macro is 256 + number
                    break
                end
            end
            return number
        end
    end
    return nil
end
```

## Shown in recipes

- `Hotbars.Get(hotbar)`: The filled slots of a hotbar. See recipe "List the actions on the first hotbar".
- `Hotbars.GetSlot(hotbar, slot)`: What one slot holds, without creating a table. See recipe "Put a macro on a hotbar".
- `Hotbars.Set(hotbar, slot, type, id)`: Fill a slot. See recipe "Put a macro on a hotbar".

## No example yet

- `Hotbars.Clear(hotbar, slot)`: Empty a slot.
- `Hotbars.Use(hotbar, slot)`: Use a slot as its key would.
