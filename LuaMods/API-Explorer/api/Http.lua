-- Http: HTTPS requests to Universalis, XIVAPI, Teamcraft and HusbandoMax.
-- Needs the web-requests feature (Premium). Requests run only on Run; the
-- answer of the last one is polled at the panel rate.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
HttpApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local sendReturns = {
    row("requestId", "integer?", "For Http.Poll."),
    row("reason", "string?", "NeedsPremium, NotAllowed, InvalidUrl, HostNotAllowed, Busy; Post also BodyTooLarge, InvalidContentType."),
}

local group = {
    id = "Http", icon = Icons.Globe or Icons.Cloud or Icons.Info,
    source = "FFXIVMinion.d.lua / Http",
    summary = "HTTPS requests to Universalis, XIVAPI, Teamcraft and HusbandoMax. Needs Premium (web-requests).",
    members = {
        {
            id = "Http.Access", name = "web-requests", kind = "feature", liveKey = "http.access",
            signature = "Addon.FeatureState(\"web-requests\"): 'on'|'premium'|'off'",
            summary = "Whether this account may send requests. Live: the feature state.",
        },
        {
            id = "Http.Get", name = "Get", kind = "function", action = "get", command = true,
            signature = "Http.Get(url: string): integer?, string?",
            summary = "Sends a GET to an allowed host.",
            sideEffect = "Sends one request to the URL.",
            parameters = { row("url", "string", "https:// URL on an allowed host, at most 1024 bytes.") },
            returns = sendReturns,
        },
        {
            id = "Http.Post", name = "Post", kind = "function", action = "post", command = true,
            signature = "Http.Post(url: string, body: string, contentType?: string): integer?, string?",
            summary = "Sends a POST to an allowed host.",
            sideEffect = "Sends one request with the body to the URL.",
            parameters = { row("url", "string", "https:// URL on an allowed host."), row("body", "string", "At most 64 KiB."),
                row("contentType", "string?", "Default application/json.") },
            returns = sendReturns,
        },
        {
            id = "Http.Poll", name = "Poll", kind = "function", liveKey = "http.poll",
            signature = "Http.Poll(requestId: integer): string, integer, string?, string?",
            summary = "The answer of a request, once. Live: the last request sent here.",
            parameters = { row("requestId", "integer", "From Http.Get or Http.Post.") },
            returns = { row("state", "string", "pending, done (every HTTP answer), failed or unknown."), row("status", "integer", "HTTP status; 0 without an answer."),
                row("body", "string?", "When done."), row("reason", "string?", "When failed.") },
        },
    },
}
ApiExplorerRegistry.Register(group)

function HttpApiExplorer.Create(app, state)
    state.url = "https://v2.xivapi.com/api/sheet/Item/5111?fields=Name"
    state.body = "{}"
    state.contentType = "application/json"
    state.request = nil
    state.answer = "no request"
    state.lastResult = ""
end

function HttpApiExplorer.Apply(app, state, pending)
    if pending.url ~= nil then state.url = pending.url end
    if pending.body ~= nil then state.body = pending.body end
    if pending.contentType ~= nil then state.contentType = pending.contentType end
end

function HttpApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Http" then return end
    local accessOk, access = app:CheckedCall("Http", "Addon.FeatureState", Addon.FeatureState, "web-requests")
    app.live["http.access"] = accessOk and access or "Unavailable"
    if state.request then
        local ok, answer, status, body, reason = app:CheckedCall("Http", "Http.Poll", Http.Poll, state.request)
        if not ok then
            state.answer = "Unavailable"
            state.request = nil
        elseif answer ~= "pending" then
            local text = body and (#body > 300 and (body:sub(1, 300) .. "...") or body) or tostring(reason)
            state.answer = string.format("%s, HTTP %d, %s", answer, status, text)
            state.request = nil
        end
    end
    app.live["http.poll"] = state.answer
end

function HttpApiExplorer.Execute(app, state, action)
    local ok, requestId, reason
    if action == "get" then
        ok, requestId, reason = app:CheckedCall("Http", "Http.Get", Http.Get, state.url)
    elseif action == "post" then
        ok, requestId, reason = app:CheckedCall("Http", "Http.Post", Http.Post, state.url, state.body, state.contentType)
    else
        return
    end
    if ok and requestId then
        state.request = requestId
        state.answer = "pending"
    end
    state.lastResult = ok and app:ReturnsResult("Http", action, requestId, reason) or App.FormatResult(requestId)
end

local urlInput = { key = "url", label = "url", type = "text", tooltip = "https:// URL on an allowed host" }
group.inputs = {
    get = { urlInput },
    post = {
        urlInput,
        { key = "body", label = "body", type = "text" },
        { key = "contentType", label = "contentType", type = "text" },
    },
}

group.create = HttpApiExplorer.Create
group.apply = HttpApiExplorer.Apply
group.refresh = HttpApiExplorer.Refresh
group.execute = HttpApiExplorer.Execute
end
