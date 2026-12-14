-- Party rosters refresh at a bounded rate. Party-changing calls run only from their Run button.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
PartyApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Party",
    icon = Icons.Users or Icons.User or Icons.Cube,
    source = "FFXIVMinion.d.lua / Party, Event.Party, API-Lib",
    summary = "Inspect party and cross-realm rosters, watch party events, then try party commands.",
    tabs = {
        { id = "party", label = "Party" },
        { id = "crossRealm", label = "Cross-Realm" },
        { id = "ready", label = "Ready Check" },
        { id = "invitations", label = "Invitations" },
        { id = "commands", label = "Commands" },
        { id = "events", label = "Events" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, sideEffect)
    local member = {
        tab = tab,
        id = id,
        name = name,
        kind = kind,
        signature = signature,
        summary = summary,
        parameters = parameters,
        returns = returns,
        action = action,
        sideEffect = sideEffect,
    }
    group.members[#group.members + 1] = member
    return member
end

local function addFields(parent, prefix, fields)
    parent.children = parent.children or {}
    for _, spec in ipairs(fields) do
        parent.children[#parent.children + 1] = {
            id = prefix .. "." .. spec[1],
            name = spec[1],
            kind = "table field",
            signature = spec[1] .. ": " .. spec[2],
            summary = spec[3],
            returns = { row("value", spec[2], spec[3]) },
        }
    end
end

-- Members of the Api.PartyMember handle. Member properties are nil when the
-- handle's slot is empty in the current frame.
local memberProperties = {
    { "Index", "integer", "1-based party or alliance slot." },
    { "IsAllianceMember", "boolean", "True for alliance slots." },
    { "ContentId", "string?", "Exact decimal content ID." },
    { "AccountId", "string?", "Exact decimal account ID." },
    { "EntityId", "integer?", "In-world entity ID." },
    { "PetEntityId", "integer?", "Pet entity ID." },
    { "CompanionEntityId", "integer?", "Companion entity ID." },
    { "TerritoryTypeId", "integer?", "TerritoryType row ID." },
    { "HomeWorldId", "integer?", "World row ID." },
    { "ClassJobId", "integer?", "ClassJob row ID." },
    { "Level", "integer?", "Current level." },
    { "Hp", "integer?", "Current HP." },
    { "MaxHp", "integer?", "Maximum HP." },
    { "Mp", "integer?", "Current MP." },
    { "MaxMp", "integer?", "Maximum MP." },
    { "ShieldValue", "integer?", "Shield amount." },
    { "Sex", "integer?", "Character sex." },
    { "Flags", "integer?", "Native member flags." },
    { "Name", "string?", "Character name." },
    { "NameOverride", "string?", "Display name override; empty when absent." },
    { "IsPartyLeader", "boolean?", "True for the party leader." },
    { "StatusCount", "integer?", "Number of active statuses." },
}
local memberMethods = {
    { "GetPosition", "(): number?, number?, number?", "World position when the game reports it.", nil,
      { row("x", "number?", "World X; nil while the game reports no position."), row("y", "number?", "World Y."), row("z", "number?", "World Z.") },
      "memberPosition" },
    { "GetStatusAt", "(index: integer): integer?, integer?, number?, integer?", "One status of the member.",
      { row("index", "integer", "1 to StatusCount.") },
      { row("statusId", "integer?", "Status row ID; nil for an empty position."), row("param", "integer?", "Stacks or other parameter."),
        row("remainingTime", "number?", "Seconds."), row("sourceId", "integer?", "Object ID of who applied it.") },
      "memberStatuses", "Lists every status of the selected member, index 1 to StatusCount." },
}

-- The handle's rows show the member chosen above the table; `prefix` names
-- the roster, party or alliance, whose live keys they read.
local function addMemberMembers(parent, prefix)
    parent.children = {}
    for _, spec in ipairs(memberProperties) do
        parent.children[#parent.children + 1] = {
            id = "PartyMember." .. spec[1],
            name = spec[1],
            kind = "property",
            signature = "member." .. spec[1] .. ": " .. spec[2],
            summary = spec[3],
            liveKey = prefix .. "." .. spec[1],
        }
    end
    for _, spec in ipairs(memberMethods) do
        parent.children[#parent.children + 1] = {
            id = "PartyMember." .. spec[1],
            name = spec[1],
            kind = "method",
            signature = "member:" .. spec[1] .. spec[2],
            summary = spec[3],
            parameters = spec[4],
            returns = spec[5],
            action = spec[6],
            sideEffect = spec[7],
        }
    end
end

local crossRealmMemberFields = {
    { "ContentId", "string", "Decimal content ID." },
    { "EntityId", "integer", "In-world entity ID." },
    { "HomeWorldId", "integer", "Home world ID." },
    { "CurrentWorldId", "integer", "Current world ID." },
    { "ClassJobId", "integer", "Class/job ID." },
    { "Level", "integer", "Current level." },
    { "GroupIndex", "integer", "1-based group index." },
    { "MemberIndex", "integer", "1-based position in the group." },
    { "IsPartyLeader", "boolean", "True for the party leader." },
    { "Name", "string", "Character name." },
    { "NameOverride", "string", "Display name override; empty when absent." },
}

add("party", "Party.IterateMembers", "IterateMembers", "function",
    "for index, member in Party.IterateMembers(replay?) do ... end", "The occupied party slots; IterateAllianceMembers walks the alliance slots.",
    { row("replay", "boolean?", "Read the replay roster when true.") },
    { row("index", "integer", "Slot, as GetMember takes it."), row("member", "Api.PartyMember", "Member handle.") }, "iterateMembers")
group.members[#group.members].returnsLabel = "Yields"

local getMember = add("party", "Party.GetMember", "GetMember", "function",
    "Party.GetMember(index: integer, replay?: boolean): Api.PartyMember?", "Get the handle for one party slot.",
    { row("index", "integer", "Party slot from 1 to 8."),
      row("replay", "boolean?", "Read the replay roster when true.") },
    { row("member", "Api.PartyMember?", "Reused read-only handle, or nil when the slot is empty.") }, "getMember")
addMemberMembers(getMember, "partyMember")

local getAllianceMember = add("party", "Party.GetAllianceMember", "GetAllianceMember", "function",
    "Party.GetAllianceMember(index: integer, replay?: boolean): Api.PartyMember?", "Get the handle for one alliance slot.",
    { row("index", "integer", "Alliance slot from 1 to 20."),
      row("replay", "boolean?", "Read the replay roster when true.") },
    { row("member", "Api.PartyMember?", "Reused read-only handle, or nil when the slot is inactive.") }, "getAllianceMember")
addMemberMembers(getAllianceMember, "allianceMember")

local getGroupInfo = add("party", "Party.GetGroupInfo", "GetGroupInfo", "function",
    "Party.GetGroupInfo(replay?: boolean): Api.Party.GroupInfo?", "Read party IDs and alliance flags.",
    { row("replay", "boolean?", "Read the replay roster when true.") },
    { row("info", "Api.Party.GroupInfo?", "Fresh table, or nil when unavailable.") }, "getGroupInfo")
addFields(getGroupInfo, "PartyGroupInfo", {
    { "PartyId", "string", "Decimal party ID." },
    { "MemberCount", "integer", "Number of party members." },
    { "PartyLeaderIndex", "integer?", "1-based party leader slot; nil when absent." },
    { "IsAlliance", "boolean", "True when the group is an alliance." },
    { "IsSmallGroupAlliance", "boolean", "True for a small-group alliance." },
    { "AllianceGroupIndices", "integer[]", "Zero-based native group numbers in the alliance." },
})

add("party", "Party.GetPositions", "GetPositions", "function",
    "Party.GetPositions(): table<string, Api.Party.Position>?",
    "Raid positions MT, OT, H1, H2 and D1 to D4 from the party list order and job roles (API-Lib).", nil,
    { row("positions", "table<string, Api.Party.Position>?", "Keyed by position name.") }).liveKey = "Party.GetPositions"
add("party", "Party.GetPositionOf", "GetPositionOf", "function",
    "Party.GetPositionOf(entityId: integer): string?", "Position name of a party member (API-Lib).",
    { row("entityId", "integer", "Party member entity ID.") }, { row("position", "string?", "MT, OT, H1, H2, D1 to D4 or nil.") })
local partyList = add("party", "Party.GetPartyList", "GetPartyList", "function",
    "Party.GetPartyList(): Api.Party.PartyListEntry[]?", "Read the game's party list data.", nil,
    { row("members", "Api.Party.PartyListEntry[]?", "Fresh party list entries.") }, "getPartyList")
addFields(partyList, "PartyListEntry", {
    { "ContentId", "string", "Decimal content ID." },
    { "AccountId", "string", "Decimal account ID." },
    { "Name", "string", "Character name." },
    { "FCTag", "string", "Free company tag." },
    { "CurrentWorldId", "integer", "Current world ID." },
    { "HomeWorldId", "integer", "Home world ID." },
    { "Location", "integer", "Location value." },
    { "ClassJobId", "integer", "Class/job ID." },
    { "Sex", "integer", "Character sex, 0 or 1." },
    { "RawSexFlags", "integer", "Original sex and character flags." },
    { "GrandCompany", "integer", "Grand Company ID." },
    { "ClientLanguage", "integer", "Client language value." },
    { "Languages", "integer", "Language flags." },
    { "State", "string", "Party list state value." },
    { "ExtraFlags", "integer", "Additional party list flags." },
    { "Sort", "integer", "Party list sort value." },
})

add("party", "Party.GetDisplayName", "GetDisplayName", "function",
    "Party.GetDisplayName(member: Api.PartyMember | Api.Party.CrossRealmMember): string?", "Return the member's display name.",
    { row("member", "Api.PartyMember | Api.Party.CrossRealmMember", "A member handle or cross-realm member.") },
    { row("name", "string?", "Name override when set, otherwise the character name.") }, "getDisplayName")
add("party", "Party.GetMemberHomeWorldName", "GetMemberHomeWorldName", "function",
    "Party.GetMemberHomeWorldName(member: Api.PartyMember): string?", "Get a member's home world name.",
    { row("member", "Api.PartyMember", "A member handle.") },
    { row("name", "string?", "Cached home world name or nil.") }, "getMemberHomeWorldName")
group.members[#group.members].staticData = true
add("party", "Party.GetMemberClassJobName", "GetMemberClassJobName", "function",
    "Party.GetMemberClassJobName(member: Api.PartyMember): string?", "Get the member's class/job name from cached game data.",
    { row("member", "Api.PartyMember", "A member handle.") },
    { row("name", "string?", "Cached class/job name or nil.") }, "getMemberClassJobName")
group.members[#group.members].staticData = true
add("party", "Party.GetMemberTerritoryName", "GetMemberTerritoryName", "function",
    "Party.GetMemberTerritoryName(member: Api.PartyMember): string?", "Get the member's territory name from cached game data.",
    { row("member", "Api.PartyMember", "A member handle.") },
    { row("name", "string?", "Cached territory name or nil.") }, "getMemberTerritoryName")
group.members[#group.members].staticData = true
add("party", "Party.FindMemberByContentId", "FindMemberByContentId", "function",
    "Party.FindMemberByContentId(contentId: string, replay?: boolean): Api.PartyMember?",
    "Find a party or alliance member by decimal content ID.",
    { row("contentId", "string", "Decimal content ID."),
      row("replay", "boolean?", "Read the replay roster when true.") },
    { row("member", "Api.PartyMember?", "Matching handle or nil.") }, "findMemberByContentId")
add("party", "Party.FindMemberByEntityId", "FindMemberByEntityId", "function",
    "Party.FindMemberByEntityId(entityId: integer, replay?: boolean): Api.PartyMember?",
    "Find a party or alliance member by entity ID.",
    { row("entityId", "integer", "In-world entity ID."),
      row("replay", "boolean?", "Read the replay roster when true.") },
    { row("member", "Api.PartyMember?", "Matching handle or nil.") }, "findMemberByEntityId")

local getCrossRealm = add("crossRealm", "Party.GetCrossRealm", "GetCrossRealm", "function",
    "Party.GetCrossRealm(): Api.Party.CrossRealm?", "Read the cross-realm party and alliance groups.", nil,
    { row("crossRealm", "Api.Party.CrossRealm?", "Fresh group and member tables.") }, "getCrossRealm")
addFields(getCrossRealm, "CrossRealm", {
    { "LocalPlayerGroupIndex", "integer?", "1-based group index for the local player; nil without a group." },
    { "GroupCount", "integer", "Number of active groups." },
    { "IsCrossRealm", "boolean", "True when members are from multiple worlds." },
    { "IsInAllianceRaid", "boolean", "True in a cross-realm alliance raid." },
    { "IsPartyLeader", "boolean", "True when the local player leads the group." },
    { "IsInCrossRealmParty", "boolean", "True when the local player is in a cross-realm party." },
    { "Groups", "Api.Party.CrossRealmGroup[]", "Groups and their members." },
})
local crossGroup = {
    id = "CrossRealmGroup",
    name = "Group",
    kind = "table field",
    signature = "CrossRealmGroup: table",
    summary = "One cross-realm party or alliance group.",
}
addFields(crossGroup, "CrossRealmGroup", {
    { "Index", "integer", "1-based group index." },
    { "MemberCount", "integer", "Number of members in the group." },
    { "Members", "Api.Party.CrossRealmMember[]", "Members in group order." },
})
local crossMemberFields = {
    id = "CrossRealmMember.Fields", name = "Member fields", kind = "table field",
    signature = "CrossRealmMember: table", summary = "Cross-realm member data.",
}
addFields(crossMemberFields, "CrossRealmMember", crossRealmMemberFields)
crossGroup.children[#crossGroup.children + 1] = crossMemberFields
getCrossRealm.children[#getCrossRealm.children + 1] = crossGroup
add("crossRealm", "Party.IsCrossRealmParty", "IsCrossRealmParty", "function",
    "Party.IsCrossRealmParty(): boolean?", "Check whether the current party is cross-realm.", nil,
    { row("isCrossRealm", "boolean?", "True when the party spans multiple worlds.") }, "isCrossRealmParty")

local getReadyCheck = add("ready", "Party.GetReadyCheck", "GetReadyCheck", "function",
    "Party.GetReadyCheck(): Api.Party.ReadyCheck?", "Read ready-check state and responses.", nil,
    { row("readyCheck", "Api.Party.ReadyCheck?", "Active state and response entries.") }, "getReadyCheck")
addFields(getReadyCheck, "ReadyCheck", {
    { "IsActive", "boolean", "True while a ready check is active." },
    { "IsAwaitingResponse", "boolean", "True while responses are pending." },
    { "Entries", "Api.Party.ReadyCheckEntry[]", "Member content IDs and response values." },
})
local readyEntry = {
    id = "ReadyCheckEntry",
    name = "Entry",
    kind = "table field",
    signature = "ReadyCheckEntry: table",
    summary = "One ready-check response.",
}
addFields(readyEntry, "ReadyCheckEntry", {
    { "ContentId", "string", "Decimal content ID." },
    { "Status", "ReadyCheckStatus", "Ready-check response value." },
})
getReadyCheck.children[#getReadyCheck.children + 1] = readyEntry

add("ready", "Party.GetReadyCheckStatus", "GetReadyCheckStatus", "function",
    "Party.GetReadyCheckStatus(contentId: string): ReadyCheckStatus?",
    "Read one member's ready-check response.",
    { row("contentId", "string", "Decimal content ID.") },
    { row("status", "ReadyCheckStatus?", "Response value or nil when absent.") }, "getReadyCheckStatus")
local readyStatusTable = ReadyCheckStatus or {}
local readyStatusNames = ReadyCheckStatusNames or {}
local readyStatusMember = add("ready", "ReadyCheckStatus", "ReadyCheckStatus", "read-only table",
    "ReadyCheckStatus: Api.ReadyCheckStatus", "Ready-check response values. ReadyCheckStatusNames maps values to names.")
readyStatusMember.staticData = true
readyStatusMember.children = {}
for _, name in ipairs({ "Unknown", "AwaitingResponse", "Ready", "NotReady", "MemberNotPresent" }) do
    local value = readyStatusTable[name]
    readyStatusMember.children[#readyStatusMember.children + 1] = {
        id = "ReadyCheckStatus." .. name,
        name = name,
        kind = "integer property",
        signature = "ReadyCheckStatus." .. name .. ": integer",
        summary = "Ready-check response value.",
        displayValue = type(value) == "number" and tostring(value) or "Unavailable",
        staticData = true,
    }
end
add("ready", "Party.RequestReadyCheck", "RequestReadyCheck", "function",
    "Party.RequestReadyCheck(): boolean, string", "Start a ready check.", nil,
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "requestReadyCheck", "Starts a ready check.")
add("ready", "Party.RespondReadyCheck", "RespondReadyCheck", "function",
    "Party.RespondReadyCheck(isReady: boolean): boolean, string", "Send the local ready-check response.",
    { row("isReady", "boolean", "True when ready, false when not ready.") },
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "respondReadyCheck", "Sends a ready-check response.")

local getInvitations = add("invitations", "Party.GetInvitations", "GetInvitations", "function",
    "Party.GetInvitations(): Api.Party.Invitations?", "Read the current invitation list.", nil,
    { row("invitations", "Api.Party.Invitations?", "Inviter details and invitation entries.") }, "getInvitations")
addFields(getInvitations, "Invitations", {
    { "InviterWorldId", "integer", "Inviter's world ID." },
    { "InviterName", "string", "Inviter's character name." },
    { "InviterNameWithHomeworld", "string", "Inviter name with home world." },
    { "Entries", "Api.Party.InvitationEntry[]", "Current invitation entries." },
})
local invitationEntry = {
    id = "InvitationEntry",
    name = "Entry",
    kind = "table field",
    signature = "InvitationEntry: table",
    summary = "One pending invitation.",
}
addFields(invitationEntry, "InvitationEntry", {
    { "ContentId", "string", "Decimal content ID." },
    { "WorldId", "integer", "World ID." },
    { "IsCrossWorld", "boolean", "True for a cross-world invitation." },
    { "Name", "string", "Character name." },
})
getInvitations.children[#getInvitations.children + 1] = invitationEntry

add("invitations", "Party.GetInvitationByContentId", "GetInvitationByContentId", "function",
    "Party.GetInvitationByContentId(contentId: string): Api.Party.InvitationEntry?",
    "Find a current invitation by content ID.",
    { row("contentId", "string", "Decimal content ID.") },
    { row("invitation", "Api.Party.InvitationEntry?", "Matching invitation or nil.") }, "getInvitationByContentId")
add("invitations", "Party.RespondToInvitation", "RespondToInvitation", "function",
    "Party.RespondToInvitation(contentId: string, accept: boolean): boolean, string",
    "Accept or decline the invitation of one player.",
    { row("contentId", "string", "Decimal content ID of the inviter, from GetInvitations."),
      row("accept", "boolean", "True to accept, false to decline.") },
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, StaleInvitation, AmbiguousInvitation (two inviters with that name), Unavailable or NativeFault.") },
    "respondToInvitation", "Accepts or declines an invitation.")
add("invitations", "Party.Invite", "Invite", "function",
    "Party.Invite(player: Api.Entity|integer|string, worldId?: integer): boolean, string",
    "Invite a player to your party: one near you by entity or content ID, one elsewhere by name and home world. A content ID with a world reaches only a player on another world.",
    { row("player", "Api.Entity|integer|string", "Entity or game object ID of a player near you, a decimal content ID, or a character name."),
      row("worldId", "integer?", "Home world of a named player (default: your current world), or of a player on another world given by content ID.") },
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, NotFound (no such entity), Unavailable or NativeFault.") },
    "invite", "Invites the name or content ID entered, or your target without one.")

add("commands", "Party.Promote", "Promote", "function",
    "Party.Promote(contentId: string): boolean, string", "Make a member of your own party the leader.",
    { row("contentId", "string", "Decimal content ID of the member.") },
    { row("requested", "boolean", "True when the confirmation was requested."),
      row("status", "string", "Submitted, NotInParty, Unavailable or NativeFault.") }, "promote", "Opens the leader change confirmation.")
add("commands", "Party.Kick", "Kick", "function",
    "Party.Kick(contentId: string): boolean, string", "Remove a member from your own party.",
    { row("contentId", "string", "Decimal content ID of the member.") },
    { row("requested", "boolean", "True when the confirmation was requested."),
      row("status", "string", "Submitted, NotInParty, Unavailable or NativeFault.") }, "kick", "Opens the kick confirmation.")
add("commands", "Party.GetPrompt", "GetPrompt", "function",
    "Party.GetPrompt(index?: integer): string?",
    "The party question the SelectYesno window asks. Answer Promote, Kick and TeleportOffer with Party.AnswerPromote, Party.AnswerKick and Party.AnswerTeleportOffer (GameGUI actions).",
    { row("index", "integer?", "Window occurrence, from 1; default 1.") },
    { row("kind", "string?", "Invitation, Promote, Kick or TeleportOffer; nil while no party question is shown.") }, "getPrompt")
add("commands", "Party.ChangeOrder", "ChangeOrder", "function",
    "Party.ChangeOrder(selectedIndex: integer, targetIndex: integer): boolean, string",
    "Move a party-list entry down to a later position.",
    { row("selectedIndex", "integer", "Current 1-based party-list index."),
      row("targetIndex", "integer", "Later 1-based party-list index.") },
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "changeOrder", "Changes party member order.")
add("commands", "Party.LeaveParty", "LeaveParty", "function",
    "Party.LeaveParty(): boolean, string", "Leave the current party.", nil,
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "leaveParty", "Leaves the party.")
add("commands", "Party.DisbandParty", "DisbandParty", "function",
    "Party.DisbandParty(): boolean, string", "Disband the current party.", nil,
    { row("requested", "boolean", "True when the game accepted the request."),
      row("status", "string", "Submitted, Unavailable or NativeFault.") }, "disbandParty", "Disbands the party.")

local eventSpecs = {
    { "RosterChanged", "source", "A roster changed. source: 0 main, 1 replay, 2 cross-realm. HP and position changes do not count." },
    { "ReadyCheckChanged", "", "The ready check started, ended or a response changed." },
    { "InvitationChanged", "", "The invitation list changed." },
}
local events = add("events", "Event.Party", "Party", "read-only table",
    "Event.Party: Api.Event.Party", "Party event selectors. Checks run only while a callback is subscribed.")
events.children = {}
for _, spec in ipairs(eventSpecs) do
    events.children[#events.children + 1] = {
        id = "Event.Party." .. spec[1], name = spec[1], kind = "event",
        signature = "Event.On(Event.Party." .. spec[1] .. ", function(" .. spec[2] .. ") ... end)",
        summary = spec[3],
        liveKey = "Event.Party." .. spec[1],
    }
end

-- Calls that change game state. GetPrompt only reads, inside the Commands section.
for _, member in ipairs(group.members) do
    if member.sideEffect and member.id ~= "Party.GetPrompt" then
        member.command = true
    elseif member.id == "Party.GetPrompt" then
        member.role = "functions"
    end
end

ApiExplorerRegistry.Register(group)

local MAX_SAFE_INTEGER = 9007199254740991

local function validContentId(value)
    return type(value) == "string" and value:match("^%d+$") ~= nil and value:find("[1-9]") ~= nil
end

local function exactInteger(value, minimum, maximum)
    local number = tonumber(value)
    if not number or number ~= math.floor(number) or number < minimum or number > maximum or number > MAX_SAFE_INTEGER then
        return nil
    end
    return number
end

local function call(app, methodName, ...)
    local method = Party and Party[methodName]
    if type(method) ~= "function" then
        return false, methodName .. " is unavailable in this API build."
    end
    return app:CheckedCall("Party", "Party." .. methodName, method, ...)
end

-- Handle methods report their errors on the matching PartyMember row.
local function callMethod(app, member, methodName, ...)
    return app:CheckedCall("Party", "PartyMember." .. methodName, member[methodName], member, ...)
end

-- Reads one handle property; errors are reported on the matching PartyMember row.
local function readProperty(app, member, name)
    local ok, value = app:CheckedCall("Party", "PartyMember." .. name, function() return member[name] end)
    if ok then return value end
    return nil
end

-- Name of a static row, read through the permanent GameData row cache.
local function readStaticName(app, sheet, id)
    if not id or id == 0 then return nil end
    local ok, data = app:CheckedCall("GameData", "GameData.GetCachedRow", GameData.GetCachedRow, sheet, id)
    local name = ok and data and data.Name
    return name ~= "" and name or nil
end

local function readHelper(app, methodName, value)
    if value == nil then return nil end
    local ok, result = call(app, methodName, value)
    return ok and result or nil
end

local function isHandle(value)
    return type(value) == "userdata"
end

local function withName(id, name)
    if id ~= nil and name then return tostring(id) .. " (" .. name .. ")" end
    return id
end

-- Handle properties that hold an ID, with the helper that names it.
local propertyNames = {
    HomeWorldId = "GetMemberHomeWorldName",
    ClassJobId = "GetMemberClassJobName",
    TerritoryTypeId = "GetMemberTerritoryName",
}

local function memberValue(app, member, name)
    local value = readProperty(app, member, name)
    local helper = propertyNames[name]
    if helper and value ~= nil and value ~= 0 then
        return withName(value, readHelper(app, helper, member))
    end
    return value
end

-- A call that returns a member handle: one row per property, or nil.
local function memberResult(app, action, member)
    if not isHandle(member) then
        return app:ReturnsResult("Party", action, member)
    end
    local result = App.TableResult({ "Field", "Value" })
    for _, spec in ipairs(memberProperties) do
        App.AddRow(result, "member." .. spec[1], memberValue(app, member, spec[1]))
    end
    return result
end

-- The named fields of a table as rows; a list of values is joined.
local function fieldsResult(value, names)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        local item = value[name]
        if type(item) == "table" then
            local parts = {}
            for index, part in ipairs(item) do parts[index] = tostring(part) end
            item = table.concat(parts, ", ")
        end
        App.AddRow(result, name, item)
    end
    return result
end

local rosterLabels = { "Party", "Alliance" }
local rosterKeys = { "partyMember", "allianceMember" }
local displaySources = { "party member", "cross-realm member" }

function PartyApiExplorer.Create(app, state)
    state.replay = false
    state.memberSource = 0
    state.memberIndex = 1
    state.allianceIndex = 1
    state.memberLines = {}
    state.memberLabels = { "No members" }
    state.memberPick = 0
    state.crossGroupIndex = 1
    state.crossMemberIndex = 1
    state.crossGroups = {}
    state.crossGroupLabels = { "No groups" }
    state.crossGroupPick = 0
    state.crossMembers = {}
    state.crossMemberLabels = { "No members" }
    state.crossMemberPick = 0
    state.invitationLines = {}
    state.invitationLabels = { "No invitations" }
    state.invitationPick = 0
    state.displaySource = 0
    state.statusNames = {}
    state.contentId = ""
    state.entityId = 0
    state.worldId = 0
    state.selectedIndex = 1
    state.targetIndex = 2
    state.accept = true
    state.isReady = true
    state.subjectNote = ""
    state.sectionStatus = {}
    state.eventHandles = {}
    state.monitoring = false
    state.lastResult = ""
    state.nextRefreshAt = 0
end

function PartyApiExplorer.Apply(app, state, pending)
    for _, key in ipairs({ "replay", "accept", "isReady" }) do
        if pending[key] ~= nil then state[key] = pending[key] == true end
    end
    local integerFields = {
        memberIndex = { 1, 8 }, allianceIndex = { 1, 20 },
        entityId = { 0, 4294967295 }, worldId = { 0, 65535 },
        selectedIndex = { 1, 8 }, targetIndex = { 1, 8 },
    }
    for key, limits in pairs(integerFields) do
        if pending[key] ~= nil then
            state[key] = math.max(limits[1], math.min(limits[2], math.floor(tonumber(pending[key]) or limits[1])))
        end
    end
    if pending.memberSource ~= nil then state.memberSource = pending.memberSource == 1 and 1 or 0 end
    if pending.displaySource ~= nil then state.displaySource = pending.displaySource == 1 and 1 or 0 end
    if pending.contentId ~= nil then state.contentId = tostring(pending.contentId) end
    -- A chosen roster entry fills its slot and the content ID the commands take.
    local line = pending.memberPick and state.memberLines[pending.memberPick + 1]
    if line then
        state[state.memberSource == 1 and "allianceIndex" or "memberIndex"] = line.index
        state.contentId = line.contentId
    end
    local crossGroup = pending.crossGroupPick and state.crossGroups[pending.crossGroupPick + 1]
    if crossGroup then
        state.crossGroupIndex = crossGroup.Index
        state.crossMemberIndex = 1
    end
    local crossMember = pending.crossMemberPick and state.crossMembers[pending.crossMemberPick + 1]
    if crossMember then
        state.crossMemberIndex = crossMember.MemberIndex
        state.contentId = tostring(crossMember.ContentId or "")
    end
    local invitation = pending.invitationPick and state.invitationLines[pending.invitationPick + 1]
    if invitation then
        state.contentId = tostring(invitation.ContentId or "")
    end
    state.nextRefreshAt = 0
end

-- The occupied slots of the chosen roster, with the labels of the member choice.
local function readRoster(app, state)
    local methodName = state.memberSource == 1 and "GetAllianceMember" or "GetMember"
    local count = state.memberSource == 1 and 20 or 8
    local selectedIndex = state.memberSource == 1 and state.allianceIndex or state.memberIndex
    local lines, labels = {}, {}
    state.memberPick = 0
    state.selectedMember = nil
    for index = 1, count do
        local ok, member = call(app, methodName, index, state.replay)
        if ok and member then
            local name = readHelper(app, "GetDisplayName", member)
            lines[#lines + 1] = { index = index, contentId = readProperty(app, member, "ContentId") or "", member = member }
            labels[#labels + 1] = tostring(index) .. "  " .. (name and name ~= "" and name or "(unnamed)")
            if index == selectedIndex then
                state.memberPick = #lines - 1
                state.selectedMember = member
            end
        end
    end
    state.memberLines = lines
    state.memberLabels = #labels > 0 and labels or { "No members" }
end

local function refreshParty(app, state)
    local positionsOk, positions = call(app, "GetPositions")
    if positionsOk and positions then
        local parts = {}
        for _, name in ipairs({ "MT", "OT", "H1", "H2", "D1", "D2", "D3", "D4" }) do
            local position = positions[name]
            if position then parts[#parts + 1] = name .. " " .. position.Name end
        end
        app.live["Party.GetPositions"] = #parts == 0 and "None" or table.concat(parts, ", ")
    else
        app.live["Party.GetPositions"] = positionsOk and "nil" or App.FormatResult(positions)
    end
    local infoOk, info = call(app, "GetGroupInfo", state.replay)
    if infoOk and type(info) == "table" then
        state.subjectNote = string.format("%s members, leader slot %s, alliance %s", App.Display(info.MemberCount),
            App.Display(info.PartyLeaderIndex), App.Display(info.IsAlliance))
    else
        state.subjectNote = infoOk and "No party data." or App.FormatResult(info)
    end
    readRoster(app, state)
    -- The handle rows of the chosen roster show the chosen member; the other roster's do not apply.
    local member = state.selectedMember
    local activeKey = rosterKeys[state.memberSource + 1]
    local otherKey = rosterKeys[2 - state.memberSource]
    for _, spec in ipairs(memberProperties) do
        local value = "nil"
        if member then
            value = App.Display(memberValue(app, member, spec[1]))
        end
        app.live[activeKey .. "." .. spec[1]] = value
        app.live[otherKey .. "." .. spec[1]] = "Unavailable"
    end
end

local function crossMemberName(member)
    local name = member.NameOverride ~= "" and member.NameOverride or member.Name
    return name ~= "" and name or "(unnamed)"
end

local function refreshCrossRealm(app, state)
    local ok, snapshot = call(app, "GetCrossRealm")
    local groups = ok and type(snapshot) == "table" and snapshot.Groups or {}
    local groupLabels, members, memberLabels = {}, {}, {}
    local selectedGroup = nil
    state.crossGroupPick = 0
    for index, value in ipairs(groups) do
        groupLabels[index] = "Group " .. App.Display(value.Index) .. " (" .. Theme.Count(value.MemberCount or 0, "member") .. ")"
        if value.Index == state.crossGroupIndex then
            selectedGroup = value
            state.crossGroupPick = index - 1
        end
    end
    if not selectedGroup and groups[1] then
        selectedGroup = groups[1]
        state.crossGroupIndex = selectedGroup.Index
    end
    state.crossMemberPick = 0
    state.selectedCrossMember = nil
    for index, member in ipairs(selectedGroup and selectedGroup.Members or {}) do
        members[index] = member
        memberLabels[index] = tostring(member.MemberIndex) .. "  " .. crossMemberName(member)
        if member.MemberIndex == state.crossMemberIndex then
            state.crossMemberPick = index - 1
            state.selectedCrossMember = member
        end
    end
    state.crossGroups = groups
    state.crossGroupLabels = #groupLabels > 0 and groupLabels or { "No groups" }
    state.crossMembers = members
    state.crossMemberLabels = #memberLabels > 0 and memberLabels or { "No members" }
    local selected = state.selectedCrossMember
    if selected then
        state.subjectNote = string.format("%s, content ID %s, job %s, level %s", crossMemberName(selected),
            App.Display(selected.ContentId), App.Display(withName(selected.ClassJobId, readStaticName(app, "ClassJob", selected.ClassJobId))),
            App.Display(selected.Level))
    else
        state.subjectNote = ok and "No cross-realm group." or App.FormatResult(snapshot)
    end
    state.sectionStatus.crossRealm = #groups == 0 and "no cross-realm group" or nil
end

local function refreshReadyCheck(app, state)
    local ok, snapshot = call(app, "GetReadyCheck")
    local active = ok and type(snapshot) == "table" and snapshot.IsActive
    state.sectionStatus.ready = not active and "no ready check" or nil
end

local function refreshInvitations(app, state)
    local ok, snapshot = call(app, "GetInvitations")
    local entries = ok and type(snapshot) == "table" and snapshot.Entries or {}
    local labels = {}
    state.invitationPick = 0
    for index, entry in ipairs(entries) do
        labels[index] = tostring(index) .. "  " .. App.Display(entry.Name) .. ", world " .. App.Display(entry.WorldId)
        if tostring(entry.ContentId) == state.contentId then
            state.invitationPick = index - 1
        end
    end
    state.invitationLines = entries
    state.invitationLabels = #labels > 0 and labels or { "No invitations" }
    if ok and type(snapshot) == "table" and #entries > 0 then
        state.subjectNote = "Inviter: " .. App.Display(snapshot.InviterNameWithHomeworld or snapshot.InviterName)
    else
        state.subjectNote = ok and "" or App.FormatResult(snapshot)
    end
    state.sectionStatus.invitations = #entries == 0 and "no invitations" or nil
end

function PartyApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Party" then return end
    if state.refreshedTab ~= app.selectedTabId then
        state.refreshedTab = app.selectedTabId
        state.nextRefreshAt = 0
    end
    local now = MonotonicNow()
    if now < state.nextRefreshAt then return end
    state.nextRefreshAt = now + 500

    local tab = app.selectedTabId
    if tab == "party" or tab == "commands" then
        refreshParty(app, state)
    elseif tab == "crossRealm" then
        refreshCrossRealm(app, state)
    elseif tab == "ready" then
        refreshReadyCheck(app, state)
    elseif tab == "invitations" then
        refreshInvitations(app, state)
    end
end

local function stopMonitoring(app, state)
    for _, handle in ipairs(state.eventHandles) do
        app:CheckedCall("Party", "Event.Party", Event.Off, handle)
    end
    state.eventHandles = {}
    state.monitoring = false
end

local function startMonitoring(app, state)
    for _, spec in ipairs(eventSpecs) do
        local name = spec[1]
        local ok, handle = app:CheckedCall("Party", "Event.Party." .. name, Event.On, Event.Party[name], function(...)
            local source = ...
            app.live["Event.Party." .. name] = source ~= nil and ("source " .. App.Display(source)) or "fired"
        end)
        if not ok or not handle then
            stopMonitoring(app, state)
            return false
        end
        state.eventHandles[#state.eventHandles + 1] = handle
    end
    state.monitoring = true
    return true
end

-- Calls whose return values are shown as they are.
local function runReturns(app, state, action, methodName, ...)
    local ok, a, b = call(app, methodName, ...)
    state.lastResult = ok and app:ReturnsResult("Party", action, a, b) or App.FormatResult(a)
end

local function listMembers(app, state)
    local result = App.TableResult({ "index", "name", "contentId", "entityId", "classJobId", "level" })
    result.empty = "No party members."
    local ok, failure = app:CheckedCall("Party", "Party.IterateMembers", function()
        for index, member in Party.IterateMembers(state.replay) do
            App.AddRow(result, index, readHelper(app, "GetDisplayName", member), member.ContentId, member.EntityId,
                member.ClassJobId, member.Level)
        end
    end)
    return ok and result or App.FormatResult(failure)
end

local function listPartyList(entries)
    local result = App.TableResult({ "index", "Name", "FCTag", "ContentId", "ClassJobId", "HomeWorldId", "CurrentWorldId", "State" })
    result.empty = "The party list is empty."
    for index, entry in ipairs(entries) do
        App.AddRow(result, index, entry.Name, entry.FCTag, entry.ContentId, entry.ClassJobId, entry.HomeWorldId,
            entry.CurrentWorldId, entry.State)
    end
    return result
end

local function listCrossRealm(snapshot)
    local result = App.TableResult({ "group", "member", "Name", "ContentId", "ClassJobId", "Level", "HomeWorldId", "IsPartyLeader" })
    result.empty = "No cross-realm members."
    result.note = string.format("GroupCount %s, LocalPlayerGroupIndex %s, IsCrossRealm %s, IsInAllianceRaid %s, IsPartyLeader %s, IsInCrossRealmParty %s",
        App.Display(snapshot.GroupCount), App.Display(snapshot.LocalPlayerGroupIndex), App.Display(snapshot.IsCrossRealm),
        App.Display(snapshot.IsInAllianceRaid), App.Display(snapshot.IsPartyLeader), App.Display(snapshot.IsInCrossRealmParty))
    for _, groupEntry in ipairs(snapshot.Groups or {}) do
        for _, member in ipairs(groupEntry.Members or {}) do
            App.AddRow(result, groupEntry.Index, member.MemberIndex, crossMemberName(member), member.ContentId,
                member.ClassJobId, member.Level, member.HomeWorldId, member.IsPartyLeader)
        end
    end
    return result
end

local function listReadyCheck(snapshot)
    local result = App.TableResult({ "ContentId", "Status" })
    result.empty = "No responses."
    result.note = "IsActive " .. App.Display(snapshot.IsActive) .. ", IsAwaitingResponse " .. App.Display(snapshot.IsAwaitingResponse)
    for _, entry in ipairs(snapshot.Entries or {}) do
        App.AddRow(result, entry.ContentId, withName(entry.Status, readyStatusNames[entry.Status]))
    end
    return result
end

local function listInvitations(snapshot)
    local result = App.TableResult({ "index", "Name", "ContentId", "WorldId", "IsCrossWorld" })
    result.empty = "No invitations."
    result.note = "Inviter " .. App.Display(snapshot.InviterNameWithHomeworld or snapshot.InviterName) ..
        ", world " .. App.Display(snapshot.InviterWorldId)
    for index, entry in ipairs(snapshot.Entries or {}) do
        App.AddRow(result, index, entry.Name, entry.ContentId, entry.WorldId, entry.IsCrossWorld)
    end
    return result
end

local function listStatuses(app, state, member)
    local result = App.TableResult({ "index", "statusId", "param", "remainingTime", "sourceId" })
    result.empty = "No statuses."
    local count = readProperty(app, member, "StatusCount") or 0
    for index = 1, count do
        local ok, statusId, param, remaining, sourceId = callMethod(app, member, "GetStatusAt", index)
        if not ok then
            return App.FormatResult(statusId)
        end
        if statusId then
            local name = state.statusNames[statusId]
            if name == nil then
                name = readStaticName(app, "Status", statusId) or false
                state.statusNames[statusId] = name
            end
            App.AddRow(result, index, withName(statusId, name or nil), param, remaining, sourceId)
        end
    end
    return result
end

-- Read calls that return one table, shown as rows by these functions.
local tableReads = {
    getPartyList = { "GetPartyList", listPartyList },
    getCrossRealm = { "GetCrossRealm", listCrossRealm },
    getReadyCheck = { "GetReadyCheck", listReadyCheck },
    getInvitations = { "GetInvitations", listInvitations },
}

-- Actions that need a valid content ID before they run.
local contentIdActions = {
    findMemberByContentId = true, getReadyCheckStatus = true, getInvitationByContentId = true,
    promote = true, kick = true, respondToInvitation = true,
}

-- Commands with their method and arguments.
local commandCalls = {
    promote = function(state) return "Promote", state.contentId end,
    kick = function(state) return "Kick", state.contentId end,
    leaveParty = function() return "LeaveParty" end,
    disbandParty = function() return "DisbandParty" end,
    requestReadyCheck = function() return "RequestReadyCheck" end,
    respondReadyCheck = function(state) return "RespondReadyCheck", state.isReady end,
    respondToInvitation = function(state) return "RespondToInvitation", state.contentId, state.accept end,
}

local function runInvite(app, state)
    -- The name or content ID entered, or your current target without one.
    if state.contentId == "" then
        local target = Target.Get()
        if not target then
            state.lastResult = "Enter a name or content ID, or target a player."
            return
        end
        return runReturns(app, state, "invite", "Invite", target)
    end
    local worldId = exactInteger(state.worldId, 0, 65535)
    if not worldId then
        state.lastResult = "Enter a valid world ID."
        return
    end
    if not state.contentId:find("%D") and not validContentId(state.contentId) then
        state.lastResult = "Enter a name or a decimal content ID."
        return
    end
    runReturns(app, state, "invite", "Invite", state.contentId, worldId > 0 and worldId or nil)
end

function PartyApiExplorer.Execute(app, state, action)
    if action == "monitor" then
        if state.monitoring then
            stopMonitoring(app, state)
        else
            startMonitoring(app, state)
        end
        return
    end
    if contentIdActions[action] and not validContentId(state.contentId) then
        state.lastResult = "Enter a decimal content ID."
        return
    end
    if action == "iterateMembers" then
        state.lastResult = listMembers(app, state)
        return
    end
    if action == "getGroupInfo" then
        local ok, info = call(app, "GetGroupInfo", state.replay)
        if not ok then
            state.lastResult = App.FormatResult(info)
        elseif type(info) ~= "table" then
            state.lastResult = app:ReturnsResult("Party", action, info)
        else
            state.lastResult = fieldsResult(info, { "PartyId", "MemberCount", "PartyLeaderIndex", "IsAlliance",
                "IsSmallGroupAlliance", "AllianceGroupIndices" })
        end
        return
    end
    local memberCalls = {
        getMember = function() return "GetMember", state.memberIndex, state.replay end,
        getAllianceMember = function() return "GetAllianceMember", state.allianceIndex, state.replay end,
        findMemberByContentId = function() return "FindMemberByContentId", state.contentId, state.replay end,
        findMemberByEntityId = function() return "FindMemberByEntityId", state.entityId, state.replay end,
    }
    if memberCalls[action] then
        if action == "findMemberByEntityId" and not exactInteger(state.entityId, 1, 4294967295) then
            state.lastResult = "Enter an entity ID from 1 to 4294967295."
            return
        end
        local ok, member = call(app, memberCalls[action]())
        state.lastResult = ok and memberResult(app, action, member) or App.FormatResult(member)
        return
    end
    local read = tableReads[action]
    if read then
        local ok, snapshot = call(app, read[1])
        if not ok then
            state.lastResult = App.FormatResult(snapshot)
        elseif type(snapshot) ~= "table" then
            state.lastResult = app:ReturnsResult("Party", action, snapshot)
        else
            state.lastResult = read[2](snapshot)
        end
        return
    end
    if action == "getInvitationByContentId" then
        local ok, invitation = call(app, "GetInvitationByContentId", state.contentId)
        if not ok then
            state.lastResult = App.FormatResult(invitation)
        elseif type(invitation) ~= "table" then
            state.lastResult = app:ReturnsResult("Party", action, invitation)
        else
            state.lastResult = fieldsResult(invitation, { "ContentId", "WorldId", "IsCrossWorld", "Name" })
        end
        return
    end
    if action == "getReadyCheckStatus" then
        local ok, status = call(app, "GetReadyCheckStatus", state.contentId)
        state.lastResult = ok and app:ReturnsResult("Party", action, withName(status, readyStatusNames[status])) or App.FormatResult(status)
        return
    end
    if action == "isCrossRealmParty" then return runReturns(app, state, action, "IsCrossRealmParty") end
    if action == "getPrompt" then return runReturns(app, state, action, "GetPrompt") end
    if action == "getDisplayName" then
        local member = state.displaySource == 1 and state.selectedCrossMember or state.selectedMember
        if member == nil then
            state.lastResult = state.displaySource == 1 and "Choose a member in the Cross-Realm section." or
                "Choose a member in the Party section."
            return
        end
        return runReturns(app, state, action, "GetDisplayName", member)
    end
    local member = state.selectedMember
    if action == "getMemberHomeWorldName" or action == "getMemberClassJobName" or action == "getMemberTerritoryName" then
        if not isHandle(member) then state.lastResult = "Choose a party member above."; return end
        local methodName = action == "getMemberHomeWorldName" and "GetMemberHomeWorldName" or
            action == "getMemberClassJobName" and "GetMemberClassJobName" or "GetMemberTerritoryName"
        return runReturns(app, state, action, methodName, member)
    end
    if action == "memberPosition" or action == "memberStatuses" then
        if not isHandle(member) then state.lastResult = "Choose a party member above."; return end
        if action == "memberStatuses" then
            state.lastResult = listStatuses(app, state, member)
            return
        end
        local ok, x, y, z = callMethod(app, member, "GetPosition")
        state.lastResult = ok and app:ReturnsResult("Party", action, x, y, z) or App.FormatResult(x)
        return
    end
    if action == "changeOrder" then
        if state.targetIndex <= state.selectedIndex then
            state.lastResult = "targetIndex must be after selectedIndex."
            return
        end
        return runReturns(app, state, action, "ChangeOrder", state.selectedIndex, state.targetIndex)
    end
    if action == "invite" then return runInvite(app, state) end
    if commandCalls[action] then return runReturns(app, state, action, commandCalls[action](state)) end
    state.lastResult = "Unknown Party action."
end

-- What the rows of a section describe, and the inputs of each call.
local replayInput = { key = "replay", label = "replay", type = "bool", tooltip = "Read the replay roster" }
local rosterSubject = {
    { key = "memberSource", label = "Roster", type = "choice", options = rosterLabels },
    { key = "memberPick", label = "Member", type = "choice", optionsKey = "memberLabels",
        tooltip = "The member the handle rows show; it also fills contentId" },
    replayInput,
}
group.subjects = {
    party = rosterSubject,
    commands = rosterSubject,
    crossRealm = {
        { key = "crossGroupPick", label = "Group", type = "choice", optionsKey = "crossGroupLabels" },
        { key = "crossMemberPick", label = "Member", type = "choice", optionsKey = "crossMemberLabels",
            tooltip = "Fills contentId; GetDisplayName can use it" },
    },
    invitations = {
        { key = "invitationPick", label = "Invitation", type = "choice", optionsKey = "invitationLabels",
            tooltip = "Fills contentId" },
    },
}
group.subjectNote = "subjectNote"
group.monitor = { action = "monitor", stateKey = "monitoring" }

local contentIdInput = { key = "contentId", label = "contentId", type = "text", hint = "Decimal content ID" }
group.inputs = {
    iterateMembers = { replayInput },
    getGroupInfo = { replayInput },
    getMember = { { key = "memberIndex", label = "index", type = "int", tooltip = "1 to 8" }, replayInput },
    getAllianceMember = { { key = "allianceIndex", label = "index", type = "int", tooltip = "1 to 20" }, replayInput },
    findMemberByContentId = { contentIdInput, replayInput },
    findMemberByEntityId = { { key = "entityId", label = "entityId", type = "int" }, replayInput },
    getDisplayName = { { key = "displaySource", label = "member", type = "choice", options = displaySources,
        tooltip = "The member chosen in the Party or the Cross-Realm section" } },
    getReadyCheckStatus = { contentIdInput },
    getInvitationByContentId = { contentIdInput },
    promote = { contentIdInput },
    kick = { contentIdInput },
    respondToInvitation = { contentIdInput, { key = "accept", label = "accept", type = "bool" } },
    invite = {
        { key = "contentId", label = "player", type = "text", hint = "Name or content ID; empty: your target" },
        { key = "worldId", label = "worldId", type = "int",
            tooltip = "Home world; 0: your current world for a name, the player's instance for a content ID" },
    },
    changeOrder = {
        { key = "selectedIndex", label = "selectedIndex", type = "int", tooltip = "1 to 8" },
        { key = "targetIndex", label = "targetIndex", type = "int", tooltip = "A later index, up to 8" },
    },
    respondReadyCheck = { { key = "isReady", label = "isReady", type = "bool" } },
}

function PartyApiExplorer.Dispose(app, state)
    stopMonitoring(app, state)
end

group.create = PartyApiExplorer.Create
group.apply = PartyApiExplorer.Apply
group.refresh = PartyApiExplorer.Refresh
group.execute = PartyApiExplorer.Execute
group.dispose = PartyApiExplorer.Dispose
end
