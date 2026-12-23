-- Http recipes: several calls doing one task, for the Recipes section and the
-- generated api-examples file. Requests are functions you call.
do
ApiExplorerRegistry.AddRecipes("Http", [[
Http sends HTTPS requests to Universalis, XIVAPI, Teamcraft and HusbandoMax and nothing else.
It needs the `web-requests` feature (Premium); a store addon also needs to be marked Needs
Premium. Send with `Http.Get` or `Http.Post`, then read the answer once with `Http.Poll` on a
later update. Each addon has at most 4 requests pending; keep what you learned instead of asking
again.]], {
    {
        id = "XivapiItemName",
        title = "Read an item from XIVAPI",
        summary = "Check the feature, send a GET, poll it on later updates and read one field of the JSON answer.",
        uses = { "Addon.HasFeature", "Http.Get", "Http.Poll" },
        example = [[
local requestId = nil

-- itemId: an Item row ID. Returns false with the reason when nothing was sent.
local function AskItem(itemId)
    if not Addon.HasFeature("web-requests") then
        return false, "NeedsPremium"
    end
    local reason
    requestId, reason = Http.Get("https://v2.xivapi.com/api/sheet/Item/" .. itemId .. "?fields=Name")
    return requestId ~= nil, reason -- NotAllowed, HostNotAllowed, Busy ...
end

-- Call from OnUpdate: nil while pending, then the item's name or false.
local function ReadItem()
    if not requestId then
        return false
    end
    local state, status, body, reason = Http.Poll(requestId)
    if state == "pending" then
        return nil
    end
    requestId = nil
    if state ~= "done" or status ~= 200 then
        log("Http: " .. state .. " " .. status .. " " .. tostring(reason or body))
        return false
    end
    -- The answer is JSON: {"row_id":5111,"fields":{"Name":"..."}}
    return body:match('"Name"%s*:%s*"([^"]*)"') or false
end]],
    },
})
end
