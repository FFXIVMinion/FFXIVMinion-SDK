# CosmicExploration

CosmicExploration reads the current Stellar Mission and Mech Op on the moon, a mission's static
requirements, and drives the mission windows (list, choose, report, abandon) and Mech Op sign-up.
The game asks its own Yes/No questions; answer them with `GameGUI.AnswerYesNo`.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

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
- `CosmicExploration.GetMissionRow()`: WKSMissionUnit row of the current Stellar Mission, or nil. See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetMechaEventRow()`: WKSMechaEventData row of the current Mech Op, or nil. See recipe "Read the mission and Mech Op".
- `CosmicExploration.GetMissionRequirements(missionUnitId)`: What a Stellar Mission asks for and hands out: its recipes, required items and quantities, and supplied items, each joined to its Item row and the mission recipe that makes it. See recipe "Read what a mission asks for".
- `CosmicExploration.GetMissionList()`: The missions the open mission list (WKSMission) offers for the current job, as WKSMissionUnit rows in window order. See recipe "Read the mission and Mech Op".
- `CosmicExploration.OpenMissions()`: Presses the HUD's mission button (WKSHud): the mission list without a mission, the current mission's window (WKSMissionInfomation) during one. See recipe "Take, report and leave missions".
- `CosmicExploration.ChooseMission(missionUnitId)`: Chooses a listed mission. See recipe "Take, report and leave missions".
- `CosmicExploration.CloseMissions()`: Closes the mission list. See recipe "Take, report and leave missions".
- `CosmicExploration.ReportMission()`: Presses Report in the current mission's window. See recipe "Take, report and leave missions".
- `CosmicExploration.AbandonMission()`: Presses Abandon in the current mission's window; the game asks with SelectYesno. See recipe "Take, report and leave missions".
- `CosmicExploration.CloseMission()`: Closes the current mission's window. See recipe "Take, report and leave missions".
- `CosmicExploration.JoinMechaEvent()`: Joins the current Mech Op. See recipe "Take, report and leave missions".
- `CosmicExploration.LeaveMechaEvent()`: Leaves the current Mech Op. See recipe "Take, report and leave missions".
