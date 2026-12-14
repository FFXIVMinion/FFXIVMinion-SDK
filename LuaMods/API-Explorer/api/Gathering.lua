-- Gathering: the live node, static point data and window commands.
-- Live values refresh at the panel rate; commands run only after Run.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
GatheringApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Gathering", icon = Icons.Leaf or Icons.Seedling or Icons.Cube,
    source = "FFXIVMinion.d.lua / Gathering",
    summary = "Gathering node values, point data and window commands.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "data", label = "Data" },
        { id = "commands", label = "Commands" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind,
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

local commandResult = { row("submitted", "boolean", "Callback sent."),
    row("status", "string", "Submitted, Unavailable or NativeFault.") }

-- Live ------------------------------------------------------------------------
add("live", "Gathering.GetNode", "GetNode", "function",
    "Gathering.GetNode(): Api.GatheringNode?", "Active node, or nil. API-Lib.",
    nil, { row("node", "Api.GatheringNode?", "Reused view.") }, nil, "Gathering.GetNode")
local nodeProperties = {
    { "GatheringPointId", "integer?", "GatheringPoint row ID." },
    { "GatheringType", "integer?", "GatheringType row ID." },
    { "EntityId", "integer?", "Gathering point object." },
    { "RemainingAttempts", "integer?", "Attempts left." },
    { "MaxAttempts", "integer?", "Attempts at start." },
    { "SelectedSlot", "integer?", "Selected slot, 1-based." },
    { "CollectableSlot", "integer?", "Collectable window slot, 1-based." },
}
for _, spec in ipairs(nodeProperties) do
    add("live", "GatheringNode." .. spec[1], spec[1], "property",
        "node." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "GatheringNode." .. spec[1])
end
add("live", "GatheringNode.GetSlot", "GetSlot", "function",
    "node:GetSlot(index: integer): Api.GatheringSlot?",
    "Slot handle; Run lists ItemId, Chance, BoonChance, Yield per slot.",
    { row("index", "integer", "1 to SlotCount.") },
    { row("slot", "Api.GatheringSlot?", "Nil for an empty slot.") }, "listSlots").sideEffect = "Lists every slot of the open node."
add("live", "GatheringSlot.IsDiscovered", "IsDiscovered", "property",
    "slot.IsDiscovered: boolean?", "False for a hidden item not yet revealed; the live value lists each slot. API-Lib.",
    nil, { row("value", "boolean?", "Nil while the Gathering window is not ready.") }, nil, "GatheringSlot.IsDiscovered")
add("live", "GatheringSlot.IsEligible", "IsEligible", "property",
    "slot.IsEligible: boolean?", "False when you lack a quest, level or status the slot needs; the live value lists each slot. API-Lib.",
    nil, { row("value", "boolean?", "Nil while the Gathering window is not ready.") }, nil, "GatheringSlot.IsEligible")
add("live", "Gathering.IsCollectableWindowOpen", "IsCollectableWindowOpen", "function",
    "Gathering.IsCollectableWindowOpen(): boolean", "Collectable window is ready. API-Lib.",
    nil, { row("open", "boolean", "Window ready.") }, nil, "Gathering.IsCollectableWindowOpen")
add("live", "Gathering.GetCollectable", "GetCollectable", "function",
    "Gathering.GetCollectable(): Api.Gathering.Collectable?",
    "The collectable being gathered: item, collectability, integrity, Scour's gain. API-Lib.",
    nil, { row("collectable", "Api.Gathering.Collectable?", "Nil while the collectable window is not ready.") }, nil, "Gathering.GetCollectable")

-- Data ------------------------------------------------------------------------
local dataSpecs = {
    { "GetPoint", "gatheringPointId", "Api.Gathering.Point?", "Point joined with its base row.", "point" },
    { "GetPointLocations", "gatheringPointId", "Api.Gathering.Location[]", "Level and ExportedGatheringPoint candidates.", "point" },
    { "GetPointWindow", "gatheringPointId", "integer?, integer?", "Unix seconds the time window open now or next opens and closes; nil for a point without one.", "point" },
    { "IsPointUnlocked", "gatheringPointId", "boolean?", "Whether a folklore point's tome or quest is done; true without a sub-category.", "point" },
    { "GetBaseItems", "baseId", "Api.Gathering.BaseItem[]?", "Items of a GatheringPointBase row.", "base" },
    { "FindPointsByBase", "baseId", "integer[]?", "GatheringPoint IDs using a base.", "base" },
    { "GetBaseExperience", "baseId", "integer?, integer?", "The most experience one of a base's regular items gives (not hidden, not collectable), and that item.", "base" },
    { "IsRareFind", "itemId", "boolean", "Whether an item is a treasure map or an item a gathering base hides (Luck reveals it); the planner gathers those first.", "item" },
    { "IsItemGathered", "itemId", "boolean?", "Whether the item was gathered before (gathering log); the first gather gives extra experience.", "item" },
    { "FindBasesByItem", "itemId", "integer[]?", "GatheringPointBase IDs that yield an item.", "item" },
    { "GetSlotByItem", "itemId", "Api.GatheringSlot?", "Live slot holding an item.", "item" },
}
local liveData = { GetSlotByItem = true, GetPointWindow = true, IsPointUnlocked = true, IsItemGathered = true }
local dataActions = {}
for _, spec in ipairs(dataSpecs) do
    dataActions[spec[1]] = spec
    local member = add("data", "Gathering." .. spec[1], spec[1], "function",
        "Gathering." .. spec[1] .. "(" .. spec[2] .. ": integer): " .. spec[3],
        spec[4] .. " API-Lib.", { row(spec[2], "integer", "Row or Item ID.") },
        { row("result", spec[3], "Result or nil.") }, spec[1])
    -- Live slots, the clock, unlocks and the gathering log change; the rest
    -- is sheet data and stays in the Data tab.
    if liveData[spec[1]] then
        member.role = "functions"
    end
end

add("data", "Gathering.GetGatherAction", "GetGatherAction", "function",
    "Gathering.GetGatherAction(name: Api.Gathering.ActionName, classJobId: integer): Api.Gathering.Action?",
    "A gatherer action of Miner or Botanist by name, with its level and GP cost from Data.bin. API-Lib.",
    { row("name", "Api.Gathering.ActionName", "Prospect, SharpVision, KingsYield, SolidReason, Scrutiny, ..."), row("classJobId", "integer", "Miner 16 or Botanist 17; the current one here.") },
    { row("action", "Api.Gathering.Action?", "Name, ActionType, ActionId, Level, Gp, Lasting; StatusId for Prospect (Botanist: Triangulate), which nodes need to be targetable, Truth (unspoiled and legendary nodes) and Sneak; nil when unknown or the row moved.") }, "GetGatherAction").staticData = true
add("data", "Gathering.NextGatherAttempt", "NextGatherAttempt", "function",
    "Gathering.NextGatherAttempt(used: table<Api.Gathering.ActionName, boolean>)",
    "Forgets the per-attempt effects in a used set after an attempt; lasting ones stay. Pure. API-Lib.",
    { row("used", "table", "The set Gathering.PlanGathering reads.") }, nil).role = "functions"
group.members[#group.members].example = [[
-- the actions used on this node, by name; kept until the node ends:
local used = {}
-- after each gathering attempt:
Gathering.NextGatherAttempt(used)]]
add("data", "Gathering.GetItemExperience", "GetItemExperience", "function",
    "Gathering.GetItemExperience(itemId: integer): integer?, integer?",
    "The experience one gathered item gives at its gathering level (GatheringExp), before level-gap and bonus factors. API-Lib.",
    { row("itemId", "integer", "Item row ID.") },
    { row("experience", "integer?", "Nil for an item no GatheringItem row names."), row("level", "integer?", "The item's gathering level.") }, "GetItemExperience").staticData = true
add("data", "Gathering.GetGathererInspections", "GetGathererInspections", "function",
    "Gathering.GetGathererInspections(classJobId?: integer): Api.Gathering.Inspection[]?",
    "The Diadem materials handed in at the Firmament's gatherer inspection, every phase; here for the current Miner or Botanist (else Miner). API-Lib.",
    { row("classJobId", "integer?", "16 Miner, 17 Botanist or 18 Fisher; nil lists all three.") },
    { row("inspections", "Api.Gathering.Inspection[]?", "Per material: ItemId, Amount, ReceivedItemId, Level, Stars, Scrips, Points, Phase, Tab; nil when Data.bin lacks the sheet.") },
    "GetGathererInspections").staticData = true
add("live", "Gathering.PlanGathering", "PlanGathering", "function",
    "Gathering.PlanGathering(state: Api.Gathering.PlanState): Api.Gathering.ActionName?, integer?",
    "The next gatherer action before an attempt and the slot to gather, from an expected value search over the node; the live value plans the open node for experience with the current GP. Pure. API-Lib.",
    { row("state", "Api.Gathering.PlanState", "ClassJobId, Level, Gp, MaxGp, AttemptsLeft, Goal, Slots (or Chance, BoonChance, Yield), ItemId, Collectability, Target, Used.") },
    { row("name", "Api.Gathering.ActionName?", "Nil: gather now."), row("slot", "integer?", "One-based slot to gather; nil without Slots.") }, nil, "Gathering.PlanGathering")
group.members[#group.members].example = [[
local node = Gathering.GetNode()
if node then
    local slots = {}
    for index = 1, node.SlotCount do
        slots[#slots + 1] = node:GetSlot(index)
    end
    local name, slot = Gathering.PlanGathering({
        ClassJobId = 16, Level = 50, Gp = 400,
        AttemptsLeft = node.RemainingAttempts,
        Slots = slots, Goal = "experience", Used = {},
    })
end]]

-- Commands --------------------------------------------------------------------
add("commands", "Gathering.GatherSlot", "GatherSlot", "function",
    "Gathering.GatherSlot(index: integer): boolean, string",
    "Gather a slot through the Gathering window. API-Lib.",
    { row("index", "integer", "Slot position.") }, commandResult, "GatherSlot").sideEffect = "Uses a gathering attempt."
add("commands", "Gathering.GatherItem", "GatherItem", "function",
    "Gathering.GatherItem(itemId: integer): boolean, string",
    "Gather the slot holding an item. API-Lib.",
    { row("itemId", "integer", "Item row ID.") },
    { row("submitted", "boolean", "Callback sent."), row("status", "string", "Submitted, NotFound, Unavailable or NativeFault.") },
    "GatherItem").sideEffect = "Uses a gathering attempt."
add("commands", "Gathering.Collect", "Collect", "function",
    "Gathering.Collect(): boolean, string", "Collect the current collectable. API-Lib.",
    nil, commandResult, "Collect").sideEffect = "Ends the collectable attempt."
add("commands", "Gathering.CloseNode", "CloseNode", "function",
    "Gathering.CloseNode(): boolean, string", "Close the Gathering window; the node keeps its attempts. API-Lib.",
    nil, commandResult, "CloseNode").sideEffect = "Closes the Gathering window."
add("commands", "Gathering.ReturnToList", "ReturnToList", "function",
    "Gathering.ReturnToList(): boolean, string", "Leave the collectable window. API-Lib.",
    nil, commandResult, "ReturnToList").sideEffect = "Returns to the item list."

ApiExplorerRegistry.Register(group)

local function display(value)
    return App.Display(value)
end

-- What each Data call returns, as a result table: a record's fields, a list's
-- columns, an ID list, or two named values.
local recordFields = {
    GetPoint = { "Id", "BaseId", "GatheringType", "GatheringLevel", "TerritoryTypeId", "PlaceNameId", "GatheringSubCategoryId", "Type", "Count" },
    GetSlotByItem = { "Index", "ItemId", "Chance", "BoonChance", "Yield", "Collectability", "IsDiscovered", "IsEligible" },
    GetGatherAction = { "Name", "ActionType", "ActionId", "Level", "Gp", "Lasting", "StatusId" },
}
local listColumns = {
    GetPointLocations = { "Source", "Space", "LevelId", "TerritoryTypeId", "X", "Y", "Z", "Radius" },
    GetBaseItems = { "ItemId", "SourceSheet", "SourceId", "IsHidden", "PerceptionReq", "RequiredQuestId" },
    GetGathererInspections = { "ClassJobId", "Tab", "ItemId", "GatheringItemId", "FishParameterId", "Amount", "ReceivedItemId",
        "Level", "Stars", "Scrips", "Points", "PostPhaseScrips", "PostPhasePoints", "Phase" },
}
local idLists = { FindPointsByBase = true, FindBasesByItem = true }
local pairNames = { GetPointWindow = { "opensAt", "closesAt" }, GetBaseExperience = { "experience", "itemId" } }

local function resultOf(app, action, value, second)
    if pairNames[action] then
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, pairNames[action][1], value)
        App.AddRow(result, pairNames[action][2], second)
        return result
    end
    if value == nil then
        return app:ReturnsResult("Gathering", action, nil)
    end
    if recordFields[action] then
        local result = App.TableResult({ "Field", "Value" })
        for _, field in ipairs(recordFields[action]) do
            App.AddRow(result, field, value[field])
        end
        return result
    end
    if listColumns[action] then
        local columns = listColumns[action]
        local result = App.TableResult(columns)
        result.empty = "None."
        for _, entry in ipairs(value) do
            local cells = {}
            for index, column in ipairs(columns) do
                cells[index] = entry[column]
            end
            App.AddRow(result, (unpack or table.unpack)(cells, 1, #columns))
        end
        return result
    end
    if idLists[action] then
        local result = App.TableResult({ "index", "id" })
        for index, id in ipairs(value) do
            App.AddRow(result, index, id)
        end
        return result
    end
    return app:ReturnsResult("Gathering", action, value, second)
end

function GatheringApiExplorer.Create(app, state)
    state.pointId = 0
    state.baseId = 0
    state.itemId = 0
    state.slotIndex = 1
    state.commandItemId = 0
    state.actionName = "SharpVision"
    state.idNote = ""
    state.sectionStatus = {}
    state.lastResult = ""
end

-- The gatherer job the action lookups use: the current one, else Miner.
local function gathererJob()
    local player = Entities.GetPlayer()
    local job = player and player.ClassJobId
    return (job == 16 or job == 17) and job or 16
end

local function clampId(value)
    return math.max(0, math.min(4294967295, value))
end

function GatheringApiExplorer.Apply(app, state, pending)
    for _, key in ipairs({ "pointId", "baseId", "itemId", "commandItemId" }) do
        if pending[key] ~= nil then
            state[key] = clampId(pending[key])
        end
    end
    if pending.slotIndex ~= nil then
        state.slotIndex = math.max(1, math.min(8, pending.slotIndex))
    end
    if pending.actionName ~= nil then
        state.actionName = tostring(pending.actionName):sub(1, 32)
    end
end

-- One window property of every slot, such as "1: true | 3: false".
local function describeSlotProperty(node, key)
    local parts = {}
    for index = 1, node.SlotCount do
        local slot = node:GetSlot(index)
        if slot then
            parts[#parts + 1] = tostring(index) .. ": " .. display(slot[key])
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "nil"
end

local function itemName(itemId)
    local item = itemId and itemId ~= 0 and GameData.GetCachedRow("Item", itemId)
    return item and item.Name and item.Name ~= "" and (tostring(itemId) .. " (" .. item.Name .. ")") or itemId
end

function GatheringApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Gathering" then return end
    state.idNote = string.format("gatheringPointId %d, baseId %d, itemId %d", state.pointId, state.baseId, state.itemId)
    if app.selectedTabId ~= "live" then return end
    local ok, node = app:CheckedCall("Gathering", "Gathering.GetNode", Gathering.GetNode)
    node = ok and node or nil
    local collectableOk, open = app:CheckedCall("Gathering", "Gathering.IsCollectableWindowOpen", Gathering.IsCollectableWindowOpen)
    app.live["Gathering.IsCollectableWindowOpen"] = collectableOk and display(open) or "Unavailable"
    state.sectionStatus.live = not node and not open and "no gathering node" or nil
    app.live["Gathering.GetNode"] = node and ("point " .. display(node.GatheringPointId)) or "nil"
    for _, spec in ipairs(nodeProperties) do
        local id = "GatheringNode." .. spec[1]
        app.live[id] = node and display(node[spec[1]]) or "nil"
    end
    for _, key in ipairs({ "IsDiscovered", "IsEligible" }) do
        local id = "GatheringSlot." .. key
        local windowOk, windowState = app:CheckedCall("Gathering", id, function()
            return node and describeSlotProperty(node, key) or "nil"
        end)
        app.live[id] = windowOk and windowState or "Unavailable"
    end
    local pieceOk, piece = app:CheckedCall("Gathering", "Gathering.GetCollectable", Gathering.GetCollectable)
    app.live["Gathering.GetCollectable"] = pieceOk and (piece and string.format("item %d, %d of %d, integrity %d of %d, Scour +%d", piece.ItemId, piece.Collectability,
        piece.MaxCollectability, piece.Integrity, piece.MaxIntegrity, piece.ScourGain) or "nil") or "Unavailable"
    local planOk, plan = app:CheckedCall("Gathering", "Gathering.PlanGathering", function()
        local player = Entities.GetPlayer()
        if not node or not player then
            return "nil"
        end
        local job = gathererJob()
        local slots = {}
        for index = 1, node.SlotCount or 0 do
            local slot = node:GetSlot(index)
            if slot then
                slots[#slots + 1] = { Index = index, ItemId = slot.ItemId, Chance = slot.Chance, BoonChance = slot.BoonChance, Yield = slot.Yield, IsEligible = slot.IsEligible, IsDiscovered = slot.IsDiscovered }
            end
        end
        local name, slotIndex = Gathering.PlanGathering({
            ClassJobId = job, Level = Player.GetClassJobLevel(job), Gp = player.GatheringPoints or 0, MaxGp = player.MaxGatheringPoints or 0,
            AttemptsLeft = node.RemainingAttempts, Slots = slots, Goal = "experience", Used = {},
        })
        return display(name) .. ", slot " .. display(slotIndex)
    end)
    app.live["Gathering.PlanGathering"] = planOk and plan or "Unavailable"
end

-- The state key of each Data call's ID.
local idKeys = { point = "pointId", base = "baseId", item = "itemId" }

function GatheringApiExplorer.Execute(app, state, action)
    local spec = dataActions[action]
    if action == "useCurrent" then
        -- The IDs of the active node, for the Data calls.
        local node = Gathering.GetNode()
        local point = node and node.GatheringPointId and Gathering.GetPoint(node.GatheringPointId)
        if node then
            state.pointId = node.GatheringPointId or 0
        end
        if point then
            state.baseId = point.BaseId
        end
        state.idNote = node and string.format("gatheringPointId %d, baseId %d, itemId %d", state.pointId, state.baseId, state.itemId) or
            "No gathering node is open."
        return
    end
    if action == "listSlots" then
        local ok, result = app:CheckedCall("Gathering", "GatheringNode.GetSlot", function()
            local node = Gathering.GetNode()
            if not node then
                return "No gathering node is open."
            end
            local slots = App.TableResult({ "index", "itemId", "chance", "boonChance", "yield", "isDiscovered", "isEligible" })
            slots.empty = "No slots."
            for index = 1, node.SlotCount do
                local slot = node:GetSlot(index)
                if slot then
                    App.AddRow(slots, index, itemName(slot.ItemId), slot.Chance, slot.BoonChance, slot.Yield, slot.IsDiscovered, slot.IsEligible)
                end
            end
            return slots
        end)
        state.lastResult = ok and result or App.FormatResult(result)
        return
    end

    local ok, value, second
    if spec then
        ok, value, second = app:CheckedCall("Gathering", "Gathering." .. action, Gathering[action], state[idKeys[spec[5]]])
    elseif action == "GetGatherAction" then
        ok, value = app:CheckedCall("Gathering", "Gathering.GetGatherAction", Gathering.GetGatherAction, state.actionName, gathererJob())
    elseif action == "GetItemExperience" then
        ok, value, second = app:CheckedCall("Gathering", "Gathering.GetItemExperience", Gathering.GetItemExperience, state.itemId)
    elseif action == "GetGathererInspections" then
        ok, value = app:CheckedCall("Gathering", "Gathering.GetGathererInspections", Gathering.GetGathererInspections, gathererJob())
    elseif action == "GatherSlot" then
        ok, value, second = app:CheckedCall("Gathering", "Gathering.GatherSlot", Gathering.GatherSlot, state.slotIndex)
    elseif action == "GatherItem" then
        ok, value, second = app:CheckedCall("Gathering", "Gathering.GatherItem", Gathering.GatherItem, state.commandItemId)
    elseif action == "Collect" or action == "ReturnToList" or action == "CloseNode" then
        ok, value, second = app:CheckedCall("Gathering", "Gathering." .. action, Gathering[action])
    else
        return
    end
    if not ok then
        state.lastResult = App.FormatResult(value)
        return
    end
    local built, result = pcall(resultOf, app, action, value, second)
    state.lastResult = built and result or App.FormatResult(result)
end

-- The IDs the Data rows use, and the inputs of each call.
group.subjects = {
    data = { { key = "useCurrent", label = "Use current node", type = "button", action = "useCurrent",
        tooltip = "Copy gatheringPointId and baseId from the active node" } },
}
group.subjectNote = "idNote"

local idInputs = {
    point = { key = "pointId", label = "gatheringPointId", type = "int", tooltip = "GatheringPoint row ID" },
    base = { key = "baseId", label = "baseId", type = "int", tooltip = "GatheringPointBase row ID" },
    item = { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" },
}
local actionNames = { "Prospect", "Sneak", "Truth", "Luck", "SharpVision", "SharpVision2", "SharpVision3", "MountaineersGift",
    "MountaineersGift2", "TwelvesBounty", "BountifulYield", "BountifulYield2", "SolidReason", "KingsYield", "KingsYield2",
    "TheGivingLand", "NaldthalsTidings", "WiseToTheWorld", "Collect", "Scour", "BrazenProspector", "MeticulousProspector",
    "Scrutiny", "CollectorsFocus", "PrimingTouch" }
group.inputs = {
    GetItemExperience = { idInputs.item },
    GetGatherAction = { { key = "actionName", label = "name", type = "choice", options = actionNames, values = actionNames,
        tooltip = "classJobId is your Miner or Botanist, else Miner" } },
    GatherSlot = { { key = "slotIndex", label = "index", type = "int", tooltip = "1 to 8" } },
    GatherItem = { { key = "commandItemId", label = "itemId", type = "int", tooltip = "Item row ID" } },
}
for action, spec in pairs(dataActions) do
    group.inputs[action] = { idInputs[spec[5]] }
end

group.create = GatheringApiExplorer.Create
group.apply = GatheringApiExplorer.Apply
group.refresh = GatheringApiExplorer.Refresh
group.execute = GatheringApiExplorer.Execute
end
