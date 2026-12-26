# Player

Player reads the local character's state and progression: conditions (mounted, in combat,
in an event), what keeps it from acting, levels and experience per job, item level,
attributes, Grand Company, the chocobo companion, and the revive prompt after death. Most
tasks start with `Player.HasCondition`, `Player.GetBusyReason` and `Player.GetClassJobLevel`;
the player's entity (position, job, HP) is `Entities.GetPlayer()`. Reads return nil while
no character is loaded.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Answer the revive prompt after death

Accept a raise when one is offered, else return to the home point after a wait; only the revive questions are answered.

Changes game state. Uses `Player.GetReviveState`, `Player.GetReviveStateName`, `Player.GetRevivePrompt`, `Player.AnswerRaise`, `Player.AnswerReturnHome`.

```lua
local deadSince = nil

-- Call from OnUpdate. waitMs: how long to wait for a raise before returning home.
local function ReviveStep(waitMs)
    local prompt = Player.GetRevivePrompt() -- nil while no revive question is shown
    if not prompt then
        deadSince = nil
        return
    end
    log("Revive state " .. tostring(Player.GetReviveStateName()) .. " (" .. tostring(Player.GetReviveState()) .. ")")
    if prompt == "AcceptRaise" then
        Player.AnswerRaise(true)
        return
    end
    deadSince = deadSince or MonotonicNow()
    if MonotonicNow() - deadSince > waitMs then
        Player.AnswerReturnHome(true) -- OK: back to the home point; false would keep waiting
    end
end
```

### Check whether the player can act now

The condition or status that blocks commands, the strongest status lock, and the usual conditions a bot checks.

Read-only; needs a character in game. Uses `Player.GetBusyReason`, `Player.GetStatusLock`, `Player.HasCondition`.

```lua
-- nil: the game takes commands. Else a condition name (OccupiedInEvent, BetweenAreas ...)
-- or "LockActions" with the status that locks.
local busy, busyStatus = Player.GetBusyReason()
local lock, lockStatus = Player.GetStatusLock() -- "Actions" (stun, sleep) or "Movement" (bind)
log(string.format("Player: %s; lock %s; mounted %s, in combat %s, carrying %s",
    busy and ("busy: " .. busy .. (busyStatus and (" " .. busyStatus) or "")) or "free to act",
    lock and (lock .. " by status " .. tostring(lockStatus)) or "none",
    tostring(Player.HasCondition("Mounted")), tostring(Player.HasCondition("InCombat")),
    tostring(Player.HasCondition("Carrying"))))
```

### Equip the recommended gear

Ask the game to equip its recommended gear for the current job, then compare the item level on a later update.

Changes game state. Uses `Player.EquipRecommendedGear`, `Player.GetItemLevel`.

```lua
local before = nil

-- Call outside combat and events; the equip completes on a later frame.
local function EquipBest()
    before = Player.GetItemLevel()
    return Player.EquipRecommendedGear()
end

-- On a later update: the change in item level.
local function GearGain()
    local now = Player.GetItemLevel()
    return now and before and (now - before) or nil
end
```

### Read the Free Company's actions

A function that lists the company's running actions with their time left and counts the stored ones, asking the server first.

Changes game state. Uses `Player.GetFreeCompanyActions`, `Player.RequestFreeCompanyActions`, `Player.HasFreeCompanyPermission`, `Player.ExecuteFreeCompanyAction`.

```lua
-- Call it every update until it returns values; nil also without a Free Company.
local function CompanyActions()
    local actions = Player.GetFreeCompanyActions()
    if not actions then
        Player.RequestFreeCompanyActions() -- Pending within a second of the last request
        return nil
    end
    local lines, stored = {}, {}
    for _, active in ipairs(actions.Active) do
        lines[#lines + 1] = string.format("%s, %d min left", GameData.GetCachedRow("CompanyAction", active.Id).Name, active.TimeLeft / 60)
    end
    for _, actionId in ipairs(actions.Stored) do
        stored[actionId] = (stored[actionId] or 0) + 1
    end
    return lines, stored
end

-- Stored actions belong to the company's members, and starting one uses it up.
local EXECUTING_ACTIONS = 13 -- FCAuthority row
local function StartCompanyAction(actionId)
    if not Player.HasFreeCompanyPermission(EXECUTING_ACTIONS) then
        return false, "your rank may not start company actions"
    end
    return Player.ExecuteFreeCompanyAction(actionId)
end
```

### Read the Free Company's tag and credits

A function that returns the tag, credits and your rank, asking the server first.

Changes game state. Uses `Player.GetFreeCompany`, `Player.RequestFreeCompany`.

```lua
-- Call it every update until it returns values; nil also without a Free Company.
local function FreeCompanyDetails()
    local company = Player.GetFreeCompany()
    if company and not company.Tag then
        Player.RequestFreeCompany() -- Pending within a second of the last request
        return nil
    end
    return company and company.Tag, company and company.Credits, company and company.OwnRankName
end
```

### Read the PvP profile

PvP rank, the series level with the claimed rewards, and the Crystalline Conflict and Frontline matches.

Read-only; needs a character in game. Uses `Player.GetPvPProfile`.

```lua
local profile = Player.GetPvPProfile()
if not profile then
    log("PvP profile not received yet")
    return
end
log(string.format("PvP rank %d, %d/%d experience", profile.Rank, profile.RankExperience, profile.RankNeededExperience))
log(string.format("Series %d: level %d, rewards claimed to %d", profile.SeriesId, profile.SeriesRank, profile.SeriesClaimedRank))
local conflict, frontline = profile.CrystallineConflict, profile.Frontline
log(string.format("Crystalline Conflict: %d of %d casual matches won, ranked tier %s",
    conflict.CasualWins, conflict.CasualMatches, conflict.TierName or "none"))
log(string.format("Frontline: %d matches, %d first places", frontline.Matches, frontline.FirstPlaces))
```

### Read the chocobo companion

Whether the chocobo is out, its time left, rank and skills.

Read-only; needs a character in game. Uses `Player.GetCompanion`.

```lua
local companion = Player.GetCompanion()
if not companion then
    log("Companion: not summoned")
    return
end
log(string.format("Companion: %.0f s left, rank %s, defender %s, attacker %s, healer %s%s", companion.TimeLeft or 0,
    tostring(companion.Rank), tostring(companion.DefenderLevel), tostring(companion.AttackerLevel),
    tostring(companion.HealerLevel), companion.Mounted and ", ridden" or ""))
```

### Spend companion skill points and change its barding

Functions that learn the next level of a companion skill and dress the companion.

Changes game state. Uses `Player.GetCompanionDetails`, `Player.LearnCompanionSkill`, `Player.SetCompanionBarding`, `Unlock.IsBardingUnlocked`.

```lua
-- skill: CompanionSkill.Defender, Attacker or Healer. A level costs as many points
-- as its number, and a spent point comes back only with an item.
local function LearnNext(skill)
    local details = Player.GetCompanionDetails()
    if not details or details.SkillPoints == 0 then
        return false, "NoPoints"
    end
    return Player.LearnCompanionSkill(skill) -- Rejected when the points do not reach
end

-- bardingId: BuddyEquip row; 0 takes the slot's barding off.
local function Wear(bardingId)
    if bardingId ~= 0 and not Unlock.IsBardingUnlocked(bardingId) then
        return false, "Locked"
    end
    for _, slot in pairs(CompanionBardingSlot) do
        Player.SetCompanionBarding(slot, bardingId) -- Rejected for a part the set does not have
    end
    return true
end
```

### Summarize the character's progress

Current job level and experience, synced level, item level, highest level, a main attribute, expansion, race, Grand Company and Free Company.

Read-only; needs a character in game. Uses `Player.GetClassJobLevel`, `Player.GetClassJobExp`, `Player.GetClassJobNeededExp`, `Player.GetRestedExp`, `Player.GetSyncedLevel`, `Player.GetItemLevel`, `Player.GetHighestClassJobLevel`, `Player.GetAttribute`, `Player.GetMaxExpansion`, `Player.GetMaxExpansionName`, `Player.GetRace`, `Player.GetGrandCompany`, `Player.GetCurrentGrandCompanyName`, `Player.GetGrandCompanyRank`, `Player.GetFreeCompany`, `Player.GetDesynthesisLevel`.

```lua
local jobId = Entities.GetPlayer().ClassJobId
local VITALITY = 3 -- BaseParam row 3, Vitality: a stable ID
log(string.format("Level %d (synced %s) job %d, %d/%d exp, item level %s, highest level %s, vitality %s",
    Player.GetClassJobLevel(jobId), tostring(Player.GetSyncedLevel()), jobId, Player.GetClassJobExp(jobId),
    Player.GetClassJobNeededExp(jobId), tostring(Player.GetItemLevel()), tostring(Player.GetHighestClassJobLevel()),
    tostring(Player.GetAttribute(VITALITY))))
log("Rested experience left: " .. tostring(Player.GetRestedExp()))
local company = Player.GetGrandCompany() -- 0 when not enlisted
log(string.format("Expansion %s (%s), race %s, %s rank %s", tostring(Player.GetMaxExpansionName()),
    tostring(Player.GetMaxExpansion()), tostring(Player.GetRace()), Player.GetCurrentGrandCompanyName() or "no company",
    company and company > 0 and tostring(Player.GetGrandCompanyRank(company)) or "-"))
local freeCompany = Player.GetFreeCompany() -- nil without one
log("Free Company " .. (freeCompany and string.format("%s, rank %d, estate %s",
    freeCompany.Name, freeCompany.Rank, tostring(freeCompany.HasEstate)) or "none"))
local CARPENTER = 8 -- ClassJob row 8: desynthesis levels exist for crafters only
log("Carpenter desynthesis level " .. tostring(Player.GetDesynthesisLevel(CARPENTER)))
```

## Shown in recipes

- `Player.HasCondition(name)`: Returns the named local-player condition flag, or nil when the condition flags are unavailable. See recipe "Check whether the player can act now".
- `Player.GetCompanion()`: Return the companion handle, or nil while no companion is summoned. See recipe "Read the chocobo companion".
- `Player.GetCompanionDetails()`: See recipe "Spend companion skill points and change its barding".
- `Player.LearnCompanionSkill(skill)`: Learns the next level of a companion skill, up to 10. See recipe "Spend companion skill points and change its barding".
- `Player.SetCompanionBarding(slot, bardingId)`: Puts a barding on the companion. See recipe "Spend companion skill points and change its barding".
- `Player.GetItemLevel()`: See recipe "Equip the recommended gear".
- `Player.GetReviveState()`: See recipe "Answer the revive prompt after death".
- `Player.GetMaxExpansion()`: See recipe "Summarize the character's progress".
- `Player.GetRace()`: See recipe "Summarize the character's progress".
- `Player.GetSyncedLevel()`: See recipe "Summarize the character's progress".
- `Player.GetAttribute(baseParamRowId)`: See recipe "Summarize the character's progress".
- `Player.GetHighestClassJobLevel()`: See recipe "Summarize the character's progress".
- `Player.GetGrandCompanyRank(grandCompanyId)`: See recipe "Summarize the character's progress".
- `Player.GetGrandCompany()`: See recipe "Summarize the character's progress".
- `Player.GetFreeCompany()`: Return the character's own Free Company as a new table. See recipe "Read the Free Company's tag and credits".
- `Player.RequestFreeCompany()`: Ask the server for the own Free Company's details, as opening its window does. See recipe "Read the Free Company's tag and credits".
- `Player.GetFreeCompanyActions()`: The Free Company's running and stored actions, as the server last sent them, as a new table. See recipe "Read the Free Company's actions".
- `Player.RequestFreeCompanyActions()`: Ask the server for the Free Company's actions, as the Actions tab of its window does. See recipe "Read the Free Company's actions".
- `Player.ExecuteFreeCompanyAction(actionId)`: Start a stored action of the Free Company. See recipe "Read the Free Company's actions".
- `Player.HasFreeCompanyPermission(permissionId)`: Whether your rank in the Free Company has a permission. See recipe "Read the Free Company's actions".
- `Player.GetPvPProfile()`: Return the character's PvP profile as a new table. See recipe "Read the PvP profile".
- `Player.EquipRecommendedGear()`: Starts the game's recommended gear calculation; the equip completes on a later frame. See recipe "Equip the recommended gear".
- `Player.GetClassJobExp(classJobId)`: Return a ClassJob's experience through the game's own getter; 0 when the job has no experience slot. See recipe "Summarize the character's progress".
- `Player.GetClassJobNeededExp(classJobId)`: Return the experience a ClassJob needs for its next level. See recipe "Summarize the character's progress".
- `Player.GetRestedExp()`: The rested bonus left, as experience of the current job's level: the light part of the experience bar. See recipe "Summarize the character's progress".
- `Player.GetClassJobLevel(classJobId, synced)`: Return a ClassJob's level through the game's own getter; 0 when the job has no level slot. See recipe "Summarize the character's progress".
- `Player.GetDesynthesisLevel(classJobId)`: Return the desynthesis level for a crafting ClassJob, or nil for other jobs. See recipe "Summarize the character's progress".
- `Player.GetMaxExpansionName()`: See recipe "Summarize the character's progress".
- `Player.GetCurrentGrandCompanyName()`: See recipe "Summarize the character's progress".
- `Player.GetReviveStateName()`: See recipe "Answer the revive prompt after death".
- `Player.GetBusyReason()`: What keeps the player from acting now, or nil when the game takes commands: the condition BetweenAreas, WatchingCutscene, WatchingCutscene78, OccupiedInCutSceneEvent, Occupied, OccupiedInEvent, OccupiedInQuestEvent, OccupiedSummoningBell, BeingMoved, GimmickJump, ClientPath (the game moves the player), LoggingOut or Dead, checked in that order, else "LockActions" while a status locks actions (Player.GetStatusLock). See recipe "Check whether the player can act now".
- `Player.GetStatusLock()`: The strongest lock a status on the player holds now, from its Status row: "Actions" (LockActions: Stun, Sleep, Down for the Count; most also lock movement) or "Movement" (LockMovement only: Bind). See recipe "Check whether the player can act now".
- `Player.GetRevivePrompt(index)`: The revive question the SelectYesno window asks: "Return to <home point>?" after death (ReturnHome; its buttons read OK and Wait) or "Accept Raise from <name>?" (AcceptRaise). See recipe "Answer the revive prompt after death".
- `Player.AnswerReturnHome(returnHome, index)`: Answers "Return to <home point>?" after death: true presses OK (return to the home point), false presses Wait (stay and wait for a raise). See recipe "Answer the revive prompt after death".
- `Player.AnswerRaise(accept, index)`: Accepts or declines a raise ("Accept Raise from <name>?"). See recipe "Answer the revive prompt after death".

## No example yet

- `Player.GetResetTimes()`
- `Player.RequestResetTimes()`: Ask the server for the times of Player.GetResetTimes, as the Timers window does.
- `Player.GetDomanEnclave()`: The weekly donations of the Doman Enclave.
- `Player.GetSquadron()`: The Adventurer Squadron of the character's Grand Company.
- `Player.GetInteractionState()`: How far an interaction of the player got, by the test the game itself makes before it starts another: "Dismounting" (an interaction waits until the player is off the mount), "Selecting" (the game's own list of an object's events, such as an NPC's quests, is open or opening; it sets no condition), "Starting" (the game sent an event start and the server has not answered), "Running" (an event runs: a talk, a menu, a shop, a cutscene's event).
