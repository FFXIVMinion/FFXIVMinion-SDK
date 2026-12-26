# Agent

Agent reads the game's UI agents, which hold a window's data even while it is closed: the lobby
(login, worlds, characters), the map flag, repair, Duty Support and Trust, the quest journal, item
requests, the last catch, crafting previews, the aethernet, world visit, ventures and the Keybound
Brawler minigame. Every named agent can also show or hide its window; `Agent.SendEvent` sends raw
events recorded with `Agent.SetMonitor`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check an agent and the map flag

Whether the map agent exists, is active, ready and may open, whether it is monitored, and the map's territory and flag.

Read-only; needs a character in game. Uses `Agent.Exists`, `Api.Agent.Base.IsActive`, `Api.Agent.Base.IsReady`, `Api.Agent.Base.CanActivate`, `Agent.IsMonitored`, `Api.Agent.Map.GetCurrentTerritoryId`, `Api.Agent.Map.GetFlag`.

```lua
local flagTerritory, flagMap, flagX, flagZ = Agent.Map.GetFlag()
log(string.format("Map agent: exists %s, active %s, ready %s, can open %s, monitored %s; map territory %s; flag %s",
    tostring(Agent.Exists("Map")), tostring(Agent.Map.IsActive()), tostring(Agent.Map.IsReady()),
    tostring(Agent.Map.CanActivate()), tostring(Agent.IsMonitored("Map")), tostring(Agent.Map.GetCurrentTerritoryId()),
    flagTerritory and string.format("territory %d map %d at %.1f, %.1f", flagTerritory, flagMap, flagX, flagZ) or "none"))
```

### Hop through the aethernet window

A function that teleports to an aethernet shard by Aetheryte row while the aethernet window is open.

Changes game state. Uses `Api.Agent.TelepotTown.GetAethernet`, `Api.Agent.TelepotTown.Teleport`.

```lua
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
end
```

### Log in from the title screen

A step function from the title menu through data center, world and character selection to the login question.

Changes game state. Uses `Api.Agent.Lobby.GetLobbyUIStage`, `Api.Agent.Lobby.GetQueueTimeSinceLastUpdate`, `Api.Agent.Lobby.Start`, `Api.Agent.Lobby.OpenDataCenterSelect`, `Api.Agent.Lobby.SelectDataCenter`, `Api.Agent.Lobby.GetWorldId`, `Api.Agent.Lobby.OpenWorldSelect`, `Api.Agent.Lobby.GetWorldCount`, `Api.Agent.Lobby.GetWorld`, `Api.Agent.Lobby.SelectWorld`, `Api.Agent.Lobby.CloseWorldSelect`, `Api.Agent.Lobby.GetCharacterCount`, `Api.Agent.Lobby.GetCharacter`, `Api.Agent.Lobby.SelectCharacter`, `GameGUI.AnswerYesNo`.

```lua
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
end
```

### Open and close an agent's window

Functions that open the Duty Support window and close it again.

Changes game state. Uses `Api.Agent.Base.CanActivate`, `Api.Agent.Base.Show`, `Api.Agent.Base.Hide`.

```lua
local function OpenDutySupport()
    if not Agent.DawnStory.CanActivate() then
        return false, "the game does not allow it now"
    end
    return Agent.DawnStory.Show() -- IsReady once the window is built
end

local function CloseDutySupport()
    return Agent.DawnStory.Hide()
end
```

### Play Keybound Brawler

A step function that types the word of the enemy closest to finishing its cast.

Changes game state. Uses `Api.Agent.KTGHud.GetWords`, `Api.Agent.KTGInput.Submit`.

```lua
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
end
```

### Put a flag on the map

Functions that flag an object's place, open the map on a place, remove the flag and show another zone's map.

Changes game state. Uses `Api.Agent.Map.SetFlag`, `Api.Agent.Map.ShowFlag`, `Api.Agent.Map.ClearFlag`, `Api.Agent.Map.Open`, `World.GetContext`.

```lua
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
end
```

### Put items on a request

A function that puts a bag stack on each request row by hand, for rows StageRequestedItems would fill differently.

Changes game state. Uses `Api.Agent.NpcTrade.GetRequestCount`, `Api.Agent.NpcTrade.GetRequestItem`, `Inventory.CreateQuery`, `Inventory.Iterate`, `Api.Agent.NpcTrade.StageItem`.

```lua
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
end
```

### Read Duty Support duties and members

The duties the Duty Support window lists, the members of the selected one and the chosen party; nil before the window was opened.

Read-only; needs a character in game. Uses `Api.Agent.Dawn.GetContents`, `Api.Agent.Dawn.GetMembers`, `Api.Agent.Dawn.GetParty`.

```lua
local Story = Agent.DawnStory -- Agent.Dawn is the Trust window, with the same functions
local contents = Story.GetContents()
local members = Story.GetMembers()
local party = Story.GetParty()
local selected = contents and contents.SelectedContent
log(string.format("Duty Support: %s duties listed, selected %s (duty %s, level %s); %s members; party of %s",
    contents and #contents.Entries or "no", selected and selected.Name or "-",
    tostring(selected and selected.ContentFinderConditionId), tostring(selected and selected.Level),
    members and #members.Members or "no", party and party.MemberCount or "-"))
```

### Read the lobby state

The lobby screen and login step with the session's worlds, and in character selection the selection and the characters (without names).

Read-only; needs a character in game. Uses `Api.Agent.Lobby.GetLobbyUIStage`, `Api.Agent.Lobby.GetLobbyUpdateStage`, `Api.Agent.Lobby.IsLoggedIn`, `Api.Agent.Lobby.IsLoggedIntoZone`, `Api.Agent.Lobby.IsTemporaryLocked`, `Api.Agent.Lobby.GetClientRegion`, `Api.Agent.Lobby.GetCurrentWorldId`, `Api.Agent.Lobby.GetHomeWorldId`, `Api.Agent.Lobby.GetQueueTimeSinceLastUpdate`, `Api.Agent.Lobby.GetDataCenter`, `Api.Agent.Lobby.GetWorldId`, `Api.Agent.Lobby.GetWorldIndex`, `Api.Agent.Lobby.GetServiceAccountIndex`, `Api.Agent.Lobby.GetSelectedCharacterIndex`, `Api.Agent.Lobby.GetCharacterCount`, `Api.Agent.Lobby.GetCharacter`, `Api.Agent.Lobby.GetWorldCount`, `Api.Agent.Lobby.GetWorld`.

```lua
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
end
```

### Read the place clicked on the map

Logs the zone and world position of a right click on the open map window.

Changes game state. Uses `Api.Agent.Map.GetWorldAt`.

```lua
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
Event.On(Event.Input.MouseButtonUp, onMouseUp)
```

### Read the repair list

The repair window's state and the gear it lists; closed outside the repair window.

Read-only; needs a character in game. Uses `Api.Agent.Repair.GetState`, `Api.Agent.Repair.GetItem`, `Agent.Repair.IterateItems`.

```lua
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
end
```

### Read what other agents hold

The journal selection, an open item request, the last catch, a crafting preview, the aethernet, world visit, ventures and minigame words; nil where an agent has none.

Read-only; needs a character in game. Uses `Api.Agent.QuestJournal.GetSelectedEntry`, `Api.Agent.QuestJournal.GetMaximumLeveDifficulty`, `Api.Agent.NpcTrade.GetRequestCount`, `Api.Agent.NpcTrade.GetRequestItem`, `Api.Agent.NpcTrade.GetRequestItemMateria`, `Api.Agent.Catch.GetCatch`, `Api.Agent.CraftActionSimulator.GetAction`, `Api.Agent.TelepotTown.GetAethernet`, `Api.Agent.WorldTravel.GetState`, `Api.Agent.RetainerTaskSupply.GetVentures`, `Api.Agent.KTGHud.GetWords`.

```lua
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
    words and #words or "none"))
```

### Record and send agent events

Functions that log an agent's events to the console while the player clicks, and send one again.

Changes game state. Uses `Agent.SetMonitor`, `Agent.Exists`, `Agent.SendEvent`.

```lua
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
end
```

## Shown in recipes

- `Api.Agent.Base.IsActive()`: Agent is active. See recipe "Check an agent and the map flag".
- `Api.Agent.Base.IsReady()`: Its UI addon is ready. See recipe "Check an agent and the map flag".
- `Api.Agent.Base.CanActivate()`: Game allows activation. See recipe "Check an agent and the map flag".
- `Api.Agent.Base.Show()`: Ask the agent to show its UI; submitted, status. See recipe "Open and close an agent's window".
- `Api.Agent.Base.Hide()`: Ask the agent to hide its UI; submitted, status. See recipe "Open and close an agent's window".
- `Api.Agent.Lobby.GetClientRegion()`: See recipe "Read the lobby state".
- `Api.Agent.Lobby.IsLoggedIn()`: 1 while logged in, else 0. See recipe "Read the lobby state".
- `Api.Agent.Lobby.IsLoggedIntoZone()`: 1 while in a zone, else 0. See recipe "Read the lobby state".
- `Api.Agent.Lobby.IsTemporaryLocked()`: 1 while the lobby is temporarily locked, else 0. See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetLobbyUIStage()`: Lobby screen: 14 intro video, 7 loading, 9 title menu, 19 data center selection, 12 moving to character selection, 2 character selection, 1 in game. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetLobbyUpdateStage()`: Lobby step in progress: 1 idle (in character selection a login can start), 14 and 15 a confirmed login is being sent, 31 waiting in the login queue, 16 entering the game. See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetDataCenter()`: Data center of this session, a WorldDCGroupType row ID; 0 after the game starts until a data center was connected (also in game when the login did not pass the data center selection). See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetWorldId()`: World selected in character selection; 0 in game. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetWorldIndex()`: Character selection's world position; 65535 in game. See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetServiceAccountIndex()`: Character selection's service account; 255 in game. See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetSelectedCharacterIndex()`: Character chosen in character selection, counted from 0 within the characters of the selected world (GetWorldIndex), not within GetCharacter positions. See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetQueueTimeSinceLastUpdate()`: Not 0 while the login is queued; do not log in again then. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetCurrentWorldId()`: See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetHomeWorldId()`: See recipe "Read the lobby state".
- `Api.Agent.Lobby.GetCharacterCount()`: Character entry count. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetCharacter(position)`: Position from 1; nativeIndex, name, currentWorldId, homeWorldId, isLocked, or nothing when absent. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetWorldCount()`: Number of worlds in the world list of character selection. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.GetWorld(position)`: World row ID at a position from 1 in the world list as the game shows it; nil outside the list. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.Start(index)`: Press Start in the title menu to go to character selection. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.OpenDataCenterSelect(index)`: Press Data Center in the title menu. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.SelectDataCenter(dataCenterId, index)`: Choose a data center (WorldDCGroupType row ID) in the data center selection; the game then continues to character selection. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.SelectCharacter(position, index)`: Choose the character at a position from 1 in the character list of the selected world (characters whose GetCharacter currentWorldId is GetWorldId). See recipe "Log in from the title screen".
- `Api.Agent.Lobby.OpenWorldSelect(index)`: Open the world list in character selection. See recipe "Log in from the title screen".
- `Api.Agent.Lobby.SelectWorld(position, index)`: Choose a world by its position from 1 in the world list as the game shows it (not a World row ID). See recipe "Log in from the title screen".
- `Api.Agent.Lobby.CloseWorldSelect(index)`: Close the world list. See recipe "Log in from the title screen".
- `Api.Agent.Map.GetCurrentTerritoryId()`: Current map territory ID. See recipe "Check an agent and the map flag".
- `Api.Agent.Map.GetFlag()`: The player's map flag: territory ID, map ID, world X and world Z (the game converted the map click), or nil without a flag. See recipe "Check an agent and the map flag".
- `Api.Agent.Map.GetWorldAt(screenX, screenY)`: The place under a pixel of the open map window, as Event.Input gives them (client area): territory ID, map ID, world X and world Z of the map it shows; pan, zoom and UI scale included, no height. See recipe "Read the place clicked on the map".
- `Api.Agent.Map.SetFlag(territoryId, x, z, mapId)`: Sets the player's map flag at a world position, replacing the old one; no window opens. mapId (Map row ID) defaults to the territory's own map; a territory with several maps, such as the floors of a city, needs it for the others. See recipe "Put a flag on the map".
- `Api.Agent.Map.ShowFlag(territoryId, x, z, mapId)`: Like SetFlag, and opens the map window on the flag, as a click on a map link in chat does. See recipe "Put a flag on the map".
- `Api.Agent.Map.ClearFlag()`: Removes the player's map flag. See recipe "Put a flag on the map".
- `Api.Agent.Map.Open(mapId)`: Opens the map window on a map (Map row ID), or switches the open window to it. See recipe "Put a flag on the map".
- `Api.Agent.Repair.GetState()`: Current repair state, or nil. See recipe "Read the repair list".
- `Api.Agent.Repair.GetItem(row)`: Item at displayed row 1 to 140; nil if unavailable. See recipe "Read the repair list".
- `Api.Agent.Dawn.GetContents()`: See recipe "Read Duty Support duties and members".
- `Api.Agent.Dawn.GetMembers(contentIndex)`: Content index 0 to 79; nil reads the displayed members. See recipe "Read Duty Support duties and members".
- `Api.Agent.Dawn.GetParty()`: See recipe "Read Duty Support duties and members".
- `Api.Agent.QuestJournal.GetSelectedEntry()`: selectedType, selectedId; type 2 is a leve. See recipe "Read what other agents hold".
- `Api.Agent.QuestJournal.GetMaximumLeveDifficulty()`: For the selected leve. See recipe "Read what other agents hold".
- `Api.Agent.NpcTrade.GetRequestCount()`: nil while no request is open. See recipe "Put items on a request".
- `Api.Agent.NpcTrade.GetRequestItem(row)`: Row 1-5: itemId, quantity, isHQ, isCollectable, minimumCollectability, rejectHQ, extraMateriaCount. See recipe "Put items on a request".
- `Api.Agent.NpcTrade.GetRequestItemMateria(row, materia)`: Row 1-5, materia 1-5: materiaId, grade. See recipe "Read what other agents hold".
- `Api.Agent.NpcTrade.StageItem(slot, row)`: Put the item on request row 1-5, as dropping it there does; the game checks eligibility. submitted, status (Submitted, Rejected, Stale, Unavailable, NativeFault). See recipe "Put items on a request".
- `Api.Agent.NpcTrade.StageRequestedItems(options)`: Stage every requested item from the bags, crystals, key items and the armoury chest (HQ counts unless the row rejects it; with preferHq an HQ copy is staged first; a collectable row takes the lowest collectable at or above the row's own minimum collectability, never one whose collectability cannot be read). staged rows, status (Submitted, Missing: nothing fits a row, Unknown: the row's minimum or a candidate's collectability cannot be read, Rejected, Unavailable, NativeFault), the item ID of the row that stopped it for Missing and Unknown. See recipe "Accept, hand in and complete quests" in `GameGUI.md`.
- `Api.Agent.Catch.GetCatch()`: New table, or nil while no catch is recorded. See recipe "Read what other agents hold".
- `Api.Agent.CraftActionSimulator.GetAction(actionId)`: New table, or nil when the action is not previewed. See recipe "Read what other agents hold".
- `Api.Agent.TelepotTown.GetAethernet()`: New table, or nil while the window is not ready. See recipe "Hop through the aethernet window".
- `Api.Agent.TelepotTown.Teleport(index)`: Node position 1-64; the window's aethernet request. See recipe "Hop through the aethernet window".
- `Api.Agent.WorldTravel.GetState()`: New table, or nil while the list is not built. See recipe "Pick a world in the world visit window" in `Travel.md`.
- `Api.Agent.RetainerTaskSupply.GetVentures()`: New table, or nil while the venture window is not ready. See recipe "Read what other agents hold".
- `Api.Agent.KTGHud.GetWords()`: New list in object ID order, or nil while the agent or its list is unavailable. See recipe "Play Keybound Brawler".
- `Api.Agent.KTGInput.Submit(text)`: See recipe "Play Keybound Brawler".
- `Agent.Repair.IterateItems()`: Iterate 1-based displayed repair rows. See recipe "Read the repair list".
- `Agent.Exists(agent)`: True when the agent slot currently has a native instance. See recipe "Check an agent and the map flag".
- `Agent.IsMonitored(agent)`: See recipe "Check an agent and the map flag".
- `Agent.SetMonitor(agent, enabled)`: Enables or disables console logging of this agent's events. See recipe "Record and send agent events".
- `Agent.SendEvent(agent, eventId, values)`: Sends a raw event to an agent, as its window does when a control is clicked. See recipe "Record and send agent events".
