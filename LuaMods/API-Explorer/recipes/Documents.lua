-- Plans, QuestProfiles and QuestModules recipes, for the Recipes sections and the
-- generated api-examples files. File changes and syncs are functions you call.
do
ApiExplorerRegistry.AddRecipes("Plans", [[
Plans are MinionCore's fight plans: JSON documents per duty that addons register and the player
keeps as files in the FightPlans folder. `Plans.List` shows every plan with the caller's rights;
read the text with `GetData`, and decode again only when `GetRevision` changed.]], {
    {
        id = "ListPlans",
        title = "List the fight plans",
        summary = "Every plan with its owner and rights, the first readable plan's size and the revision.",
        uses = { "Plans.List", "Plans.GetData", "Plans.GetRevision", "Plans.IsSourceWritable" },
        safe = true,
        expect = "^Plans: %d+ plans %(%d+ readable, %d+ editable%), revision %d+",
        example = [[
local plans = Plans.List()
local readable, editable, sample = 0, 0, "none readable"
for _, plan in ipairs(plans) do
    if plan.editable then
        editable = editable + 1
    end
    if plan.readable then
        readable = readable + 1
        if readable == 1 then
            local json, reason = Plans.GetData(plan.id)
            sample = string.format("%s by %s: %s", plan.id, plan.owner, json and (#json .. " bytes") or tostring(reason))
        end
    end
end
log(string.format("Plans: %d plans (%d readable, %d editable), revision %d, shipped files writable %s; %s", #plans, readable,
    editable, Plans.GetRevision(), tostring(Plans.IsSourceWritable()), sample))]],
    },
    {
        id = "PlanChanges",
        title = "Notice changed plans",
        summary = "A function that tells when plans changed, and one to call after the player edited plan files outside the game.",
        uses = { "Plans.GetRevision", "Plans.ReloadFiles" },
        example = [[
local seenRevision = nil

-- Call from OnUpdate; decode Plans.List and GetData again only when it returns true.
local function PlansChanged()
    local revision = Plans.GetRevision()
    if revision == seenRevision then
        return false
    end
    seenRevision = revision
    return true
end

local function AfterExternalEdit()
    return Plans.ReloadFiles() -- read again in the next update; the revision changes then
end]],
    },
})

ApiExplorerRegistry.AddRecipes("QuestProfiles", [[
QuestProfiles are MinionCore's quest profiles: JSON documents that addons register and the player
keeps as files in the QuestProfiles folder. They work like Plans: List with rights, GetData for the
text, and GetRevision to decode again only after a change.]], {
    {
        id = "ListProfiles",
        title = "List the quest profiles",
        summary = "Every profile with its owner and rights, the first readable profile's size and the revision.",
        uses = { "QuestProfiles.List", "QuestProfiles.GetData", "QuestProfiles.GetRevision" },
        safe = true,
        expect = "^Quest profiles: %d+ profiles %(%d+ readable%), revision %d+",
        example = [[
local profiles = QuestProfiles.List()
local readable, sample = 0, "none readable"
for _, profile in ipairs(profiles) do
    if profile.readable then
        readable = readable + 1
        if readable == 1 then
            local json, reason = QuestProfiles.GetData(profile.id)
            sample = string.format("%s by %s (%s): %s", profile.id, profile.owner, profile.origin,
                json and (#json .. " bytes") or tostring(reason))
        end
    end
end
log(string.format("Quest profiles: %d profiles (%d readable), revision %d; %s", #profiles, readable,
    QuestProfiles.GetRevision(), sample))]],
    },
    {
        id = "OwnPlan",
        title = "Register a plan under your own heading",
        summary = "A plan whose tile has its own glyph, colors and section in the mode picker; removed on unload.",
        uses = { "QuestProfiles.Register", "QuestProfiles.Unregister" },
        example = [==[
local PLAN = "MyAddon.walk"

function OnLoad()
    local registered = QuestProfiles.Register({
        id = PLAN,
        data = [[
{ "schema": 2, "id": "MyAddon.walk", "name": "Walk demo",
  "parts": [ { "id": "walk", "title": "Walk and wait",
    "steps": [ { "id": "rest", "action": "wait", "seconds": 5 } ] } ] }
]],
        icon = Icons.Route, color = "green", background = 0xFF1F2D24,
        group = "My pack", -- modes and choices with this group stand in the same section
    })
    log("Walk demo registered: " .. tostring(registered)) -- false: another addon owns the ID, or a limit
end

function OnUnload()
    QuestProfiles.Unregister(PLAN)
end]==],
    },
    {
        id = "PlanWithoutRetainers",
        title = "Leave the retainers to your addon while your plan runs",
        summary = "A plan that turns MinionCore's own retainer visits off, and only while it runs; started by the player's button.",
        uses = { "QuestProfiles.Register", "QuestProfiles.Unregister", "Routines.CallEngine" },
        example = [==[
local PLAN = "MyAddon.queue"

function OnLoad()
    -- globalOverwatchOff: what MinionCore does not do by itself while this plan
    -- runs. Nothing to restore: the next plan has every entry again. All IDs:
    -- MinionCore.md, "Turning Global overwatch off".
    QuestProfiles.Register({
        id = PLAN,
        data = [[
{ "schema": 2, "id": "MyAddon.queue", "name": "My queue",
  "globalOverwatchOff": [ "retainers" ],
  "parts": [ { "id": "work", "title": "Work",
    "steps": [ { "id": "rest", "action": "wait", "seconds": 5 } ] } ] }
]],
        icon = Icons.Route, color = "green", group = "My pack",
    })
end

-- Call it from your Start queue button only: it starts MinionCore.
local function StartQueue()
    local reply, reason = Routines.CallEngine("plans", { op = "start", id = PLAN })
    if not (reply and reply.ok) then
        log("The queue did not start: " .. tostring(reply and (reply.why or reply.reason) or reason))
    end
end

function OnUnload()
    QuestProfiles.Unregister(PLAN)
end]==],
    },
    {
        id = "ProfileFiles",
        title = "Reload edited profile files",
        summary = "A function to call after the player changed profile files outside the game.",
        uses = { "QuestProfiles.ReloadFiles" },
        example = [[
local function AfterExternalEdit()
    return QuestProfiles.ReloadFiles() -- read again in the next update; GetRevision changes then
end]],
    },
})

ApiExplorerRegistry.AddRecipes("QuestModules", [[
QuestModules are the quest catalog's module files in four folders: "official" (shipped), "mine"
(the player's), "community" (sent by the launcher) and "outbox" (actions waiting to be sent). List a
folder, read a file's text, or read every module's header fields on a worker thread.]], {
    {
        id = "ListModules",
        title = "List and read module files",
        summary = "The shipped module files, the first single module's size, whether packs can be read, and the revision.",
        uses = { "QuestModules.List", "QuestModules.Read", "QuestModules.ContentAccess", "QuestModules.IsOfficialWritable",
            "QuestModules.GetRevision" },
        safe = true,
        expect = "^Quest modules: [1-9]%d* official files",
        example = [[
local files, reason = QuestModules.List("official")
local sample = "no single module"
for _, file in ipairs(files or {}) do
    if file.name:sub(-5) == ".json" then
        local text, failure = QuestModules.Read("official", file.name)
        sample = string.format("%s: %s", file.name, text and (#text .. " bytes") or tostring(failure))
        break
    end
end
log(string.format("Quest modules: %d official files (%s), packs %s, official writable %s, revision %d; %s",
    files and #files or 0, tostring(reason), QuestModules.ContentAccess(), tostring(QuestModules.IsOfficialWritable()),
    QuestModules.GetRevision(), sample))]],
    },
    {
        id = "ModuleHeaders",
        title = "Read every module's header",
        summary = "A step function that reads the header fields of the player's modules on a worker thread and returns them when done.",
        uses = { "QuestModules.ReadHeaders", "QuestModules.TakeHeaders" },
        example = [[
local readId = nil

-- Call every update until it returns the headers or a reason.
local function ReadMyHeaders()
    if not readId then
        local reason
        readId, reason = QuestModules.ReadHeaders("mine")
        return nil, reason
    end
    local headers, reason = QuestModules.TakeHeaders(readId)
    if reason == "pending" then
        return nil
    end
    readId = nil
    return headers, reason -- each: name, parsed, id, kind, title, minLevel ...
end]],
    },
    {
        id = "CommunitySync",
        title = "Fetch new community modules",
        summary = "Functions that ask the launcher for new community modules and tell when the folder changed.",
        uses = { "QuestModules.RequestCommunitySync", "QuestModules.GetRevision", "QuestModules.ReloadFiles" },
        example = [[
local revisionBefore = nil

local function RequestSync()
    revisionBefore = QuestModules.GetRevision()
    return QuestModules.RequestCommunitySync() -- the launcher checks at most once a minute
end

local function SyncArrived()
    return revisionBefore ~= nil and QuestModules.GetRevision() ~= revisionBefore
end

local function AfterExternalEdit()
    return QuestModules.ReloadFiles()
end]],
    },
})
end
