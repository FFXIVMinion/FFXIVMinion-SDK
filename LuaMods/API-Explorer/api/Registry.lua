---@class ApiExplorerParameter
---@field name string
---@field type string
---@field description string
---@field referenceIcon string|nil
---@field referenceKind string|nil
---@field referenceTarget table|nil # App:RequestJump target of the reference icon.
---@field referenceTooltip string|nil

---@class ApiExplorerMember
---@field id string
---@field name string
---@field kind string
---@field signature string|nil
---@field summary string|nil
---@field parameters ApiExplorerParameter[]|nil
---@field returns ApiExplorerParameter[]|nil
---@field returnsLabel string|nil
---@field failure string|nil
---@field sideEffect string|nil
---@field liveKey string|nil
---@field staticData boolean|nil
---@field action string|nil
---@field children ApiExplorerMember[]|nil
---@field childCountText string|nil
---@field displayValue string|nil
---@field runLabel string|nil
---@field runTooltip string|nil
---@field tab string|nil # Section ID: one of the group's tabs.
---@field role string|nil # values, functions, commands, events or data; derived when left out.
---@field command boolean|nil # The call changes game or addon state: it belongs to Commands.
---@field example string|nil # Lua shown with a copy button; for calls the Explorer does not run.
---@field safe boolean|nil # The example only reads state: the live example check runs it.
---@field needs string|nil # The game state the example needs; the live check reports "needs <state>" without it. character, target, duty, routes (travel graph Ready), party (another player in it), deepdungeon, fieldop (Bozja or Occult Crescent), gathering (a node window open), spearfishing (its window open), notebook (the crafting log open), crafting (a synthesis running).
---@field table string|nil # Recipes: the API table whose api-examples file lists it, when not the group's.
---@field expect string|nil # Safe examples: a Lua pattern the live check's log lines must match, so an empty or zero result does not pass as ok.
---@field uses string[]|nil # Recipes: the member IDs the recipe calls.
---@field inputs ApiExplorerInput[]|nil # Inputs of the member's action; group.inputs[action] is the same.
---@field returnsText string|nil # "-> type, type": the Value text of a row without a live value.

---One input of an action, drawn by the panel as a label and one widget. The
---value lives in the group's state under `key`; a change is queued with
---App:SetState and applied by the group's apply().
---@class ApiExplorerInput
---@field key string
---@field label string
---@field type string # int, float, text, bool, choice or button.
---@field options string[]|nil # choice: the labels.
---@field optionsKey string|nil # choice: state field holding the labels, for lists that change.
---@field values any[]|nil # choice: the state value per label; without it the state holds the 0-based index.
---@field valuesKey string|nil # choice: state field holding the values, for lists that change.
---@field hint string|nil # text: shown while empty.
---@field tooltip string|nil
---@field action string|nil # button: the action it queues.
---@field get (fun(state: table): any)|nil # Reads a value that is not state[key].

---@class ApiExplorerTab
---@field id string
---@field label string

---@class ApiExplorerGroup
---@field id string
---@field icon string
---@field summary string|nil
---@field source string
---@field members ApiExplorerMember[]
---@field label string
---@field category string # Rail category; set by the registry.
---@field orientation string|nil # A few lines for the api-examples file: what the table does, the calls most tasks start with, the game state it needs.
---@field tableOrientations table<string, string>|nil # Orientation per API table without its own page whose recipes this group shows.
---@field tabs ApiExplorerTab[]|nil # Sections of the member table. Only the open one is refreshed.
---@field subjects table<string, ApiExplorerInput[]>|nil # Per section ID, or "*": what the rows describe (which entity, which director).
---@field subjectNote string|nil # State field with one line of text about the chosen subject.
---@field inputs table<string, ApiExplorerInput[]>|nil # Inputs per action.
---@field monitor { action: string, stateKey: string }|nil # The switch of the Events tab.
---@field tabMembers table<string, ApiExplorerMember[]>|nil
---@field visibleMembers ApiExplorerMember[]|nil
---@field actionMemberIds table<string, string>
---@field create? fun(app: ApiExplorerApp, state: table)
---@field apply? fun(app: ApiExplorerApp, state: table, pending: table)
---@field subscribe? fun(app: ApiExplorerApp, state: table)
---@field refresh? fun(app: ApiExplorerApp, state: table)
---@field update? fun(app: ApiExplorerApp, state: table) # Every update; for continuous tests and overlay reads.
---@field drawOverlay? fun(app: ApiExplorerApp, state: table) # Every render while selected; draws prepared data only.
---@field execute? fun(app: ApiExplorerApp, state: table, action: string)
---@field dispose? fun(app: ApiExplorerApp)
---@field drawTabPanel? fun(app: ApiExplorerApp, state: table, tabId: string) # A real tool under the subject rows; no selector or input.

-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
ApiExplorerRegistry = {
    groups = {},
    byId = {},
}

-- The rail lists the groups by what a developer looks for, alphabetical inside a
-- category. A group without an entry is listed under Other.
ApiExplorerRegistry.categories = {
    { id = "Character", groups = { "Entities", "Party", "Player", "Social", "Target", "Unlock" } },
    { id = "Combat", groups = { "ActionEffects", "Actions", "Combat", "Markers", "Reactions", "SpellGeometry", "Timeline", "Waymarks" } },
    { id = "World", groups = { "Camera", "Movement", "Navigation", "Travel", "World" } },
    { id = "Content", groups = { "CosmicExploration", "Crafting", "Cutscene", "Duty", "Fishing", "Gathering", "Loot", "Quest" } },
    { id = "Items", groups = { "Glamour", "Inventory", "Items", "Market", "Retainers", "Shop", "Workshop" } },
    { id = "Game UI", groups = { "Agent", "Alerts", "Chat", "GameGUI", "GameGUIActions", "Hotbars", "Input" } },
    { id = "Data", groups = { "GameData", "GameEnums" } },
    { id = "Addon", groups = { "Core", "Event", "GUI", "Http", "Modes", "Modifications", "Overlay", "Plans", "QuestModules", "QuestProfiles", "Routines", "SettingRows", "System" } },
    { id = "Other", groups = {} },
}
local categoryOfGroup = {}
for _, category in ipairs(ApiExplorerRegistry.categories) do
    for _, groupId in ipairs(category.groups) do
        categoryOfGroup[groupId] = category.id
    end
end

-- The member tabs, the same in every group and always in this order.
ApiExplorerRegistry.roles = {
    { id = "values", label = "Values" },
    { id = "functions", label = "Functions" },
    { id = "commands", label = "Commands" },
    { id = "events", label = "Events" },
    { id = "data", label = "Data" },
}
-- A section named like a role puts all its members there.
local sectionRoles = { commands = "commands", events = "events", data = "data" }

---The tab a member without children belongs to: values show themselves,
---functions need a run, commands change state, events arrive, data is static.
---@param member ApiExplorerMember
---@param sectionId string|nil
---@return string
function ApiExplorerRegistry.RoleOf(member, sectionId)
    local role = member.role
    if role then
        return role
    end
    local kind = member.kind or ""
    if kind == "event" then
        role = "events"
    elseif sectionRoles[sectionId or ""] then
        role = sectionRoles[sectionId]
    elseif member.command then
        role = "commands"
    elseif member.staticData or string.find(kind, "constant", 1, true) then
        role = "data"
    elseif member.returns and member.returns[1] and member.returns[1].name == "submitted" then
        -- The game accepted a request: the shared return of a command.
        role = "commands"
    elseif member.action then
        role = "functions"
    elseif member.liveKey or member.displayValue then
        role = "values"
    elseif kind == "function" or kind == "method" then
        role = "functions"
    else
        role = "values"
    end
    member.role = role
    return role
end

local function sortMembers(members)
    table.sort(members, function(left, right)
        return left.name < right.name
    end)

    for _, member in ipairs(members) do
        if member.children then
            sortMembers(member.children)
        end
    end
end

local enumReferences = {
    "ObjectKind", "ObjectType", "TargetType", "MovementState", "CharacterMode",
    "TargetCategory", "StatusCategory", "ActionType", "CastType", "UnlockConditionType", "ReviveState", "ActionCategory",
    "InventoryType", "InventoryGroup", "InventoryValue", "Loot.RollType", "Loot.RollState", "Loot.RollResult", "Loot.Mode",
    "ActionCategoryType", "EntityValue", "ActionValue", "ValueCompare", "AgentModule", "TextureLanguage",
    "ContentsFinderQueueState", "ContentsFinderLootRule", "ContentsType", "QueueContentType", "ContentType",
    "TodoType", "TodoBarColor", "TodoJoinButtonType", "InstanceContentType", "DynamicEventState", "EventHandlerContent",
}

-- Constant tables that live in their own group instead of GameEnums. Checked
-- before enumReferences, so a longer name wins over a contained one.
local groupReferences = {
    { name = "ActionEffects.EffectType", groupId = "ActionEffects", tabId = "effectTypes" },
    { name = "ActionEffects.HotDotTickType", groupId = "ActionEffects", tabId = "tickTypes" },
}

-- The sheet a row description names: "Status row ID", "ClassJob sheet ID".
local function sheetName(description)
    local name = description:match("(%u%w*) row ID") or description:match("(%u%w*) [Ss]heet")
    if not name and (description:find("status ID", 1, true) or description:find("Status ID", 1, true)) then
        name = "Status"
    end
    return name
end

-- Each reference icon knows where a click jumps: the enum's GameEnums member,
-- the owning group's tab, or the GameData group with the named sheet.
local function prepareReferences(rows)
    if not rows then return end
    for _, row in ipairs(rows) do
        local description = row.description or ""
        local valueType = row.type or ""
        for _, reference in ipairs(groupReferences) do
            if description:find(reference.name, 1, true) or valueType:find(reference.name, 1, true) then
                row.referenceIcon = Icons.Cube
                row.referenceKind = "enum"
                row.referenceTarget = { groupId = reference.groupId, tabId = reference.tabId }
                row.referenceTooltip = "Open " .. reference.name
                break
            end
        end
        if not row.referenceIcon then
            for _, enumName in ipairs(enumReferences) do
                if description:find(enumName, 1, true) or valueType:find(enumName, 1, true) then
                    row.referenceIcon = Icons.Cube
                    row.referenceKind = "enum"
                    row.referenceTarget = { groupId = "GameEnums", memberId = enumName }
                    row.referenceTooltip = "Open GameEnums: " .. enumName
                    break
                end
            end
        end
        if not row.referenceIcon and (
            valueType:find("Api.GameData.", 1, true) or
            description:find("row ID", 1, true) or
            description:find("Row ID", 1, true) or
            description:find("sheet", 1, true) or
            description:find("Sheet", 1, true) or
            description:find("status ID", 1, true) or
            description:find("Status ID", 1, true)) then
            row.referenceIcon = Icons.Database or Icons.Cubes
            row.referenceKind = "sheet"
            local sheet = sheetName(description)
            row.referenceTarget = { groupId = "GameData", values = sheet and { sheet = sheet } or nil }
            row.referenceTooltip = sheet and ("Open GameData: " .. sheet) or "Open GameData"
        end
    end
end

local function prepareMembers(members)
    for _, member in ipairs(members) do
        if member.kind == "integer property" and not member.signature then
            member.signature = member.id .. ": integer"
        end
        prepareReferences(member.parameters)
        prepareReferences(member.returns)
        if member.action then
            member.runLabel = Icons.Play .. "  Run##api.test." .. member.id
            member.runTooltip = "Run " .. member.name
        end
        if member.returns and #member.returns > 0 and not member.returnsText then
            local types = {}
            for index, row in ipairs(member.returns) do
                types[index] = row.type or "?"
            end
            member.returnsText = "-> " .. table.concat(types, ", ")
        end
        if member.children then
            member.childCountText = Theme.Count(#member.children, "entry", "entries")
            prepareMembers(member.children)
        end
    end
end

---@param group ApiExplorerGroup
function ApiExplorerRegistry.Register(group)
    assert(type(group) == "table" and type(group.id) == "string", "Invalid API group")
    assert(not ApiExplorerRegistry.byId[group.id], "Duplicate API group: " .. group.id)

    sortMembers(group.members)
    prepareMembers(group.members)
    if group.tabs then
        group.tabMembers = {}
        for _, tab in ipairs(group.tabs) do
            assert(not group.tabMembers[tab.id], "Duplicate API tab: " .. tab.id)
            group.tabMembers[tab.id] = {}
        end
        for _, member in ipairs(group.members) do
            local tabMembers = group.tabMembers[member.tab]
            assert(tabMembers, "Missing API tab for " .. member.id)
            tabMembers[#tabMembers + 1] = member
        end
    end
    group.actionMemberIds = {}
    local function indexActions(members)
        for _, member in ipairs(members) do
            if member.action then
                group.actionMemberIds[member.action] = member.id
            end
            if member.children then
                indexActions(member.children)
            end
        end
    end
    indexActions(group.members)

    group.category = categoryOfGroup[group.id] or "Other"
    group.label = group.icon .. "  " .. group.id
    ApiExplorerRegistry.groups[#ApiExplorerRegistry.groups + 1] = group
    ApiExplorerRegistry.byId[group.id] = group
    table.sort(ApiExplorerRegistry.groups, function(left, right)
        return left.id < right.id
    end)
end

---Adds worked recipes to a registered group: several calls doing one task,
---shown in a Recipes section with a copy button like any example, and the
---group's orientation, the opening lines of its api-examples file. `uses`
---names the functions a recipe calls (the api-examples files list them as
---shown there); `safe` marks a recipe that only reads state, so the live
---example check runs it; `needs` names the game state it needs (see
---ApiExplorerMember.needs); `expect` is a Lua pattern its log lines must match
---in that state. Risky recipes define functions the reader calls; nothing runs.
---@param groupId string
---@param orientation string What the table does, the calls most tasks start with, the game state it needs.
---@param recipes { id: string, title: string, summary: string, uses: string[], example: string, safe?: boolean, needs?: string, expect?: string }[]
---@param tableName string|nil An API table without its own page (LocalDB, Addon): the recipes and orientation go to its api-examples file; this group shows them.
function ApiExplorerRegistry.AddRecipes(groupId, orientation, recipes, tableName)
    local group = assert(ApiExplorerRegistry.byId[groupId], "Unknown API group: " .. tostring(groupId))
    if tableName then
        group.tableOrientations = group.tableOrientations or {}
        group.tableOrientations[tableName] = orientation
    else
        group.orientation = orientation
    end
    local rows = {}
    for _, recipe in ipairs(recipes) do
        rows[#rows + 1] = {
            id = (tableName or groupId) .. ".Recipe." .. recipe.id, name = "Recipe: " .. recipe.title, kind = "recipe",
            role = "functions", tab = group.tabs and "recipes" or nil, summary = recipe.summary, table = tableName,
            example = recipe.example, uses = recipe.uses, safe = recipe.safe, needs = recipe.needs, expect = recipe.expect,
        }
    end
    prepareMembers(rows)
    sortMembers(rows)
    for _, row in ipairs(rows) do
        group.members[#group.members + 1] = row
    end
    if group.tabs then
        group.tabs[#group.tabs + 1] = { id = "recipes", label = "Recipes" }
        group.tabMembers.recipes = rows
    end
end

---Prepares members a group built after its registration (Modes, Routines).
---@param members ApiExplorerMember[]
function ApiExplorerRegistry.PrepareMembers(members)
    sortMembers(members)
    prepareMembers(members)
end

---@param group ApiExplorerGroup
---@return table<string, ApiExplorerMember>
function ApiExplorerRegistry.IndexMembers(group)
    local result = {}

    local function add(members)
        for _, member in ipairs(members) do
            result[member.id] = member
            if member.children then
                add(member.children)
            end
        end
    end

    add(group.members)
    return result
end
end
