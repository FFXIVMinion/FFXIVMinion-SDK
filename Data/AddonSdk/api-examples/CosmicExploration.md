# CosmicExploration

CosmicExploration reads the current Stellar Mission and Mech Op on the moon, the missions on offer,
your class scores and cosmic tool research, a mission's static requirements, and drives the mission windows (list, choose, report, abandon), the planet window
and Mech Op sign-up.
The game asks its own Yes/No questions; answer them with `GameGUI.AnswerYesNo`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Blast off to a planet

Step function for the planet window Drivingway opens once more than one planet can be visited; call it once per update until the ride starts. World Travel does this by itself.

Changes game state. Uses `CosmicExploration.GetPlanetList`, `CosmicExploration.ChoosePlanet`, `CosmicExploration.ClosePlanets`, `GameGUI.IsWindowVisible`, `GameGUI.AnswerYesNo`.

```lua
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
end
```

### Pick a mission you have no gold in

A function that returns the first mission on offer for a class that is open and not completed with gold, without the mission window.

Changes game state. Uses `CosmicExploration.GetMissions`.

```lua
-- classJobId: 8 to 18. Nil outside Cosmic Exploration or when every offer has gold.
local function NextMission(classJobId)
    for _, mission in ipairs(CosmicExploration.GetMissions(classJobId) or {}) do
        if not mission.IsGold and not mission.IsLocked then
            return mission.MissionUnitRowId, mission.Group -- "D" to "A", "Sequential", "Provisional", "Critical", "Master"
        end
    end
    return nil
end
```

### Read the mission and Mech Op

The current Stellar Mission, Mech Op and mission list, or that there are none.

Read-only; needs a character in game. Uses `CosmicExploration.GetMission`, `CosmicExploration.GetMissionRow`, `CosmicExploration.GetMechaEvent`, `CosmicExploration.GetMechaEventRow`, `CosmicExploration.GetMissionList`.

```lua
local mission = CosmicExploration.GetMission()
local event = CosmicExploration.GetMechaEvent()
local listed = CosmicExploration.GetMissionList() -- nil while the list is not open
log(string.format("Cosmic: mission %s (score %s, row read %s), Mech Op %s (progress %s of %s, row read %s), list %s",
    tostring(mission and mission.MissionUnitRowId), tostring(mission and mission.Score),
    tostring(CosmicExploration.GetMissionRow() ~= nil), tostring(event and event.WKSMechaEventDataRowId),
    tostring(event and event.EventProgress), tostring(event and event.EventProgressMax),
    tostring(CosmicExploration.GetMechaEventRow() ~= nil), listed and (#listed .. " missions") or "closed"))
```

### Read what a mission asks for

The first Stellar Mission with required items: its name, star scores, time limit and items.

Read-only. Uses `CosmicExploration.GetMissionRequirements`.

```lua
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
    table.concat(items, ", "), #found.Supplied))
```

### Read your cosmic scores and tool research

The planet and its development, then every class with a score: its tool's stage and the analysis data it holds.

Read-only; needs a character in game. Uses `CosmicExploration.GetProgress`, `CosmicExploration.GetResearch`.

```lua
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
end
```

### Take, report and leave missions

Step functions for the mission windows and the Mech Op sign-up; call one per update until it is done.

Changes game state. Uses `CosmicExploration.OpenMissions`, `CosmicExploration.GetMissionList`, `CosmicExploration.ChooseMission`, `CosmicExploration.CloseMissions`, `CosmicExploration.ReportMission`, `CosmicExploration.AbandonMission`, `CosmicExploration.CloseMission`, `CosmicExploration.JoinMechaEvent`, `CosmicExploration.LeaveMechaEvent`, `GameGUI.AnswerYesNo`.

```lua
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
end
```

## Shown in recipes

- `CosmicExploration.GetMission()`: See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetMechaEvent()`: See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetProgress()`: Your progress and the planet's. See recipe "Read your cosmic scores and tool research".
- `CosmicExploration.GetMissions(classJobId)`: The missions on offer for a crafter or gatherer, whatever your job is and without the mission window, lowest class first. See recipe "Pick a mission you have no gold in".
- `CosmicExploration.GetResearch(classJobId)`: The research of a class's cosmic tool. See recipe "Read your cosmic scores and tool research".
- `CosmicExploration.GetMissionRow()`: WKSMissionUnit row of the current Stellar Mission, or nil. See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetMechaEventRow()`: WKSMechaEventData row of the current Mech Op, or nil. See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetMissionRequirements(missionUnitId)`: What a Stellar Mission asks for and hands out: its recipes, required items and quantities, and supplied items, each joined to its Item row and the mission recipe that makes it. See recipe "Read what a mission asks for".
- `CosmicExploration.GetMissionList()`: The missions the open mission list (WKSMission) offers for the current job, as WKSMissionUnit rows in window order. See recipe "Read the mission and Mech Op".
- `CosmicExploration.OpenMissions()`: Presses the HUD's mission button (WKSHud): the mission list without a mission, the current mission's window (WKSMissionInfomation) during one. See recipe "Take, report and leave missions".
- `CosmicExploration.ChooseMission(missionUnitId)`: Chooses a listed mission. See recipe "Take, report and leave missions".
- `CosmicExploration.CloseMissions()`: Closes the mission list. See recipe "Take, report and leave missions".
- `CosmicExploration.GetPlanetList()`: The planets the open planet window (WKSPlanetSelect) offers, by name in the client language, in window order. See recipe "Blast off to a planet".
- `CosmicExploration.ChoosePlanet(position)`: Presses Blast Off! for a listed planet; the game asks with SelectYesno, and Yes starts the ride. See recipe "Blast off to a planet".
- `CosmicExploration.ClosePlanets()`: Closes the planet window; open, it keeps the player occupied. See recipe "Blast off to a planet".
- `CosmicExploration.ReportMission()`: Presses Report in the current mission's window. See recipe "Take, report and leave missions".
- `CosmicExploration.AbandonMission()`: Presses Abandon in the current mission's window; the game asks with SelectYesno. See recipe "Take, report and leave missions".
- `CosmicExploration.CloseMission()`: Closes the current mission's window. See recipe "Take, report and leave missions".
- `CosmicExploration.JoinMechaEvent()`: Joins the current Mech Op. See recipe "Take, report and leave missions".
- `CosmicExploration.LeaveMechaEvent()`: Leaves the current Mech Op. See recipe "Take, report and leave missions".

## No example yet

- `CosmicExploration.IsMissionCompleted(missionUnitId)`: Whether you completed a Stellar Mission.
