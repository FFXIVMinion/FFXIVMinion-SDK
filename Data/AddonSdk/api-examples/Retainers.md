# Retainers

Retainers reads the hired retainers (name, class, level, gil, venture) and what their
inventories held when last summoned. Most tasks start with `Retainers.Iterate` and
`Retainers.GetInventories`. The roster arrives from the server only at a summoning bell,
so an empty list away from one does not mean no retainers; a retainer's own pages are
readable only while it is summoned. Ventures and selling are driven through GameGUI.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Find an item in the retainers' inventories

Search the inventory records kept from each retainer's last summon, across sessions.

Read-only; needs a character in game. Uses `Retainers.GetInventories`.

```lua
local itemId = 5106 -- Copper Ore: a stable Item ID
local inventories = Retainers.GetInventories()
local held, items = 0, 0
for _, inventory in ipairs(inventories) do
    for _, item in ipairs(inventory.Items) do
        items = items + 1
        if item.ItemId == itemId then
            held = held + item.Quantity
        end
    end
end
-- A retainer never summoned since the records began has none; crystals and listings are not in it.
log(string.format("Retainer inventories: %d recorded, %d item kinds; %d x %s", #inventories, items, held,
    Items.GetItemName(itemId) or itemId))
```

### List the retainers and their ventures

Each retainer with class, level, gil and venture end, the account's limit, and the one summoned now.

Read-only; needs a character in game. Uses `Retainers.Iterate`, `Retainers.GetMaxEntitlement`, `Retainers.GetRetainer`, `Retainers.GetLastSelected`, `Retainers.GetSummonedObjectId`.

```lua
local lines = {}
for _, retainer in Retainers.Iterate() do
    local venture = retainer.VentureId and string.format("venture %d ends at %d", retainer.VentureId,
        retainer.VentureComplete or 0) or "no venture"
    lines[#lines + 1] = string.format("%s (class %s, level %s, %s gil, %s)", tostring(retainer.Name),
        tostring(retainer.ClassJobId), tostring(retainer.Level), tostring(retainer.Gil), venture)
end
if #lines == 0 then
    -- The server sends the roster at a summoning bell (Shop.FindNearestSummoningBell).
    log("Retainers: roster not received yet; position 1 is " .. tostring(Retainers.GetRetainer(1)))
    return
end
log(string.format("Retainers: %d of %s: %s", #lines, tostring(Retainers.GetMaxEntitlement()), table.concat(lines, "; ")))
local last = Retainers.GetLastSelected()
log("Last selected: " .. tostring(last and last.Name) .. ", summoned object " .. tostring(Retainers.GetSummonedObjectId()))
```

## Shown in recipes

- `Retainers.Iterate()`: Use directly in a for loop: for index, retainer in Retainers.Iterate() do ... end The hired retainers in display order; nothing until the server has sent the roster. See recipe "Find an item in the saddlebags, the dresser and with the retainers" in `Inventory.md`.
- `Retainers.GetRetainer(index)`: Returns the reused handle of a roster position, or nil past the roster. See recipe "List the retainers and their ventures".
- `Retainers.GetLastSelected()`: See recipe "List the retainers and their ventures".
- `Retainers.GetMaxEntitlement()`: See recipe "List the retainers and their ventures".
- `Retainers.GetSummonedObjectId()`: See recipe "List the retainers and their ventures".
- `Retainers.GetInventories()`: The logged-in character's retainer inventories as last summoned. See recipe "Find an item in the retainers' inventories".
