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

### Summarize the character's progress

Current job level and experience, synced level, item level, highest level, a main attribute, expansion, race, Grand Company and Free Company.

Read-only; needs a character in game. Uses `Player.GetClassJobLevel`, `Player.GetClassJobExp`, `Player.GetClassJobNeededExp`, `Player.GetSyncedLevel`, `Player.GetItemLevel`, `Player.GetHighestClassJobLevel`, `Player.GetAttribute`, `Player.GetMaxExpansion`, `Player.GetMaxExpansionName`, `Player.GetRace`, `Player.GetGrandCompany`, `Player.GetCurrentGrandCompanyName`, `Player.GetGrandCompanyRank`, `Player.GetFreeCompany`, `Player.GetDesynthesisLevel`.

```lua
local jobId = Entities.GetPlayer().ClassJobId
local VITALITY = 3 -- BaseParam row 3, Vitality: a stable ID
log(string.format("Level %d (synced %s) job %d, %d/%d exp, item level %s, highest level %s, vitality %s",
    Player.GetClassJobLevel(jobId), tostring(Player.GetSyncedLevel()), jobId, Player.GetClassJobExp(jobId),
    Player.GetClassJobNeededExp(jobId), tostring(Player.GetItemLevel()), tostring(Player.GetHighestClassJobLevel()),
    tostring(Player.GetAttribute(VITALITY))))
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
- `Player.GetItemLevel()`: See recipe "Equip the recommended gear".
- `Player.GetReviveState()`: See recipe "Answer the revive prompt after death".
- `Player.GetMaxExpansion()`: See recipe "Summarize the character's progress".
- `Player.GetRace()`: See recipe "Summarize the character's progress".
- `Player.GetSyncedLevel()`: See recipe "Summarize the character's progress".
- `Player.GetAttribute(baseParamRowId)`: See recipe "Summarize the character's progress".
- `Player.GetHighestClassJobLevel()`: See recipe "Summarize the character's progress".
- `Player.GetGrandCompanyRank(grandCompanyId)`: See recipe "Summarize the character's progress".
- `Player.GetGrandCompany()`: See recipe "Summarize the character's progress".
- `Player.GetFreeCompany()`: Return the character's own Free Company as a new table. See recipe "Summarize the character's progress".
- `Player.EquipRecommendedGear()`: Starts the game's recommended gear calculation; the equip completes on a later frame. See recipe "Equip the recommended gear".
- `Player.GetClassJobExp(classJobId)`: Return a ClassJob's experience through the game's own getter; 0 when the job has no experience slot. See recipe "Summarize the character's progress".
- `Player.GetClassJobNeededExp(classJobId)`: Return the experience a ClassJob needs for its next level. See recipe "Summarize the character's progress".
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

- `Player.GetInteractionState()`: How far an interaction of the player got, by the test the game itself makes before it starts another: "Dismounting" (an interaction waits until the player is off the mount), "Selecting" (the game's own list of an object's events, such as an NPC's quests, is open or opening; it sets no condition), "Starting" (the game sent an event start and the server has not answered), "Running" (an event runs: a talk, a menu, a shop, a cutscene's event).
