-- Workshop, CosmicExploration and Modifications recipes, for the Recipes sections
-- and the generated api-examples files. Window presses and game modifications are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Workshop", [[
Workshop is Free Company submarines: the registered vessels and the company's unlocked sectors inside
the company workshop, and voyages as data and math anywhere: sectors, builds from four parts and a
rank, a route's distance, duration, fuel and exp, a sector's expected gil, and a chosen next voyage
for a vessel. It reads no window; the workshop windows are the GameGUI.GetWorkshop* functions.]], {
    {
        id = "PlanVoyage",
        title = "Plan a submarine voyage",
        summary = "The Deep-sea Site sectors, a rank 1 Shark-class build, a two-sector route, one sector's value and the voyage ChooseRoute picks.",
        uses = { "Workshop.GetSectors", "Workshop.GetMaxRank", "Workshop.GetBuild", "Workshop.GetSector", "Workshop.GetRoute",
            "Workshop.GetSectorValue", "Workshop.ChooseRoute" },
        safe = true,
        expect = "^Voyage: [1-9]%d* sectors, [1-9]%d* open, rank cap %d+; build speed %d+",
        example = [[
local DEEP_SEA_SITE = 1 -- SubmarineMap row
local SHARK_PARTS = { 1, 2, 3, 4 } -- SubmarinePart rows of the Shark-class parts
local sectors = Workshop.GetSectors(DEEP_SEA_SITE)
local open = {}
for _, sector in ipairs(sectors) do
    if sector.UnlockedBy == 0 then
        open[#open + 1] = sector.Id
    end
end
local build = Workshop.GetBuild(SHARK_PARTS, 1)
local first = Workshop.GetSector(open[1])
local route, reason = Workshop.GetRoute({ open[1], open[2] }, build)
local value, priced = Workshop.GetSectorValue(open[1], build)
local chosen, why = Workshop.ChooseRoute({ Rank = 1, Build = build, Unlocked = open, Maps = { DEEP_SEA_SITE } })
log(string.format("Voyage: %d sectors, %d open, rank cap %s; build speed %d, range %d; %s (%s) worth %.0f gil (priced %s); "
    .. "route %s; chosen %s", #sectors, #open, tostring(Workshop.GetMaxRank()), build.Speed, build.Range, first.Name,
    first.Letter, value, tostring(priced), route and string.format("%d sectors, %d h, %d tanks, %d exp", #route.Sectors,
    math.floor(route.Duration / 3600), route.Fuel, route.Exp) or tostring(reason),
    chosen and string.format("%s by %s", table.concat(chosen.Sectors, "-"), tostring(chosen.Reason)) or tostring(why)))]],
    },
    {
        id = "NextVoyages",
        title = "List the submarines and their next voyages",
        summary = "A function that names each registered submarine's time left or the route ChooseRoute picks for it, in the company workshop.",
        uses = { "Workshop.GetSubmarines", "Workshop.GetSectorProgress", "Workshop.ChooseRoute", "World.GetServerTime",
            "Player.HasFreeCompanyPermission" },
        example = [[
local VOYAGE_DEPLOYMENT = 72 -- FCAuthority row
-- Nil outside the workshop and until the voyage control panel was opened once.
local function NextVoyages()
    local submarines, progress = Workshop.GetSubmarines(), Workshop.GetSectorProgress()
    if not submarines or not progress then
        return nil
    end
    local lines = {}
    for _, submarine in ipairs(submarines) do
        local text = submarine.Status
        if submarine.Status == "underway" then
            text = string.format("back in %d min", math.ceil((submarine.ReturnTime - World.GetServerTime()) / 60))
        elseif submarine.Status == "available" then
            local route, reason = Workshop.ChooseRoute({ Rank = submarine.Rank, Build = submarine.Build, Unlocked = progress.Unlocked })
            text = route and "next " .. table.concat(route.Sectors, "-") or reason
        end
        lines[#lines + 1] = submarine.Name .. ": " .. text
    end
    return lines, Player.HasFreeCompanyPermission(VOYAGE_DEPLOYMENT) -- false: your rank may not send them
end]],
    },
    {
        id = "SubmarineParts",
        title = "Check a submarine's parts",
        summary = "A function that reads a registered submarine's parts and the repair materials they need, inside the company's house.",
        uses = { "Workshop.GetParts", "Workshop.GetBuild" },
        example = [[
-- vessel: 1 to 4 in registration order. Nil outside the company's house.
local function CheckSubmarine(vessel, rank)
    local parts = Workshop.GetParts(vessel)
    if not parts then
        return nil, "parts not loaded here"
    end
    local partIds, broken, materials = {}, 0, 0
    for _, part in ipairs(parts) do
        partIds[part.Slot + 1] = part.PartId
        if part.Condition <= 0 then
            broken = broken + 1
            materials = materials + part.RepairMaterials -- of item Workshop.RepairItemId
        end
    end
    return { Build = Workshop.GetBuild(partIds, rank), Broken = broken, RepairMaterials = materials }
end]],
    },
})

ApiExplorerRegistry.AddRecipes("CosmicExploration", [[
CosmicExploration reads the current Stellar Mission and Mech Op on the moon, the missions on offer,
your class scores and cosmic tool research, a mission's static requirements, and drives the mission windows (list, choose, report, abandon), the planet window
and Mech Op sign-up.
The game asks its own Yes/No questions; answer them with `GameGUI.AnswerYesNo`.]], {
    {
        id = "MissionState",
        title = "Read the mission and Mech Op",
        summary = "The current Stellar Mission, Mech Op and mission list, or that there are none.",
        uses = { "CosmicExploration.GetMission", "CosmicExploration.GetMissionRow", "CosmicExploration.GetMechaEvent",
            "CosmicExploration.GetMechaEventRow", "CosmicExploration.GetMissionList" },
        safe = true,
        needs = "character",
        expect = "^Cosmic: mission ",
        example = [[
local mission = CosmicExploration.GetMission()
local event = CosmicExploration.GetMechaEvent()
local listed = CosmicExploration.GetMissionList() -- nil while the list is not open
log(string.format("Cosmic: mission %s (score %s, row read %s), Mech Op %s (progress %s of %s, row read %s), list %s",
    tostring(mission and mission.MissionUnitRowId), tostring(mission and mission.Score),
    tostring(CosmicExploration.GetMissionRow() ~= nil), tostring(event and event.WKSMechaEventDataRowId),
    tostring(event and event.EventProgress), tostring(event and event.EventProgressMax),
    tostring(CosmicExploration.GetMechaEventRow() ~= nil), listed and (#listed .. " missions") or "closed"))]],
    },
    {
        id = "CosmicProgress",
        title = "Read your cosmic scores and tool research",
        summary = "The planet and its development, then every class with a score: its tool's stage and the analysis data it holds.",
        uses = { "CosmicExploration.GetProgress", "CosmicExploration.GetResearch" },
        safe = true,
        needs = "character",
        expect = "^Cosmic progress: ",
        example = [[
local progress = CosmicExploration.GetProgress()
log("Cosmic progress: " .. (progress and string.format("planet %d, development grade %d", progress.PlanetId, progress.DevGradeId)
    or "not in Cosmic Exploration"))
for classJobId, score in pairs(progress and progress.Scores or {}) do
    local research = score > 0 and CosmicExploration.GetResearch(classJobId)
    if research then
        local parts = {}
        for _, analysis in ipairs(research.Types) do
            parts[#parts + 1] = string.format("type %d %d/%d", analysis.Type, analysis.Current, analysis.Needed)
        end
        log(string.format("Class job %d: score %d, tool stage %d%s, %s", classJobId, score, research.Stage,
            research.UnlockedStage > research.Stage and " (next one ready)" or "", table.concat(parts, ", ")))
    end
end]],
    },
    {
        id = "NextMission",
        title = "Pick a mission you have no gold in",
        summary = "A function that returns the first mission on offer for a class that is open and not completed with gold, without the mission window.",
        uses = { "CosmicExploration.GetMissions" },
        example = [[
-- classJobId: 8 to 18. Nil outside Cosmic Exploration or when every offer has gold.
local function NextMission(classJobId)
    for _, mission in ipairs(CosmicExploration.GetMissions(classJobId) or {}) do
        if not mission.IsGold and not mission.IsLocked then
            return mission.MissionUnitRowId, mission.Group -- "D" to "A", "Sequential", "Provisional", "Critical", "Master"
        end
    end
    return nil
end]],
    },
    {
        id = "MissionRequirements",
        title = "Read what a mission asks for",
        summary = "The first Stellar Mission with required items: its name, star scores, time limit and items.",
        uses = { "CosmicExploration.GetMissionRequirements" },
        safe = true,
        expect = "^Mission %d+ \"[^\"]*\": silver %d+",
        example = [[
local found = nil
for missionUnitId = 1, 2000 do -- WKSMissionUnit rows; the first ones are empty
    local requirements = CosmicExploration.GetMissionRequirements(missionUnitId)
    if requirements and #requirements.Required > 0 then
        found = requirements
        break
    end
end
local items = {}
for _, item in ipairs(found.Required) do
    items[#items + 1] = string.format("%d x item %s%s", item.Quantity, tostring(item.ItemId),
        item.RecipeId and (" (recipe " .. item.RecipeId .. ")") or "")
end
log(string.format("Mission %d \"%s\": silver %d, gold %d, %d s, %d recipes; needs %s; supplies %d items", found.MissionUnitId,
    found.Name, found.SilverStarRequirement, found.GoldStarRequirement, found.TimeLimit, #found.Recipes,
    table.concat(items, ", "), #found.Supplied))]],
    },
    {
        id = "PlanetSteps",
        title = "Blast off to a planet",
        summary = "Step function for the planet window Drivingway opens once more than one planet can be visited; call it once per update until the ride starts. World Travel does this by itself.",
        uses = { "CosmicExploration.GetPlanetList", "CosmicExploration.ChoosePlanet", "CosmicExploration.ClosePlanets",
            "GameGUI.IsWindowVisible", "GameGUI.AnswerYesNo" },
        example = [[
-- planetName: the planet's name in the client language, such as "Sinus Ardorum".
local function BlastOff(planetName)
    if GameGUI.IsWindowVisible("SelectYesno") then
        return GameGUI.AnswerYesNo(true) -- "Travel to the selected destination?"
    end
    local planets = CosmicExploration.GetPlanetList()
    if not planets or #planets == 0 then
        return false, "Pending" -- not open, or still filling
    end
    for position, name in ipairs(planets) do
        if name == planetName then
            return CosmicExploration.ChoosePlanet(position)
        end
    end
    CosmicExploration.ClosePlanets()
    return false, "Not unlocked"
end]],
    },
    {
        id = "MissionSteps",
        title = "Take, report and leave missions",
        summary = "Step functions for the mission windows and the Mech Op sign-up; call one per update until it is done.",
        uses = { "CosmicExploration.OpenMissions", "CosmicExploration.GetMissionList", "CosmicExploration.ChooseMission",
            "CosmicExploration.CloseMissions", "CosmicExploration.ReportMission", "CosmicExploration.AbandonMission",
            "CosmicExploration.CloseMission", "CosmicExploration.JoinMechaEvent", "CosmicExploration.LeaveMechaEvent",
            "GameGUI.AnswerYesNo" },
        example = [[
-- Opens the list and chooses the first listed mission; the game then asks "Commence?".
local function TakeFirstMission()
    local listed = CosmicExploration.GetMissionList()
    if not listed then
        return CosmicExploration.OpenMissions()
    end
    if #listed == 0 then
        return false, "Pending" -- the list fills a moment after it opens
    end
    return CosmicExploration.ChooseMission(listed[1])
end

local function ConfirmQuestion()
    return GameGUI.AnswerYesNo(true)
end

local function FinishMission(abandon)
    if abandon then
        return CosmicExploration.AbandonMission() -- asks Yes/No
    end
    return CosmicExploration.ReportMission() -- ends a mission whose objectives are done
end

local function CloseWindows()
    CosmicExploration.CloseMissions()
    return CosmicExploration.CloseMission()
end

local function MechOp(join)
    if join then
        return CosmicExploration.JoinMechaEvent() -- Rejected while it takes no pilots
    end
    return CosmicExploration.LeaveMechaEvent()
end]],
    },
})

ApiExplorerRegistry.AddRecipes("Modifications", [[
Modifications change the game on this client: camera zoom, field of view and pitch limits (seen only
by you), and movement speed, knockback immunity, floor-fall protection and position (all visible to
the server). The server-visible ones break the game's terms of service and can lead to action
against the account; a call with no value turns a modification off.]], {
    {
        id = "ReadModifications",
        title = "Read the active modifications",
        summary = "Every modification's current value; nil or false where it is off.",
        uses = { "Modifications.GetCameraZoomLimits", "Modifications.GetCameraFoV", "Modifications.GetCameraPitchLimits",
            "Modifications.GetMovementSpeed", "Modifications.GetNoKnockback", "Modifications.GetNoFloorFall",
            "Modifications.GetNoMisdirection" },
        safe = true,
        needs = "character",
        expect = "^Modifications: zoom ",
        example = [[
local minZoom, maxZoom = Modifications.GetCameraZoomLimits()
local minPitch, maxPitch = Modifications.GetCameraPitchLimits()
local scale, runSpeed = Modifications.GetMovementSpeed()
log(string.format("Modifications: zoom %s to %s, FoV %s, pitch %s to %s, speed x%.2f (run %s), no knockback %s, no floor fall %s, no misdirection %s",
    tostring(minZoom), tostring(maxZoom), tostring(Modifications.GetCameraFoV()), tostring(minPitch), tostring(maxPitch),
    scale, tostring(runSpeed), tostring(Modifications.GetNoKnockback()), tostring(Modifications.GetNoFloorFall()),
    tostring(Modifications.GetNoMisdirection())))]],
    },
    {
        id = "WideCamera",
        title = "Widen the camera",
        summary = "Functions that let the camera zoom out further, widen the view and tilt more, and turn all three off.",
        uses = { "Modifications.SetCameraZoomLimits", "Modifications.SetCameraFoV", "Modifications.SetCameraPitchLimits" },
        example = [[
-- Client-side only. Each raises for values outside its documented range.
local function WideCamera()
    Modifications.SetCameraZoomLimits(1.5, 40)
    Modifications.SetCameraFoV(1.2)
    return Modifications.SetCameraPitchLimits(-1.5, 1.2)
end

local function NormalCamera()
    Modifications.SetCameraZoomLimits() -- no values: off
    Modifications.SetCameraFoV()
    return Modifications.SetCameraPitchLimits()
end]],
    },
    {
        id = "ServerVisible",
        title = "Change movement (visible to the server)",
        summary = "Functions for speed, knockback, floor fall and moving to a point on the ground; each is seen by the server and breaks the game's terms.",
        uses = { "Modifications.SetMovementSpeed", "Modifications.SetNoKnockback", "Modifications.SetNoFloorFall",
            "World.Raycast", "Modifications.SetPlayerPosition" },
        example = [[
-- Only with the user's explicit consent: these can lead to action against the account.
local function SetFast(enabled)
    return Modifications.SetMovementSpeed(enabled and 1.5 or nil) -- nil: off
end

local function HoldGround(enabled)
    Modifications.SetNoKnockback(enabled)
    return Modifications.SetNoFloorFall(enabled)
end

-- Moves onto the ground at x, z in this zone; the server may move you back.
local function PlaceOnGround(x, z)
    local _, groundY = World.Raycast(x, 1000, z, x, -1000, z)
    if not groundY then
        return false, "no ground"
    end
    return Modifications.SetPlayerPosition(x, groundY, z)
end]],
    },
})
end
