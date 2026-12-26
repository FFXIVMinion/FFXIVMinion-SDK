-- Player conditions are a local-player API, separate from entity statuses.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local conditionNames = {}
for name in ([[
Normal Dead Emoting Mounted Crafting Gathering MeldingMateria AnimLock Carrying RidingPillion
ChocoboRacing PlayingLordOfVerminion ParticipatingInCustomMatch Performing Occupied InCombat Casting
OccupiedInEvent OccupiedInQuestEvent BoundByDuty OccupiedInCutSceneEvent InDuelingArea TradeOpen
ExecutingCraftingAction PreparingToCraft ExecutingGatheringAction Fishing BetweenAreas Stealthed Jumping
UsingChocoboTaxi OccupiedSummoningBell SystemError LoggingOut WaitingForDuty MountOrOrnamentTransition
WatchingCutscene WaitingForDutyFinder CreatingCharacter GimmickJump PvPDisplayActive Mounting CarryingItem
UsingPartyFinder UsingHousingFunctions Transformed OnFreeTrial BeingMoved RegisteringForRaceOrMatch
WaitingForRaceOrMatch WaitingForTripleTriadMatch InFlight WatchingCutscene78 InDeepDungeon Swimming Diving
RegisteringForTripleTriadMatch ParticipatingInCrossWorldPartyOrAlliance DutyRecorderPlayback MountImmobile
RolePlaying InDutyQueue ReadyingVisitOtherWorld WaitingToVisitOtherWorld UsingFashionAccessory Disguised
RecruitingWorldOnly EditingPortrait ClientPath PilotingMech EditingStrategyBoard
]]):gmatch("%S+") do
    conditionNames[#conditionNames + 1] = name
end

PlayerApiExplorer = {}
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description or "" }
end

local group = {
    id = "Player",
    icon = Icons.Users,
    source = "FFXIVMinion.d.lua / Player, Gearsets, ReviveState",
    summary = "Local player, jobs, gearsets, conditions, and companion.",
    tabs = {
        { id = "general", label = "Player" },
        { id = "jobs", label = "Jobs" },
        { id = "stats", label = "Stats" },
        { id = "companion", label = "Companion" },
        { id = "conditions", label = "Conditions" },
        { id = "gearsets", label = "Gearsets" },
        { id = "commands", label = "Commands" },
    },
    members = {},
}

local function add(tab, name, signature, summary, parameters, returns, options)
    local member = {
        tab = tab, id = "Player." .. name, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = name,
    }
    if options then
        member.liveKey = options.live and "player." .. name or nil
        member.sideEffect = options.sideEffect
        member.command = options.command
        -- A live reader without arguments shows its value; Run repeats it.
        member.role = options.live and "values" or nil
    end
    group.members[#group.members + 1] = member
    return member
end

local generalReaders = {
    { "GetRace", "integer?", "Race row ID.", "raceId" },
    { "GetSyncedLevel", "integer?", "Effective level after syncing.", "level" },
    { "GetItemLevel", "integer?", "Current item level.", "itemLevel" },
    { "GetReviveState", "integer?", "ReviveState value.", "state" },
    { "GetReviveStateName", "string?", "Revive state name.", "name" },
    { "GetInteractionState", "string?", "How far your interaction got: Dismounting, Selecting (an NPC's list of quests), Starting (sent, the server has not answered), Running (an event runs), or nil.", "state" },
    { "GetBusyReason", "string?", "What keeps you from acting now (zoning, a cutscene, a talk, dead, LockActions), or nil.", "reason" },
    { "GetStatusLock", "string?", "Status lock on you now: Actions (Stun, Sleep, Down for the Count) or Movement (Bind), or nil.", "lock" },
    { "GetRevivePrompt", "string?", "Revive question shown: ReturnHome (after death) or AcceptRaise; answer with Player.AnswerReturnHome or Player.AnswerRaise.", "kind" },
    { "GetMaxExpansion", "integer?", "Highest unlocked ExVersion ID.", "expansionId" },
    { "GetMaxExpansionName", "string?", "Highest unlocked expansion name.", "name", true },
    { "GetGrandCompany", "integer?", "Current Grand Company ID.", "grandCompanyId" },
    { "GetCurrentGrandCompanyName", "string?", "Current Grand Company name.", "name", true },
}
local jobReaders = {
    { "GetHighestClassJobLevel", "integer?", "Highest attained ClassJob level.", "level" },
    { "GetRestedExp", "integer?", "Rested bonus left, as experience of the current job's level.", "experience" },
}
local autoReaders = { general = generalReaders, jobs = jobReaders }

local function addReaders(tab, specs)
    for _, spec in ipairs(specs) do
        local name, resultType, summary, resultName = spec[1], spec[2], spec[3], spec[4]
        add(tab, name, "Player." .. name .. "(): " .. resultType, summary, nil,
            { row(resultName, resultType) }, { live = true })
    end
end
addReaders("general", generalReaders)
addReaders("jobs", jobReaders)

-- Static names (ClassJob, BaseParam, Race, ExVersion ...) come from GameData.GetCachedRow.
-- Readers with one ID argument: range, default, parameter, result, and whether
-- the ID may be nil for the current job.
local inputSpecs = {
    GetClassJobExp = { 0, 255, 1, "classJobId", "ClassJob row ID; nil is your current job.", "integer?", "experience", true },
    GetClassJobNeededExp = { 0, 255, 1, "classJobId", "ClassJob row ID; nil is your current job.", "integer?", "experience", true },
    GetClassJobLevel = { 0, 255, 1, "classJobId", "ClassJob row ID; nil is your current job.", "integer?", "level", true },
    GetDesynthesisLevel = { 0, 255, 8, "classJobId", "Crafting ClassJob row ID.", "number?", "level" },
    GetAttribute = { 1, 65535, 1, "baseParamRowId", "BaseParam row ID.", "integer?", "value" },
    HasFreeCompanyPermission = { 0, 255, 72, "permissionId", "FCAuthority row ID; 72 is Voyage Deployment/Recall.", "boolean?", "allowed" },
    ExecuteFreeCompanyAction = { 1, 65535, 31, "actionId", "CompanyAction row ID the company has stored." },
}
local jobInputs = { "GetClassJobExp", "GetClassJobNeededExp", "GetClassJobLevel", "GetDesynthesisLevel" }
local statInputs = { "GetAttribute" }
local inputSummaries = {
    GetClassJobExp = "Experience of a job, or of your current job; 0 when the job has no slot.",
    GetClassJobNeededExp = "Experience a job needs for its next level, or your current job's.",
    GetClassJobLevel = "Level of a job, or of your current job; 0 when the job has no slot. synced: the synced level.",
    GetDesynthesisLevel = "Desynthesis level for a crafting ClassJob; nil for other jobs.",
    GetAttribute = "Current BaseParam value.",
    HasFreeCompanyPermission = "Whether your rank in the Free Company has a permission.",
}
-- Extra optional parameters shown in a reader's signature.
local extraParameters = { GetClassJobLevel = ", synced?: boolean" }
local extraParameterRows = { GetClassJobLevel = row("synced", "boolean?", "True reads the synced level.") }
local function addInputs(tab, names)
    for _, name in ipairs(names) do
        local spec = inputSpecs[name]
        local optional = spec[8] and "?" or ""
        local parameters = { row(spec[4], "integer" .. optional, spec[5]) }
        parameters[#parameters + 1] = extraParameterRows[name]
        add(tab, name, "Player." .. name .. "(" .. spec[4] .. optional .. ": integer" .. (extraParameters[name] or "") .. "): " .. spec[6],
            inputSummaries[name], parameters, { row(spec[7], spec[6]) })
    end
end
addInputs("jobs", jobInputs)
addInputs("stats", statInputs)

add("stats", "GetGrandCompanyRank",
    "Player.GetGrandCompanyRank(grandCompanyId: integer): integer?",
    "Rank with one Grand Company.",
    { row("grandCompanyId", "integer", "1 Maelstrom, 2 Twin Adder, 3 Immortal Flames.") },
    { row("rank", "integer?") })

local companionFields = {
    { "EntityId", "integer", "Companion entity ID." },
    { "CurrentXP", "integer", "Current companion XP." },
    { "TimeLeft", "number", "Summon time left in seconds." },
    { "Rank", "integer", "Companion rank." },
    { "SkillPoints", "integer", "Unspent skill points." },
    { "DefenderLevel", "integer", "Defender skill level." },
    { "AttackerLevel", "integer", "Attacker skill level." },
    { "HealerLevel", "integer", "Healer skill level." },
    { "ActiveCommand", "integer", "Native companion command ID." },
    { "Mounted", "boolean", "Player is mounted on the companion." },
}
local companion = add("companion", "GetCompanion",
    "Player.GetCompanion(): Api.Player.Companion?",
    "Copied companion snapshot.", nil,
    { row("companion", "Api.Player.Companion?") }, { live = true })

local freeCompanyFields = {
    { "Id", "string", "Free Company ID as decimal digits." },
    { "Name", "string", "Free Company name; empty for a long one until RequestFreeCompany was answered." },
    { "Tag", "string", "Company tag; nil until RequestFreeCompany was answered." },
    { "Credits", "integer", "Company credits; nil until RequestFreeCompany was answered." },
    { "Reputation", "integer", "Standing with its Grand Company, 0 to 8; nil until RequestFreeCompany was answered." },
    { "OwnRankId", "integer", "Your rank in the company; 0 is the master." },
    { "OwnRankName", "string", "Name of your rank." },
    { "MasterName", "string", "Character name of the company master." },
    { "GrandCompany", "integer", "Allied Grand Company ID." },
    { "Rank", "integer", "Free Company rank." },
    { "OnlineMembers", "integer", "Members online; RequestFreeCompany refreshes it." },
    { "TotalMembers", "integer", "Members; RequestFreeCompany refreshes it." },
    { "HasEstate", "boolean", "The company owns an estate." },
    { "Estate", "table", "TerritoryId, Ward and Plot of the estate; nil without one." },
}
local freeCompany = add("general", "GetFreeCompany",
    "Player.GetFreeCompany(): Api.FreeCompany?",
    "Your Free Company as a new table, or nil without one.", nil,
    { row("company", "Api.FreeCompany?") }, { live = true })
addInputs("general", { "HasFreeCompanyPermission" })
add("general", "GetFreeCompanyActions",
    "Player.GetFreeCompanyActions(): Api.FreeCompanyActions?",
    "Your Free Company's running actions with their time left, and its stored ones.", nil,
    { row("actions", "Api.FreeCompanyActions?", "Active: { Id, TimeLeft seconds }[]; Stored: CompanyAction row IDs. Nil without a company and until RequestFreeCompanyActions was answered.") })

-- The snapshot readers' fields, shown below their function.
local function addFields(member, idPrefix, livePrefix, fields)
    member.children = {}
    for _, spec in ipairs(fields) do
        member.children[#member.children + 1] = {
            id = idPrefix .. spec[1], name = spec[1],
            kind = spec[2] .. " property",
            signature = member.id .. "()." .. spec[1] .. ": " .. spec[2] .. "?",
            summary = spec[3],
            returns = { row("value", spec[2] .. "?", spec[3]) },
            liveKey = livePrefix .. spec[1],
        }
    end
end
addFields(companion, "Player.Companion.", "player.companion.", companionFields)
addFields(freeCompany, "Player.FreeCompany.", "player.freeCompany.", freeCompanyFields)

group.members[#group.members + 1] = {
    tab = "general", id = "Player.GetPvPProfile", name = "GetPvPProfile", kind = "function",
    signature = "Player.GetPvPProfile(): Api.PvPProfile?",
    summary = "PvP rank, series level and match counts as a new table. API-Lib.",
    returns = { row("profile", "Api.PvPProfile?", "Nil until the server sent it.") },
    action = "pvpProfile",
}
group.members[#group.members + 1] = {
    tab = "companion", id = "Player.GetCompanionDetails", name = "GetCompanionDetails", kind = "function",
    signature = "Player.GetCompanionDetails(): Api.Player.CompanionDetails?",
    summary = "Name, rank, skills, barding and plumage of the companion, summoned or not.",
    returns = { row("details", "Api.Player.CompanionDetails?", "New table; nil without a companion.") },
    action = "companionDetails",
}
group.members[#group.members + 1] = {
    tab = "general", id = "Player.GetResetTimes", name = "GetResetTimes", kind = "function",
    signature = "Player.GetResetTimes(): Api.ResetTimes?",
    summary = "When the next treasure map may be gathered and the challenge log resets.",
    returns = { row("times", "Api.ResetTimes?", "MapAllowance and ChallengeLog in Unix seconds; nil until RequestResetTimes was answered.") },
    action = "resetTimes",
}
group.members[#group.members + 1] = {
    tab = "general", id = "Player.GetDomanEnclave", name = "GetDomanEnclave", kind = "function",
    signature = "Player.GetDomanEnclave(): Api.DomanEnclave?",
    summary = "The weekly donations of the Doman Enclave.",
    returns = { row("enclave", "Api.DomanEnclave?", "Donated, Allowance, PricePercent, IsAcceptingDonations; nil until the server sent it, in the enclave.") },
    action = "domanEnclave",
}
group.members[#group.members + 1] = {
    tab = "general", id = "Player.GetSquadron", name = "GetSquadron", kind = "function",
    signature = "Player.GetSquadron(): Api.Squadron?",
    summary = "The Adventurer Squadron: rank, training bonuses and members.",
    returns = { row("squadron", "Api.Squadron?", "ProgressId, Physical, Mental, Tactical, Members; nil until the server sent it, in the barracks.") },
    action = "squadron",
}
group.members[#group.members + 1] = {
    tab = "conditions", id = "Player.HasCondition", name = "HasCondition", kind = "function",
    signature = "Player.HasCondition(name: Api.PlayerConditionName): boolean?",
    summary = "One named local-player condition flag.",
    parameters = { row("name", "Api.PlayerConditionName", "Condition name.") },
    returns = { row("active", "boolean?", "Nil when the condition flags are unavailable.") },
    failure = "Raises for an unknown condition name.",
    action = "hasCondition",
}

add("commands", "RequestFreeCompany",
    "Player.RequestFreeCompany(): boolean, string",
    "Ask the server for your Free Company's tag, credits and reputation.", nil,
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Pending within one second of the last request, Unavailable without a company or NativeFault.") },
    { sideEffect = "Sends one request.", command = true })
add("commands", "RequestResetTimes",
    "Player.RequestResetTimes(): boolean, string",
    "Ask the server for your map allowance and challenge log times.", nil,
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Pending within one second of the last request, Unavailable or NativeFault.") },
    { sideEffect = "Sends one request.", command = true })
add("commands", "RequestFreeCompanyActions",
    "Player.RequestFreeCompanyActions(): boolean, string",
    "Ask the server for your Free Company's running and stored actions.", nil,
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Pending within one second of the last request, Unavailable without a company or NativeFault.") },
    { sideEffect = "Sends one request.", command = true })
add("commands", "ExecuteFreeCompanyAction",
    "Player.ExecuteFreeCompanyAction(actionId: integer): boolean, string",
    "Start a stored action of your Free Company. Not checked in the game yet.",
    { row("actionId", "integer", "CompanyAction row ID from GetFreeCompanyActions().Stored.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Pending within one second of the last request, Unavailable when the last list does not hold it, or NativeFault.") },
    { sideEffect = "Uses up a stored action of the company.", command = true })
add("commands", "LearnCompanionSkill",
    "Player.LearnCompanionSkill(skill: integer): boolean, string",
    "Learn the next level of a companion skill.",
    { row("skill", "integer", "CompanionSkill.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Rejected (at level 10 or too few skill points), Unavailable or NativeFault.") },
    { sideEffect = "Spends skill points.", command = true })
add("commands", "SetCompanionBarding",
    "Player.SetCompanionBarding(slot: integer, bardingId: integer): boolean, string",
    "Put an unlocked barding on the companion; 0 takes the slot's barding off.",
    { row("slot", "integer", "CompanionBardingSlot."), row("bardingId", "integer", "BuddyEquip row ID, or 0.") },
    { row("submitted", "boolean", "Request sent."),
      row("status", "string", "Submitted, Rejected (not unlocked or not for this slot), Unavailable or NativeFault.") },
    { sideEffect = "Changes the companion's barding.", command = true })
add("commands", "EquipRecommendedGear",
    "Player.EquipRecommendedGear(): boolean, string",
    "Start the recommended gear calculation.", nil,
    { row("submitted", "boolean", "Calculation started."),
      row("status", "string", "Submitted, Pending while a calculation runs, Unavailable or NativeFault.") },
    { sideEffect = "Equips gear after the native calculation completes.", command = true })

local gearsets = {
    tab = "gearsets", id = "Gearsets", name = "Gearsets", kind = "read-only table",
    signature = "Gearsets: Api.Gearsets", summary = "Saved gearsets for the local player.",
    children = {},
}
group.members[#group.members + 1] = gearsets
local function addGearset(name, signature, summary, parameters, returns, action, liveKey, effect)
    gearsets.children[#gearsets.children + 1] = {
        id = "Gearsets." .. name, name = name, kind = "function",
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey, sideEffect = effect,
        command = effect ~= nil or nil,
        role = (liveKey and not parameters) and "values" or nil,
    }
end
local gearsetNumberInput = { row("gearset", "integer", "In-game gearset number, 1 to Gearsets.Capacity.") }
local gearsetCommandResult = {
    row("submitted", "boolean", "The game accepted the command."),
    row("status", "string", "Submitted, Rejected, Unavailable (also an empty slot) or NativeFault."),
    row("result", "integer?", "Equip: 0 or -1. Update: the gearset number, -1 or -2. Nil for an empty slot."),
}
gearsets.children[#gearsets.children + 1] = {
    id = "Gearsets.Capacity", name = "Capacity", kind = "integer constant",
    signature = "Gearsets.Capacity: integer", summary = "Number of gearset slots.",
    liveKey = "gearsets.Capacity",
}
gearsets.children[#gearsets.children + 1] = {
    id = "Gearsets.ItemCount", name = "ItemCount", kind = "integer constant",
    signature = "Gearsets.ItemCount: integer", summary = "Item positions per gearset.",
    liveKey = "gearsets.ItemCount",
}
addGearset("Get", "Gearsets.Get(gearset: integer): Api.Gearset?",
    "Reused handle of a saved gearset.", gearsetNumberInput,
    { row("gearset", "Api.Gearset?", "Nil while the slot is empty or unavailable.") },
    "gearsetGet", "gearsets.Get")
addGearset("GetCurrent", "Gearsets.GetCurrent(): Api.Gearset?",
    "Handle of the equipped gearset.", nil,
    { row("gearset", "Api.Gearset?", "Nil while no saved gearset is equipped.") },
    "gearsetCurrent", "gearsets.GetCurrent")
addGearset("Equip", "Gearsets.Equip(gearset: integer): boolean, string, integer?",
    "Equip the selected gearset with its linked glamour plate.", gearsetNumberInput, gearsetCommandResult,
    "gearsetEquip", nil, "Changes equipped items.")
addGearset("Update", "Gearsets.Update(gearset: integer): boolean, string, integer?",
    "Save equipped items to the selected gearset.", gearsetNumberInput, gearsetCommandResult,
    "gearsetUpdate", nil, "Overwrites saved gearset items.")
local gearsetChangeResult = {
    row("submitted", "boolean", "The game made the change."),
    row("status", "string", "Submitted, Rejected while the game is busy, Unavailable for an empty slot, or NativeFault."),
}
addGearset("Create", "Gearsets.Create(): boolean, string, integer?",
    "Save the worn gear as a new gearset.", nil,
    { gearsetChangeResult[1], row("status", "string", "Submitted, Unavailable without a free slot, or NativeFault."), row("gearset", "integer?", "Its number.") },
    "gearsetCreate", nil, "Adds a gearset.")
addGearset("Delete", "Gearsets.Delete(gearset: integer): boolean, string",
    "Delete a gearset and its hotbar slots. The gear stays.", gearsetNumberInput, gearsetChangeResult, "gearsetDelete", nil, "Deletes the gearset.")
addGearset("Rename", "Gearsets.Rename(gearset: integer, name: string): boolean, string",
    "Rename a gearset.", { gearsetNumberInput[1], row("name", "string", "1 to 15 characters.") }, gearsetChangeResult, "gearsetRename", nil, "Renames the gearset.")
addGearset("Move", "Gearsets.Move(gearset: integer, to: integer): boolean, string",
    "Change a gearset's number; a gearset with that number takes the old one.",
    { gearsetNumberInput[1], row("to", "integer", "New number, 1 to Gearsets.Capacity.") }, gearsetChangeResult, "gearsetMove", nil, "Renumbers gearsets.")
addGearset("SetGlamourPlate", "Gearsets.SetGlamourPlate(gearset: integer, plate: integer): boolean, string",
    "Link a glamour plate, which Equip then applies.",
    { gearsetNumberInput[1], row("plate", "integer", "1 to 20, or 0 for none.") }, gearsetChangeResult, "gearsetSetGlamourPlate", nil, "Changes the gearset's plate.")

local gearset = {
    tab = "gearsets", id = "Gearset", name = "Gearset", kind = "handle",
    signature = "Gearsets.Get(gearset): Api.Gearset?",
    summary = "Selected gearset; properties are nil once the slot is empty.", children = {},
}
group.members[#group.members + 1] = gearset
for _, field in ipairs({
    { "Index", "integer", "In-game gearset number." },
    { "Name", "string?", "Gearset name." },
    { "ClassJobId", "integer?", "ClassJob row ID." },
    { "ItemLevel", "integer?", "Saved item level." },
    { "GlamourPlate", "integer?", "Linked glamour plate, 0 for none." },
}) do
    gearset.children[#gearset.children + 1] = {
        id = "Gearset." .. field[1], name = field[1],
        kind = field[2] .. " property",
        signature = "gearset." .. field[1] .. ": " .. field[2],
        summary = field[3], returns = { row("value", field[2], field[3]) },
        liveKey = "gearset." .. field[1],
    }
end
gearset.children[#gearset.children + 1] = {
    id = "Gearset.GetItem", name = "GetItem", kind = "function",
    signature = "gearset:GetItem(position: integer): integer?, boolean?, boolean?, integer?",
    summary = "Saved item at position 1 (main hand) to Gearsets.ItemCount (soul crystal).",
    parameters = { row("position", "integer", "Item position, 1 to Gearsets.ItemCount.") },
    returns = {
        row("baseId", "integer?", "Base Item ID; 0 for an empty position."),
        row("hq", "boolean?", "High-quality item."),
        row("collectable", "boolean?", "Collectable item."),
        row("encodedId", "integer?", "Saved item ID."),
    },
    action = "gearsetItem", liveKey = "gearset.GetItem",
}

ApiExplorerRegistry.Register(group)

local companyLabels = { "Maelstrom", "Twin Adder", "Immortal Flames" }
-- App loads after the groups, so its helpers are looked up at call time.
local function display(value)
    return App.Display(value)
end

local function companionText(snapshot)
    if not snapshot then
        return "nil"
    end
    return "Entity " .. display(snapshot.EntityId) .. ", rank " .. display(snapshot.Rank) ..
        ", " .. display(snapshot.TimeLeft) .. "s left"
end

-- The state key of a reader's ID input.
local function inputKey(action)
    return "input" .. action
end

function PlayerApiExplorer.Create(app, state)
    for action, spec in pairs(inputSpecs) do
        state[inputKey(action)] = spec[3]
    end
    state.synced = false
    state.conditionIndex = 0
    state.companyIndex = 1
    state.nextRefreshAt = 0
    state.lastResult = ""
    state.dataAvailable = GameData.IsInitialized()
    state.gearsetNumber = 1
    state.gearsetSlot = 1
    state.gearsetTarget = 1
    state.gearsetPlate = 0
    state.companionSlot = 0
    state.companionBardingId = 0
    state.gearsetName = "Gearset"
    state.gearsetList = nil
    state.gearsetLabels = {}
    state.gearsetNote = ""
    state.nextGearsetListAt = 0
    state.gearsetNumberChanged = false
end

function PlayerApiExplorer.Apply(app, state, pending)
    if pending.gearsetPick ~= nil and state.gearsetList then
        local gearset = state.gearsetList[pending.gearsetPick + 1]
        if gearset then
            pending.gearsetNumber = gearset.Index
        end
    end
    if pending.gearsetNumber ~= nil then
        state.gearsetNumber = math.max(1, math.min(Gearsets.Capacity, pending.gearsetNumber))
        state.gearsetNumberChanged = true
        state.nextRefreshAt = 0
    end
    if pending.gearsetTarget ~= nil then
        state.gearsetTarget = math.max(1, math.min(Gearsets.Capacity, pending.gearsetTarget))
    end
    if pending.companionSlot ~= nil then
        state.companionSlot = math.max(0, math.min(2, pending.companionSlot))
    end
    if pending.companionBardingId ~= nil then
        state.companionBardingId = math.max(0, math.min(255, pending.companionBardingId))
    end
    if pending.gearsetPlate ~= nil then
        state.gearsetPlate = math.max(0, math.min(20, pending.gearsetPlate))
    end
    if pending.gearsetName ~= nil then
        state.gearsetName = pending.gearsetName
    end
    if pending.gearsetSlot ~= nil then
        state.gearsetSlot = math.max(1, math.min(Gearsets.ItemCount, pending.gearsetSlot))
        state.nextRefreshAt = 0
    end
    if pending.conditionIndex ~= nil then
        state.conditionIndex = math.max(0, math.min(#conditionNames - 1, pending.conditionIndex))
    end
    if pending.companyIndex ~= nil then
        state.companyIndex = math.max(1, math.min(3, pending.companyIndex))
    end
    if pending.synced ~= nil then
        state.synced = pending.synced and true or false
    end
    for action, spec in pairs(inputSpecs) do
        local value = pending[inputKey(action)]
        if value ~= nil then
            state[inputKey(action)] = math.max(spec[1], math.min(spec[2], value))
        end
    end
end

-- Readers whose ID is decorated with the name from its static row.
local rowSheets = {
    GetRace = "Race",
    GetMaxExpansion = "ExVersion", GetGrandCompany = "GrandCompany",
}

local function readGeneral(app, state, spec)
    local method = spec[1]
    local liveKey = "player." .. method
    if spec[5] and not state.dataAvailable then
        app.live[liveKey] = "Data unavailable"
        return
    end
    local ok, value = app:CheckedCall("Player", "Player." .. method, Player[method])
    if not ok then
        app.live[liveKey] = App.FormatResult(value)
        return
    end
    local result = display(value)
    local sheet = rowSheets[method]
    if sheet and value ~= nil and (value ~= 0 or method == "GetMaxExpansion") and state.dataAvailable then
        local rowOk, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, sheet, value)
        if rowOk and data then
            local name
            if method == "GetRace" then
                name = tostring(data.Masculine) .. " / " .. tostring(data.Feminine)
            else
                name = method == "GetGrandCompany" and data.Singular or data.Name
            end
            if name and name ~= "" then
                result = result .. " (" .. name .. ")"
            end
        end
    elseif method == "GetReviveState" and value ~= nil then
        local nameOk, name = app:CheckedCall("Player", "Player.GetReviveStateName", Player.GetReviveStateName)
        if nameOk and name and name ~= "" then
            result = result .. " (" .. name .. ")"
        end
    end
    app.live[liveKey] = result
end

local function freeCompanyText(company)
    return company and display(company.Name) .. ", rank " .. display(company.Rank) or "nil"
end

local function estateText(estate)
    return estate and string.format("territory %d, ward %d, plot %d", estate.TerritoryId, estate.Ward, estate.Plot) or nil
end

-- Readers that return one table: its fields, live key prefix and live text.
local snapshotReaders = {
    GetCompanion = { fields = companionFields, livePrefix = "player.companion.", text = companionText },
    GetFreeCompany = { fields = freeCompanyFields, livePrefix = "player.freeCompany.", text = freeCompanyText },
}

local function refreshSnapshot(app, method)
    local reader = snapshotReaders[method]
    local ok, snapshot = app:CheckedCall("Player", "Player." .. method, Player[method])
    app.live["player." .. method] = ok and reader.text(snapshot) or App.FormatResult(snapshot)
    for _, spec in ipairs(reader.fields) do
        local value = nil
        if ok and snapshot then
            value = snapshot[spec[1]]
        end
        if spec[1] == "Estate" then
            value = estateText(value)
        end
        app.live[reader.livePrefix .. spec[1]] = display(value)
    end
end

local function gearsetSummary(gearset)
    if not gearset then return "nil" end
    return tostring(gearset.Index) .. " - " .. display(gearset.Name)
end

-- An ID with the name of its static row: "19 (Paladin)".
local function namedRow(app, state, sheet, id)
    if type(id) ~= "number" or id == 0 or not state.dataAvailable then
        return id
    end
    local ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, sheet, id)
    if ok and data and data.Name and data.Name ~= "" then
        return tostring(id) .. " (" .. tostring(data.Name) .. ")"
    end
    return id
end

local function itemName(app, state, baseId)
    if type(baseId) ~= "number" or baseId <= 0 or not state.dataAvailable then
        return baseId
    end
    local ok, name = app:CheckedCall("Player", "Items.GetItemName", Items.GetItemName, baseId)
    return ok and name and (tostring(baseId) .. " (" .. name .. ")") or baseId
end

-- Collects the saved gearsets. Handles are reused, so the list stays usable;
-- a slot that empties later shows nil properties until the next refresh.
local function loadGearsetList(app, state)
    local list = {}
    for number = 1, Gearsets.Capacity do
        local ok, gearset = app:CheckedCall("Player", "Gearsets.Get", Gearsets.Get, number)
        if not ok then
            state.gearsetNote = App.FormatResult(gearset)
            return false
        end
        if gearset then
            list[#list + 1] = gearset
        end
    end
    state.gearsetList = list
    state.gearsetLabels = {}
    for index, gearset in ipairs(list) do
        state.gearsetLabels[index] = tostring(gearset.Index) .. "  " .. display(gearset.Name)
    end
    return true
end

local function gearsetItemText(app, state, gearset)
    if not gearset then return "nil" end
    local ok, baseId, hq, collectable, encodedId = app:CheckedCall("Player",
        "Gearset.GetItem", gearset.GetItem, gearset, state.gearsetSlot)
    if not ok then return App.FormatResult(baseId) end
    if baseId == nil then return "nil" end
    return tostring(itemName(app, state, baseId)) .. "  HQ=" .. display(hq) .. "  Collectable=" .. display(collectable) ..
        "  Encoded=" .. tostring(encodedId)
end

local gearsetFieldNames = { "Index", "Name", "ClassJobId", "ItemLevel", "GlamourPlate" }

local function refreshGearsets(app, state, now)
    app.live["gearsets.Capacity"] = tostring(Gearsets.Capacity)
    app.live["gearsets.ItemCount"] = tostring(Gearsets.ItemCount)
    local currentOk, current = app:CheckedCall("Player", "Gearsets.GetCurrent", Gearsets.GetCurrent)
    app.live["gearsets.GetCurrent"] = currentOk and gearsetSummary(current) or App.FormatResult(current)
    if state.gearsetList == nil and now >= state.nextGearsetListAt then
        local loaded = loadGearsetList(app, state)
        state.nextGearsetListAt = now + 5000
        if loaded and not state.gearsetNumberChanged then
            local first = state.gearsetList[1]
            if currentOk and current then
                state.gearsetNumber = current.Index
            elseif first then
                state.gearsetNumber = first.Index
            end
        end
    end
    local ok, gearset = app:CheckedCall("Player", "Gearsets.Get", Gearsets.Get, state.gearsetNumber)
    state.gearset = ok and gearset or nil
    app.live["gearsets.Get"] = ok and gearsetSummary(gearset) or App.FormatResult(gearset)
    if not ok then
        state.gearsetNote = App.FormatResult(gearset)
    elseif not gearset then
        state.gearsetNote = "Gearset " .. tostring(state.gearsetNumber) .. " is empty."
    elseif state.gearsetList and #state.gearsetList == 0 then
        state.gearsetNote = "No saved gearsets."
    else
        state.gearsetNote = ""
    end
    for _, field in ipairs(gearsetFieldNames) do
        local value = nil
        if gearset then
            value = gearset[field]
        end
        if field == "ClassJobId" then
            value = namedRow(app, state, "ClassJob", value)
        end
        app.live["gearset." .. field] = display(value)
    end
    app.live["gearset.GetItem"] = ok and gearsetItemText(app, state, gearset) or App.FormatResult(gearset)
end

function PlayerApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Player" then
        return
    end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then
        return
    end
    state.nextRefreshAt = now + 500
    if not state.dataAvailable then
        state.dataAvailable = GameData.IsInitialized()
    end
    local tab = app.selectedTabId
    if autoReaders[tab] then
        for _, spec in ipairs(autoReaders[tab]) do
            readGeneral(app, state, spec)
        end
        if tab == "general" then
            refreshSnapshot(app, "GetFreeCompany")
        end
    elseif tab == "gearsets" then
        refreshGearsets(app, state, now)
    elseif tab == "companion" then
        refreshSnapshot(app, "GetCompanion")
    end
end

-- The named fields of a record, one row each.
local companionDetailFields = {
    "Name", "Rank", "Stars", "CurrentXP", "SkillPoints", "DefenderLevel", "AttackerLevel", "HealerLevel",
    "HeadBardingId", "BodyBardingId", "LegsBardingId", "StainId",
}
local function fieldsResult(app, action, record, fields)
    if not record then
        return app:ReturnsResult("Player", action, nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(fields) do
        App.AddRow(result, field, record[field])
    end
    return result
end

-- The PvP profile as one row per field, "Frontline.Matches" for the match counts.
local function pvpProfileResult(app, profile)
    if not profile then
        return app:ReturnsResult("Player", "pvpProfile", nil)
    end
    local result, rows = App.TableResult({ "Field", "Value" }), {}
    for key, value in pairs(profile) do
        if type(value) == "table" then
            for name, count in pairs(value) do
                rows[#rows + 1] = { key .. "." .. name, count }
            end
        else
            rows[#rows + 1] = { key, value }
        end
    end
    table.sort(rows, function(left, right) return left[1] < right[1] end)
    for _, entry in ipairs(rows) do
        App.AddRow(result, entry[1], entry[2])
    end
    return result
end

-- The company's running and stored actions, one row each.
local function companyActionsResult(app, state, actions)
    if not actions then
        return app:ReturnsResult("Player", "GetFreeCompanyActions", nil)
    end
    local result = App.TableResult({ "Action", "State" })
    for _, active in ipairs(actions.Active) do
        App.AddRow(result, namedRow(app, state, "CompanyAction", active.Id), string.format("running, %d s left", active.TimeLeft))
    end
    for _, actionId in ipairs(actions.Stored) do
        App.AddRow(result, namedRow(app, state, "CompanyAction", actionId), "stored")
    end
    return result
end

-- A gearset handle as one row per property.
local function gearsetResult(app, state, gearset)
    if not gearset then
        return app:ReturnsResult("Player", "gearsetGet", nil)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs(gearsetFieldNames) do
        local value = gearset[field]
        if field == "ClassJobId" then
            value = namedRow(app, state, "ClassJob", value)
        end
        App.AddRow(result, field, value)
    end
    return result
end

local function reloadGearsets(state)
    state.gearsetList = nil
    state.gearsetLabels = {}
    state.nextGearsetListAt = 0
    state.nextRefreshAt = 0
end

local gearsetChanges = {
    gearsetCreate = { name = "Create", arguments = function() end },
    gearsetDelete = { name = "Delete", arguments = function(state) return state.gearsetNumber end },
    gearsetRename = { name = "Rename", arguments = function(state) return state.gearsetNumber, state.gearsetName end },
    gearsetMove = { name = "Move", arguments = function(state) return state.gearsetNumber, state.gearsetTarget end },
    gearsetSetGlamourPlate = { name = "SetGlamourPlate", arguments = function(state) return state.gearsetNumber, state.gearsetPlate end },
}

function PlayerApiExplorer.Execute(app, state, action)
    if action == "gearsetList" then
        reloadGearsets(state)
        loadGearsetList(app, state)
        return
    end
    if action == "gearsetCurrent" or action == "gearsetGet" then
        local ok, gearset
        if action == "gearsetCurrent" then
            ok, gearset = app:CheckedCall("Player", "Gearsets.GetCurrent", Gearsets.GetCurrent)
        else
            ok, gearset = app:CheckedCall("Player", "Gearsets.Get", Gearsets.Get, state.gearsetNumber)
        end
        state.lastResult = ok and gearsetResult(app, state, gearset) or App.FormatResult(gearset)
        return
    end
    if action == "gearsetEquip" or action == "gearsetUpdate" then
        local methodName = action == "gearsetEquip" and "Equip" or "Update"
        local ok, submitted, status, code = app:CheckedCall("Player", "Gearsets." .. methodName,
            Gearsets[methodName], state.gearsetNumber)
        state.lastResult = ok and app:ReturnsResult("Player", action, submitted, status, code) or App.FormatResult(submitted)
        reloadGearsets(state)
        return
    end
    if gearsetChanges[action] then
        local change = gearsetChanges[action]
        local ok, submitted, status, number = app:CheckedCall("Player", "Gearsets." .. change.name, Gearsets[change.name], change.arguments(state))
        state.lastResult = ok and app:ReturnsResult("Player", action, submitted, status, number) or App.FormatResult(submitted)
        reloadGearsets(state)
        return
    end
    if action == "gearsetItem" then
        if not state.gearset then
            state.lastResult = "Gearset " .. tostring(state.gearsetNumber) .. " is empty."
            return
        end
        local ok, baseId, hq, collectable, encodedId = app:CheckedCall("Player",
            "Gearset.GetItem", state.gearset.GetItem, state.gearset, state.gearsetSlot)
        state.lastResult = ok and app:ReturnsResult("Player", action, itemName(app, state, baseId), hq, collectable, encodedId) or
            App.FormatResult(baseId)
        return
    end

    if action == "hasCondition" then
        local name = conditionNames[state.conditionIndex + 1]
        local ok, value = app:CheckedCall("Player", "Player.HasCondition",
            Player.HasCondition, name)
        state.lastResult = ok and app:ReturnsResult("Player", action, value) or App.FormatResult(value)
        return
    end
    if action == "GetGrandCompanyRank" then
        local ok, value = app:CheckedCall("Player", "Player.GetGrandCompanyRank",
            Player.GetGrandCompanyRank, state.companyIndex)
        state.lastResult = ok and app:ReturnsResult("Player", action, value) or App.FormatResult(value)
        return
    end
    if action == "GetFreeCompanyActions" then
        local ok, actions = app:CheckedCall("Player", "Player.GetFreeCompanyActions", Player.GetFreeCompanyActions)
        state.lastResult = ok and companyActionsResult(app, state, actions) or App.FormatResult(actions)
        return
    end
    if action == "ExecuteFreeCompanyAction" then
        local ok, submitted, status = app:CheckedCall("Player", "Player.ExecuteFreeCompanyAction", Player.ExecuteFreeCompanyAction, state[inputKey(action)])
        state.lastResult = ok and app:ReturnsResult("Player", action, submitted, status) or App.FormatResult(submitted)
        return
    end
    if inputSpecs[action] then
        local ok, value
        if action == "GetClassJobLevel" then
            ok, value = app:CheckedCall("Player", "Player." .. action, Player[action], state[inputKey(action)], state.synced)
        else
            ok, value = app:CheckedCall("Player", "Player." .. action, Player[action], state[inputKey(action)])
        end
        state.lastResult = ok and app:ReturnsResult("Player", action, value) or App.FormatResult(value)
        return
    end
    if snapshotReaders[action] then
        local ok, snapshot = app:CheckedCall("Player", "Player." .. action, Player[action])
        if not ok then
            state.lastResult = App.FormatResult(snapshot)
        elseif not snapshot then
            state.lastResult = app:ReturnsResult("Player", action, nil)
        else
            local result = App.TableResult({ "Field", "Value" })
            for _, spec in ipairs(snapshotReaders[action].fields) do
                local value = snapshot[spec[1]]
                App.AddRow(result, spec[1], spec[1] == "Estate" and estateText(value) or value)
            end
            state.lastResult = result
        end
        return
    end
    if action == "pvpProfile" then
        local ok, profile = app:CheckedCall("Player", "Player.GetPvPProfile", Player.GetPvPProfile)
        state.lastResult = ok and pvpProfileResult(app, profile) or App.FormatResult(profile)
        return
    end
    if action == "companionDetails" then
        local ok, details = app:CheckedCall("Player", "Player.GetCompanionDetails", Player.GetCompanionDetails)
        state.lastResult = ok and fieldsResult(app, action, details, companionDetailFields) or App.FormatResult(details)
        return
    end
    if action == "LearnCompanionSkill" or action == "SetCompanionBarding" then
        local value = action == "SetCompanionBarding" and state.companionBardingId or nil
        local ok, submitted, status = app:CheckedCall("Player", "Player." .. action, Player[action], state.companionSlot, value)
        state.lastResult = ok and app:ReturnsResult("Player", action, submitted, status) or App.FormatResult(submitted)
        return
    end
    if action == "resetTimes" then
        local ok, times = app:CheckedCall("Player", "Player.GetResetTimes", Player.GetResetTimes)
        state.lastResult = ok and fieldsResult(app, "resetTimes", times, { "MapAllowance", "ChallengeLog" }) or App.FormatResult(times)
        return
    end
    if action == "domanEnclave" then
        local ok, enclave = app:CheckedCall("Player", "Player.GetDomanEnclave", Player.GetDomanEnclave)
        state.lastResult = ok and fieldsResult(app, "domanEnclave", enclave, { "Donated", "Allowance", "PricePercent", "IsAcceptingDonations" })
            or App.FormatResult(enclave)
        return
    end
    if action == "squadron" then
        local ok, squadron = app:CheckedCall("Player", "Player.GetSquadron", Player.GetSquadron)
        local result = ok and fieldsResult(app, "squadron", squadron, { "ProgressId", "Physical", "Mental", "Tactical" }) or App.FormatResult(squadron)
        for _, member in ipairs(ok and squadron and squadron.Members or {}) do
            App.AddRow(result, "Member " .. member.NpcId, string.format("job %d, level %d, %d exp%s%s", member.ClassJobId, member.Level, member.Experience,
                member.IsOnMission and ", on mission" or "", member.IsInTraining and ", in training" or ""))
        end
        state.lastResult = result
        return
    end
    if Player[action] then
        local ok, value, status = app:CheckedCall("Player", "Player." .. action, Player[action])
        state.lastResult = ok and app:ReturnsResult("Player", action, value, status) or App.FormatResult(value)
    end
end

-- The gearset the Gearsets rows describe, and the inputs of each call.
local function gearsetPick(state)
    for index, gearset in ipairs(state.gearsetList or {}) do
        if gearset.Index == state.gearsetNumber then
            return index - 1
        end
    end
    return 0
end
group.subjects = {
    gearsets = {
        { key = "gearsetPick", label = "Gearset", type = "choice", optionsKey = "gearsetLabels", get = gearsetPick,
            tooltip = "A saved gearset; Get, Equip and Update also take any number" },
        { key = "gearsetList", label = "Reload gearsets", type = "button", action = "gearsetList" },
    },
}
group.subjectNote = "gearsetNote"

local gearsetInput = { { key = "gearsetNumber", label = "gearset", type = "int", tooltip = "1 to Gearsets.Capacity" } }
group.inputs = {
    LearnCompanionSkill = { { key = "companionSlot", label = "skill", type = "int", tooltip = "CompanionSkill: 0 Defender, 1 Attacker, 2 Healer" } },
    SetCompanionBarding = {
        { key = "companionSlot", label = "slot", type = "int", tooltip = "CompanionBardingSlot: 0 Head, 1 Body, 2 Legs" },
        { key = "companionBardingId", label = "bardingId", type = "int", tooltip = "BuddyEquip row ID, 0 for none" },
    },
    gearsetGet = gearsetInput,
    gearsetEquip = gearsetInput,
    gearsetUpdate = gearsetInput,
    gearsetDelete = gearsetInput,
    gearsetRename = { gearsetInput[1], { key = "gearsetName", label = "name", type = "text" } },
    gearsetMove = { gearsetInput[1], { key = "gearsetTarget", label = "to", type = "int", tooltip = "1 to Gearsets.Capacity" } },
    gearsetSetGlamourPlate = { gearsetInput[1], { key = "gearsetPlate", label = "plate", type = "int", tooltip = "1 to 20, 0 for none" } },
    gearsetItem = { { key = "gearsetSlot", label = "position", type = "int", tooltip = "1 (main hand) to Gearsets.ItemCount" } },
    hasCondition = { { key = "conditionIndex", label = "name", type = "choice", options = conditionNames } },
    GetGrandCompanyRank = { { key = "companyIndex", label = "grandCompanyId", type = "choice", options = companyLabels,
        values = { 1, 2, 3 } } },
}
for action, spec in pairs(inputSpecs) do
    group.inputs[action] = { { key = inputKey(action), label = spec[4], type = "int",
        tooltip = string.format("%d to %d", spec[1], spec[2]) } }
end
table.insert(group.inputs.GetClassJobLevel, { key = "synced", label = "synced", type = "bool" })

group.create = PlayerApiExplorer.Create
group.apply = PlayerApiExplorer.Apply
group.refresh = PlayerApiExplorer.Refresh
group.execute = PlayerApiExplorer.Execute
end
