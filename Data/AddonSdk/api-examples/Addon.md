# Addon

Addon holds services of the addon's own environment: the account's features (Premium,
trial), diagnostics the launcher's agent tools read (`Addon.SetState`, `Addon.Report`,
`Addon.Log`) and values a provider addon shares with its consumers. The server decides an
account's features and the answer can change while the game runs (a trial or an event ends),
so check when a run starts. Not available in the developer console.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Gate a feature on the account

Whether a feature is on, Premium or off, when it ends, and the trial's time left, for a lock badge or a Get Premium button.

Changes game state. Uses `Addon.HasFeature`, `Addon.FeatureState`, `Addon.FeatureEndsIn`, `Addon.TrialEndsIn`.

```lua
-- Feature names follow the MinionCore modules: "quests", "duties", "level-up" ...
local function DescribeFeature(featureId)
    if Addon.HasFeature(featureId) then
        local seconds = Addon.FeatureEndsIn(featureId)
        return seconds and string.format("on for %d more days", math.ceil(seconds / 86400)) or "on"
    end
    local state = Addon.FeatureState(featureId) -- "premium": the account lacks it; "off": off for everyone
    local trial = Addon.TrialEndsIn()
    return state .. (trial and string.format(", trial ends in %d h", math.ceil(trial / 3600)) or "")
end
```

### Report diagnostics to the agent tools

A state snapshot, an assertion result and a log line that the launcher's addon tools show.

Changes game state. Uses `Addon.SetState`, `Addon.Report`, `Addon.Log`.

```lua
-- At most 16 string pairs; 32 Addon.Log lines per minute.
local function ReportRun(step, itemCount, expectedCount)
    Addon.SetState("run", "running", "step " .. step, { step = tostring(step), items = tostring(itemCount) })
    local status = itemCount == expectedCount and "pass" or "fail"
    Addon.Report("item count after step " .. step, status, tostring(itemCount), tostring(expectedCount))
    if status == "fail" then
        Addon.Log("warn", string.format("Step %d: %d items, expected %d", step, itemCount, expectedCount))
    end
end
```

### Share a value between a provider and its consumer

A provider addon publishes one value for a product; the consumer reads it.

Changes game state. Uses `Addon.ShareWith`, `Addon.GetShared`.

```lua
local PRODUCT = "00000000-0000-0000-0000-000000000000" -- the consumer's product UUID

-- In the provider: once; a second call keeps the first value.
local function Publish(api)
    return Addon.ShareWith(PRODUCT, api)
end

-- In the consumer: nil until the provider published.
local function ReadProvider(providerProduct)
    return Addon.GetShared(providerProduct)
end
```

## Shown in recipes

- `Addon.SetState(stateId, status, reason, data)`: Writes a diagnostic snapshot for this addon to the native diagnostics view. See recipe "Report diagnostics to the agent tools".
- `Addon.Report(check, status, actual, expected)`: Records one named assertion result for this addon. See recipe "Report diagnostics to the agent tools".
- `Addon.Log(level, message)`: Publishes a bounded diagnostic message for a local addon. See recipe "Report diagnostics to the agent tools".
- `Addon.ShareWith(productId, value)`: Publishes one value for another addon/product that this addon provides. See recipe "Share a value between a provider and its consumer".
- `Addon.GetShared(productId)`: Reads the value a provider addon published for the calling addon. See recipe "Share a value between a provider and its consumer".
- `Addon.HasFeature(featureId)`: Whether the account may use a named feature now. See recipe "Gate a feature on the account".
- `Addon.FeatureState(featureId)`: How a named feature stands for this account, as the server decided it; it can change while the game runs. See recipe "Gate a feature on the account".
- `Addon.TrialEndsIn()`: Seconds until the Premium trial ends, rounded up: the shortest end of the features that are on only for the game account the trial was started with, while that account is logged in. See recipe "Gate a feature on the account".
- `Addon.FeatureEndsIn(featureId)`: Seconds until an enabled feature switches off, rounded up. See recipe "Gate a feature on the account".
