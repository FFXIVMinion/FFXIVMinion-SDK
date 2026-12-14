-- Event recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file.
do
ApiExplorerRegistry.AddRecipes("Event", [[
Event delivers native events to callbacks: zone and weather changes, FATEs, chat lines, party
roster and ready checks, entities and statuses, casts and tethers, action effects, duty and
quest progress, navigation and input. Subscribe with `Event.On(Event.<Group>.<Name>, callback)`
from addon code (the developer console gets an inactive handle); the subscription ends with
`Event.Off`, when the addon unloads or when the callback raises. Events are compared only while
subscribed, and the first update after subscribing only sets the baseline.]], {
    {
        id = "ActiveEvents",
        title = "List the events something listens to",
        summary = "The native events that have at least one subscriber now, from any addon.",
        uses = { "Event.List" },
        safe = true,
        expect = "^Subscribed events: %d+",
        example = [[
local names = Event.List()
log(string.format("Subscribed events: %d %s", #names, table.concat(names, ", ")))]],
    },
    {
        id = "WatchZone",
        title = "React to zone changes, a status and one key press",
        summary = "A subscription kept for the whole load, one ended by its own callback, and one that fires once.",
        uses = { "Event.On", "Event.Once", "Event.Off" },
        example = [[
local statusHandle

-- Call from OnLoad. Callbacks run later on the game thread, never inside Event.On.
local function Subscribe()
    Event.On(Event.World.ContextChanged, function()
        local context = World.GetContext()
        log("Now in territory " .. tostring(context and context.TerritoryTypeId))
    end)
    local WELL_FED = 48 -- Status row 48: a stable ID
    statusHandle = Event.On(Event.Entities.StatusLost, function(objectId, statusId)
        local player = Entities.GetPlayer()
        if player and objectId == player.ObjectId and statusId == WELL_FED then
            log("Food wore off")
            Event.Off(statusHandle) -- once is enough here
        end
    end)
    Event.Once(Event.Input.KeyDown, function(virtualKey)
        log("First key after loading: " .. virtualKey)
    end)
end]],
    },
})
end
