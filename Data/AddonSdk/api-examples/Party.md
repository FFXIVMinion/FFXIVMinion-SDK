# Party

Party reads the party and alliance roster (slots with job, level, HP, statuses and position),
raid positions (MT, OT, H1 ...), the game's party list, cross-realm groups, the ready check and
invitations, and sends party commands (invite, promote, kick, leave, ready check). Member handles
name a slot, not a character: compare `ContentId` (exact decimal text) when you keep one. Most
tasks start with `Party.IterateMembers()`; alone, the roster is empty. Duty Support and Trust
allies are not party members here (Combat's party helpers count them).

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Invite, promote, kick and leave

Functions that invite a player, accept an invitation, promote or kick a member with the confirmation, accept a teleport offer, reorder the list, leave and disband.

Changes game state. Uses `Party.Invite`, `Party.RespondToInvitation`, `Party.Promote`, `Party.AnswerPromote`, `Party.Kick`, `Party.AnswerKick`, `Party.AnswerTeleportOffer`, `Party.ChangeOrder`, `Party.LeaveParty`, `Party.DisbandParty`, `Party.GetPrompt`.

```lua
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
end
```

### List the party members

Each member with name, job, level, HP, home world, zone, position and first status, the group's leader and size, and a lookup of yourself.

Read-only; needs a character in game. Uses `Party.IterateMembers`, `Party.GetMember`, `Party.GetGroupInfo`, `Party.GetDisplayName`, `Party.GetMemberClassJobName`, `Party.GetMemberHomeWorldName`, `Party.GetMemberTerritoryName`, `Api.PartyMember:GetPosition`, `Api.PartyMember:GetStatusAt`, `Party.FindMemberByEntityId`, `Party.FindMemberByContentId`.

```lua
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
    tostring(first and first.ContentId and Party.FindMemberByContentId(first.ContentId) ~= nil)))
```

### Read raid positions and the party list

MT, OT, H1 ... with names, your own position, the game's party list order, cross-realm groups and the alliance slots.

Read-only; needs a party with another player. Uses `Party.GetPositions`, `Party.GetPositionOf`, `Party.GetPartyList`, `Party.IsCrossRealmParty`, `Party.GetCrossRealm`, `Party.IterateAllianceMembers`, `Party.GetAllianceMember`.

```lua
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
    tostring(Party.GetAllianceMember(1) ~= nil)))
```

### Read the ready check, invitations and party questions

Whether a ready check runs and each member's answer, open invitations, and which party question the Yes/No window asks.

Read-only; needs a character in game. Uses `Party.GetReadyCheck`, `Party.GetReadyCheckStatus`, `Party.GetInvitations`, `Party.GetInvitationByContentId`, `Party.GetPrompt`.

```lua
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
    tostring(Party.GetPrompt())))
```

### Run a ready check

Functions that start a ready check, answer one, and close the result window afterwards.

Changes game state. Uses `Party.RequestReadyCheck`, `Party.RespondReadyCheck`, `Party.CloseReadyCheck`, `Party.GetReadyCheck`.

```lua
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
end
```

## Shown in recipes

- `Api.PartyMember:GetPosition()`: Returns nil values when the game does not report this member's position. See recipe "List the party members".
- `Api.PartyMember:GetStatusAt(index)`: See recipe "List the party members".
- `Party.IterateMembers(replay)`: Use directly in a for loop: for slot, member in Party.IterateMembers() do ... end The occupied party slots 1 to 8; the slot is the one GetMember takes. See recipe "List the party members".
- `Party.IterateAllianceMembers(replay)`: Use directly in a for loop: for slot, member in Party.IterateAllianceMembers() do ... end The occupied alliance slots 1 to 20; the slot is the one GetAllianceMember takes. See recipe "Read raid positions and the party list".
- `Party.GetMember(index, replay)`: Return the handle for one party slot, or nil when the slot is empty. See recipe "List the party members".
- `Party.GetAllianceMember(index, replay)`: Return the handle for one alliance slot, or nil when the slot is inactive. See recipe "Read raid positions and the party list".
- `Party.GetGroupInfo(replay)`: Return party IDs and alliance flags, or nil when unavailable. See recipe "List the party members".
- `Party.GetCrossRealm()`: Return the cross-realm group and members, or nil when unavailable. See recipe "Read raid positions and the party list".
- `Party.GetPartyList()`: Return the game's party list entries, or nil when unavailable. See recipe "Read raid positions and the party list".
- `Party.GetPositions()`: Raid positions: tanks become MT and OT, healers H1 and H2, DPS D1 to D4, each in the game's party list order (the order players set with the party list sort). See recipe "Read raid positions and the party list".
- `Party.GetPositionOf(entityId)`: Position name of a party member's entity ID, or nil. See recipe "Read raid positions and the party list".
- `Party.GetReadyCheck()`: Return the current ready check, or nil when unavailable. See recipe "Read the ready check, invitations and party questions".
- `Party.GetInvitations()`: Return current invitations, or nil when unavailable. See recipe "Read the ready check, invitations and party questions".
- `Party.IsCrossRealmParty()`: Return whether the current party is cross-realm, or nil when unavailable. See recipe "Read raid positions and the party list".
- `Party.ChangeOrder(selectedIndex, targetIndex)`: Move a party-list entry down to a later position. See recipe "Invite, promote, kick and leave".
- `Party.LeaveParty()`: Request leaving the current party. See recipe "Invite, promote, kick and leave".
- `Party.DisbandParty()`: Request disbanding the current party. See recipe "Invite, promote, kick and leave".
- `Party.RequestReadyCheck()`: Start the game's ready check. See recipe "Run a ready check".
- `Party.RespondReadyCheck(isReady)`: Send your ready-check response. See recipe "Run a ready check".
- `Party.CloseReadyCheck(index)`: Presses Close in the ready-check result window (ReadyCheck), which stays open on the screen of the player who started the check. See recipe "Run a ready check".
- `Party.GetDisplayName(member)`: Return the displayed name of a member handle or a cross-realm member. See recipe "List the party members".
- `Party.FindMemberByContentId(contentId, replay)`: Find a party or alliance member handle by exact ContentId. See recipe "List the party members".
- `Party.FindMemberByEntityId(entityId, replay)`: Find a party or alliance member handle by entity ID. See recipe "List the party members".
- `Party.GetMemberHomeWorldName(member)`: Return a member's cached home world name. See recipe "List the party members".
- `Party.GetMemberClassJobName(member)`: Return a member's cached ClassJob name. See recipe "List the party members".
- `Party.GetMemberTerritoryName(member)`: Return a member's cached territory name. See recipe "List the party members".
- `Party.Promote(contentId)`: Open the game's promote confirmation for a member of your own party, or of your own cross-realm group; answer it with Party.AnswerPromote. See recipe "Invite, promote, kick and leave".
- `Party.Kick(contentId)`: Open the game's kick confirmation for a member of your own party, or of your own cross-realm group; answer it with Party.AnswerKick. See recipe "Invite, promote, kick and leave".
- `Party.Invite(player, worldId)`: Invite a player to your party. See recipe "Invite, promote, kick and leave".
- `Party.GetPrompt(index)`: The party question the SelectYesno window asks: "Join <name>'s party?" (Invitation), "Promote <name> to party leader?" (Promote, opened by Party.Promote), "Kick <name> from party?" (Kick, opened by Party.Kick) or another player's "Accept Teleport to <aetheryte>?" (TeleportOffer). See recipe "Invite, promote, kick and leave".
- `Party.AnswerPromote(yes, index)`: Answers the "Promote <name> to party leader?" question; another SelectYesno question is not answered. See recipe "Invite, promote, kick and leave".
- `Party.AnswerKick(yes, index)`: Answers the "Kick <name> from party?" question; another SelectYesno question is not answered. See recipe "Invite, promote, kick and leave".
- `Party.AnswerTeleportOffer(yes, index)`: Answers another player's "Accept Teleport to <aetheryte>?" offer; another SelectYesno question is not answered. See recipe "Invite, promote, kick and leave".
- `Party.GetReadyCheckStatus(contentId)`: Return a member's current ready-check status. See recipe "Read the ready check, invitations and party questions".
- `Party.GetInvitationByContentId(contentId)`: Return a current invitation by ContentId. See recipe "Read the ready check, invitations and party questions".
- `Party.RespondToInvitation(contentId, accept)`: Accept or decline the invitation from one ContentId. See recipe "Invite, promote, kick and leave".
