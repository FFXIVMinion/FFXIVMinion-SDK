-- Named UI agents. Member rows are built once; selecting a name swaps the prepared list.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
AgentApiExplorer = {}

local group = {
    id = "Agent",
    icon = Icons.WindowMaximize or Icons.Cube,
    source = "FFXIVMinion.d.lua / Agent",
    summary = "Named game UI agents and their shared controls.",
    members = {},
}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description or "" }
end

-- Agents with a Lua section, in slot order.
local names, labels, positions = {}, {}, {}
local slots = {}
for slot, name in pairs(AgentModuleNames) do
    if type(slot) == "number" and type(name) == "string" and Agent[name] ~= nil then
        slots[#slots + 1] = slot
    end
end
table.sort(slots)
for _, slot in ipairs(slots) do
    local name = AgentModuleNames[slot]
    names[#names + 1] = name
    labels[#labels + 1] = name
    positions[name] = #names
end
assert(#names > 0, "AgentModule has no named Agent sections")

local common = {
    { "IsActive", "boolean?", "Agent is active.", true },
    { "IsReady", "boolean?", "UI addon is ready.", true },
    { "CanActivate", "boolean?", "Game allows activation.", true },
    { "Show", "boolean, string", "Show the agent UI; submitted, status.", false },
    { "Hide", "boolean, string", "Hide the agent UI; submitted, status.", false },
}
local details = {
    Lobby = {
        { "GetClientRegion", "integer?", "Client region." },
        { "IsLoggedIn", "integer?", "1 while logged in, else 0." },
        { "IsLoggedIntoZone", "integer?", "1 while in a zone, else 0." },
        { "IsTemporaryLocked", "integer?", "1 while the login is temporarily locked, else 0." },
        { "GetLobbyUIStage", "integer?", "Lobby screen: 14 intro video, 7 loading, 9 title menu, 19 data center selection, 12 moving to character selection, 2 character selection, 1 in game." },
        { "GetLobbyUpdateStage", "integer?", "Lobby step in progress: 1 idle, 14 and 15 a confirmed login is being sent, 31 waiting in the login queue, 16 entering the game." },
        { "GetDataCenter", "integer?", "Data center." },
        { "GetWorldId", "integer?", "World selected in character selection; 0 in game." },
        { "GetWorldIndex", "integer?", "Character selection's world position; 65535 in game." },
        { "GetServiceAccountIndex", "integer?", "Character selection's service account; 255 in game." },
        { "GetSelectedCharacterIndex", "integer?", "Chosen character, from 0 within the selected world's characters." },
        { "GetQueueTimeSinceLastUpdate", "integer?", "Not 0 while the login is queued; do not log in again then. The queue shows in a SelectOk window whose only button is Cancel; it stays a moment after the queue ends." },
        { "GetCurrentWorldId", "integer?", "Character's current world ID." },
        { "GetHomeWorldId", "integer?", "Character's home world ID." },
        { "GetCharacterCount", "integer?", "Character entry count." },
        { "GetWorldCount", "integer?", "Worlds in the character selection world list." },
    },
    Map = {
        { "GetCurrentTerritoryId", "integer?", "Current map territory ID." },
        { "GetFlag", "integer?, integer?, number?, number?", "Map flag: territory ID, map ID, world X and Z; nil without a flag." },
    },
    QuestJournal = {
        { "GetSelectedEntry", "integer?, integer?", "Selected journal entry: type, ID; type 2 is a leve." },
        { "GetMaximumLeveDifficulty", "integer?", "Maximum difficulty of the selected leve." },
    },
    NpcTrade = {
        { "GetRequestCount", "integer?", "Requested items; nil while no Request window is open." },
    },
}
-- Data readers that return several values or tables run as tests.
local extraMethods = {
    NpcTrade = {
        { "GetRequestItem", "Agent.NpcTrade.GetRequestItem(row: integer): integer?, integer?, boolean?, boolean?, integer?, boolean?, integer?",
            "Requested item at row 1 to 5: itemId, quantity, isHQ, isCollectable, minimumCollectability, rejectHQ, extraMateriaCount.", "request" },
        { "StageRequestedItems", "Agent.NpcTrade.StageRequestedItems(options?: { preferHq: boolean? }): integer, string, integer?",
            "Put every requested item on its row from the bags, crystals and key items; with preferHq an HQ copy goes first. A collectable row takes the lowest collectable at or above the row's minimum collectability. Returns rows staged, status (Submitted, Missing, Unknown, Rejected, Unavailable, NativeFault) and the item of the row that stopped it. Hand Over is GameGUI.HandOverRequest. API-Lib.", "stage" },
    },
    Dawn = {
        { "GetContents", "Agent.Dawn.GetContents(): Api.Agent.DawnContents?", "Content entries of the selected expansion.", "contents" },
        { "GetMembers", "Agent.Dawn.GetMembers(contentIndex?: integer): Api.Agent.DawnMembers?", "Members of the displayed content.", "members" },
        { "GetParty", "Agent.Dawn.GetParty(): Api.Agent.DawnParty?", "Current party composition.", "party" },
    },
    KTGHud = {
        { "GetWords", "Agent.KTGHud.GetWords(): Api.Agent.KTGWord[]?",
            "Keybound Brawler words: enemy object ID, word, kana reading, defeated flag and the cast to interrupt.", "words" },
    },
}
extraMethods.DawnStory = extraMethods.Dawn
local sectionTypes = { Lobby = "Lobby", Map = "Map", Repair = "Repair", QuestJournal = "QuestJournal",
    NpcTrade = "NpcTrade", Dawn = "Dawn", DawnStory = "Dawn", KTGHud = "KTGHud", KTGInput = "KTGInput" }
local repairFields = {
    { "IsActive", "boolean", "Repair agent is active." },
    { "IsSelfRepairOpen", "boolean", "Self repair window is open." },
    { "UseSelfRepair", "boolean", "Self repair is selected." },
    { "HasNpcCallback", "boolean", "NPC repair callback is available." },
    { "HasNpcEventOwner", "boolean", "NPC event owner is available." },
    { "Category", "integer", "Selected item category." },
    { "PendingPrompt", "integer", "Pending repair prompt." },
    { "DialogAddonId", "integer", "Dialog window ID." },
    { "AutoAddonId", "integer", "Auto repair window ID." },
    { "Count", "integer", "Displayed item count." },
    { "TotalCost", "integer", "Total repair cost." },
    { "RefreshPending", "boolean", "List refresh is pending." },
    { "BulkPending", "boolean", "Bulk repair is pending." },
    { "BulkBusy", "boolean", "Bulk repair is busy." },
}

local byName = {}
local function addMethod(children, agentName, spec)
    local name, resultType, summary, automatic = spec[1], spec[2], spec[3], spec[4]
    local id = "Agent." .. agentName .. "." .. name
    -- Live readers refresh on their own; only commands get a run button.
    -- (`automatic and nil or x` would always yield x, so branch explicitly.)
    local liveKey = nil
    local action = nil
    if automatic then
        liveKey = id
    else
        action = name:lower() .. "." .. agentName
    end
    local member = {
        id = id, name = name, kind = "function",
        signature = "Agent." .. agentName .. "." .. name .. "(): " .. resultType,
        summary = summary,
        returns = { row("value", resultType, summary) },
        liveKey = liveKey,
        action = action,
    }
    children[#children + 1] = member
    return member
end

-- Generic agent functions take a slot or AgentModule name; the page passes the selected name.
local function addGeneric(children, agentName)
    local agentParameter = row("agent", "integer|string", "AgentModule slot or name.")
    children[#children + 1] = {
        id = "Agent.Exists." .. agentName, name = "Agent.Exists", kind = "function",
        signature = "Agent.Exists(agent: integer|string): boolean",
        summary = "The agent slot has a native instance.", parameters = { agentParameter },
        returns = { row("exists", "boolean", "Instance exists.") }, liveKey = "Agent.Exists",
    }
    children[#children + 1] = {
        id = "Agent.IsMonitored." .. agentName, name = "Agent.IsMonitored", kind = "function",
        signature = "Agent.IsMonitored(agent: integer|string): boolean",
        summary = "Agent events are logged to the console.", parameters = { agentParameter },
        returns = { row("monitored", "boolean", "Monitoring enabled.") }, liveKey = "Agent.IsMonitored",
    }
    children[#children + 1] = {
        id = "Agent.SetMonitor." .. agentName, name = "Agent.SetMonitor", kind = "function",
        signature = "Agent.SetMonitor(agent: integer|string, enabled: boolean)",
        summary = "Toggle console logging of this agent's events.",
        parameters = { agentParameter, row("enabled", "boolean", "Enable logging.") },
        action = "monitor." .. agentName,
    }
    children[#children + 1] = {
        id = "Agent.SendEvent." .. agentName, name = "Agent.SendEvent", kind = "function",
        signature = "Agent.SendEvent(agent: integer|string, eventId: integer, values?: table): boolean, string",
        summary = "Send a raw event; values use { {type, value}, ... } with AtkValue type codes.",
        parameters = { agentParameter, row("eventId", "integer", "Agent event ID."),
            row("values", "table?", "Event arguments.") },
        returns = { row("submitted", "boolean", "Event sent."),
            row("status", "string", "Submitted, Unavailable or NativeFault.") },
        failure = "Raises for an unknown agent or invalid values.",
    }
end

for _, agentName in ipairs(names) do
    local children = {}
    addGeneric(children, agentName)
    for _, spec in ipairs(common) do
        addMethod(children, agentName, spec)
    end
    for _, spec in ipairs(details[agentName] or {}) do
        spec[4] = true
        addMethod(children, agentName, spec)
    end
    for _, spec in ipairs(extraMethods[agentName] or {}) do
        children[#children + 1] = {
            id = "Agent." .. agentName .. "." .. spec[1], name = spec[1], kind = "function",
            signature = spec[2]:gsub("Agent%.Dawn%.", "Agent." .. agentName .. "."), summary = spec[3],
            action = spec[4] .. "." .. agentName,
        }
    end
    if agentName == "Map" then
        children[#children + 1] = {
            id = "Agent.Map.GetWorldAt", name = "GetWorldAt", kind = "function",
            signature = "Agent.Map.GetWorldAt(screenX: integer, screenY: integer): integer?, integer?, number?, number?",
            summary = "The place under a pixel of the open map window. The live value reads the mouse position.",
            parameters = { row("screenX", "integer", "Client-area pixel, as Event.Input gives it."),
                row("screenY", "integer", "Client-area pixel.") },
            returns = {
                row("territoryId", "integer?", "Territory of the map shown; nil off the map or under another window."),
                row("mapId", "integer?", "Map row ID."),
                row("x", "number?", "World X."),
                row("z", "number?", "World Z."),
            },
            liveKey = "Agent.Map.GetWorldAt",
        }
        local mapReturns = { row("submitted", "boolean", "The game took it."),
            row("status", "string", "Submitted, Rejected, Unavailable or NativeFault.") }
        local placeParameters = { row("territoryId", "integer", "TerritoryType row ID."), row("x", "number", "World X."),
            row("z", "number", "World Z."), row("mapId", "integer?", "Map row ID; default the territory's own map.") }
        children[#children + 1] = {
            id = "Agent.Map.SetFlag", name = "SetFlag", kind = "function",
            signature = "Agent.Map.SetFlag(territoryId: integer, x: number, z: number, mapId?: integer): boolean, string",
            summary = "Set your map flag, replacing the old one. No window opens.",
            parameters = placeParameters, returns = mapReturns,
            failure = "Rejected when the territory has no such map. Raises for an invalid argument.",
            action = "setflag.Map",
        }
        children[#children + 1] = {
            id = "Agent.Map.ShowFlag", name = "ShowFlag", kind = "function",
            signature = "Agent.Map.ShowFlag(territoryId: integer, x: number, z: number, mapId?: integer): boolean, string",
            summary = "Set your map flag and open the map on it, as a click on a map link does.",
            parameters = placeParameters, returns = mapReturns,
            failure = "Rejected when the territory has no such map or the game refuses the link. Raises for an invalid argument.",
            action = "showflag.Map",
        }
        children[#children + 1] = {
            id = "Agent.Map.ClearFlag", name = "ClearFlag", kind = "function",
            signature = "Agent.Map.ClearFlag(): boolean, string",
            summary = "Remove your map flag.", returns = mapReturns,
            action = "clearflag.Map",
        }
        children[#children + 1] = {
            id = "Agent.Map.Open", name = "Open", kind = "function",
            signature = "Agent.Map.Open(mapId: integer): boolean, string",
            summary = "Open the map window on a map, or switch the open window to it.",
            parameters = { row("mapId", "integer", "Map row ID.") }, returns = mapReturns,
            failure = "Rejected for an unknown map. Raises for an invalid argument.",
            action = "openmap.Map",
        }
    end
    if agentName == "Lobby" then
        children[#children + 1] = {
            id = "Agent.Lobby.GetCharacter", name = "GetCharacter", kind = "function",
            signature = "Agent.Lobby.GetCharacter(position: integer): integer?, string?, integer?, integer?, boolean?",
            summary = "Character at a list position; nothing when absent.",
            parameters = { row("position", "integer", "Character position, starting at 1.") },
            returns = {
                row("nativeIndex", "integer?", "Native character index."),
                row("name", "string?", "Character name."),
                row("currentWorldId", "integer?", "Current world ID."),
                row("homeWorldId", "integer?", "Home world ID."),
                row("isLocked", "boolean?", "Character is locked."),
            },
            action = "character.Lobby",
        }
        local windowActionReturns = { row("submitted", "boolean", "Values sent to the window."),
            row("status", "string", "Submitted, Unavailable or NativeFault.") }
        children[#children + 1] = {
            id = "Agent.Lobby.Start", name = "Start", kind = "function",
            signature = "Agent.Lobby.Start(): boolean, string",
            summary = "Press Start in the title menu to go to character selection.",
            returns = windowActionReturns,
            sideEffect = "Leaves the title menu.",
            failure = "Unavailable while the _TitleMenu window is not visible.",
            action = "start.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.OpenDataCenterSelect", name = "OpenDataCenterSelect", kind = "function",
            signature = "Agent.Lobby.OpenDataCenterSelect(): boolean, string",
            summary = "Press Data Center in the title menu.",
            returns = windowActionReturns,
            sideEffect = "Opens the data center selection.",
            failure = "Unavailable while the _TitleMenu window is not visible.",
            action = "opendc.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.SelectDataCenter", name = "SelectDataCenter", kind = "function",
            signature = "Agent.Lobby.SelectDataCenter(dataCenterId: integer): boolean, string",
            summary = "Choose a data center; the game then continues to character selection.",
            parameters = { row("dataCenterId", "integer", "WorldDCGroupType row ID, such as 5 Primal or 6 Chaos.") },
            returns = windowActionReturns,
            sideEffect = "Connects to the chosen data center.",
            failure = "Unavailable while the TitleDCWorldMap window is not visible. Raises for an invalid ID.",
            action = "selectdc.Lobby",
        }
        local positionInput = row("position", "integer", "Position from 1 in the list as the game shows it.")
        children[#children + 1] = {
            id = "Agent.Lobby.GetWorld", name = "GetWorld", kind = "function",
            signature = "Agent.Lobby.GetWorld(position: integer): integer?",
            summary = "World at a position in the character selection world list; the game shuffles this list.",
            parameters = { positionInput },
            returns = { row("worldId", "integer?", "World row ID, or nil outside the list.") },
            action = "world.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.SelectCharacter", name = "SelectCharacter", kind = "function",
            signature = "Agent.Lobby.SelectCharacter(position: integer): boolean, string",
            summary = "Choose a character of the selected world; the game then asks whether to log in.",
            parameters = { positionInput },
            returns = windowActionReturns,
            sideEffect = "Opens the login question; answer it with GameGUI.AnswerYesNo.",
            failure = "Unavailable while the _CharaSelectListMenu window is not visible.",
            action = "selectchar.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.OpenWorldSelect", name = "OpenWorldSelect", kind = "function",
            signature = "Agent.Lobby.OpenWorldSelect(): boolean, string",
            summary = "Open the world list in character selection.",
            returns = windowActionReturns,
            sideEffect = "Opens the world list.",
            failure = "Unavailable while the _CharaSelectListMenu window is not visible.",
            action = "openworld.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.SelectWorld", name = "SelectWorld", kind = "function",
            signature = "Agent.Lobby.SelectWorld(position: integer): boolean, string",
            summary = "Choose a world by its position in the world list, not by World row ID.",
            parameters = { positionInput },
            returns = windowActionReturns,
            sideEffect = "Shows that world's characters.",
            failure = "Unavailable while the _CharaSelectWorldServer window is not visible.",
            action = "selectworld.Lobby",
        }
        children[#children + 1] = {
            id = "Agent.Lobby.CloseWorldSelect", name = "CloseWorldSelect", kind = "function",
            signature = "Agent.Lobby.CloseWorldSelect(): boolean, string",
            summary = "Close the world list.",
            returns = windowActionReturns,
            sideEffect = "Closes the world list.",
            failure = "Unavailable while the _CharaSelectWorldServer window is not visible.",
            action = "closeworld.Lobby",
        }
    elseif agentName == "Repair" then
        local state = {
            id = "Agent.Repair.GetState", name = "GetState", kind = "function",
            signature = "Agent.Repair.GetState(): Api.Agent.RepairState?",
            summary = "Current repair state.",
            returns = { row("state", "Api.Agent.RepairState?", "State or nil.") },
            liveKey = "Agent.Repair.GetState", children = {},
        }
        for _, field in ipairs(repairFields) do
            state.children[#state.children + 1] = {
                id = "Agent.Repair.State." .. field[1],
                name = field[1], kind = field[2] .. " property",
                signature = "Agent.Repair.GetState()." .. field[1] .. ": " .. field[2],
                summary = field[3],
                returns = { row("value", field[2], field[3]) },
                liveKey = "Agent.Repair.State." .. field[1],
            }
        end
        children[#children + 1] = state
        children[#children + 1] = {
            id = "Agent.Repair.GetItem", name = "GetItem", kind = "function",
            signature = "Agent.Repair.GetItem(row: integer): Api.Agent.RepairItem?",
            summary = "Repair item at a displayed row.",
            parameters = { row("row", "integer", "Displayed row, 1 to 140.") },
            returns = { row("item", "Api.Agent.RepairItem?", "Container, slot and item ID; nil if unavailable.") },
            action = "item.Repair",
        }
        children[#children + 1] = {
            id = "Agent.Repair.IterateItems", name = "IterateItems", kind = "function",
            signature = "for row, item in Agent.Repair.IterateItems() do ... end",
            summary = "Iterate displayed repair items.",
            returns = {
                row("row", "integer", "Displayed row, starting at 1."),
                row("item", "Api.Agent.RepairItem", "Container, slot and item ID."),
            },
            returnsLabel = "Yields",
            action = "items.Repair",
        }
    elseif agentName == "KTGInput" then
        children[#children + 1] = {
            id = "Agent.KTGInput.Submit", name = "Submit", kind = "function",
            signature = "Agent.KTGInput.Submit(text: string): boolean, string, boolean?",
            summary = "Send text as the Keybound Brawler text box does with Enter.",
            parameters = { row("text", "string", "The word, 1 to 255 bytes.") },
            returns = {
                row("submitted", "boolean", "The agent received the text."),
                row("status", "string", "Submitted, Unavailable or NativeFault."),
                row("matched", "boolean?", "The text matched an enemy; nil unless submitted."),
            },
            sideEffect = "In the minigame a match attacks that enemy; other text uses the miss action on you.",
            failure = "Raises for a non-string, empty text, 256 bytes or more, or a null byte.",
            action = "submit.KTGInput",
        }
    end
    group.members[#group.members + 1] = {
        id = "Agent." .. agentName, name = agentName, kind = "read-only table",
        signature = "Agent." .. agentName .. ": Api.Agent." .. (sectionTypes[agentName] or "Base"),
        children = children,
    }
    byName[agentName] = children
end

-- The inputs of each call by the method part of its action, and the calls that
-- change game or addon state.
local positionField = { key = "characterIndex", label = "position", type = "int", tooltip = "Position from 1" }
local placeFields = {
    { key = "mapTerritoryId", label = "territoryId", type = "int", tooltip = "TerritoryType row ID" },
    { key = "mapX", label = "x", type = "float", tooltip = "World X" },
    { key = "mapZ", label = "z", type = "float", tooltip = "World Z" },
    { key = "mapId", label = "mapId", type = "int", tooltip = "Map row ID; 0 = the territory's own map" },
}
local methodInputs = {
    setflag = placeFields,
    showflag = placeFields,
    openmap = { { key = "mapId", label = "mapId", type = "int", tooltip = "Map row ID" } },
    character = { positionField },
    world = { positionField },
    selectchar = { positionField },
    selectworld = { positionField },
    selectdc = { { key = "dataCenterId", label = "dataCenterId", type = "int", tooltip = "WorldDCGroupType row ID" } },
    monitor = { { key = "monitorEnabled", label = "enabled", type = "bool" } },
    submit = { { key = "submitText", label = "text", type = "text" } },
    item = { { key = "itemRow", label = "row", type = "int", tooltip = "1 to 140" } },
    request = { { key = "itemRow", label = "row", type = "int", tooltip = "1 to 5" } },
}
local commandMethods = {
    show = true, hide = true, monitor = true, start = true, opendc = true, selectdc = true, selectchar = true,
    openworld = true, selectworld = true, closeworld = true, stage = true, submit = true,
    setflag = true, showflag = true, clearflag = true, openmap = true,
}
for _, children in pairs(byName) do
    for _, member in ipairs(children) do
        local method = member.action and member.action:match("^(%w+)%.")
        if method then
            member.inputs = methodInputs[method]
            member.command = commandMethods[method]
        end
        if member.name == "Agent.SendEvent" then
            member.command = true
        end
    end
end

ApiExplorerRegistry.Register(group)
group.visibleMembers = byName[names[1]]

local function readProperty(object, key)
    return object[key]
end

local function worldLabel(app, worldId)
    if type(worldId) ~= "number" or worldId <= 0 then return worldId end
    local ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, "World", worldId)
    local name = ok and data and data.Name
    return name and name ~= "" and (tostring(worldId) .. " (" .. tostring(name) .. ")") or worldId
end

local function dataCenterLabel(app, dataCenterValue, worldId)
    if type(worldId) ~= "number" or worldId <= 0 then return dataCenterValue end
    local ok, name = app:CheckedCall("Agent", "Agent.Lobby.GetDataCenter",
        World.GetWorldDataCenterName, worldId)
    return ok and name and name ~= "" and (App.Display(dataCenterValue) .. " (" .. tostring(name) .. ")") or dataCenterValue
end

function AgentApiExplorer.Create(app, state)
    state.selectedName = names[1]
    state.selectedIndex = 0
    state.characterIndex = 1
    state.dataCenterId = 1
    state.itemRow = 1
    state.submitText = ""
    state.mapTerritoryId = 0 -- the current zone until the player enters one
    state.mapX = 0
    state.mapZ = 0
    state.mapId = 0
    state.monitorEnabled = true
    state.agentNote = ""
    state.nextRefreshAt = 0
    state.lastResult = ""
end

function AgentApiExplorer.Apply(app, state, pending)
    local name = pending.selectedIndex and names[pending.selectedIndex + 1]
    if name and name ~= state.selectedName then
        state.selectedName = name
        state.selectedIndex = positions[name] - 1
        group.visibleMembers = byName[name]
        -- The panel picks the first row of the open tab.
        app.selectedMemberId = ""
        app.view.dirty = true
        state.lastResult = ""
        state.nextRefreshAt = 0
        AgentApiExplorer.Refresh(app, state)
    end
    if pending.characterIndex ~= nil then
        state.characterIndex = math.max(1, math.min(256, pending.characterIndex))
    end
    if pending.dataCenterId ~= nil then
        state.dataCenterId = math.max(1, math.min(255, pending.dataCenterId))
    end
    if pending.itemRow ~= nil then
        state.itemRow = math.max(1, math.min(140, pending.itemRow))
    end
    if pending.monitorEnabled ~= nil then
        state.monitorEnabled = pending.monitorEnabled == true
    end
    if pending.submitText ~= nil then
        state.submitText = pending.submitText
    end
    for _, key in ipairs({ "mapTerritoryId", "mapX", "mapZ", "mapId" }) do
        if pending[key] ~= nil then
            state[key] = pending[key]
        end
    end
end

function AgentApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Agent" then return end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500
    local name = state.selectedName
    local section = Agent[name]
    local existsOk, exists = app:CheckedCall("Agent", "Agent.Exists." .. name, Agent.Exists, name)
    state.agentNote = existsOk and (exists and "Loaded: the agent has a native instance." or "Closed: no native instance.") or "n/a"
    app.live["Agent.Exists"] = existsOk and App.Display(exists) or "Unavailable"
    local monitoredOk, monitored = app:CheckedCall("Agent", "Agent.IsMonitored." .. name, Agent.IsMonitored, name)
    app.live["Agent.IsMonitored"] = monitoredOk and App.Display(monitored) or "Unavailable"

    for _, spec in ipairs(common) do
        if spec[4] then
            local id = "Agent." .. name .. "." .. spec[1]
            local ok, value = app:CheckedCall("Agent", id, section[spec[1]])
            app.live[id] = ok and App.Display(value) or "Unavailable"
        end
    end
    local specialized = details[name]
    if specialized then
        local selectedWorldId, dataCenterValue
        for _, spec in ipairs(specialized) do
            local id = "Agent." .. name .. "." .. spec[1]
            local ok, value, extra, third, fourth = app:CheckedCall("Agent", id, section[spec[1]])
            if not ok then
                app.live[id] = "Unavailable"
            elseif name == "Lobby" and (spec[1] == "GetWorldId" or
                spec[1] == "GetCurrentWorldId" or spec[1] == "GetHomeWorldId") then
                app.live[id] = App.Display(worldLabel(app, value))
                if spec[1] == "GetWorldId" then selectedWorldId = value end
            elseif name == "Map" and spec[1] == "GetCurrentTerritoryId" then
                local placeName
                if type(value) == "number" and value > 0 then
                    local nameOk, found = app:CheckedCall("Agent", id, World.GetTerritoryName, value)
                    if nameOk then placeName = found end
                end
                app.live[id] = placeName and
                    (App.Display(value) .. " (" .. tostring(placeName) .. ")") or App.Display(value)
            elseif name == "Map" and spec[1] == "GetFlag" then
                app.live[id] = value == nil and "nil" or string.format("territory %s, map %s, x %.2f, z %.2f",
                    tostring(value), tostring(extra), third or 0, fourth or 0)
            else
                app.live[id] = extra ~= nil and (App.Display(value) .. ", " .. App.Display(extra)) or App.Display(value)
                if name == "Lobby" and spec[1] == "GetDataCenter" then dataCenterValue = value end
            end
        end
        if name == "Map" then
            if state.mapTerritoryId == 0 then
                state.mapTerritoryId = section.GetCurrentTerritoryId() or 0
            end
            local mouseX, mouseY = GUI.GetMousePos()
            local ok, territoryId, mapId, x, z = app:CheckedCall("Agent", "Agent.Map.GetWorldAt", section.GetWorldAt,
                math.floor(mouseX or 0), math.floor(mouseY or 0))
            app.live["Agent.Map.GetWorldAt"] = not ok and "Unavailable" or territoryId == nil and "nil"
                or string.format("territory %d, map %d, x %.2f, z %.2f", territoryId, mapId, x, z)
        end
        if name == "Lobby" and dataCenterValue ~= nil then
            app.live["Agent.Lobby.GetDataCenter"] = App.Display(dataCenterLabel(app, dataCenterValue, selectedWorldId))
        end
    end
    if name == "Repair" then
        local ok, data = app:CheckedCall("Agent", "Agent.Repair.GetState", section.GetState)
        app.live["Agent.Repair.GetState"] = ok and (data and "Available" or "nil") or "Unavailable"
        for _, field in ipairs(repairFields) do
            local id = "Agent.Repair.State." .. field[1]
            if ok and data then
                local fieldOk, value = app:CheckedCall("Agent", id,
                    readProperty, data, field[1])
                app.live[id] = fieldOk and App.Display(value) or "Unavailable"
            else
                app.live[id] = ok and "nil" or "Unavailable"
            end
        end
    end
end

-- Lists of the Dawn and KTGHud agents, by method.
local function dawnContents(data)
    local result = App.TableResult({ "index", "Name", "Level", "ContentFinderConditionId", "ExVersion", "IsTrustAvailable" })
    local tabs = {}
    for tab, expansion in ipairs(data.Expansions) do
        tabs[tab] = tostring(tab) .. ": ex " .. tostring(expansion.ExVersion) .. " (" .. tostring(expansion.EntryCount) .. ")"
    end
    result.note = "Selected " .. tostring(data.SelectedContent.Name) .. ", cfc " ..
        tostring(data.SelectedContent.ContentFinderConditionId) .. "; tabs (selected " ..
        tostring(data.SelectedExpansion + 1) .. "): " .. table.concat(tabs, ", ")
    for index, entry in ipairs(data.Entries) do
        App.AddRow(result, index, entry.Name, entry.Level, entry.ContentFinderConditionId, entry.ExVersion, entry.IsTrustAvailable)
    end
    return result
end

local function dawnMembers(data)
    local result = App.TableResult({ "index", "Name", "ClassJob", "Level", "Roles", "IsAllRounder" })
    for index, member in ipairs(data.Members) do
        App.AddRow(result, index, member.Name, member.ClassJob, member.Level, member.Roles, member.IsAllRounder)
    end
    return result
end

local function dawnParty(data)
    local result = App.TableResult({ "index", "MemberIndex", "Role", "ClassJob", "Level" })
    result.note = "PlayerClassJobId " .. App.Display(data.PlayerClassJobId)
    for index, member in ipairs(data.Members) do
        App.AddRow(result, index, member.MemberIndex, member.Role, member.ClassJob, member.Level)
    end
    return result
end

local dawnLists = { contents = dawnContents, members = dawnMembers, party = dawnParty }

local function ktgWords(words)
    local result = App.TableResult({ "index", "ObjectId", "Text", "Reading", "IsDefeated", "CastProgress", "CastName" })
    for index, word in ipairs(words) do
        App.AddRow(result, index, string.format("0x%X", word.ObjectId), word.Text, word.Reading, word.IsDefeated,
            word.CastProgress, word.CastName)
    end
    return result
end

local function repairItems(section)
    local result = App.TableResult({ "row", "Container", "Slot", "ItemId" })
    for rowIndex, item in section.IterateItems() do
        App.AddRow(result, rowIndex, item.Container, item.Slot, item.ItemId)
    end
    return result
end

local requestNames = { "itemId", "quantity", "isHQ", "isCollectable", "minimumCollectability", "rejectHQ", "extraMateriaCount" }

local methodNames = {
    character = "GetCharacter", start = "Start", opendc = "OpenDataCenterSelect", selectdc = "SelectDataCenter",
    selectchar = "SelectCharacter", openworld = "OpenWorldSelect", selectworld = "SelectWorld", closeworld = "CloseWorldSelect",
    world = "GetWorld", item = "GetItem", items = "IterateItems", show = "Show", hide = "Hide", request = "GetRequestItem",
    stage = "StageRequestedItems", contents = "GetContents", members = "GetMembers", party = "GetParty",
    words = "GetWords", submit = "Submit", setflag = "SetFlag", showflag = "ShowFlag", clearflag = "ClearFlag",
    openmap = "Open",
}

-- Runs one method of the selected agent and returns its result.
local function runMethod(app, state, method, section, action)
    local memberId = "Agent." .. state.selectedName .. "." .. methodNames[method]
    local function call(...)
        return app:CheckedCall("Agent", memberId, section[methodNames[method]], ...)
    end
    if method == "character" then
        local ok, nativeIndex, name, currentWorld, homeWorld, locked = call(state.characterIndex)
        if not ok then return App.FormatResult(nativeIndex) end
        return app:ReturnsResult("Agent", action, nativeIndex, name, worldLabel(app, currentWorld), worldLabel(app, homeWorld), locked)
    end
    if method == "world" then
        local ok, worldId = call(state.characterIndex)
        return ok and app:ReturnsResult("Agent", action, worldLabel(app, worldId)) or App.FormatResult(worldId)
    end
    if method == "selectchar" or method == "selectworld" or method == "selectdc" or method == "item" or method == "request"
        or method == "submit" then
        local argument = ({ selectdc = state.dataCenterId, item = state.itemRow, request = math.min(state.itemRow, 5),
            submit = state.submitText })[method] or state.characterIndex
        local ok, a, b, c, d, e, f, g = call(argument)
        if not ok then return App.FormatResult(a) end
        if method == "item" then
            if not a then return app:ReturnsResult("Agent", action, nil) end
            local result = App.TableResult({ "Field", "Value" })
            App.AddRow(result, "item.Container", a.Container)
            App.AddRow(result, "item.Slot", a.Slot)
            App.AddRow(result, "item.ItemId", a.ItemId)
            return result
        end
        if method == "request" then
            local result = App.TableResult({ "Return", "Value" })
            local values = { a, b, c, d, e, f, g }
            for index, returnName in ipairs(requestNames) do
                App.AddRow(result, returnName, values[index])
            end
            return result
        end
        return app:ReturnsResult("Agent", action, a, b, c)
    end
    if method == "setflag" or method == "showflag" or method == "openmap" then
        local ok, submitted, status
        if method == "openmap" then
            ok, submitted, status = call(state.mapId)
        else
            local mapId = state.mapId > 0 and state.mapId or nil
            ok, submitted, status = call(state.mapTerritoryId, state.mapX, state.mapZ, mapId)
        end
        return ok and app:ReturnsResult("Agent", action, submitted, status) or App.FormatResult(submitted)
    end
    if method == "stage" then
        local ok, staged, status, rowItem = call()
        if not ok then return App.FormatResult(staged) end
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "staged", staged)
        App.AddRow(result, "status", status)
        App.AddRow(result, "itemId", rowItem)
        return result
    end
    if dawnLists[method] or method == "words" or method == "items" then
        local ok, result = app:CheckedCall("Agent", memberId, function()
            if method == "items" then
                return repairItems(section)
            end
            local data = section[methodNames[method]]()
            if not data then
                return "nil"
            end
            return method == "words" and ktgWords(data) or dawnLists[method](data)
        end)
        return ok and result or App.FormatResult(result)
    end
    -- Show, Hide, ClearFlag and the Lobby window buttons take no argument. Show and Hide
    -- document both values as one return, so they get a row each here.
    local ok, submitted, status = call()
    if not ok then return App.FormatResult(submitted) end
    if method == "show" or method == "hide" then
        local result = App.TableResult({ "Return", "Value" })
        App.AddRow(result, "submitted", submitted)
        App.AddRow(result, "status", status)
        return result
    end
    return app:ReturnsResult("Agent", action, submitted, status)
end

function AgentApiExplorer.Execute(app, state, action)
    local name = state.selectedName
    local method, target = action:match("^([%w]+)%.([%w]+)$")
    if target ~= name then
        state.lastResult = "Choose " .. tostring(target) .. " above to run this."
        return
    end
    if method == "monitor" then
        local ok, failure = app:CheckedCall("Agent", "Agent.SetMonitor." .. name,
            Agent.SetMonitor, name, state.monitorEnabled)
        state.lastResult = ok and ("Monitor " .. (state.monitorEnabled and "on" or "off")) or App.FormatResult(failure)
        state.nextRefreshAt = 0
        return
    end
    if not methodNames[method] then
        state.lastResult = "Unknown Agent action."
        return
    end
    state.lastResult = runMethod(app, state, method, Agent[name], action)
end

-- The agent the rows describe.
group.subjects = {
    ["*"] = { { key = "selectedIndex", label = "Agent", type = "choice", options = labels,
        tooltip = "AgentModule name; the rows below belong to this agent" } },
}
group.subjectNote = "agentNote"

group.create = AgentApiExplorer.Create
group.apply = AgentApiExplorer.Apply
group.refresh = AgentApiExplorer.Refresh
group.execute = AgentApiExplorer.Execute
end
