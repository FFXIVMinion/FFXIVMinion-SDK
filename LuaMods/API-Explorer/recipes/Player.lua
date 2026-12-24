-- Player recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Gear changes and revive answers are functions
-- you call.
do
ApiExplorerRegistry.AddRecipes("Player", [[
Player reads the local character's state and progression: conditions (mounted, in combat,
in an event), what keeps it from acting, levels and experience per job, item level,
attributes, Grand Company, the chocobo companion, and the revive prompt after death. Most
tasks start with `Player.HasCondition`, `Player.GetBusyReason` and `Player.GetClassJobLevel`;
the player's entity (position, job, HP) is `Entities.GetPlayer()`. Reads return nil while
no character is loaded.]], {
    {
        id = "CanAct",
        title = "Check whether the player can act now",
        summary = "The condition or status that blocks commands, the strongest status lock, and the usual conditions a bot checks.",
        uses = { "Player.GetBusyReason", "Player.GetStatusLock", "Player.HasCondition" },
        safe = true,
        needs = "character",
        expect = "^Player: ",
        example = [[
-- nil: the game takes commands. Else a condition name (OccupiedInEvent, BetweenAreas ...)
-- or "LockActions" with the status that locks.
local busy, busyStatus = Player.GetBusyReason()
local lock, lockStatus = Player.GetStatusLock() -- "Actions" (stun, sleep) or "Movement" (bind)
log(string.format("Player: %s; lock %s; mounted %s, in combat %s, carrying %s",
    busy and ("busy: " .. busy .. (busyStatus and (" " .. busyStatus) or "")) or "free to act",
    lock and (lock .. " by status " .. tostring(lockStatus)) or "none",
    tostring(Player.HasCondition("Mounted")), tostring(Player.HasCondition("InCombat")),
    tostring(Player.HasCondition("Carrying"))))]],
    },
    {
        id = "Progress",
        title = "Summarize the character's progress",
        summary = "Current job level and experience, synced level, item level, highest level, a main attribute, expansion, race, Grand Company and Free Company.",
        uses = { "Player.GetClassJobLevel", "Player.GetClassJobExp", "Player.GetClassJobNeededExp", "Player.GetSyncedLevel",
            "Player.GetItemLevel", "Player.GetHighestClassJobLevel", "Player.GetAttribute", "Player.GetMaxExpansion",
            "Player.GetMaxExpansionName", "Player.GetRace", "Player.GetGrandCompany", "Player.GetCurrentGrandCompanyName",
            "Player.GetGrandCompanyRank", "Player.GetFreeCompany", "Player.GetDesynthesisLevel" },
        safe = true,
        needs = "character",
        expect = "^Level %d+ ",
        example = [[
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
log("Carpenter desynthesis level " .. tostring(Player.GetDesynthesisLevel(CARPENTER)))]],
    },
    {
        id = "Companion",
        title = "Read the chocobo companion",
        summary = "Whether the chocobo is out, its time left, rank and skills.",
        uses = { "Player.GetCompanion" },
        safe = true,
        needs = "character",
        expect = "^Companion: ",
        example = [[
local companion = Player.GetCompanion()
if not companion then
    log("Companion: not summoned")
    return
end
log(string.format("Companion: %.0f s left, rank %s, defender %s, attacker %s, healer %s%s", companion.TimeLeft or 0,
    tostring(companion.Rank), tostring(companion.DefenderLevel), tostring(companion.AttackerLevel),
    tostring(companion.HealerLevel), companion.Mounted and ", ridden" or ""))]],
    },
    {
        id = "Revive",
        title = "Answer the revive prompt after death",
        summary = "Accept a raise when one is offered, else return to the home point after a wait; only the revive questions are answered.",
        uses = { "Player.GetReviveState", "Player.GetReviveStateName", "Player.GetRevivePrompt", "Player.AnswerRaise",
            "Player.AnswerReturnHome" },
        example = [[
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
end]],
    },
    {
        id = "RecommendedGear",
        title = "Equip the recommended gear",
        summary = "Ask the game to equip its recommended gear for the current job, then compare the item level on a later update.",
        uses = { "Player.EquipRecommendedGear", "Player.GetItemLevel" },
        example = [[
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
end]],
    },
})
end
