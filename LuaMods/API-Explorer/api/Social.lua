-- Social: friends, Free Company members and linkshells, the mailbox and the Party Finder.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
SocialApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Social", icon = Icons.Users,
    source = "FFXIVMinion.d.lua / Social, Mail, PartyFinder",
    summary = "Friends, Free Company members, linkshells, mail and Party Finder.",
    tabs = {
        { id = "people", label = "People" },
        { id = "mail", label = "Mail" },
        { id = "finder", label = "Party Finder" },
    },
    members = {},
}

local submitted = row("submitted", "boolean", "The request was sent.")
local requestStatus = row("status", "string", "Submitted, Pending within one second of the last request, Unavailable or NativeFault.")

local function add(tab, name, arguments, returnType, summary, parameters, returns, sideEffect)
    local id = name
    group.members[#group.members + 1] = {
        tab = tab, id = id, name = name:match("%.(.+)$"), kind = "function", signature = id .. "(" .. arguments .. "): " .. returnType, summary = summary,
        parameters = parameters, returns = returns, sideEffect = sideEffect, command = sideEffect and true or nil, action = id,
    }
end

add("people", "Social.GetFriends", "", "Api.Social.Character[]?", "The friend list as the server last sent it.", nil,
    { row("friends", "Api.Social.Character[]?", "Nil while it cannot be read. Job and place are 0 while offline.") })
add("people", "Social.RequestFriends", "", "boolean, string", "Ask the server for the friend list.", nil, { submitted, requestStatus }, "Sends one request.")
add("people", "Social.GetCompanyMembers", "", "Api.Social.Character[]?", "The members of your Free Company as the server last sent them.", nil,
    { row("members", "Api.Social.Character[]?", "Incomplete until RequestCompanyMembers was answered; nil while it cannot be read.") })
add("people", "Social.RequestCompanyMembers", "", "boolean, string", "Ask the server for the members of your Free Company.", nil, { submitted, requestStatus }, "Sends one request.")
add("people", "Social.GetLinkshells", "", "Api.Social.Linkshell[]?", "Your linkshells.", nil,
    { row("linkshells", "Api.Social.Linkshell[]?", "Number (of the chat commands) and Name.") })
add("people", "Social.GetCrossWorldLinkshells", "", "Api.Social.Linkshell[]?", "Your cross-world linkshells.", nil,
    { row("linkshells", "Api.Social.Linkshell[]?", "Number (of the chat commands) and Name.") })

add("people", "Social.RequestExamine", "target: Api.Entity|integer", "boolean, string", "Ask for a player's gear and attributes, without the game's window. This page examines your target, or yourself.",
    { row("target", "Api.Entity|integer", "Entity handle or object ID of a player.") },
    { submitted, row("status", "string", "Submitted, Pending, Rejected (not a player), Unavailable or NativeFault.") }, "The game tells the player.")
add("people", "Social.GetExamined", "", "Api.Social.Examined?", "The last player you examined. The gear is in InventoryType.Examine.", nil,
    { row("player", "Api.Social.Examined?", "Nil until the server answered.") })

local letterStatus = row("status", "string", "Submitted, Stale (another letter stands there now), Unavailable or NativeFault.")
local letterInput = { row("letter", "Api.Mail.Letter", "A letter of GetLetters. This page takes the one at the index above.") }
add("mail", "Mail.GetUnreadCount", "", "integer?", "Unread letters, known without a mailbox.", nil, { row("count", "integer?", "Nil while it cannot be read.") })
add("mail", "Mail.GetLetters", "", "Api.Mail.Letter[]?", "The letters of the open mailbox.", nil, { row("letters", "Api.Mail.Letter[]?", "Newest first; nil while no mailbox is open.") })
add("mail", "Mail.TakeAttachments", "letter: Api.Mail.Letter", "boolean, string", "Take everything attached to a letter.", letterInput, { submitted, letterStatus },
    "Moves the items and the gil into your bags.")
add("mail", "Mail.Delete", "letter: Api.Mail.Letter", "boolean, string", "Delete a letter without attachments.", letterInput, { submitted, letterStatus }, "Deletes the letter.")

add("finder", "PartyFinder.GetListings", "", "Api.PartyFinder.Listing[]?", "The recruitments the open Party Finder received last.", nil,
    { row("listings", "Api.PartyFinder.Listing[]?", "At most 50 per request; nil while the window is closed.") })
add("finder", "PartyFinder.RequestListings", "category?: integer", "boolean, string", "Ask for the recruitments of a category.",
    { row("category", "integer?", "PartyFinderCategory; None is every category. Default: repeat the last search.") }, { submitted, requestStatus }, "Sends one request.")
add("finder", "PartyFinder.OpenListing", "id: string", "boolean, string", "Open the details of a recruitment.",
    { row("id", "string", "Listing.Id.") }, { submitted, row("status", "string", "Submitted, Unavailable (window closed) or NativeFault.") }, "Opens a window.")

ApiExplorerRegistry.Register(group)

local categoryNames, categoryValues = {}, {}
for value = 0, 16 do
    categoryNames[value + 1] = PartyFinderCategoryNames[value]
    categoryValues[value + 1] = value
end

function SocialApiExplorer.Create(app, state)
    state.letterIndex = 1
    state.category = 0
    state.listingId = ""
    state.lastResult = ""
end

function SocialApiExplorer.Apply(app, state, pending)
    if pending.letterIndex ~= nil then
        state.letterIndex = math.max(1, math.min(130, pending.letterIndex))
    end
    if pending.category ~= nil then
        state.category = pending.category
    end
    if pending.listingId ~= nil then
        state.listingId = pending.listingId
    end
end

local function charactersResult(characters)
    local result = App.TableResult({ "Name", "IsOnline", "World", "ClassJobId", "TerritoryId", "FreeCompanyTag", "IsPending" })
    result.empty = "Nobody is listed."
    for _, character in ipairs(characters) do
        App.AddRow(result, character.Name, character.IsOnline, character.CurrentWorldId, character.ClassJobId, character.TerritoryId, character.FreeCompanyTag, character.IsPending)
    end
    return result
end

local function linkshellsResult(linkshells)
    local result = App.TableResult({ "Number", "Name" })
    result.empty = "No linkshell."
    for _, linkshell in ipairs(linkshells) do
        App.AddRow(result, linkshell.Number, linkshell.Name)
    end
    return result
end

local function lettersResult(letters)
    local result = App.TableResult({ "Index", "SenderName", "Kind", "IsRead", "SentAt", "Gil", "Attachments" })
    result.empty = "No letters."
    for _, letter in ipairs(letters) do
        local items = {}
        for index, attachment in ipairs(letter.Attachments) do
            items[index] = string.format("%dx %s%s", attachment.Count, tostring(Items.GetItemName(attachment.ItemId)), attachment.IsHQ and " HQ" or "")
        end
        App.AddRow(result, letter.Index, letter.SenderName, letter.Kind, letter.IsRead, letter.SentAt, letter.Gil, table.concat(items, ", "))
    end
    return result
end

local function listingsResult(listings)
    local result = App.TableResult({ "Id", "Category", "Duty", "Members", "MinimumItemLevel", "SecondsLeft", "LeaderName", "Comment" })
    result.empty = "No recruitment."
    for _, listing in ipairs(listings) do
        App.AddRow(result, listing.Id, PartyFinderCategoryNames[listing.Category], listing.ContentFinderConditionId or listing.ContentRouletteId or "",
            listing.MemberCount .. "/" .. listing.SlotCount, listing.MinimumItemLevel, listing.SecondsLeft, listing.LeaderName, listing.Comment)
    end
    return result
end

local function examinedResult(player)
    local result = App.TableResult({ "Field", "Value" })
    for _, field in ipairs({ "Name", "EntityId", "HomeWorldId", "ClassJobId", "Level", "SyncedLevel", "ItemLevel", "TitleId", "GrandCompany", "GrandCompanyRank" }) do
        App.AddRow(result, field, player[field])
    end
    for rowId, value in pairs(player.Attributes) do
        local param = GameData.GetCachedRow("BaseParam", rowId)
        App.AddRow(result, param and param.Name ~= "" and param.Name or "Attributes[" .. rowId .. "]", value)
    end
    return result
end

local results = {
    ["Social.GetExamined"] = examinedResult,
    ["Social.GetFriends"] = charactersResult, ["Social.GetCompanyMembers"] = charactersResult,
    ["Social.GetLinkshells"] = linkshellsResult, ["Social.GetCrossWorldLinkshells"] = linkshellsResult,
    ["Mail.GetLetters"] = lettersResult, ["PartyFinder.GetListings"] = listingsResult,
}
local tables = { Social = Social, Mail = Mail, PartyFinder = PartyFinder }

-- The letter the page's index names, or nil with a note.
local function chosenLetter(state)
    local letters = Mail.GetLetters()
    if not letters then
        return nil, "No mailbox is open."
    end
    return letters[state.letterIndex], "No letter " .. state.letterIndex .. "."
end

function SocialApiExplorer.Execute(app, state, action)
    local owner, name = action:match("^(%a+)%.(%a+)$")
    local call = owner and tables[owner] and tables[owner][name]
    if not call then
        return
    end
    local argument
    if action == "Mail.TakeAttachments" or action == "Mail.Delete" then
        local letter, note = chosenLetter(state)
        if not letter then
            state.lastResult = note
            return
        end
        argument = letter
    elseif action == "PartyFinder.RequestListings" then
        argument = state.category
    elseif action == "PartyFinder.OpenListing" then
        argument = state.listingId
    elseif action == "Social.RequestExamine" then
        argument = Target.Get() or Entities.GetPlayer()
    end
    local ok, value, status = app:CheckedCall("Social", action, call, argument)
    if not ok then
        state.lastResult = App.FormatResult(value)
    elseif results[action] and value then
        state.lastResult = results[action](value)
    else
        state.lastResult = app:ReturnsResult("Social", action, value, status)
    end
end

local letterIndexInput = { { key = "letterIndex", label = "letter", type = "int", tooltip = "Letter.Index in the open mailbox" } }
group.inputs = {
    ["Mail.TakeAttachments"] = letterIndexInput,
    ["Mail.Delete"] = letterIndexInput,
    ["PartyFinder.RequestListings"] = { { key = "category", label = "category", type = "choice", options = categoryNames, values = categoryValues } },
    ["PartyFinder.OpenListing"] = { { key = "listingId", label = "id", type = "text", tooltip = "Listing.Id" } },
}

group.create = SocialApiExplorer.Create
group.apply = SocialApiExplorer.Apply
group.execute = SocialApiExplorer.Execute
end
