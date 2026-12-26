# Inventory

Inventory reads the character's containers (bags, crystals, armoury chest, equipped gear,
saddlebags and retainer pages while their window is open) and sends item operations: move,
split, discard, sort, repair, materia. Most tasks start with `Inventory.GetItemCount`,
`Inventory.Iterate` (filtered by `Inventory.CreateQuery`) and `Inventory.GetFreeSlots`.
Needs a character in game. Use an item with `Actions.Use(ActionType.Item, id)`, its HQ
stack with id + 1000000; names and static data are in Items.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Classify the first bag item

Base ID of an HQ stack, whether it is a crafting material or an unlock the character has, and which currency a special ID names.

Read-only; needs a character in game. Uses `Inventory.NormalizeItemId`, `Inventory.IsCraftingMaterial`, `Inventory.IsItemObtained`, `Inventory.GetItemIdBySpecialId`.

```lua
local unlockText = { [true] = "an unlock you have", [false] = "an unlock you do not have yet" }
for _, slot in Inventory.Iterate(InventoryGroup.PlayerBags) do
    local baseId = Inventory.NormalizeItemId(slot.ItemId) -- HQ and collectable IDs give the base row
    -- nil: the item unlocks nothing (not a minion, mount, card, orchestrion roll ...).
    local obtained = Inventory.IsItemObtained(baseId)
    log(string.format("%s: crafting material: %s; %s", Items.GetItemName(baseId) or baseId,
        Inventory.IsCraftingMaterial(baseId) and "yes" or "no", unlockText[obtained] or "not an unlock item"))
    break
end
-- Exchange costs name scrips by a small special ID; nil before the server sent the list.
log("Special currency 2 is item " .. tostring(Inventory.GetItemIdBySpecialId(2)))
```

### Count an item the character has

Each container holds its own kind of item: count where the item lives, or everything carried at once; currency and saddlebags have their own selections.

Read-only; needs a character in game. Uses `Inventory.GetItemCount`, `Inventory.GetEquippedItemCount`.

```lua
local FIRE_SHARD = 2 -- Item 2, the Fire Shard: a stable ID.
local GIL = 1        -- Item 1, gil, counted in InventoryType.Currency.

-- Shards and crystals never sit in the bags: they have the Crystals container.
-- `complete` is false while the container is not loaded.
local inCrystals, complete = Inventory.GetItemCount(FIRE_SHARD, InventoryType.Crystals)
if not complete then
    log("Inventory not loaded yet; ask again on a later update")
    return
end
-- Everything carried: bags, crystals, key items, armoury chest and worn gear.
local carried = Inventory.GetEquippedItemCount(FIRE_SHARD)
-- The default selection is the four bag pages, where ordinary items are.
local inBags = Inventory.GetItemCount(FIRE_SHARD)
local gil = Inventory.GetItemCount(GIL, InventoryType.Currency)
-- Saddlebags read only after their window was opened this session.
local stored, known = Inventory.GetItemCount(FIRE_SHARD, InventoryGroup.Saddlebags)
log(string.format("Fire Shards: %d in the crystal container, %d carried in all, %d in the bags, saddlebags %s; gil %d",
    inCrystals, carried, inBags, known and tostring(stored) or "not opened yet", gil))
```

### Desynthesize, reduce or lower the quality of an item

One request per call on a slot the caller picked; each needs its unlock and the game answers in its own window.

Changes game state. Uses `Api.InventorySlot:Desynthesize`, `Api.InventorySlot:Reduce`, `Api.InventorySlot:LowerQuality`.

```lua
-- how: "desynthesize" (gear, Desynthesis unlocked), "reduce" (collectables, Aetherial
-- Reduction unlocked) or "lower" (HQ to NQ). Stale: the slot no longer holds that item.
local function BreakDown(slot, how)
    local submitted, status
    if how == "desynthesize" then
        submitted, status = slot:Desynthesize()
    elseif how == "reduce" then
        submitted, status = slot:Reduce()
    elseif how == "lower" then
        submitted, status = slot:LowerQuality()
    else
        return false, "unknown operation"
    end
    return submitted, status
end
```

### Discard one stack, guarded

Check that the slot still holds the expected item and that it is not HQ, collectable or part of a gear set before the request.

Changes game state. Uses `Inventory.GetSlot`, `Inventory.DiscardItem`.

```lua
-- Call only for an item the player chose to throw away.
local function DiscardStack(containerType, slotIndex, expectedItemId)
    local slot = Inventory.GetSlot(containerType, slotIndex)
    if not slot or slot.ItemId ~= expectedItemId then
        return false, "the slot changed"
    end
    if slot.IsHQ or slot.IsCollectable or slot.IsInGearset then
        return false, "kept: HQ, collectable or in a gear set"
    end
    local submitted, status, result = Inventory.DiscardItem(containerType, slotIndex)
    if not submitted then
        return false, status .. " " .. tostring(result)
    end
    return true -- the stack disappears once the server answers
end
```

### Eat the best food for the current job

Pick the food that helps the job most and eat it when Well Fed (status 48) is missing; an HQ stack needs its HQ ID.

Changes game state. Uses `Inventory.FindFood`, `Actions.Use`.

```lua
local WELL_FED = 48 -- Status row 48, Well Fed: a stable ID.

-- Call outside combat while standing; returns true when the request went out.
local function EatIfHungry(keep)
    local player = Entities.GetPlayer()
    if not player or player:HasStatus(WELL_FED) ~= false then
        return false -- fed already, or unknown
    end
    local slot = Inventory.FindFood(player.ClassJobId, keep)
    if not slot then
        return false
    end
    local id = slot.IsHQ and slot.ItemId + 1000000 or slot.ItemId -- by the base ID an HQ stack is refused
    local submitted, status = Actions.Use(ActionType.Item, id)
    if not submitted then
        log("Food refused: " .. status)
    end
    return submitted
end
```

### Extract materia from fully spiritbonded gear

Find worn or carried gear at 100 percent spiritbond and extract one per call; the game needs Materia Extraction unlocked and a free bag slot.

Changes game state. Uses `Inventory.CreateQuery`, `Api.InventoryQuery:SetContainers`, `Api.InventoryQuery:Add`, `Api.InventorySlot:ExtractMateria`, `Inventory.GetFreeSlots`.

```lua
-- Call outside combat and while not mounted, once per few seconds until it returns false.
local function ExtractNext()
    if Inventory.GetFreeSlots() < 1 then
        return false, "bags full"
    end
    local query = Inventory.CreateQuery()
    query:SetContainers(InventoryGroup.Equipped, InventoryGroup.Armoury)
    query:Add(InventoryValue.Spiritbond, ValueCompare.GreaterOrEqual, 1)
    for _, slot in Inventory.Iterate(query) do
        local submitted, status, result = slot:ExtractMateria()
        if not submitted then
            return false, status .. " " .. tostring(result)
        end
        return true
    end
    return false, "nothing to extract"
end
```

### Fill the transmutation window

Add items to the open transmutation window one per update, check the five positions, then confirm.

Changes game state. Uses `Api.Inventory.Transmutation.GetData`, `Api.Inventory.Transmutation.Add`, `Api.Inventory.Transmutation.Remove`, `Api.Inventory.Transmutation.Confirm`, `Api.Inventory.TransmutationData:GetSlot`.

```lua
-- slots: the items to give, as slot handles. Returns nil while working.
local function TransmuteStep(slots)
    local data = Inventory.Transmutation.GetData()
    if not data or not data.IsActive then
        return false, "the transmutation window is not open"
    end
    local filled = 0
    for position = 1, 5 do
        local item = data:GetSlot(position)
        if item then
            filled = filled + 1
            if item.Quantity == 0 then
                Inventory.Transmutation.Remove(position) -- an emptied stack
                return nil
            end
        end
    end
    local nextSlot = slots[filled + 1]
    if nextSlot and filled < 5 then
        local submitted, status = Inventory.Transmutation.Add(nextSlot)
        if not submitted then
            return false, status
        end
        return nil
    end
    return Inventory.Transmutation.Confirm()
end
```

### Find an item in the saddlebags, the dresser and with the retainers

Names every storage outside the bags that holds an item, without a bell or an open window.

Read-only. Uses `Inventory.FindRemembered`, `Inventory.GetItemCount`, `Retainers.Iterate`.

```lua
local ITEM_ID = 5333 -- Hempen Yarn
local places, total = Inventory.FindRemembered(ITEM_ID)
local names = {}
for _, retainer in Retainers.Iterate() do -- empty until a summoning bell was used this session
    names[retainer.Id] = retainer.Name
end
local lines = {}
for index, place in ipairs(places) do
    local name = place.Kind == "Retainer" and names[place.RetainerId] or place.Kind
    -- IsCurrent false: from the game's saved file, not yet confirmed in this session.
    lines[index] = string.format("%s %d%s", name, place.Quantity, place.IsCurrent and "" or "?")
end
log(string.format("Item %d: %d in the bags, %d elsewhere %s", ITEM_ID, Inventory.GetItemCount(ITEM_ID),
    total, table.concat(lines, ", ")))
```

### Find worn gear and repair it with Dark Matter

A query over the equipped gear and armoury chest finds items below 30 percent condition; the repair is a function you call.

Changes game state. Uses `Inventory.CreateQuery`, `Api.InventoryQuery:SetContainers`, `Api.InventoryQuery:Add`, `Api.InventorySlot:Repair`, `Inventory.RepairAll`.

```lua
-- Condition is 0 to 1; 0.3 is 30 percent.
local function FindWornGear()
    local query = Inventory.CreateQuery()
    query:SetContainers(InventoryGroup.Equipped, InventoryGroup.Armoury)
    query:Add(InventoryValue.Condition, ValueCompare.Less, 0.3)
    local worn = {}
    for _, slot in Inventory.Iterate(query) do
        worn[#worn + 1] = slot
    end
    return worn
end

-- Call outside combat; the game checks the Dark Matter grade per item.
local function RepairWornGear()
    local worn = FindWornGear()
    if #worn == 0 then
        return true
    end
    -- One request repairs every worn piece that is equipped.
    local submitted, status = Inventory.RepairAll(InventoryType.EquippedItems, true)
    if not submitted then
        log("Repair refused: " .. status)
        return false
    end
    -- Armoury pieces are repaired one by one; Stale means the slot changed.
    for _, slot in ipairs(worn) do
        if slot.ContainerType ~= InventoryType.EquippedItems then
            local ok, why = slot:Repair(true)
            if not ok then
                log("Not repaired: " .. tostring(slot.ItemId) .. " " .. why)
            end
        end
    end
    return true
end
```

### List the bags with names and free slots

Walk the bag slots once, name each stack and count the free slots.

Read-only; needs a character in game. Uses `Inventory.Iterate`, `Inventory.GetFreeSlots`, `Items.GetItemName`.

```lua
local free, complete = Inventory.GetFreeSlots(InventoryGroup.PlayerBags)
if not complete then
    log("Bags not loaded yet")
    return
end
local lines = {}
-- Iterate is a for-loop iterator over non-empty slots; never keep it across updates.
for _, slot in Inventory.Iterate(InventoryGroup.PlayerBags) do
    local name = Items.GetItemName(slot.ItemId) or ("item " .. tostring(slot.ItemId))
    lines[#lines + 1] = string.format("%s x%d%s (%s slot %d)", name, slot.Quantity or 0,
        slot.IsHQ and " HQ" or "", InventoryTypeNames[slot.ContainerType] or "?", slot.Slot)
end
log(#lines .. " stacks, " .. free .. " free slots")
log(table.concat(lines, "\n"))
```

### List the materia on the worn gear

Materia row IDs and grades of each equipped piece, read from its slot.

Read-only; needs a character in game. Uses `Api.InventorySlot:GetMateriaIds`, `Api.InventorySlot:GetMateriaGrades`.

```lua
local pieces, lines = 0, {}
for _, slot in Inventory.Iterate(InventoryType.EquippedItems) do
    pieces = pieces + 1
    local ids = { slot:GetMateriaIds() }
    local grades = { slot:GetMateriaGrades() }
    local parts = {}
    for index = 1, 5 do
        if ids[index] and ids[index] ~= 0 then
            parts[#parts + 1] = string.format("%d (grade %s)", ids[index], tostring(grades[index]))
        end
    end
    if #parts > 0 then
        lines[#lines + 1] = string.format("%s: %s", Items.GetItemName(slot.ItemId) or slot.ItemId, table.concat(parts, ", "))
    end
end
log(string.format("Worn gear: %d pieces, %s", pieces, #lines > 0 and table.concat(lines, "; ") or "no materia"))
```

### Mark an item to keep, or sell one stack once

Change the player's item list and once-orders; MinionCore's sale follows them. These are settings, not game requests.

Changes game state. Uses `Inventory.SetItemChoice`, `Inventory.SetOnceOrder`, `Inventory.FindDisposal`.

```lua
-- Call only for a choice the player made.
local function KeepForever(itemId)
    return Inventory.SetItemChoice(itemId, "Keep") -- never sold; nil lets the filters decide
end

local function SellOnceAtVendor(itemId, hq, quantity)
    return Inventory.SetOnceOrder(itemId, hq, quantity, "Vendor") -- quantity 0 removes the order
end

-- The next stack the settings sell, leaving out items a running task still needs.
local function NextToSell(stillNeeded)
    local slot, disposal = Inventory.FindDisposal(stillNeeded, InventoryGroup.PlayerBags)
    return slot, disposal and disposal.UnitPrice
end
```

### Meld a materia into a piece of gear

Open the melding window for the gear, then meld; the first meld call only begins melding (Pending), so call again on a later update.

Changes game state. Uses `Api.InventorySlot:OpenMelding`, `Api.InventorySlot:MeldMateria`, `Api.InventorySlot:RetrieveMateria`.

```lua
-- gear, materia: slot handles from Inventory.GetSlot. Returns nil while working.
local function MeldStep(gear, materia)
    local submitted, status = gear:MeldMateria(materia)
    if status == "Unavailable" then
        -- The melding window is not open for this item yet.
        local opened, why = gear:OpenMelding()
        if not opened then
            return false, why -- Rejected: Materia Melding not learned, or another window open
        end
        return nil
    end
    if status == "Pending" then
        return nil -- melding begun; the next call sends the meld
    end
    return submitted, status -- Submitted: the materia leaves the bags once the server answers
end

-- Takes every materia off the item (they break); call only when the player asked.
local function RetrieveAll(gear)
    return gear:RetrieveMateria()
end
```

### Move a stack into the saddlebags

Open the saddlebag window, wait until it shows, then move one bag stack into a free saddlebag slot; called from OnUpdate until it finishes.

Changes game state. Uses `Inventory.OpenSaddlebags`, `Inventory.GetContainerSize`, `Inventory.GetSlot`, `Inventory.MoveItem`, `GameGUI.IsWindowVisible`.

```lua
-- A move into the saddlebags while their window is closed would drop the
-- connection, so MoveItem refuses it (Unavailable). Result 6 = too soon after
-- another move or still loading: try again on a later update.
local shownAt = nil

local function FindFreeSaddlebagSlot()
    for _, container in ipairs({ InventoryType.SaddleBag1, InventoryType.SaddleBag2 }) do
        for index = 0, (Inventory.GetContainerSize(container) or 0) - 1 do
            local slot = Inventory.GetSlot(container, index)
            if slot and slot.IsEmpty then
                return container, index
            end
        end
    end
end

-- Returns nil while working, true when moved, false with a reason when it cannot.
local function StoreStack(bagSlot)
    if not GameGUI.IsWindowVisible("InventoryBuddy") then
        shownAt = nil
        local submitted, status = Inventory.OpenSaddlebags()
        if not submitted then
            return false, "saddlebags: " .. status -- not unlocked, flying, busy
        end
        return nil
    end
    shownAt = shownAt or MonotonicNow()
    if MonotonicNow() - shownAt < 1000 then
        return nil -- the contents arrive a moment after the window
    end
    local container, index = FindFreeSaddlebagSlot()
    if not container then
        return false, "saddlebags full"
    end
    local submitted, status, result = Inventory.MoveItem(bagSlot.ContainerType, bagSlot.Slot,
        container, index)
    if submitted then
        return true
    end
    if result == 6 then
        return nil
    end
    return false, status .. " " .. tostring(result)
end
```

### Open coffers and use unlock items

FindItemToUse picks the next coffer or unlock item; the game's answer can say Rejected while the item is still used, so judge by the count and stop after three tries.

Changes game state. Uses `Inventory.FindItemToUse`, `Inventory.GetItemCount`, `Actions.Use`, `Player.HasCondition`.

```lua
local skip = {}      -- items the game would not use; FindItemToUse leaves them out
local tries = {}     -- per item: attempts and the count before them
local nextTryAt = 0

-- Call from OnUpdate while the character stands idle; returns false when nothing is left.
local function UseNextItem()
    if Player.HasCondition("InCombat") or Player.HasCondition("Mounted")
        or Player.HasCondition("OccupiedInEvent") or MonotonicNow() < nextTryAt then
        return true
    end
    local slot = Inventory.FindItemToUse(skip, 2) -- keep 2 bag slots free
    if not slot then
        return false
    end
    local itemId = slot.ItemId
    local count = Inventory.GetItemCount(itemId)
    local entry = tries[itemId]
    if entry and count < entry.count then
        tries[itemId] = nil -- the last use worked, whatever its status said
        entry = nil
    end
    entry = entry or { attempts = 0, count = count }
    if entry.attempts >= 3 then
        skip[itemId] = true
        return true
    end
    entry.attempts = entry.attempts + 1
    tries[itemId] = entry
    local id = slot.IsHQ and itemId + 1000000 or itemId
    local submitted, status = Actions.Use(ActionType.Item, id)
    if not submitted then
        log("Use " .. itemId .. ": " .. status)
    end
    nextTryAt = MonotonicNow() + 3000 -- the cast and the server answer take time
    return true
end
```

### Read the Free Company chest's history

What went into and out of the open Free Company chest, summed up per item.

Read-only. Uses `Inventory.GetFreeCompanyChestHistory`, `GameData.GetCachedRow`.

```lua
-- GameGUI.OpenFreeCompanyChestHistory opens the window from the open chest.
local entries = Inventory.GetFreeCompanyChestHistory()
if not entries then
    log("History: the window is closed")
    return
end
local balance = {}
for _, entry in ipairs(entries) do
    balance[entry.ItemId] = (balance[entry.ItemId] or 0) + (entry.IsDeposit and entry.Quantity or -entry.Quantity)
end
log(string.format("History: %d moves", #entries))
for itemId, quantity in pairs(balance) do
    log(GameData.GetCachedRow("Item", itemId).Name, string.format("%+d", quantity))
end
```

### See what the Inventory settings would sell

Read the stacks the active profile's sell settings take, and the player's choice for one item.

Read-only; needs a character in game. Uses `Inventory.GetDisposals`, `Inventory.GetItemChoice`, `Inventory.GetOnceOrders`.

```lua
local disposals = Inventory.GetDisposals()
if not disposals then
    log("Not readable now (just changed zone, or a container is loading)")
    return
end
local vendor, market, saddlebags = 0, 0, 0
for _, stack in ipairs(disposals) do
    if stack.Store then
        saddlebags = saddlebags + 1
    elseif stack.ForMarket then
        market = market + 1
    elseif stack.Sell then
        vendor = vendor + 1
    end
end
log(string.format("%d for the vendor, %d for the market, %d kept for the saddlebags",
    vendor, market, saddlebags))
local first = disposals[1]
if first then
    -- Keep, Use, Vendor or Market; nil when the filters decide.
    log(Items.GetItemName(first.ItemId), Inventory.GetItemChoice(first.ItemId))
end
log(#Inventory.GetOnceOrders() .. " once-orders")
```

### Sort the first bag page and wait for it

Start the sort, then read its progress on later updates.

Changes game state. Uses `Inventory.Sort`, `Inventory.GetSortState`, `Inventory.GetSortedSlot`.

```lua
local sorting = false

-- Returns nil while sorting, true when done, false when the game refused.
local function SortBag()
    if not sorting then
        local submitted, status = Inventory.Sort(InventoryType.Inventory1)
        if not submitted then
            log("Sort refused: " .. status)
            return false
        end
        sorting = true
        return nil
    end
    local busy, percent = Inventory.GetSortState(InventoryType.Inventory1)
    if busy then
        return nil -- percent is the progress, 0 to 100
    end
    sorting = false
    -- The item shown first after the sort; positions count from 1.
    local first = Inventory.GetSortedSlot(InventoryType.Inventory1, 1)
    log("First item: " .. tostring(first and first.ItemId))
    return true
end
```

### Split part of a stack off

Split a few units into another free slot, for a trade or a hand-in that takes an exact count.

Changes game state. Uses `Inventory.GetSlot`, `Inventory.SplitItem`.

```lua
local function SplitOff(containerType, slotIndex, quantity)
    local slot = Inventory.GetSlot(containerType, slotIndex)
    if not slot or (slot.Quantity or 0) <= quantity then
        return false, "the stack is not larger than " .. quantity
    end
    local submitted, status, result = Inventory.SplitItem(containerType, slotIndex, quantity)
    if not submitted then
        return false, status .. " " .. tostring(result) -- result 6: too soon, try later
    end
    return true
end
```

### Use the Free Company chest

With the chest window open: load a compartment, then move part of a bag stack into its first free slot, take items out, or move gil; what is in the chest belongs to the company.

Changes game state. Uses `Inventory.GetFreeCompanyChest`, `GameGUI.SelectFreeCompanyChestCompartment`, `Inventory.GetContainerSize`, `Inventory.GetSlot`, `Inventory.MoveItem`, `Inventory.DepositFreeCompanyChestGil`, `GameGUI.CloseFreeCompanyChest`.

```lua
local selectAt = 0

-- compartment: 1 to 5. Returns the InventoryType once its content is there, nil
-- while it loads or the window is closed, false when you may not see it.
local function LoadCompartment(compartment)
    local chest = Inventory.GetFreeCompanyChest()
    if not chest then
        return nil -- interact with a Company Chest first
    end
    local wanted = InventoryType["FreeCompanyPage" .. compartment]
    for _, container in ipairs(chest.Containers) do
        if container.Type == wanted then
            if container.Access == "None" then
                return false
            end
            if container.IsLoaded then
                return wanted, container.Access
            end
            if MonotonicNow() >= selectAt then
                selectAt = MonotonicNow() + 4000 -- the game loads one part at a time, 3 s each
                GameGUI.SelectFreeCompanyChestCompartment(compartment)
            end
            return nil
        end
    end
    return false -- the company's rank does not open this compartment
end

-- Call from OnUpdate until it returns true or false.
local function DepositItems(compartment, bagSlot, quantity)
    local container, access = LoadCompartment(compartment)
    if not container then
        return container
    end
    if access == "View" then
        return false
    end
    for index = 0, Inventory.GetContainerSize(container) - 1 do
        if Inventory.GetSlot(container, index).IsEmpty then
            local submitted, status, result = Inventory.MoveItem(bagSlot.ContainerType, bagSlot.Slot, container, index, quantity)
            if not submitted and result == 6 then
                return nil -- an earlier move still waits for the server
            end
            -- Submitted: the items move once the server answered (IsBusy until then).
            return submitted, status
        end
    end
    return false
end

local function DepositGil(gil)
    local chest = Inventory.GetFreeCompanyChest()
    if not chest or not chest.Gil or chest.IsBusy then
        return nil
    end
    return Inventory.DepositFreeCompanyChestGil(gil)
end

local function CloseChest()
    return GameGUI.CloseFreeCompanyChest()
end
```

## Functions

### `Api.InventoryQuery:Add(field, comparison, value)`

Adds one condition.

```lua
query:Add(InventoryValue.Condition,
    ValueCompare.Less, 0.5)
```

### `Api.InventoryQuery:Clear()`

Removes all conditions.

```lua
query:Clear()
```

### `Inventory.CreateQuery()`

Creates an empty query.

```lua
local query = Inventory.CreateQuery()
query:SetContainer(InventoryGroup.PlayerBags)
query:Add(InventoryValue.IsHQ, ValueCompare.Equal, true)
for _, slot in Inventory.Iterate(query) do
    log(slot.ItemId, slot.Quantity)
end
```

### `Api.InventoryQuery:GetConditionCount()`

Number of AND conditions (0 to 32).

```lua
local count = query:GetConditionCount()
```

### `Api.InventoryQuery:GetContainer()`

Returns the selection when exactly one value was selected, or nil for a union of selections.

```lua
local selection = query:GetContainer()
```

### `Inventory.Iterate(selection)`

Iterates non-empty slots in one container selection.

```lua
local query = Inventory.CreateQuery()
query:SetContainer(InventoryGroup.PlayerBags)
query:Add(InventoryValue.IsHQ, ValueCompare.Equal, true)
for _, slot in Inventory.Iterate(query) do
    log(slot.ItemId, slot.Quantity)
end
```

### `Api.InventoryQuery:Remove(field)`

Removes all conditions for one InventoryValue field.

```lua
query:Remove(InventoryValue.Condition)
```

### `Api.InventoryQuery:SetContainer(container)`

Selects one container group or physical container.

```lua
query:SetContainer(InventoryGroup.Armoury)
```

### `Api.InventoryQuery:SetContainers(...)`

Selects the union of the supplied groups and containers.

```lua
query:SetContainers(InventoryGroup.PlayerBags,
    InventoryGroup.Saddlebags)
```

## Shown in recipes

- `Api.InventorySlot:GetMateriaIds()`: Returns five materia row IDs in slot order, or nothing while the slot is stale. See recipe "List the materia on the worn gear".
- `Api.InventorySlot:GetMateriaGrades()`: Returns five materia grades in slot order, or nothing while the slot is stale. See recipe "List the materia on the worn gear".
- `Api.InventorySlot:RetrieveMateria()`: Requests materia retrieval from this item. See recipe "Meld a materia into a piece of gear".
- `Api.InventorySlot:Desynthesize()`: Requests desynthesis for this item. See recipe "Desynthesize, reduce or lower the quality of an item".
- `Api.InventorySlot:Reduce()`: Requests reduction for this item. See recipe "Desynthesize, reduce or lower the quality of an item".
- `Api.InventorySlot:ExtractMateria()`: Extracts materia from this item. See recipe "Extract materia from fully spiritbonded gear".
- `Api.InventorySlot:OpenMelding()`: Opens the materia melding UI for this item. See recipe "Meld a materia into a piece of gear".
- `Api.InventorySlot:MeldMateria(materia)`: Melds a materia into this item, as the melding window does, without its confirm dialog. See recipe "Meld a materia into a piece of gear".
- `Api.InventorySlot:LowerQuality()`: Lowers item quality by one step. See recipe "Desynthesize, reduce or lower the quality of an item".
- `Api.InventorySlot:Repair(useDarkMatter)`: Requests repair for this item. See recipe "Find worn gear and repair it with Dark Matter".
- `Api.Inventory.TransmutationData:GetSlot(index)`: Returns one of the five selected items, or nil if that position is empty. See recipe "Fill the transmutation window".
- `Api.Inventory.Transmutation.GetData()`: Returns copied state, or nil when the transmutation agent is unavailable. See recipe "Fill the transmutation window".
- `Api.Inventory.Transmutation.Add(slot)`: Adds a valid inventory item to the current selection. See recipe "Fill the transmutation window".
- `Api.Inventory.Transmutation.Remove(index)`: Removes one selected item by position. See recipe "Fill the transmutation window".
- `Api.Inventory.Transmutation.Confirm()`: Confirms the current selection with the game. See recipe "Fill the transmutation window".
- `Inventory.GetSlot(containerType, slot)`: Returns a slot handle, including for an empty slot, or nil when the container or slot is unavailable. See recipe "Discard one stack, guarded".
- `Inventory.GetItemCount(itemId, selection, hq, collectable)`: Counts matching items by quantity. See recipe "Count an item the character has".
- `Inventory.GetEquippedItemCount(itemId, hq, collectable)`: Counts an item the character carries: the bags, crystals, key items, the armoury chest and the equipped gear. See recipe "Count an item the character has".
- `Inventory.GetFreeSlots(selection)`: Counts empty slots in one group or container. See recipe "Take everything out of the mailbox" in `Social.md`.
- `Inventory.GetContainerSize(containerType)`: Returns the slot count for one loaded physical container, or nil when it is not loaded. See recipe "Move a stack into the saddlebags".
- `Inventory.NormalizeItemId(itemId)`: Converts an encoded HQ or collectable item ID to its base Item ID. See recipe "Classify the first bag item".
- `Inventory.IsItemObtained(itemId)`: The game's "Obtained" mark of an unlock item: whether the character already has the minion, mount, orchestrion roll, Triple Triad card, unlock link (emote, hairstyle and the like), barding, fashion accessory or facewear its ItemAction teaches. See recipe "Classify the first bag item".
- `Inventory.GetItemIdBySpecialId(specialId)`: Returns the currency item of a special currency ID, such as a scrip. See recipe "Classify the first bag item".
- `Inventory.GetSortedSlot(containerType, displayPosition)`: Returns the item in a displayed sort position, or nil while sorting or when unavailable. See recipe "Sort the first bag page and wait for it".
- `Inventory.GetSortState(containerType)`: Returns whether a container is sorting and its progress. See recipe "Sort the first bag page and wait for it".
- `Inventory.Sort(containerType)`: Starts sorting one physical container. See recipe "Sort the first bag page and wait for it".
- `Inventory.MoveItem(sourceType, sourceSlot, destinationType, destinationSlot, quantity)`: Requests a move between native slots, sent to the server as the game's own drag does; the game performs its own operation checks. See recipe "Move a stack into the saddlebags".
- `Inventory.FindRemembered(itemId, hq)`: Which of the remembered storages hold an item. See recipe "Find an item in the saddlebags, the dresser and with the retainers".
- `Inventory.GetFreeCompanyChest()`: The open Free Company chest. See recipe "Use the Free Company chest".
- `Inventory.GetFreeCompanyChestHistory()`: The open history of the Free Company chest (FreeCompanyChestLog; GameGUI.OpenFreeCompanyChestHistory), newest first, at most 100 moves. See recipe "Read the Free Company chest's history".
- `Inventory.DepositFreeCompanyChestGil(gil)`: Puts gil into the open Free Company chest. See recipe "Use the Free Company chest".
- `Inventory.OpenSaddlebags()`: Opens the saddlebag window (InventoryBuddy) as the Chocobo Saddlebag main command does; the game then loads the contents. See recipe "Move a stack into the saddlebags".
- `Inventory.GetDisposals()`: The stacks in the bags and the armoury chest (not soul crystals) the active profile's Inventory settings (Profile.Inventory) sell or keep for the saddlebags (Sell, Store), in container order. See recipe "See what the Inventory settings would sell".
- `Inventory.FindDisposal(reserved, container)`: The next carried stack the Inventory settings sell, skipping items a caller still needs and crafting materials only kept for the saddlebags (Sell false). See recipe "Mark an item to keep, or sell one stack once".
- `Inventory.FindItemToUse(skip, keepFree, always)`: The next stack in the bags worth using (the item's ItemAction): one of `always`, whatever it does, while one bag slot more than `keepFree` is free; one that unlocks something the character does not have yet (a minion, mount, orchestrion roll, Triple Triad card, emote or hairstyle, barding, fashion accessory, facewear, master recipe book or framer's kit; an unknown state, such as a framer's kit's, counts), a gear set that unpacks into its pieces (ArchiveItem), a random-prize coffer (Wrapped Present, Venture Coffer, Fete Present, Materiel Container 3.0 and 4.0, Sanctuary Materiel Container and Keybound Coffer), job quest armor (Valor Armor Coffer and the like) or a quest gear coffer (Level N Weapon Coffer, White Oak to Ra'Kaznar), on a class or job it holds gear for that has reached its level. See recipe "Open coffers and use unlock items".
- `Inventory.FindFood(classJobId, keep)`: The food in the bags that helps a job most: for gatherers the most GP, Gathering and Perception, for crafters the most CP, Craftsmanship and Control (HQ values for HQ stacks); with none of those, or for other jobs, any food, the cheapest first. See recipe "Eat the best food for the current job".
- `Inventory.IsCraftingMaterial(itemId)`: Whether an item is a crafting material: an ingredient of a recipe, and not gear. See recipe "Classify the first bag item".
- `Inventory.GetItemChoice(itemId)`: The player's choice for an item in the shared item lists: Keep (never sold), Use (never sold, used while carried with UseItems on), Vendor or Market (always sold there); nil when the filters decide. See recipe "See what the Inventory settings would sell".
- `Inventory.SetItemChoice(itemId, choice)`: Sets the player's choice for an item (see Inventory.GetItemChoice), replacing the old one. See recipe "Mark an item to keep, or sell one stack once".
- `Inventory.GetOnceOrders()`: The logged-in character's once-orders, oldest first, as new tables. See recipe "See what the Inventory settings would sell".
- `Inventory.SetOnceOrder(itemId, hq, quantity, place)`: Orders the logged-in character to sell one stack of an item and quality once, at the next sale, whatever the item choices and filters say, also with materia, collectable, unique or a quest's hand-in; a gear set's item stays. See recipe "Mark an item to keep, or sell one stack once".
- `Inventory.SplitItem(containerType, slot, quantity)`: Splits part of a stack into another available slot. See recipe "Split part of a stack off".
- `Inventory.DiscardItem(containerType, slot)`: Requests that an item be discarded. See recipe "Discard one stack, guarded".
- `Inventory.RepairAll(containerType, useDarkMatter)`: Requests repair for every repairable item in a physical container. See recipe "Find worn gear and repair it with Dark Matter".

## No example yet

- `Inventory.GetWeeklyTomestones()`: The tomestone with a weekly limit.
- `Inventory.GetRememberedStorages()`: What the game's item search knows of the saddlebags, the glamour dresser and the retainers.
- `Inventory.WithdrawFreeCompanyChestGil(gil)`: Takes gil out of the open Free Company chest.
- `Inventory.FindPotion(classJobId, keep)`: The medicine in the bags that raises a combat job's main attribute (ClassJob.PrimaryStat) most, by its cap (the HQ cap for an HQ stack): a tincture or gemdraught. (Needs API-Lib)
