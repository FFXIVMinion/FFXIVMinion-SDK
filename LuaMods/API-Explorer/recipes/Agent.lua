-- Agent recipes, for the Recipes sections and the generated api-examples files.
-- Reads of agent data are safe; showing windows, lobby steps, staging, teleports and
-- raw events are functions you call.
do
ApiExplorerRegistry.AddRecipes("Agent", [[
Agent reads the game's UI agents, which hold a window's data even while it is closed: the lobby
(login, worlds, characters), the map flag, repair, Duty Support and Trust, the quest journal, item
requests, the last catch, crafting previews, the aethernet, world visit, ventures and the Keybound
Brawler minigame. Every named agent can also show or hide its window; `Agent.SendEvent` sends raw
events recorded with `Agent.SetMonitor`.]], {
    {
        id = "LobbyState",
        title = "Read the lobby state",
        summary = "The lobby screen and login step with the session's worlds, and in character selection the selection and the characters (without names).",
        uses = { "Agent.Lobby.GetLobbyUIStage", "Agent.Lobby.GetLobbyUpdateStage", "Agent.Lobby.IsLoggedIn",
            "Agent.Lobby.IsLoggedIntoZone", "Agent.Lobby.IsTemporaryLocked", "Agent.Lobby.GetClientRegion",
            "Agent.Lobby.GetCurrentWorldId", "Agent.Lobby.GetHomeWorldId", "Agent.Lobby.GetQueueTimeSinceLastUpdate",
            "Agent.Lobby.GetDataCenter", "Agent.Lobby.GetWorldId", "Agent.Lobby.GetWorldIndex",
            "Agent.Lobby.GetServiceAccountIndex", "Agent.Lobby.GetSelectedCharacterIndex", "Agent.Lobby.GetCharacterCount",
            "Agent.Lobby.GetCharacter", "Agent.Lobby.GetWorldCount", "Agent.Lobby.GetWorld" },
        safe = true,
        needs = "character",
        expect = "^Lobby: stage 1, step %d+, in zone 1, current world [1-9]%d*, home world [1-9]%d*",
        example = [[
local Lobby = Agent.Lobby
-- The flags are 1 or 0. In game the stage is 1 and the selection fields below are unset.
log(string.format("Lobby: stage %s, step %s, in zone %s, current world %s, home world %s; logged in %s, locked %s, "
    .. "region %s, queue %s", tostring(Lobby.GetLobbyUIStage()), tostring(Lobby.GetLobbyUpdateStage()),
    tostring(Lobby.IsLoggedIntoZone()), tostring(Lobby.GetCurrentWorldId()), tostring(Lobby.GetHomeWorldId()),
    tostring(Lobby.IsLoggedIn()), tostring(Lobby.IsTemporaryLocked()), tostring(Lobby.GetClientRegion()),
    tostring(Lobby.GetQueueTimeSinceLastUpdate())))
if Lobby.IsLoggedIntoZone() ~= 1 then -- character selection: what the player picked there
    local characters = Lobby.GetCharacterCount() or 0
    local locked, onThisWorld = 0, 0
    for position = 1, characters do
        local _, _, currentWorldId, _, isLocked = Lobby.GetCharacter(position) -- the name is the second value
        if isLocked then
            locked = locked + 1
        end
        if currentWorldId == Lobby.GetWorldId() then
            onThisWorld = onThisWorld + 1
        end
    end
    log(string.format("Lobby selection: data center %s, world %s (position %s), service account %s, character %s; "
        .. "%d characters (%d locked, %d on this world), %s worlds listed (first %s)", tostring(Lobby.GetDataCenter()),
        tostring(Lobby.GetWorldId()), tostring(Lobby.GetWorldIndex()), tostring(Lobby.GetServiceAccountIndex()),
        tostring(Lobby.GetSelectedCharacterIndex()), characters, locked, onThisWorld, tostring(Lobby.GetWorldCount()),
        tostring(Lobby.GetWorld(1))))
end]],
    },
    {
        id = "LoginSteps",
        title = "Log in from the title screen",
        summary = "A step function from the title menu through data center, world and character selection to the login question.",
        uses = { "Agent.Lobby.GetLobbyUIStage", "Agent.Lobby.GetQueueTimeSinceLastUpdate", "Agent.Lobby.Start",
            "Agent.Lobby.OpenDataCenterSelect", "Agent.Lobby.SelectDataCenter", "Agent.Lobby.GetWorldId",
            "Agent.Lobby.OpenWorldSelect", "Agent.Lobby.GetWorldCount", "Agent.Lobby.GetWorld", "Agent.Lobby.SelectWorld",
            "Agent.Lobby.CloseWorldSelect", "Agent.Lobby.GetCharacterCount", "Agent.Lobby.GetCharacter",
            "Agent.Lobby.SelectCharacter", "GameGUI.AnswerYesNo" },
        example = [[
-- target: { dataCenterId, worldId, name }. Call once per update; true once the login was confirmed.
local function LoginStep(target)
    local Lobby = Agent.Lobby
    local stage = Lobby.GetLobbyUIStage()
    if (Lobby.GetQueueTimeSinceLastUpdate() or 0) ~= 0 then
        return nil -- queued: never log in again now
    end
    if stage == 9 then -- title menu
        if target.dataCenterId then
            Lobby.OpenDataCenterSelect()
        else
            Lobby.Start()
        end
        return nil
    end
    if stage == 19 then -- data center selection
        Lobby.SelectDataCenter(target.dataCenterId)
        return nil
    end
    if stage ~= 2 then
        return nil -- loading or moving between screens
    end
    if GameGUI.IsWindowVisible("SelectYesno") then
        return GameGUI.AnswerYesNo(true) -- "Log in with this character?"
    end
    if Lobby.GetWorldId() ~= target.worldId then
        if not GameGUI.IsWindowVisible("_CharaSelectWorldServer") then
            Lobby.OpenWorldSelect()
            return nil
        end
        for position = 1, Lobby.GetWorldCount() or 0 do -- the game shuffles this list
            if Lobby.GetWorld(position) == target.worldId then
                Lobby.SelectWorld(position)
                return nil
            end
        end
        Lobby.CloseWorldSelect()
        return false, "world not listed"
    end
    local onWorld = 0
    for position = 1, Lobby.GetCharacterCount() or 0 do
        local _, name, currentWorldId = Lobby.GetCharacter(position)
        if currentWorldId == target.worldId then
            onWorld = onWorld + 1
            if name == target.name then
                Lobby.SelectCharacter(onWorld) -- position within this world's characters
                return nil
            end
        end
    end
    return false, "character not found"
end]],
    },
    {
        id = "AgentControls",
        title = "Check an agent and the map flag",
        summary = "Whether the map agent exists, is active, ready and may open, whether it is monitored, and the map's territory and flag.",
        uses = { "Agent.Exists", "Api.Agent.Base.IsActive", "Api.Agent.Base.IsReady", "Api.Agent.Base.CanActivate",
            "Agent.IsMonitored", "Agent.Map.GetCurrentTerritoryId", "Agent.Map.GetFlag" },
        safe = true,
        needs = "character",
        expect = "^Map agent: exists true",
        example = [[
local flagTerritory, flagMap, flagX, flagZ = Agent.Map.GetFlag()
log(string.format("Map agent: exists %s, active %s, ready %s, can open %s, monitored %s; map territory %s; flag %s",
    tostring(Agent.Exists("Map")), tostring(Agent.Map.IsActive()), tostring(Agent.Map.IsReady()),
    tostring(Agent.Map.CanActivate()), tostring(Agent.IsMonitored("Map")), tostring(Agent.Map.GetCurrentTerritoryId()),
    flagTerritory and string.format("territory %d map %d at %.1f, %.1f", flagTerritory, flagMap, flagX, flagZ) or "none"))]],
    },
    {
        id = "MapClick",
        title = "Read the place clicked on the map",
        summary = "Logs the zone and world position of a right click on the open map window.",
        uses = { "Agent.Map.GetWorldAt" },
        example = [[
local function onMouseUp(button, x, y)
    if button ~= Input.MouseButton.Right then
        return
    end
    local territoryId, mapId, worldX, worldZ = Agent.Map.GetWorldAt(x, y)
    if not territoryId then
        return -- not on the map window
    end
    -- The map has no height: find the floor on the navigation mesh before walking there.
    log(string.format("Map click: territory %d map %d at %.1f, %.1f", territoryId, mapId, worldX, worldZ))
end
Event.On(Event.Input.MouseButtonUp, onMouseUp)]],
    },
    {
        id = "FlagAPlace",
        title = "Put a flag on the map",
        summary = "Functions that flag an object's place, open the map on a place, remove the flag and show another zone's map.",
        uses = { "Agent.Map.SetFlag", "Agent.Map.ShowFlag", "Agent.Map.ClearFlag", "Agent.Map.Open", "World.GetContext" },
        example = [[
-- Quietly: the flag shows on the map and minimap, no window opens.
local function FlagEntity(entity)
    local zone = World.GetContext() -- nil while a zone loads
    local x, _, z = entity:GetPosition()
    if not zone or not x then
        return false, "Unavailable"
    end
    return Agent.Map.SetFlag(zone.TerritoryId, x, z)
end

-- For the player to see: opens the map on the place, in any zone.
local function ShowPlace(territoryId, x, z)
    return Agent.Map.ShowFlag(territoryId, x, z)
end

local function RemoveFlag()
    return Agent.Map.ClearFlag()
end

local function ShowMap(mapId) -- GameData.GetRow("TerritoryType", territoryId).Map is a zone's own map
    return Agent.Map.Open(mapId)
end]],
    },
    {
        id = "ShowWindow",
        title = "Open and close an agent's window",
        summary = "Functions that open the Duty Support window and close it again.",
        uses = { "Api.Agent.Base.CanActivate", "Api.Agent.Base.Show", "Api.Agent.Base.Hide" },
        example = [[
local function OpenDutySupport()
    if not Agent.DawnStory.CanActivate() then
        return false, "the game does not allow it now"
    end
    return Agent.DawnStory.Show() -- IsReady once the window is built
end

local function CloseDutySupport()
    return Agent.DawnStory.Hide()
end]],
    },
    {
        id = "RawAgentEvent",
        title = "Record and send agent events",
        summary = "Functions that log an agent's events to the console while the player clicks, and send one again.",
        uses = { "Agent.SetMonitor", "Agent.Exists", "Agent.SendEvent" },
        example = [[
-- The console then shows each event the window sends, with its ID and values.
local function WatchAgent(name, enabled)
    Agent.SetMonitor(name, enabled)
end

-- values in the GameWindow:FireCallback format: { { 3, 0 } } is one Int 0.
local function SendAgentEvent(name, eventId, values)
    if not Agent.Exists(name) then
        return false, "Unavailable"
    end
    return Agent.SendEvent(name, eventId, values) -- submitted, status, the agent's reply
end]],
    },
    {
        id = "RepairList",
        title = "Read the repair list",
        summary = "The repair window's state and the gear it lists; closed outside the repair window.",
        uses = { "Agent.Repair.GetState", "Agent.Repair.GetItem", "Agent.Repair.IterateItems" },
        safe = true,
        needs = "character",
        expect = "^Repair: ",
        example = [[
local state = Agent.Repair.GetState()
if not state or not state.IsActive then
    log("Repair: window closed")
else
    local items = {}
    for row, item in Agent.Repair.IterateItems() do
        items[#items + 1] = string.format("%d: item %d (container %d slot %d)", row, item.ItemId, item.Container, item.Slot)
    end
    local first = Agent.Repair.GetItem(1)
    log(string.format("Repair: %d items, %d gil in all, self repair %s, first %s; %s", state.Count, state.TotalCost,
        tostring(state.UseSelfRepair), first and tostring(first.ItemId) or "none", table.concat(items, ", ")))
end]],
    },
    {
        id = "DutySupportData",
        title = "Read Duty Support duties and members",
        summary = "The duties the Duty Support window lists, the members of the selected one and the chosen party; nil before the window was opened.",
        uses = { "Agent.Dawn.GetContents", "Agent.Dawn.GetMembers", "Agent.Dawn.GetParty" },
        safe = true,
        needs = "character",
        expect = "^Duty Support: ",
        example = [[
local Story = Agent.DawnStory -- Agent.Dawn is the Trust window, with the same functions
local contents = Story.GetContents()
local members = Story.GetMembers()
local party = Story.GetParty()
local selected = contents and contents.SelectedContent
log(string.format("Duty Support: %s duties listed, selected %s (duty %s, level %s); %s members; party of %s",
    contents and #contents.Entries or "no", selected and selected.Name or "-",
    tostring(selected and selected.ContentFinderConditionId), tostring(selected and selected.Level),
    members and #members.Members or "no", party and party.MemberCount or "-"))]],
    },
    {
        id = "AgentData",
        title = "Read what other agents hold",
        summary = "The journal selection, an open item request, the last catch, a crafting preview, the aethernet, world visit, ventures and minigame words; nil where an agent has none.",
        uses = { "Agent.QuestJournal.GetSelectedEntry", "Agent.QuestJournal.GetMaximumLeveDifficulty",
            "Agent.NpcTrade.GetRequestCount", "Agent.NpcTrade.GetRequestItem", "Agent.NpcTrade.GetRequestItemMateria",
            "Agent.Catch.GetCatch", "Agent.CraftActionSimulator.GetAction", "Agent.TelepotTown.GetAethernet",
            "Agent.WorldTravel.GetState", "Agent.RetainerTaskSupply.GetVentures", "Agent.KTGHud.GetWords" },
        safe = true,
        needs = "character",
        expect = "^Agent data: journal ",
        example = [[
local BASIC_SYNTHESIS = 100001 -- Carpenter's Basic Synthesis (CraftAction row)
local selectedType, selectedId = Agent.QuestJournal.GetSelectedEntry()
local request = "none"
local requests = Agent.NpcTrade.GetRequestCount()
if requests and requests > 0 then
    local itemId, quantity = Agent.NpcTrade.GetRequestItem(1)
    local materiaId = Agent.NpcTrade.GetRequestItemMateria(1, 1)
    request = string.format("%d rows, first %s x %s (materia %s)", requests, tostring(itemId), tostring(quantity),
        tostring(materiaId))
end
local catch = Agent.Catch.GetCatch()
local preview = Agent.CraftActionSimulator.GetAction(BASIC_SYNTHESIS)
local aethernet = Agent.TelepotTown.GetAethernet()
local worldVisit = Agent.WorldTravel.GetState()
local ventures = Agent.RetainerTaskSupply.GetVentures()
local words = Agent.KTGHud.GetWords()
log(string.format("Agent data: journal %s/%s (leve difficulty %s); request %s; catch %s; Basic Synthesis %s; aethernet %s; "
    .. "world visit %s; ventures %s; minigame words %s", tostring(selectedType), tostring(selectedId),
    tostring(Agent.QuestJournal.GetMaximumLeveDifficulty()), request, catch and tostring(catch.ItemId) or "none",
    preview and (preview.ProgressIncrease .. " progress") or "no preview", aethernet and (#aethernet.Nodes .. " nodes") or "closed",
    worldVisit and (#worldVisit.Worlds .. " worlds") or "closed", ventures and (#ventures.Ventures .. " listed") or "closed",
    words and #words or "none"))]],
    },
    {
        id = "StageRequest",
        title = "Put items on a request",
        summary = "A function that puts a bag stack on each request row by hand, for rows StageRequestedItems would fill differently.",
        uses = { "Agent.NpcTrade.GetRequestCount", "Agent.NpcTrade.GetRequestItem", "Inventory.CreateQuery",
            "Inventory.Iterate", "Agent.NpcTrade.StageItem" },
        example = [[
-- Agent.NpcTrade.StageRequestedItems() does this for every row; this is one row by hand.
local function StageRow(row)
    local itemId, quantity, wantsHq = Agent.NpcTrade.GetRequestItem(row)
    if not itemId then
        return false, "no such row"
    end
    local query = Inventory.CreateQuery()
    query:SetContainers(InventoryGroup.PlayerBags)
    query:Add(InventoryValue.ItemId, ValueCompare.Equal, wantsHq and itemId + 1000000 or itemId)
    query:Add(InventoryValue.Quantity, ValueCompare.GreaterOrEqual, quantity)
    for _, slot in Inventory.Iterate(query) do
        return Agent.NpcTrade.StageItem(slot, row) -- the game checks it
    end
    return false, "not in the bags"
end

local function StageAll()
    for row = 1, Agent.NpcTrade.GetRequestCount() or 0 do
        StageRow(row)
    end
end]],
    },
    {
        id = "AethernetHop",
        title = "Hop through the aethernet window",
        summary = "A function that teleports to an aethernet shard by Aetheryte row while the aethernet window is open.",
        uses = { "Agent.TelepotTown.GetAethernet", "Agent.TelepotTown.Teleport" },
        example = [[
local function HopToShard(aetheryteId)
    local aethernet = Agent.TelepotTown.GetAethernet()
    if not aethernet then
        return false, "window not ready"
    end
    for position, node in ipairs(aethernet.Nodes) do
        if node.AetheryteId == aetheryteId then
            if node.IsLocked or position == aethernet.CurrentIndex then
                return false, "locked or here"
            end
            return Agent.TelepotTown.Teleport(position)
        end
    end
    return false, "not on this aethernet"
end]],
    },
    {
        id = "KeyboundBrawler",
        title = "Play Keybound Brawler",
        summary = "A step function that types the word of the enemy closest to finishing its cast.",
        uses = { "Agent.KTGHud.GetWords", "Agent.KTGInput.Submit" },
        example = [[
local function BrawlerStep()
    local words = Agent.KTGHud.GetWords()
    local best = nil
    for _, word in ipairs(words or {}) do
        if not word.IsDefeated and (not best or word.CastProgress > best.CastProgress) then
            best = word
        end
    end
    if not best then
        return false
    end
    local submitted, status, matched = Agent.KTGInput.Submit(best.Text)
    return submitted and matched, status
end]],
    },
})
end
