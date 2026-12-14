# System

System.Config reads and changes the game's own settings (SystemConfig): by name or position, with
type, default and range. It works before login. `System.Config.Set` goes through the game's setter,
which checks the limits and notifies the game.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Change a game setting

A function that sets a number or switch setting within its range.

Changes game state. Uses `System.Config.GetEntry`, `Api.ConfigEntry:GetLimits`, `System.Config.Set`.

```lua
local function SetSetting(name, value)
    local entry = System.Config.GetEntry(name)
    if not entry then
        return false, "unknown setting"
    end
    local _, minimum, maximum = entry:GetLimits()
    if type(value) == "number" and minimum and (value < minimum or value > maximum) then
        return false, "out of range"
    end
    return System.Config.Set(name, value) -- true and false become 1 and 0
end
```

### Read game settings

The first settings with their type and value, a number setting's default and range, and a read by name.

Read-only. Uses `System.Config.Iterate`, `System.Config.GetEntry`, `System.Config.Get`, `Api.ConfigEntry:GetLimits`.

```lua
local count, firstNumber = 0, nil
for _, entry in System.Config.Iterate() do
    count = count + 1
    if not firstNumber and entry:GetLimits() ~= nil then
        firstNumber = entry
    end
end
log(string.format("Settings: %d", count))
if firstNumber then
    local default, minimum, maximum = firstNumber:GetLimits()
    local byName = System.Config.GetEntry(firstNumber.Name)
    log(string.format("%s = %s (type %s, default %s, %s to %s), same entry %s", firstNumber.Name,
        tostring(System.Config.Get(firstNumber.Name)), tostring(firstNumber.Type), tostring(default), tostring(minimum),
        tostring(maximum), tostring(byName and byName.Index == firstNumber.Index)))
end
```

## Shown in recipes

- `System.Config.Get(key)`: Reads a setting, or nil when absent or unreadable. See recipe "Read game settings".
- `System.Config.Set(key, value)`: Changes a UInt or Float setting through the game's own setter, which checks the setting's limits and notifies the game. true and false become 1 and 0. See recipe "Change a game setting".
- `System.Config.GetEntry(key)`: Gets a setting entry by name or position. See recipe "Change a game setting".
- `System.Config.Iterate()`: Loops through settings. See recipe "Read game settings".
- `Api.ConfigEntry:GetLimits()`: Gets the default and range of a number setting. See recipe "Change a game setting".
