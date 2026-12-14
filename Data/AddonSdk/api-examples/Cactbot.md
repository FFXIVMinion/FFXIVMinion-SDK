# Cactbot

Cactbot reads cactbot's public raid data, bundled with API-Lib: per territory a trigger file (casts
with their responses) and a timeline that `Cactbot.ParseTimeline` turns into a `Timeline.Create`
definition. Show `Cactbot.Attribution` wherever the data appears.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Find cactbot data for this zone

Whether the data is there, the timelines it lists, and this territory's triggers and timeline.

Read-only; needs a character in game. Uses `Cactbot.GetStatus`, `Cactbot.RequestEncounter`, `Cactbot.ListTimelines`.

```lua
local status = Cactbot.GetStatus()
local territoryId = World.GetContext().TerritoryTypeId
local state, encounter = Cactbot.RequestEncounter(territoryId) -- call again while "pending"
local here = tostring(encounter)
if state == "ready" then
    here = string.format("%s, %d triggers%s", tostring(encounter.zoneName), #encounter.triggers.triggers,
        encounter.timeline and ", a timeline" or "")
end
local timelines = Cactbot.ListTimelines()
log(string.format("Cactbot: available %s, %d timelines; territory %d: %s (%s); commit %s", tostring(status.available),
    timelines and #timelines or 0, territoryId, state, here, tostring(status.bundledCommit)))
```

### Load a cactbot timeline for this zone

A function to call every update until it returns this territory's timeline or the reason there is none.

Changes game state. Uses `Cactbot.ListTimelines`, `Cactbot.RequestTimeline`, `Timeline.Create`.

```lua
-- Returns nil while loading, then the timeline, or nil and a reason.
local function LoadZoneTimeline(territoryId)
    local timelines, status = Cactbot.ListTimelines()
    if not timelines then
        return nil, status ~= "pending" and status or nil
    end
    for _, listed in ipairs(timelines) do
        if listed.territoryId == territoryId then
            local state, definition = Cactbot.RequestTimeline(listed.path)
            if state == "pending" then
                return nil
            end
            if state ~= "ready" then
                return nil, tostring(definition)
            end
            return Timeline.Create(definition) -- start "combat" unless the file says otherwise
        end
    end
    return nil, "no cactbot timeline for this territory"
end
```

### Parse cactbot text

A timeline, a trigger file, zone IDs and a file listing parsed from sample text.

Read-only. Uses `Cactbot.ParseTimeline`, `Timeline.Validate`, `Cactbot.ParseTriggers`, `Cactbot.ParseZoneIds`, `Cactbot.ParseListing`.

```lua
local timelineText = [=[
0.0 "--sync--" InCombat { inGameCombat: "1" } window 0,1
10.0 "Raidwide" Ability { id: "8DF1", source: "Sample Boss" }
20.0 "Cleave" StartsUsing { id: "8DF2" } window 20,20 duration 3
]=]
local triggerText = [=[
const triggerSet = {
  id: 'Sample',
  zoneId: ZoneId.Sastasha,
  timelineFile: 'sample.txt',
  triggers: [
    { id: 'Sample Raidwide', type: 'StartsUsing', netRegex: { id: '8DF1', source: 'Sample Boss' }, response: Responses.aoe() },
  ],
};
]=]
local definition, notes = Cactbot.ParseTimeline(timelineText, "sample")
local valid = Timeline.Validate(definition)
local triggers = Cactbot.ParseTriggers(triggerText)
local first = triggers.triggers[1]
local zones = Cactbot.ParseZoneIds("const data = { 'Sastasha': 1036, 'TheTamTaraDeepcroft': 1037 };")
local listing = Cactbot.ParseListing('{"tree":[{"path":"ui/raidboss/data/02-arr/dungeon/sastasha.txt"},'
    .. '{"path":"ui/raidboss/data/02-arr/dungeon/sastasha.ts"}],"truncated":false}')
log(string.format("Cactbot parse: %d timeline entries (valid %s, %d notes), %d triggers (%s: %s, intent %s), zone %s, "
    .. "Sastasha %s, %d timeline and %d trigger files", #definition.entries, tostring(valid), #notes, #triggers.triggers,
    first and first.id or "none", first and tostring(first.response) or "-", first and tostring(Cactbot.ResponseIntents[first.response or ""]) or "-",
    tostring(triggers.zoneNames[1]), tostring(zones.Sastasha), #listing.timelines, #listing.triggers))
```

## Shown in recipes

- `Cactbot.ParseZoneIds(text)`: Territory IDs by zone name from resources/zone_id.ts. See recipe "Parse cactbot text".
- `Cactbot.ParseListing(json)`: Timeline and trigger paths from the GitHub listing of ui/raidboss/data. See recipe "Parse cactbot text".
- `Cactbot.ParseTriggers(text)`: See recipe "Parse cactbot text".
- `Cactbot.ParseTimeline(text, name)`: A cactbot .txt timeline as a Timeline.Create definition: its syncs with their windows (default 2.5 s each way), durations, jumps, forcejumps, labels and hidden entries. See recipe "Parse cactbot text".
- `Cactbot.RequestEncounter(territoryId)`: Loads a territory's trigger file and timeline. See recipe "Find cactbot data for this zone".
- `Cactbot.ListTimelines()`: Every timeline in the listing, for a list to choose from; nil until loaded. territoryId is set when the file is named like its zone in cactbot's zone list. See recipe "Find cactbot data for this zone".
- `Cactbot.RequestTimeline(path)`: Loads one listed timeline. See recipe "Load a cactbot timeline for this zone".
- `Cactbot.GetStatus()`: Whether the data is available (bundled or fetched), the bundle's cactbot commit, and the index state. See recipe "Find cactbot data for this zone".
