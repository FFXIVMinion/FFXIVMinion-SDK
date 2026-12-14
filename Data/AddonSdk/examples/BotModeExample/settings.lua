-- The mode's settings, saved per character: one row per character and key in
-- this addon's own LocalDB. Values are read once when the character changes
-- and written only when a value changes, never every update.
BotModeExample = {}

local Settings = {}
BotModeExample.Settings = Settings

Settings.DIRECTIONS = { "North", "East", "South", "West" }
Settings.MIN_DISTANCE, Settings.MAX_DISTANCE = 3, 20

local DEFAULTS = { pause = true, distance = 8, direction = 1 }

local database = nil
-- The character the values belong to (its ContentId), or nil: defaults, not saved.
local character = nil
local values = { pause = DEFAULTS.pause, distance = DEFAULTS.distance, direction = DEFAULTS.direction }

-- Whether `value` fits setting `key`.
local function valid(key, value)
    if key == "pause" then
        return type(value) == "boolean"
    elseif key == "distance" then
        return type(value) == "number" and value % 1 == 0 and value >= Settings.MIN_DISTANCE and value <= Settings.MAX_DISTANCE
    elseif key == "direction" then
        return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= #Settings.DIRECTIONS
    end
    return false
end

local function decode(key, text)
    local value
    if key == "pause" then
        value = text == "true"
    else
        value = tonumber(text)
    end
    if valid(key, value) then
        return value
    end
    return DEFAULTS[key]
end

function Settings.Open()
    database = LocalDB.Open("settings")
    database:Execute("CREATE TABLE IF NOT EXISTS settings (character TEXT NOT NULL, key TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY (character, key))")
end

function Settings.Close()
    if database then
        database:Close()
        database = nil
    end
end

---Loads the values of a character when it differs from the current one.
---@param contentId string? The player's ContentId; nil: defaults.
function Settings.UseCharacter(contentId)
    if contentId == character then
        return
    end
    character = contentId
    for key, default in pairs(DEFAULTS) do
        values[key] = default
    end
    if not (database and character) then
        return
    end
    local statement = database:Prepare("SELECT key, value FROM settings WHERE character = ?")
    statement:Bind(1, character)
    while statement:Step() do
        local key = statement:GetValue(1)
        if DEFAULTS[key] ~= nil then
            values[key] = decode(key, statement:GetValue(2))
        end
    end
    statement:Close()
end

---@return boolean saved Whether values are saved now (a character is loaded).
function Settings.HasCharacter()
    return character ~= nil
end

---@param key "pause"|"distance"|"direction"
---@return boolean|number
function Settings.Get(key)
    return values[key]
end

---Changes and saves one value of the current character.
---@return boolean accepted False without a character or for an invalid value.
function Settings.Set(key, value)
    if not (database and character) or not valid(key, value) then
        return false
    end
    if values[key] == value then
        return true
    end
    values[key] = value
    database:Execute("INSERT OR REPLACE INTO settings (character, key, value) VALUES (?, ?, ?)", character, key, tostring(value))
    return true
end
