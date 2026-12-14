-- Party recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Invites, kicks, ready checks and answers are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Party", [[
Party reads the party and alliance roster (slots with job, level, HP, statuses and position),
raid positions (MT, OT, H1 ...), the game's party list, cross-realm groups, the ready check and
invitations, and sends party commands (invite, promote, kick, leave, ready check). Member handles
name a slot, not a character: compare `ContentId` (exact decimal text) when you keep one. Most
tasks start with `Party.IterateMembers()`; alone, the roster is empty. Duty Support and Trust
allies are not party members here (Combat's party helpers count them).]], {
    {
        id = "Roster",
        title = "List the party members",
        summary = "Each member with name, job, level, HP, home world, zone, position and first status, the group's leader and size, and a lookup of yourself.",
        uses = { "Party.IterateMembers", "Party.GetMember", "Party.GetGroupInfo", "Party.GetDisplayName",
            "Party.GetMemberClassJobName", "Party.GetMemberHomeWorldName", "Party.GetMemberTerritoryName",
            "Api.PartyMember:GetPosition", "Api.PartyMember:GetStatusAt", "Party.FindMemberByEntityId",
            "Party.FindMemberByContentId" },
        safe = true,
        needs = "character",
        expect = "^Party: %d+ members",
        example = [[
local info = Party.GetGroupInfo()
local lines = {}
for slot, member in Party.IterateMembers() do
    local x, _, z = member:GetPosition()
    local statusId = (member.StatusCount or 0) > 0 and member:GetStatusAt(1) or nil
    lines[#lines + 1] = string.format("%d %s %s %d HP %d/%d from %s in %s at %.0f, %.0f, status %s%s", slot,
        Party.GetDisplayName(member) or "?", Party.GetMemberClassJobName(member) or "?", member.Level or 0, member.Hp or 0,
        member.MaxHp or 0, Party.GetMemberHomeWorldName(member) or "?", Party.GetMemberTerritoryName(member) or "?", x or 0,
        z or 0, tostring(statusId), member.IsPartyLeader and " (leader)" or "")
end
log(string.format("Party: %d members%s %s", #lines, info and info.IsAlliance and " in an alliance" or "",
    table.concat(lines, "; ")))
local me = Party.FindMemberByEntityId(Entities.GetPlayer().ObjectId)
local first = Party.GetMember(1)
log(string.format("My slot %s; slot 1 found by ContentId: %s", tostring(me and me.Index),
    tostring(first and first.ContentId and Party.FindMemberByContentId(first.ContentId) ~= nil)))]],
    },
    {
        id = "RaidPositions",
        title = "Read raid positions and the party list",
        summary = "MT, OT, H1 ... with names, your own position, the game's party list order, cross-realm groups and the alliance slots.",
        uses = { "Party.GetPositions", "Party.GetPositionOf", "Party.GetPartyList", "Party.IsCrossRealmParty",
            "Party.GetCrossRealm", "Party.IterateAllianceMembers", "Party.GetAllianceMember" },
        safe = true,
        needs = "party",
        expect = "^Positions: ",
        example = [[
local positions = Party.GetPositions() or {}
local names = {}
for _, key in ipairs({ "MT", "OT", "H1", "H2", "D1", "D2", "D3", "D4" }) do
    if positions[key] then
        names[#names + 1] = key .. " " .. positions[key].Name
    end
end
log(string.format("Positions: %s; mine %s", table.concat(names, ", "),
    tostring(Party.GetPositionOf(Entities.GetPlayer().ObjectId))))
local list = Party.GetPartyList() or {}
local crossRealm = Party.GetCrossRealm()
local alliance = 0
for _ in Party.IterateAllianceMembers() do
    alliance = alliance + 1
end
log(string.format("Party list %d entries, cross-realm %s (%s groups), %d alliance members, alliance slot 1 %s", #list,
    tostring(Party.IsCrossRealmParty()), tostring(crossRealm and crossRealm.GroupCount), alliance,
    tostring(Party.GetAllianceMember(1) ~= nil)))]],
    },
    {
        id = "ChecksAndInvites",
        title = "Read the ready check, invitations and party questions",
        summary = "Whether a ready check runs and each member's answer, open invitations, and which party question the Yes/No window asks.",
        uses = { "Party.GetReadyCheck", "Party.GetReadyCheckStatus", "Party.GetInvitations", "Party.GetInvitationByContentId",
            "Party.GetPrompt" },
        safe = true,
        needs = "character",
        expect = "^Ready check: ",
        example = [[
local check = Party.GetReadyCheck()
local answers = {}
for _, entry in ipairs(check and check.Entries or {}) do
    answers[#answers + 1] = entry.ContentId .. "=" .. tostring(Party.GetReadyCheckStatus(entry.ContentId))
end
log(string.format("Ready check: active %s, awaiting my answer %s; %s", tostring(check and check.IsActive),
    tostring(check and check.IsAwaitingResponse), table.concat(answers, ", ")))
local invitations = Party.GetInvitations()
local first = invitations and invitations.Entries[1]
log(string.format("Invitations: %d%s; party question: %s", invitations and #invitations.Entries or 0,
    first and (" from " .. first.Name .. ", found again " .. tostring(Party.GetInvitationByContentId(first.ContentId) ~= nil)) or "",
    tostring(Party.GetPrompt())))]],
    },
    {
        id = "PartyCommands",
        title = "Invite, promote, kick and leave",
        summary = "Functions that invite a player, accept an invitation, promote or kick a member with the confirmation, accept a teleport offer, reorder the list, leave and disband.",
        uses = { "Party.Invite", "Party.RespondToInvitation", "Party.Promote", "Party.AnswerPromote", "Party.Kick",
            "Party.AnswerKick", "Party.AnswerTeleportOffer", "Party.ChangeOrder", "Party.LeaveParty", "Party.DisbandParty",
            "Party.GetPrompt" },
        example = [[
-- A player near you by entity, or anyone by name and home world (World row ID).
local function InviteByName(name, homeWorldId)
    return Party.Invite(name, homeWorldId)
end

local function AcceptInvitation(contentId)
    return Party.RespondToInvitation(contentId, true)
end

-- Promote and Kick open the game's confirmation; answer it in a later update.
local function PromoteStep(contentId)
    if Party.GetPrompt() == "Promote" then
        return Party.AnswerPromote(true)
    end
    return Party.Promote(contentId)
end

local function KickStep(contentId)
    if Party.GetPrompt() == "Kick" then
        return Party.AnswerKick(true)
    end
    return Party.Kick(contentId)
end

-- Another player's "Accept Teleport to ...?": yes teleports to them.
local function AcceptTeleportOffer()
    return Party.AnswerTeleportOffer(true)
end

-- Indexes are Party.GetPartyList positions; moves an entry down.
local function MoveDown(listIndex)
    return Party.ChangeOrder(listIndex, listIndex + 1)
end

local function LeaveOrDisband(isLeader)
    if isLeader then
        return Party.DisbandParty()
    end
    return Party.LeaveParty()
end]],
    },
    {
        id = "ReadyCheckCommands",
        title = "Run a ready check",
        summary = "Functions that start a ready check, answer one, and close the result window afterwards.",
        uses = { "Party.RequestReadyCheck", "Party.RespondReadyCheck", "Party.CloseReadyCheck", "Party.GetReadyCheck" },
        example = [[
local function StartReadyCheck()
    return Party.RequestReadyCheck()
end

local function AnswerReady()
    local check = Party.GetReadyCheck()
    if check and check.IsAwaitingResponse then
        return Party.RespondReadyCheck(true)
    end
    return false, "no question"
end

-- The starter's result window stays open; close it when done.
local function CloseResult()
    return Party.CloseReadyCheck()
end]],
    },
})
end
