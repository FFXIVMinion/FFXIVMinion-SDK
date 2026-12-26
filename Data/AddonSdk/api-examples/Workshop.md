# Workshop

Workshop is Free Company submarines: the registered vessels and the company's unlocked sectors inside
the company workshop, and voyages as data and math anywhere: sectors, builds from four parts and a
rank, a route's distance, duration, fuel and exp, a sector's expected gil, and a chosen next voyage
for a vessel. It reads no window; the workshop windows are the GameGUI.GetWorkshop* functions.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Check a submarine's parts

A function that reads a registered submarine's parts and the repair materials they need, inside the company's house.

Changes game state. Uses `Workshop.GetParts`, `Workshop.GetBuild`.

```lua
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
end
```

### List the submarines and their next voyages

A function that names each registered submarine's time left or the route ChooseRoute picks for it, in the company workshop.

Changes game state. Uses `Workshop.GetSubmarines`, `Workshop.GetSectorProgress`, `Workshop.ChooseRoute`, `World.GetServerTime`, `Player.HasFreeCompanyPermission`.

```lua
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
end
```

### Plan a submarine voyage

The Deep-sea Site sectors, a rank 1 Shark-class build, a two-sector route, one sector's value and the voyage ChooseRoute picks.

Read-only. Uses `Workshop.GetSectors`, `Workshop.GetMaxRank`, `Workshop.GetBuild`, `Workshop.GetSector`, `Workshop.GetRoute`, `Workshop.GetSectorValue`, `Workshop.ChooseRoute`.

```lua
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
    chosen and string.format("%s by %s", table.concat(chosen.Sectors, "-"), tostring(chosen.Reason)) or tostring(why)))
```

## Shown in recipes

- `Workshop.GetSubmarines()`: The Free Company's registered submarines in registration order. See recipe "List the submarines and their next voyages".
- `Workshop.GetSectorProgress()`: The sectors the company has unlocked and explored, by SubmarineExploration row ID. See recipe "List the submarines and their next voyages".
- `Workshop.GetSector(sectorId)`: See recipe "Plan a submarine voyage".
- `Workshop.GetSectors(mapId)`: See recipe "Plan a submarine voyage".
- `Workshop.GetMaxRank()`: The rank cap: the last SubmarineRank row with a capacity. See recipe "Plan a submarine voyage".
- `Workshop.GetBuild(partIds, rank)`: See recipe "Check a submarine's parts".
- `Workshop.GetRoute(sectorIds, build)`: A voyage of 1 to 5 sectors of one map in its shortest visiting order (all permutations), with its distance, duration, fuel and exp for the build. See recipe "Plan a submarine voyage".
- `Workshop.GetSectorValue(sectorId, build)`: Expected gil of one visit: the loot table's chance at the build's surveillance tier times the mean quantity at its retrieval level times the price (Market.GetKnownPrice, else the vendor price). See recipe "Plan a submarine voyage".
- `Workshop.ChooseRoute(vessel)`: Chooses a vessel's next voyage without settings: "unlock" while a sector it may visit can unlock another (most such sectors, then exp per hour), "exp" below the rank cap (best exp per hour), "value" at the cap (best expected gil per day), or "salvage" (the first commonly used Deep-sea Site route it can fly, MROJZ, JORZ, JOZ, OJ) while no loot item has a market price. See recipe "List the submarines and their next voyages".
- `Workshop.GetParts(vessel)`: The four parts of a registered submarine from the inventory (container 25004, five slots per vessel in registration order). See recipe "Check a submarine's parts".
