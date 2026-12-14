-- Application state and the only place that touches live API values.
-- Views queue intent into app.request and draw app.view; they never call a group
-- function that reads game state, and they never build per-frame tables.

---@class ApiExplorerApp
---@field name string
---@field panel MainPanelInstance
---@field groups ApiExplorerGroup[]
---@field groupById table<string, ApiExplorerGroup>
---@field memberById table<string, ApiExplorerMember>
---@field selectedGroupId string
---@field selectedTabId string
---@field selectedMemberId string
---@field resultGroupId string # Group and member whose test result is shown.
---@field resultMemberId string
---@field selectedRole string # The open member tab: values, functions, commands, events or data.
---@field categories table[] # Rail categories with their groups.
---@field openCategories table<string, boolean>
---@field search string # The search over every group; empty shows the selected group.
---@field eventLogs table<string, { lines: string[], text: string }> # Past payloads per "Event." live key.
---@field state table<string, table>
---@field view table
---@field live table<string, string>
---@field errors table<string, table<string, string>>
---@field errorCounts table<string, integer>
---@field errorTooltips table<string, string>
---@field reportedErrors table<string, string>
---@field request table
---@field eventHandles EventHandle[]
---@field loaded boolean
---@field disposed boolean
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
App = {}

-- Live values refresh on this interval while the panel is visible.
App.REFRESH_INTERVAL_MS = 250

local function lower(text)
    return string.lower(text or "")
end

-- Name, signature, summary and the parameter and return texts in one
-- lower-case text, built once per member. `needle` is a list of words.
local function memberMatches(member, needle)
    local text = member.searchText
    if not text then
        local parts = { member.id or "", member.name or "", member.signature or "", member.summary or "" }
        for _, rows in ipairs({ member.parameters or {}, member.returns or {} }) do
            for _, row in ipairs(rows) do
                parts[#parts + 1] = row.name or ""
                parts[#parts + 1] = row.description or ""
            end
        end
        text = lower(table.concat(parts, " "))
        member.searchText = text
    end
    for _, word in ipairs(needle) do
        if not string.find(text, word, 1, true) then
            return false
        end
    end
    return true
end

---The words of a search, lower-case; a member must contain every one.
local function searchWords(search)
    local words = {}
    for word in string.gmatch(lower(search), "%S+") do
        words[#words + 1] = word
    end
    return words
end

-- More hits than this are not listed; the search text is too short to help.
local MAX_HITS = 300

local function sectionLabel(group, sectionId)
    for _, tab in ipairs(group.tabs or {}) do
        if tab.id == sectionId then
            return tab.label
        end
    end
    return nil
end

---Every member of every group that matches, as rows of the hit list: members
---whose own name matches first, then those that match in their texts.
local function collectHits(groups, needle)
    local byName, byText = {}, {}
    local function walk(group, members, sectionId, path)
        for _, member in ipairs(members) do
            local section = member.tab or sectionId
            if memberMatches(member, needle) then
                local name = lower(member.name)
                local inName = true
                for _, word in ipairs(needle) do
                    inName = inName and string.find(name, word, 1, true) ~= nil
                end
                local list = inName and byName or byText
                list[#list + 1] = {
                    id = group.id .. "/" .. member.id,
                    groupId = group.id,
                    memberId = member.id,
                    name = member.name,
                    kind = member.kind,
                    where = path,
                }
            end
            if member.children then
                walk(group, member.children, section, path .. " > " .. member.name)
            end
        end
    end
    for _, group in ipairs(groups) do
        for _, member in ipairs(group.visibleMembers or group.members) do
            local label = sectionLabel(group, member.tab)
            walk(group, { member }, member.tab, label and (group.id .. " > " .. label) or group.id)
        end
    end
    local total = #byName + #byText
    local hits = byName
    for _, hit in ipairs(byText) do
        hits[#hits + 1] = hit
    end
    for index = #hits, MAX_HITS + 1, -1 do
        hits[index] = nil
    end
    return hits, total
end

local function shallowCopy(member)
    local copy = {}
    for key, value in pairs(member) do
        copy[key] = value
    end
    return copy
end

---The rows of one tab: members of that role, and the tables that hold one. A
---table that keeps only some of its children is copied; `ids` collects every
---row and `leaves` counts the rows that are not tables.
local function membersOfRole(members, role, sectionId, ids)
    local result = {}
    local leaves = 0
    for _, member in ipairs(members) do
        local section = member.tab or sectionId
        if member.children then
            local children, childLeaves = membersOfRole(member.children, role, section, ids)
            local own = (member.action or member.liveKey) and ApiExplorerRegistry.RoleOf(member, section) == role
            if #children > 0 or own then
                local row = member
                if #children ~= #member.children then
                    row = shallowCopy(member)
                    row.children = children
                    row.childCountText = Theme.Count(#children, "entry", "entries")
                end
                result[#result + 1] = row
                ids[member.id] = true
                leaves = leaves + childLeaves + (own and 1 or 0)
            end
        elseif ApiExplorerRegistry.RoleOf(member, section) == role then
            result[#result + 1] = member
            ids[member.id] = true
            leaves = leaves + 1
        end
    end
    return result, leaves
end

---Where a member sits: its section, its tab and the tables above it.
local function locate(members, memberId, sectionId, parents)
    for _, member in ipairs(members) do
        local section = member.tab or sectionId
        if member.id == memberId then
            local role
            if member.children and not (member.action or member.liveKey) then
                -- A table is shown in the tab of its first row.
                local first = member
                while first.children and first.children[1] do
                    first = first.children[1]
                end
                role = ApiExplorerRegistry.RoleOf(first, section)
            else
                role = ApiExplorerRegistry.RoleOf(member, section)
            end
            return section, role, parents
        end
        if member.children then
            local path = {}
            for index, id in ipairs(parents) do
                path[index] = id
            end
            path[#path + 1] = member.id
            local foundSection, foundRole, foundParents = locate(member.children, memberId, section, path)
            if foundRole then
                return foundSection, foundRole, foundParents
            end
        end
    end
    return nil
end

-- One vocabulary for a value that is not there: "nil" is what the API
-- returned, "n/a" a read that failed or does not apply, and a dash a value
-- that was not read yet.
local liveWords = {
    ["Unavailable"] = "n/a",
    ["Waiting"] = "-",
    ["Waiting for first update"] = "-",
    ["Not run"] = "-",
}

---The text of a live value: at most three decimals and the shared words.
local function liveText(value)
    if type(value) ~= "string" then
        return value
    end
    local word = liveWords[value]
    if word then
        return word
    end
    if string.find(value, "%.%d%d%d%d") then
        value = string.gsub(value, "(%d%.%d%d%d)%d+", "%1")
    end
    if string.sub(value, 1, 13) == "Unavailable: " then
        value = "n/a: " .. string.sub(value, 14)
    end
    return value
end

-- Event rows keep this many past payloads.
local EVENT_LOG_LINES = 40

---app.live as the groups write it: every value passes liveText, and a value
---written to an "Event." key is also added to that event's log, so a group
---writes such a key only from the event's callback.
local function createLive(app)
    local values = {}
    return setmetatable({}, {
        __index = values,
        __newindex = function(_, key, value)
            value = liveText(value)
            values[key] = value
            if type(key) == "string" and string.sub(key, 1, 6) == "Event." and type(value) == "string" then
                local log = app.eventLogs[key]
                if not log then
                    log = { lines = {}, text = "" }
                    app.eventLogs[key] = log
                end
                table.insert(log.lines, 1, value)
                log.lines[EVENT_LOG_LINES + 1] = nil
                log.text = table.concat(log.lines, "\n")
            end
        end,
    })
end

function App.Create(panel)
    assert(ApiExplorerRegistry.groups[1], "API-Explorer has no reviewed groups")
    -- The panel opens on the first group of the first rail category.
    local firstGroup = ApiExplorerRegistry.groups[1]
    for _, groupId in ipairs(ApiExplorerRegistry.categories[1].groups) do
        if ApiExplorerRegistry.byId[groupId] then
            firstGroup = ApiExplorerRegistry.byId[groupId]
            break
        end
    end
    local firstTab = firstGroup.tabs and firstGroup.tabs[1]
    local firstMembers = firstTab and firstGroup.tabMembers[firstTab.id] or firstGroup.members

    local app = setmetatable({
        name = _ADDON,
        panel = panel,
        groups = ApiExplorerRegistry.groups,
        groupById = ApiExplorerRegistry.byId,
        memberById = ApiExplorerRegistry.IndexMembers(firstGroup),
        categories = {},
        openCategories = {},
        selectedGroupId = firstGroup.id,
        selectedRole = "values",
        selectedTabId = firstTab and firstTab.id or "",
        selectedMemberId = firstMembers[1] and firstMembers[1].id or "",
        resultGroupId = firstGroup.id,
        resultMemberId = firstMembers[1] and firstMembers[1].id or "",
        search = "",
        state = {},
        view = { roles = {}, sections = {}, members = {}, hits = {}, searching = false, dirty = true },
        eventLogs = {},
        errors = {},
        errorCounts = {},
        errorTooltips = {},
        reportedErrors = {},
        request = { groups = {} },
        eventHandles = {},
        nextRefreshAt = 0,
        loaded = false,
        disposed = false,
    }, { __index = App })
    app.live = createLive(app)

    -- The rail: each category with its groups, alphabetical like the registry.
    for _, category in ipairs(ApiExplorerRegistry.categories) do
        local entry = { id = category.id, groups = {} }
        for _, group in ipairs(app.groups) do
            if group.category == category.id then
                entry.groups[#entry.groups + 1] = group
            end
        end
        if #entry.groups > 0 then
            app.categories[#app.categories + 1] = entry
        end
    end
    app.openCategories[firstGroup.category] = true

    for _, group in ipairs(app.groups) do
        if group.create then
            -- A group's starting state must never be able to fail the addon load.
            app:CheckedCall(group.id, group.id .. ".Create", group.create, app, app:StateFor(group))
        end
    end

    return app
end

---Per-group state owned by the group itself; App only hands it back.
function App:StateFor(groupOrId)
    local id = type(groupOrId) == "table" and groupOrId.id or groupOrId
    local state = self.state[id]
    if not state then
        state = {}
        self.state[id] = state
    end
    return state
end

---Queue a group-owned value change; applied by the group on the next update.
function App:SetState(groupId, key, value)
    local bucket = self.request.groups[groupId]
    if not bucket then
        bucket = {}
        self.request.groups[groupId] = bucket
    end
    bucket[key] = value
end

---Queue a jump to a reference target: a group, and optionally its tab, member
---and group-owned values (such as the GameData sheet name).
---@param target table { groupId, tabId?, memberId?, values? }
function App:RequestJump(target)
    self.request.groupId = target.groupId
    self.request.tabId = target.tabId
    self.request.memberId = target.memberId
    self.request.reveal = target.memberId ~= nil
    if target.values then
        for key, value in pairs(target.values) do
            self:SetState(target.groupId, key, value)
        end
    end
end

---Queue a group action (a test that changes state) for the next update.
function App:SetAction(groupId, action)
    local bucket = self.request.groups[groupId]
    if not bucket then
        bucket = {}
        self.request.groups[groupId] = bucket
    end
    bucket.action = action
end

---Copies an API-Lib read-only view (userdata that supports pairs) and nested
---tables into plain tables, so d() can print them. Other values are returned as-is.
---@param value any
---@param depth? integer
---@return any
function App.CopyReadOnlyView(value, depth)
    depth = depth or 0
    local valueType = type(value)
    if (valueType ~= "userdata" and valueType ~= "table") or depth > 4 then
        return value
    end
    local ok, iterator, state, first = pcall(pairs, value)
    if not ok then
        return value
    end
    local copy = {}
    for key, item in iterator, state, first do
        copy[key] = App.CopyReadOnlyView(item, depth + 1)
    end
    return copy
end

---Text for the Result box. The C++ d()/dump() helper renders a table as an
---indented, multi-line list and returns that text (it logs the same text once),
---which is what makes a row or value table readable; scalars keep tostring().
function App.FormatResult(value)
    value = App.CopyReadOnlyView(value)
    if type(value) == "table" and type(d) == "function" then
        local ok, text = pcall(d, value)
        if ok and type(text) == "string" then
            return text
        end
    end
    return tostring(value)
end

---Text for a live boolean value. Every group shows a boolean as true or false,
---so the Value column always matches the documented return type; a read that
---failed is not a boolean and is reported as Unavailable by the group instead.
function App.FormatBoolean(value)
    return value and "true" or "false"
end

---Record a caught API error once in the console and keep its member highlighted.
---@param groupId string
---@param memberId string
---@param failure any
function App:ReportException(groupId, memberId, failure)
    local message = tostring(failure)
    local groupErrors = self.errors[groupId]
    if not groupErrors then
        groupErrors = {}
        self.errors[groupId] = groupErrors
    end
    if not groupErrors[memberId] then
        self.errorCounts[groupId] = (self.errorCounts[groupId] or 0) + 1
        self.errorTooltips[groupId] = tostring(self.errorCounts[groupId]) ..
            " API exception(s). See red members and console."
    end
    groupErrors[memberId] = message

    local key = groupId .. "/" .. memberId
    if self.reportedErrors[key] ~= message then
        self.reportedErrors[key] = message
        local line = "API-Explorer exception in " .. memberId .. ": " .. message
        if type(err) == "function" then
            pcall(err, line)
        elseif type(log) == "function" then
            pcall(log, line)
        elseif Addon and type(Addon.Log) == "function" then
            pcall(Addon.Log, "error", line)
        end
    end
end

---@param groupId string
---@param memberId string
function App:ClearException(groupId, memberId)
    local groupErrors = self.errors[groupId]
    if groupErrors and groupErrors[memberId] then
        groupErrors[memberId] = nil
        self.errorCounts[groupId] = self.errorCounts[groupId] - 1
        if self.errorCounts[groupId] == 0 then
            self.errorTooltips[groupId] = nil
        else
            self.errorTooltips[groupId] = tostring(self.errorCounts[groupId]) ..
                " API exception(s). See red members and console."
        end
    end
end

---Run an API call and associate any exception with its Explorer member.
---@param groupId string
---@param memberId string
---@param fn function
---@return boolean, any, any, any, any, any, any, any, any, any, any
function App:CheckedCall(groupId, memberId, fn, ...)
    local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
    if ok then
        self:ClearException(groupId, memberId)
    else
        self:ReportException(groupId, memberId, a)
    end
    return ok, a, b, c, d, e, f, g, h, i, j
end

---What the panel draws: the tabs and sections of the selected group with the
---rows of the open one, or the hits of a search. Rebuilt only when the
---selection, the search or a group's members changed, never per frame.
function App:PrepareView()
    local view = self.view
    view.dirty = false

    local needle = searchWords(self.search)
    view.searching = #needle > 0
    if view.searching then
        local hits, total = collectHits(self.groups, needle)
        view.hits = hits
        view.hitText = total > #hits and (tostring(#hits) .. " of " .. Theme.Count(total, "hit")) or Theme.Count(total, "hit")
    else
        view.hits = {}
    end

    view.roles, view.sections, view.members = {}, {}, {}
    local group = self.groupById[self.selectedGroupId]
    if not group then
        return
    end
    local base = group.visibleMembers or group.members

    -- Rows per tab and section; a group without sections has the one section "".
    local rows = {}
    local ids = {}
    local sectionIds = { "" }
    if group.tabs and not group.visibleMembers then
        sectionIds = {}
        for index, tab in ipairs(group.tabs) do
            sectionIds[index] = tab.id
        end
    end
    for _, role in ipairs(ApiExplorerRegistry.roles) do
        rows[role.id] = {}
        ids[role.id] = {}
        local any = false
        for _, sectionId in ipairs(sectionIds) do
            local members = base
            if sectionId ~= "" then
                members = group.tabMembers[sectionId]
            end
            local sectionRowIds = {}
            local list, leaves = membersOfRole(members, role.id, sectionId, sectionRowIds)
            if #list > 0 then
                rows[role.id][sectionId] = { members = list, leaves = leaves }
                ids[role.id][sectionId] = sectionRowIds
                any = true
            end
        end
        view.roles[role.id] = any
    end

    if not view.roles[self.selectedRole] then
        for _, role in ipairs(ApiExplorerRegistry.roles) do
            if view.roles[role.id] then
                self.selectedRole = role.id
                break
            end
        end
    end
    local roleRows = rows[self.selectedRole] or {}

    -- The sections of the open tab. The open section is the group's selected
    -- tab, which is what its refresh reads.
    if sectionIds[1] ~= "" then
        for _, tab in ipairs(group.tabs) do
            local entry = roleRows[tab.id]
            if entry then
                -- A section named like a tab ("Commands") holds that tab's rows;
                -- its rows of another tab are the general ones there.
                local roleNamed = tab.id == "commands" or tab.id == "events" or tab.id == "data"
                local label = roleNamed and tab.id ~= self.selectedRole and "General" or tab.label
                view.sections[#view.sections + 1] = {
                    id = tab.id,
                    label = label .. "##api.section." .. tab.id,
                    countText = Theme.Count(entry.leaves, "row"),
                }
            end
        end
        if not roleRows[self.selectedTabId] and view.sections[1] then
            self.selectedTabId = view.sections[1].id
        end
    end

    local open = roleRows[sectionIds[1] == "" and "" or self.selectedTabId]
    view.members = open and open.members or {}
    local openIds = ids[self.selectedRole] and ids[self.selectedRole][sectionIds[1] == "" and "" or self.selectedTabId] or {}
    if not openIds[self.selectedMemberId] then
        self.selectedMemberId = view.members[1] and view.members[1].id or ""
    end
end

function App:SelectGroup(groupId)
    local group = self.groupById[groupId]
    if not group then
        return
    end

    self.selectedGroupId = group.id
    self.openCategories[group.category] = true
    self.memberById = ApiExplorerRegistry.IndexMembers(group)
    local firstTab = group.tabs and group.tabs[1]
    self.selectedTabId = firstTab and firstTab.id or ""
    self.selectedRole = "values"
    self.selectedMemberId = ""
    self.view.dirty = true
end

function App:SelectTab(tabId)
    local group = self.groupById[self.selectedGroupId]
    if not group or not group.tabMembers or not group.tabMembers[tabId] then
        return
    end

    self.selectedTabId = tabId
    self.selectedMemberId = ""
    self.view.dirty = true
end

function App:SelectRole(roleId)
    self.selectedRole = roleId
    self.selectedMemberId = ""
    self.view.dirty = true
end

---Selects a member of the selected group wherever it sits: opens its tab, its
---section and the tables above it, and lets the panel scroll to it.
function App:SelectMember(memberId)
    local group = self.groupById[self.selectedGroupId]
    if not group or not self.memberById[memberId] then
        return
    end
    local section, role, parents = locate(group.visibleMembers or group.members, memberId, nil, {})
    if not role then
        return
    end
    if section and group.tabMembers and group.tabMembers[section] and not group.visibleMembers then
        self.selectedTabId = section
    end
    self.selectedRole = role
    self.selectedMemberId = memberId
    self.view.dirty = true
    self.view.reveal = { scroll = true, open = {} }
    for _, id in ipairs(parents) do
        self.view.reveal.open[id] = true
    end
end

---A result with named columns, drawn as a table. Add rows with App.AddRow.
---@param columns string[]
---@return table
function App.TableResult(columns)
    return { columns = columns, rows = {} }
end

---Text of one value in a result or a row: nil, true or false, a number with
---at most three decimals, or tostring().
function App.Display(value)
    if value == nil then
        return "nil"
    end
    if type(value) == "boolean" then
        return value and "true" or "false"
    end
    if type(value) == "number" and value % 1 ~= 0 then
        return liveText(tostring(value))
    end
    return tostring(value)
end

---Adds one row; its values are shown with App.Display.
function App.AddRow(result, ...)
    local row = {}
    for index = 1, math.max(select("#", ...), #result.columns) do
        row[index] = App.Display((select(index, ...)))
    end
    result.rows[#result.rows + 1] = row
    return row
end

---The result of a call as one row per documented return value: name and value.
---@param groupId string
---@param action string
function App:ReturnsResult(groupId, action, ...)
    local group = self.groupById[groupId]
    local member = group and self.memberById[group.actionMemberIds[action] or ""]
    local returns = member and member.returns or {}
    local result = App.TableResult({ "Return", "Value" })
    -- Documented returns decide the rows: a caller may pass more values than
    -- the call returned (CheckedCall pads with nil).
    local count = #returns > 0 and #returns or select("#", ...)
    for index = 1, count do
        App.AddRow(result, returns[index] and returns[index].name or ("#" .. index), (select(index, ...)))
    end
    return result
end

---A table result as tab-separated text, for the clipboard.
function App.ResultText(result)
    if type(result) ~= "table" then
        return tostring(result or "")
    end
    local lines = { table.concat(result.columns, "\t") }
    for _, row in ipairs(result.rows) do
        lines[#lines + 1] = table.concat(row, "\t")
    end
    return table.concat(lines, "\n")
end

function App:OnLoad()
    if self.loaded or self.disposed then
        return
    end

    assert(RegisterSidebarPanel({
        id = self.name,
        title = "API Explorer",
        tooltip = "Browse and try the Lua API groups",
        icon = Icons.Code,
        sortOrder = 30,
    }), "Native sidebar registration failed")

    self.loaded = true
    for _, group in ipairs(self.groups) do
        if group.subscribe then
            self:CheckedCall(group.id, group.id .. ".Subscribe", group.subscribe, self, self:StateFor(group))
        end
        if group.refresh then
            self:CheckedCall(group.id, group.id .. ".Refresh", group.refresh, self, self:StateFor(group))
        end
    end
    self.nextRefreshAt = MonotonicNow() + App.REFRESH_INTERVAL_MS
end

function App:OnUpdate()
    if not self.loaded or self.disposed then
        return
    end

    -- A verification run selects and runs members through the requests below.
    if self.verify then
        self.verify:Update()
    end

    -- Panel intent: selection, filters, actions and group-owned values.
    if self.request.groupId then
        self:SelectGroup(self.request.groupId)
        self.request.groupId = nil
    end

    if self.request.role then
        self:SelectRole(self.request.role)
        self.request.role = nil
    end

    if self.request.tabId then
        self:SelectTab(self.request.tabId)
        self.request.tabId = nil
    end

    -- A click on a visible row only moves the selection; a jump or a search hit
    -- names a member that may sit in another tab or section.
    if self.request.memberId then
        if self.request.reveal then
            self:SelectMember(self.request.memberId)
        elseif self.memberById[self.request.memberId] then
            self.selectedMemberId = self.request.memberId
        end
        self.request.memberId = nil
        self.request.reveal = nil
    end

    if self.request.category then
        self.openCategories[self.request.category] = not self.openCategories[self.request.category]
        self.request.category = nil
    end

    -- A test result belongs to the member that produced it.
    if self.selectedGroupId ~= self.resultGroupId or self.selectedMemberId ~= self.resultMemberId then
        local previous = self.state[self.resultGroupId]
        if previous then
            previous.lastResult = nil
        end
        self.resultGroupId = self.selectedGroupId
        self.resultMemberId = self.selectedMemberId
    end

    if self.request.search ~= nil then
        self.search = self.request.search
        self.request.search = nil
        self.view.dirty = true
    end

    for _, group in ipairs(self.groups) do
        local pending = self.request.groups[group.id]
        if pending then
            local state = self:StateFor(group)
            if group.apply then
                self:CheckedCall(group.id, group.id .. ".Apply", group.apply, self, state, pending)
            end
            if pending.action then
                if group.execute then
                    self:CheckedCall(group.id, group.actionMemberIds[pending.action] or group.id,
                        group.execute, self, state, pending.action)
                else
                    self.live.lastAction = "This API group has nothing to run."
                end
            end
            self.request.groups[group.id] = nil
        end
    end

    -- Groups with a running continuous action advance every update.
    for _, group in ipairs(self.groups) do
        if group.update then
            self:CheckedCall(group.id, group.id .. ".Update", group.update, self, self:StateFor(group))
        end
    end

    if self.view.dirty then
        self:PrepareView()
    end

    local now = MonotonicNow()
    if now >= self.nextRefreshAt then
        if IsSidebarPanelVisible(self.name) then
            for _, group in ipairs(self.groups) do
                if group.refresh then
                    self:CheckedCall(group.id, group.id .. ".Refresh", group.refresh, self, self:StateFor(group))
                end
            end
        end
        self.nextRefreshAt = now + App.REFRESH_INTERVAL_MS
    end
end

function App:OnRender()
    if self.loaded and not self.disposed then
        self.panel:Render(self)
        -- The selected group may draw prepared screen overlays (such as window outlines).
        local group = self.groupById[self.selectedGroupId]
        if group and group.drawOverlay and IsSidebarPanelVisible(self.name) then
            self:CheckedCall(group.id, group.id .. ".DrawOverlay", group.drawOverlay, self, self:StateFor(group))
        end
    end
end

function App:OnUnload()
    if self.disposed then
        return
    end

    self.disposed = true
    for _, group in ipairs(self.groups) do
        if group.dispose then
            self:CheckedCall(group.id, group.id .. ".Dispose", group.dispose, self, self:StateFor(group))
        end
    end
    UnregisterSidebarPanel(self.name)
end
end
