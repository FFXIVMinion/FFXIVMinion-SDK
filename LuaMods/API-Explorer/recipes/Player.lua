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
        uses = { "Player.GetClassJobLevel", "Player.GetClassJobExp", "Player.GetClassJobNeededExp", "Player.GetRestedExp", "Player.GetSyncedLevel",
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
log("Rested experience left: " .. tostring(Player.GetRestedExp()))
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
        id = "FreeCompanyDetails",
        title = "Read the Free Company's tag and credits",
        summary = "A function that returns the tag, credits and your rank, asking the server first.",
        uses = { "Player.GetFreeCompany", "Player.RequestFreeCompany" },
        example = [[
-- Call it every update until it returns values; nil also without a Free Company.
local function FreeCompanyDetails()
    local company = Player.GetFreeCompany()
    if company and not company.Tag then
        Player.RequestFreeCompany() -- Pending within a second of the last request
        return nil
    end
    return company and company.Tag, company and company.Credits, company and company.OwnRankName
end]],
    },
    {
        id = "FreeCompanyActions",
        title = "Read the Free Company's actions",
        summary = "A function that lists the company's running actions with their time left and counts the stored ones, asking the server first.",
        uses = { "Player.GetFreeCompanyActions", "Player.RequestFreeCompanyActions", "Player.HasFreeCompanyPermission",
            "Player.ExecuteFreeCompanyAction" },
        example = [[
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
end]],
    },
    {
        id = "PvPProfile",
        title = "Read the PvP profile",
        summary = "PvP rank, the series level with the claimed rewards, and the Crystalline Conflict and Frontline matches.",
        uses = { "Player.GetPvPProfile" },
        safe = true,
        needs = "character",
        expect = "^PvP ",
        example = [[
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
log(string.format("Frontline: %d matches, %d first places", frontline.Matches, frontline.FirstPlaces))]],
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
    {
        id = "CompanionCare",
        title = "Spend companion skill points and change its barding",
        summary = "Functions that learn the next level of a companion skill and dress the companion.",
        uses = { "Player.GetCompanionDetails", "Player.LearnCompanionSkill", "Player.SetCompanionBarding",
            "Unlock.IsBardingUnlocked" },
        example = [[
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
end]],
    },
})
end
