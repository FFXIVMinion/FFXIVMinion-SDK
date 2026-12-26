-- Social recipes, for the Recipes sections and the generated api-examples files.
-- Emptying the mailbox is a function you call.
do
ApiExplorerRegistry.AddRecipes("Social", [[
Social reads the friend list, the members of your Free Company and your linkshells; the server sends the
lists again when you ask. It also examines a player's gear without the game's window. Mail works on the letters while a mailbox or a delivery moogle's list is open.
PartyFinder reads the recruitments while the Party Finder is open; Chat.Send("/pfinder") opens it.]], {
    {
        id = "OnlineCompanyMembers",
        title = "List the Free Company members who are online",
        summary = "Asks for the member list and names who is online, with job and zone.",
        uses = { "Social.RequestCompanyMembers", "Social.GetCompanyMembers", "World.GetTerritoryName" },
        safe = true,
        expect = "^Members: ",
        example = [[
Social.RequestCompanyMembers() -- the answer arrives a moment later
local members = Social.GetCompanyMembers() or {}
local online = {}
for _, member in ipairs(members) do
    if member.IsOnline then
        online[#online + 1] = member.Name .. " in " .. tostring(World.GetTerritoryName(member.TerritoryId))
    end
end
log(string.format("Members: %d listed, %d online %s", #members, #online, table.concat(online, ", ")))]],
    },
    {
        id = "ExamineGear",
        title = "Check another player's gear",
        summary = "Two functions: the first asks, the second reads the answer about half a second later and lists pieces without materia.",
        uses = { "Social.RequestExamine", "Social.GetExamined" },
        example = [[
local function Ask(player) -- an entity handle; the game tells the player
    return Social.RequestExamine(player)
end
local function Report()
    local player = Social.GetExamined()
    if not player then
        return -- not answered yet: ask again on a later update
    end
    log(string.format("%s: level %d, item level %d, %d HP", player.Name, player.Level, player.ItemLevel, player.Attributes[7] or 0))
    for slot = 0, 12 do
        local item = Inventory.GetSlot(InventoryType.Examine, slot)
        if item and item.ItemId ~= 0 and (item:GetMateriaIds() or 0) == 0 then
            log("No materia: " .. Items.GetItemName(item.ItemId))
        end
    end
end]],
    },
    {
        id = "EmptyMailbox",
        title = "Take everything out of the mailbox",
        summary = "A function that takes the attachments of one letter per call and closes the mailbox when none is left.",
        uses = { "Mail.GetLetters", "Mail.TakeAttachments", "Inventory.GetFreeSlots", "GameGUI.CloseMail" },
        example = [[
-- Call it every two seconds with the mailbox open: the server answers one letter
-- at a time. Returns the letter it took from, or nil.
local function TakeNext()
    for _, letter in ipairs(Mail.GetLetters() or {}) do
        if (#letter.Attachments > 0 or letter.Gil > 0) and Inventory.GetFreeSlots() >= #letter.Attachments then
            if Mail.TakeAttachments(letter) then
                return letter
            end
        end
    end
    GameGUI.CloseMail()
    return nil
end]],
    },
    {
        id = "FindRecruitment",
        title = "Find a Party Finder recruitment my job can join",
        summary = "Reads the open Party Finder and lists the recruitments with a free place for the current job.",
        uses = { "PartyFinder.GetListings", "Entities.GetPlayer" },
        safe = true,
        expect = "^Party Finder: ",
        example = [[
local job = Entities.GetPlayer().ClassJobId
local found = {}
for _, listing in ipairs(PartyFinder.GetListings() or {}) do
    local hasPlace = false
    for _, slot in ipairs(listing.Slots) do
        if not slot.MemberClassJobId then
            for _, accepted in ipairs(slot.ClassJobIds) do
                hasPlace = hasPlace or accepted == job
            end
        end
    end
    if hasPlace and not listing.IsPrivate then
        found[#found + 1] = listing.LeaderName .. " (" .. PartyFinderCategoryNames[listing.Category] .. ")"
    end
end
log(string.format("Party Finder: %d recruitments for my job %s", #found, table.concat(found, ", ", 1, math.min(3, #found))))]],
    },
})
end
