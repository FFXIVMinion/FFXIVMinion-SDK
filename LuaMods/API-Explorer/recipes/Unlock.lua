-- Unlock and Overlay recipes: several calls doing one task, for the Recipes
-- sections and the generated api-examples files. Timed overlay shapes are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Unlock", [[
Unlock answers the character's unlock and completion checks the game keeps as bits: challenge
log, recipe books, orchestrion rolls, sightseeing log, glasses, Triple Triad cards, bardings,
folklore tomes, aether currents, the spearfishing log, unlock links and quests, and the game's
own unlock conditions (`Unlock.CheckCondition` with an `UnlockConditionType`). Achievements come
from the server and only when asked (`Unlock.RequestAchievements`). Checks return nil
while no character is loaded and raise for an ID outside the game's storage. Quests themselves are
in Quest, items in Inventory.IsItemObtained.]], {
    {
        id = "Collections",
        title = "Check collection and log unlocks",
        summary = "One check of each kind: challenge log, recipe book, orchestrion, sightseeing, glasses, card, barding, folklore tomes, aether currents, spearfishing log, a mount condition and an unlock link.",
        uses = { "Unlock.IsChallengeLogComplete", "Unlock.IsSecretRecipeBookUnlocked", "Unlock.IsOrchestrionRollUnlocked",
            "Unlock.IsAdventureComplete", "Unlock.IsGlassesUnlocked", "Unlock.IsTripleTriadCardUnlocked",
            "Unlock.IsBardingUnlocked", "Unlock.IsMinerFolkloreTomeUnlocked", "Unlock.IsBotanistFolkloreTomeUnlocked",
            "Unlock.IsFishingFolkloreTomeUnlocked", "Unlock.IsAetherCurrentZoneComplete", "Unlock.IsAetherCurrentUnlocked",
            "Unlock.IsSpearfishingNotebookUnlocked", "Unlock.CheckCondition", "Unlock.IsLinkOrQuestComplete",
            "Unlock.GetAdventurePlaceName", "Unlock.GetAdventureWeatherName" },
        safe = true,
        needs = "character",
        expect = "^Company Chocobo: %a+, always true: true",
        example = [[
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
    tostring(Unlock.GetAdventureWeatherName(2162688)), tostring(Unlock.IsLinkOrQuestComplete(1))))]],
    },
    {
        id = "Achievements",
        title = "Read an achievement and its progress",
        summary = "A function to call every update: it asks the server for the list and one achievement's progress, and returns them once they arrived.",
        uses = { "Unlock.IsAchievementComplete", "Unlock.RequestAchievements",
            "Unlock.GetAchievementProgress", "Unlock.RequestAchievementProgress" },
        example = [[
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
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Overlay", [[
Overlay draws in the 3D world: lines, arrows, circles, donuts, cones, rectangles, text and labels
at world positions or on entities. Frame shapes (`Overlay.Circle` ...) last one update, so call
them every update; timed shapes (`Overlay.SetShape`) stay until they expire and follow uneven
ground. It also projects between the world and the screen and reads the world point under the
mouse. Colors are 0xAARRGGBB (`Overlay.Color`). A full per-addon budget returns false.]], {
    {
        id = "ScreenAndWorld",
        title = "Project between the world and the screen",
        summary = "Where the player appears on screen, the world point under the mouse and under the player's screen point, the shape budget used, and a packed color.",
        uses = { "Overlay.WorldToScreen", "Overlay.ScreenToWorld", "Overlay.GetMouseScreenPosition",
            "Overlay.GetMouseWorldPosition", "Overlay.GetShapeCounts", "Overlay.Color" },
        safe = true,
        needs = "character",
        expect = "^Player on screen: ",
        example = [[
local x, y, z = Entities.GetPlayer():GetPosition()
local screenX, screenY, visible = Overlay.WorldToScreen(x, y, z)
log(string.format("Player on screen: %s at %.0f, %.0f", tostring(visible), screenX or 0, screenY or 0))
local mouseX, mouseY = Overlay.GetMouseScreenPosition()
local wx, _, wz = Overlay.GetMouseWorldPosition() -- nil when the mouse points at the sky
local cx, _, cz = Overlay.ScreenToWorld(screenX or 0, screenY or 0) -- back to the world: near your feet
local frameShapes, timedShapes = Overlay.GetShapeCounts()
log(string.format("Mouse %s, %s over %s, %s; your screen point over %s, %s; shapes %d this frame, %d timed; orange %08X",
    tostring(mouseX), tostring(mouseY), tostring(wx), tostring(wz), tostring(cx), tostring(cz), frameShapes, timedShapes,
    Overlay.Color(255, 160, 0, 200)))]],
    },
    {
        id = "TimedShapes",
        title = "Place timed markers on the ground",
        summary = "Functions that place a circle that appears later and follows the ground, a label on an entity, and remove one or all of them.",
        uses = { "Overlay.SetShape", "Overlay.RemoveShape", "Overlay.ClearShapes", "Overlay.Color" },
        example = [[
-- A safe-spot marker for 8 s, shown after 2 s; replacing the same ID moves it.
local function MarkSpot(x, y, z)
    return Overlay.SetShape("safeSpot", { kind = Overlay.Kind.Circle, position = { x = x, y = y, z = z }, radius = 1.5,
        color = Overlay.Color(0, 255, 120, 255), fillColor = Overlay.Color(0, 255, 120, 60), terrain = true }, 8, 2)
end

-- A label that rides on an entity until removed or 30 s pass.
local function LabelEntity(entity, text)
    return Overlay.SetShape("label", { kind = Overlay.Kind.Text, anchor = entity, text = text,
        level = Overlay.LabelLevel.Alert }, 30)
end

local function ClearMarkers(all)
    if all then
        return Overlay.ClearShapes()
    end
    return Overlay.RemoveShape("safeSpot")
end]],
    },
})
end
