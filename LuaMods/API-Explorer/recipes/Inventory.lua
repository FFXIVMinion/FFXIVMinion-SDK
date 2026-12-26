-- Inventory recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Risky ones define functions; nothing runs.
do
ApiExplorerRegistry.AddRecipes("Inventory", [[
Inventory reads the character's containers (bags, crystals, armoury chest, equipped gear,
saddlebags and retainer pages while their window is open) and sends item operations: move,
split, discard, sort, repair, materia. Most tasks start with `Inventory.GetItemCount`,
`Inventory.Iterate` (filtered by `Inventory.CreateQuery`) and `Inventory.GetFreeSlots`.
Needs a character in game. Use an item with `Actions.Use(ActionType.Item, id)`, its HQ
stack with id + 1000000; names and static data are in Items.]], {
    {
        id = "CountItem",
        title = "Count an item the character has",
        summary = "Each container holds its own kind of item: count where the item lives, or everything carried at once; currency and saddlebags have their own selections.",
        uses = { "Inventory.GetItemCount", "Inventory.GetEquippedItemCount" },
        safe = true,
        needs = "character",
        expect = "Fire Shards: %d+ in the crystal container",
        example = [[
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
    inCrystals, carried, inBags, known and tostring(stored) or "not opened yet", gil))]],
    },
    {
        id = "BagOverview",
        title = "List the bags with names and free slots",
        summary = "Walk the bag slots once, name each stack and count the free slots.",
        uses = { "Inventory.Iterate", "Inventory.GetFreeSlots", "Items.GetItemName" },
        safe = true,
        needs = "character",
        expect = "^%d+ stacks, %d+ free slots",
        example = [[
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
log(table.concat(lines, "\n"))]],
    },
    {
        id = "FindWornGear",
        title = "Find worn gear and repair it with Dark Matter",
        summary = "A query over the equipped gear and armoury chest finds items below 30 percent condition; the repair is a function you call.",
        uses = { "Inventory.CreateQuery", "InventoryQuery.SetContainers", "InventoryQuery.Add",
            "InventorySlot.Repair", "Inventory.RepairAll" },
        example = [[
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
end]],
    },
    {
        id = "StoreInSaddlebags",
        title = "Move a stack into the saddlebags",
        summary = "Open the saddlebag window, wait until it shows, then move one bag stack into a free saddlebag slot; called from OnUpdate until it finishes.",
        uses = { "Inventory.OpenSaddlebags", "Inventory.GetContainerSize", "Inventory.GetSlot",
            "Inventory.MoveItem", "GameGUI.IsWindowVisible" },
        example = [[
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
end]],
    },
    {
        id = "FreeCompanyChestHistory",
        title = "Read the Free Company chest's history",
        summary = "What went into and out of the open Free Company chest, summed up per item.",
        uses = { "Inventory.GetFreeCompanyChestHistory", "GameData.GetCachedRow" },
        safe = true,
        expect = "^History",
        example = [[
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
end]],
    },
    {
        id = "FreeCompanyChest",
        title = "Use the Free Company chest",
        summary = "With the chest window open: load a compartment, then move part of a bag stack into its first free slot, take items out, or move gil; what is in the chest belongs to the company.",
        uses = { "Inventory.GetFreeCompanyChest", "GameGUI.SelectFreeCompanyChestCompartment", "Inventory.GetContainerSize",
            "Inventory.GetSlot", "Inventory.MoveItem", "Inventory.DepositFreeCompanyChestGil", "GameGUI.CloseFreeCompanyChest" },
        example = [[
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
end]],
    },
    {
        id = "UseFoundItems",
        title = "Open coffers and use unlock items",
        summary = "FindItemToUse picks the next coffer or unlock item; the game's answer can say Rejected while the item is still used, so judge by the count and stop after three tries.",
        uses = { "Inventory.FindItemToUse", "Inventory.GetItemCount", "Actions.Use", "Player.HasCondition" },
        example = [[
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
end]],
    },
    {
        id = "SaleOverview",
        title = "See what the Inventory settings would sell",
        summary = "Read the stacks the active profile's sell settings take, and the player's choice for one item.",
        uses = { "Inventory.GetDisposals", "Inventory.GetItemChoice", "Inventory.GetOnceOrders" },
        safe = true,
        needs = "character",
        expect = "^%d+ for the vendor, %d+ for the market",
        example = [[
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
log(#Inventory.GetOnceOrders() .. " once-orders")]],
    },
    {
        id = "DiscardStack",
        title = "Discard one stack, guarded",
        summary = "Check that the slot still holds the expected item and that it is not HQ, collectable or part of a gear set before the request.",
        uses = { "Inventory.GetSlot", "Inventory.DiscardItem" },
        example = [[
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
end]],
    },
    {
        id = "ClassifyItem",
        title = "Classify the first bag item",
        summary = "Base ID of an HQ stack, whether it is a crafting material or an unlock the character has, and which currency a special ID names.",
        uses = { "Inventory.NormalizeItemId", "Inventory.IsCraftingMaterial", "Inventory.IsItemObtained",
            "Inventory.GetItemIdBySpecialId" },
        safe = true,
        needs = "character",
        expect = "crafting material: %a+; ",
        example = [[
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
log("Special currency 2 is item " .. tostring(Inventory.GetItemIdBySpecialId(2)))]],
    },
    {
        id = "EatFood",
        title = "Eat the best food for the current job",
        summary = "Pick the food that helps the job most and eat it when Well Fed (status 48) is missing; an HQ stack needs its HQ ID.",
        uses = { "Inventory.FindFood", "Actions.Use" },
        example = [[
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
end]],
    },
    {
        id = "MateriaOverview",
        title = "List the materia on the worn gear",
        summary = "Materia row IDs and grades of each equipped piece, read from its slot.",
        uses = { "InventorySlot.GetMateriaIds", "InventorySlot.GetMateriaGrades" },
        safe = true,
        needs = "character",
        -- Pieces read proves the call; gear without materia is an honest answer.
        expect = "^Worn gear: [1-9]%d* pieces",
        example = [[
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
log(string.format("Worn gear: %d pieces, %s", pieces, #lines > 0 and table.concat(lines, "; ") or "no materia"))]],
    },
    {
        id = "ExtractMateria",
        title = "Extract materia from fully spiritbonded gear",
        summary = "Find worn or carried gear at 100 percent spiritbond and extract one per call; the game needs Materia Extraction unlocked and a free bag slot.",
        uses = { "Inventory.CreateQuery", "InventoryQuery.SetContainers", "InventoryQuery.Add",
            "InventorySlot.ExtractMateria", "Inventory.GetFreeSlots" },
        example = [[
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
end]],
    },
    {
        id = "SplitStack",
        title = "Split part of a stack off",
        summary = "Split a few units into another free slot, for a trade or a hand-in that takes an exact count.",
        uses = { "Inventory.GetSlot", "Inventory.SplitItem" },
        example = [[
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
end]],
    },
    {
        id = "KeepOrSell",
        title = "Mark an item to keep, or sell one stack once",
        summary = "Change the player's item list and once-orders; MinionCore's sale follows them. These are settings, not game requests.",
        uses = { "Inventory.SetItemChoice", "Inventory.SetOnceOrder", "Inventory.FindDisposal" },
        example = [[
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
end]],
    },
    {
        id = "BreakDown",
        title = "Desynthesize, reduce or lower the quality of an item",
        summary = "One request per call on a slot the caller picked; each needs its unlock and the game answers in its own window.",
        uses = { "InventorySlot.Desynthesize", "InventorySlot.Reduce", "InventorySlot.LowerQuality" },
        example = [[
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
end]],
    },
    {
        id = "MeldMateria",
        title = "Meld a materia into a piece of gear",
        summary = "Open the melding window for the gear, then meld; the first meld call only begins melding (Pending), so call again on a later update.",
        uses = { "InventorySlot.OpenMelding", "InventorySlot.MeldMateria", "InventorySlot.RetrieveMateria" },
        example = [[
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
end]],
    },
    {
        id = "Transmute",
        title = "Fill the transmutation window",
        summary = "Add items to the open transmutation window one per update, check the five positions, then confirm.",
        uses = { "Inventory.Transmutation.GetData", "Inventory.Transmutation.Add", "Inventory.Transmutation.Remove",
            "Inventory.Transmutation.Confirm", "Inventory.TransmutationData.GetSlot" },
        example = [[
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
end]],
    },
    {
        id = "SortBags",
        title = "Sort the first bag page and wait for it",
        summary = "Start the sort, then read its progress on later updates.",
        uses = { "Inventory.Sort", "Inventory.GetSortState", "Inventory.GetSortedSlot" },
        example = [[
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
end]],
    },
    {
        id = "WhereIsMyItem",
        title = "Find an item in the saddlebags, the dresser and with the retainers",
        summary = "Names every storage outside the bags that holds an item, without a bell or an open window.",
        uses = { "Inventory.FindRemembered", "Inventory.GetItemCount", "Retainers.Iterate" },
        safe = true,
        expect = "^Item 5333: ",
        example = [[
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
    total, table.concat(lines, ", ")))]],
    },
})
end
