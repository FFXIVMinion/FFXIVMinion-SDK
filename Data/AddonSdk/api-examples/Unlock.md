# Unlock

Unlock answers the character's unlock and completion checks the game keeps as bits: challenge
log, recipe books, orchestrion rolls, sightseeing log, glasses, Triple Triad cards, bardings,
folklore tomes, aether currents, the spearfishing log, unlock links and quests, and the game's
own unlock conditions (`Unlock.CheckCondition` with an `UnlockConditionType`). Achievements come
from the server and only when asked (`Unlock.RequestAchievements`). Checks return nil
while no character is loaded and raise for an ID outside the game's storage. Quests themselves are
in Quest, items in Inventory.IsItemObtained.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check collection and log unlocks

One check of each kind: challenge log, recipe book, orchestrion, sightseeing, glasses, card, barding, folklore tomes, aether currents, spearfishing log, a mount condition and an unlock link.

Read-only; needs a character in game. Uses `Unlock.IsChallengeLogComplete`, `Unlock.IsSecretRecipeBookUnlocked`, `Unlock.IsOrchestrionRollUnlocked`, `Unlock.IsAdventureComplete`, `Unlock.IsGlassesUnlocked`, `Unlock.IsTripleTriadCardUnlocked`, `Unlock.IsBardingUnlocked`, `Unlock.IsMinerFolkloreTomeUnlocked`, `Unlock.IsBotanistFolkloreTomeUnlocked`, `Unlock.IsFishingFolkloreTomeUnlocked`, `Unlock.IsAetherCurrentZoneComplete`, `Unlock.IsAetherCurrentUnlocked`, `Unlock.IsSpearfishingNotebookUnlocked`, `Unlock.CheckCondition`, `Unlock.IsLinkOrQuestComplete`, `Unlock.GetAdventurePlaceName`, `Unlock.GetAdventureWeatherName`.

```lua
-- Mount 1 is the Company Chocobo, given by the Grand Company; AlwaysTrue answers true for every character.
log(string.format("Company Chocobo: %s, always true: %s", tostring(Unlock.CheckCondition(UnlockConditionType.MountUnlocked, 1)),
    tostring(Unlock.CheckCondition(UnlockConditionType.AlwaysTrue, 0))))
log(string.format("Challenge log 1 %s, recipe book 0 %s, orchestrion 1 %s, glasses 1 %s, card 1 %s, barding 1 %s",
    tostring(Unlock.IsChallengeLogComplete(1)), tostring(Unlock.IsSecretRecipeBookUnlocked(0)),
    tostring(Unlock.IsOrchestrionRollUnlocked(1)), tostring(Unlock.IsGlassesUnlocked(1)),
    tostring(Unlock.IsTripleTriadCardUnlocked(1)), tostring(Unlock.IsBardingUnlocked(1))))
log(string.format("Folklore 0: miner %s botanist %s fisher %s; aether zone 1 %s, first current %s; spearfishing area 1 %s",
    tostring(Unlock.IsMinerFolkloreTomeUnlocked(0)), tostring(Unlock.IsBotanistFolkloreTomeUnlocked(0)),
    tostring(Unlock.IsFishingFolkloreTomeUnlocked(0)), tostring(Unlock.IsAetherCurrentZoneComplete(1)),
    tostring(Unlock.IsAetherCurrentUnlocked(2818048)), tostring(Unlock.IsSpearfishingNotebookUnlocked(1))))
-- The sightseeing bit index and the Adventure row are separate numbers.
log(string.format("Sightseeing bit 0 %s; Adventure row 2162688 at %s in %s weather; unlock link 1 %s",
    tostring(Unlock.IsAdventureComplete(0)), tostring(Unlock.GetAdventurePlaceName(2162688)),
    tostring(Unlock.GetAdventureWeatherName(2162688)), tostring(Unlock.IsLinkOrQuestComplete(1))))
```

### Read an achievement and its progress

A function to call every update: it asks the server for the list and one achievement's progress, and returns them once they arrived.

Changes game state. Uses `Unlock.IsAchievementComplete`, `Unlock.RequestAchievements`, `Unlock.GetAchievementProgress`, `Unlock.RequestAchievementProgress`.

```lua
-- achievementId: an Achievement row. Returns nil until the server answered, then
-- true, or false with the current and the needed number.
local function ReadAchievement(achievementId)
    local complete = Unlock.IsAchievementComplete(achievementId)
    if complete == nil then
        Unlock.RequestAchievements() -- Pending while the answer is on its way
        return nil
    end
    if complete then
        return true
    end
    -- The game keeps one answer only: read one achievement at a time.
    local current, needed = Unlock.GetAchievementProgress(achievementId)
    if not current then
        Unlock.RequestAchievementProgress(achievementId)
        return nil
    end
    return false, current, needed
end
```

## Shown in recipes

- `Unlock.IsChallengeLogComplete(rowId)`: ContentsNote completion bit. See recipe "Check collection and log unlocks".
- `Unlock.IsAchievementComplete(achievementId)`: Whether an achievement is earned. See recipe "Read an achievement and its progress".
- `Unlock.RequestAchievements()`: Asks the server for the list of earned achievements, as opening the game's Achievements window does. See recipe "Read an achievement and its progress".
- `Unlock.GetAchievementProgress(achievementId)`: Progress of an achievement. See recipe "Read an achievement and its progress".
- `Unlock.RequestAchievementProgress(achievementId)`: Asks the server for the progress of one achievement, as selecting it in the Achievements window does. See recipe "Read an achievement and its progress".
- `Unlock.IsSecretRecipeBookUnlocked(bookId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsOrchestrionRollUnlocked(rollId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsAdventureComplete(bitIndex)`: Checks a zero-based Adventure completion bit, 0 to 343. See recipe "Check collection and log unlocks".
- `Unlock.IsGlassesUnlocked(glassesId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsTripleTriadCardUnlocked(cardId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsBardingUnlocked(buddyEquipId)`: See recipe "Spend companion skill points and change its barding" in `Player.md`.
- `Unlock.CheckCondition(conditionType, value)`: Dispatches one game unlock condition. See recipe "Check collection and log unlocks".
- `Unlock.IsLinkOrQuestComplete(id, minSequence, allowNewGamePlusBypass)`: Checks an unlock link below 0x10000, or a quest at or above it. See recipe "Check collection and log unlocks".
- `Unlock.IsMinerFolkloreTomeUnlocked(bitIndex)`: Folklore tome bits, one bitset per gathering class. See recipe "Check collection and log unlocks".
- `Unlock.IsBotanistFolkloreTomeUnlocked(bitIndex)`: See recipe "Check collection and log unlocks".
- `Unlock.IsFishingFolkloreTomeUnlocked(bitIndex)`: See recipe "Check collection and log unlocks".
- `Unlock.IsAetherCurrentZoneComplete(rowId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsAetherCurrentUnlocked(rowId)`: See recipe "Check collection and log unlocks".
- `Unlock.IsSpearfishingNotebookUnlocked(notebookId)`: Spearfishing log area. See recipe "Check collection and log unlocks".
- `Unlock.GetAdventurePlaceName(rowId)`: Return the place name linked by an Adventure row. See recipe "Check collection and log unlocks".
- `Unlock.GetAdventureWeatherName(rowId)`: Return the weather name linked by an Adventure row. See recipe "Check collection and log unlocks".
