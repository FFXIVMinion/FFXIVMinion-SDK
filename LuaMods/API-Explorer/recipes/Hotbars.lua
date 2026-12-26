-- Hotbar and macro recipes, for the Recipes sections and the generated api-examples files.
-- Changing a hotbar or a macro is a function you call.
do
ApiExplorerRegistry.AddRecipes("Hotbars", [[
Hotbars reads and changes the hotbar slots of the current job, Macros the character's macros and the
shared ones. The game saves every change, as if the player made it, so change only what the player asked
for and prefer an empty place.]], {
    {
        id = "HotbarActions",
        title = "List the actions on the first hotbar",
        summary = "Names the actions in the slots of hotbar 1.",
        uses = { "Hotbars.Get" },
        safe = true,
        expect = "^Hotbar 1: ",
        example = [[
local names = {}
for slot, content in pairs(Hotbars.Get(1) or {}) do
    if content.Type == HotbarSlotType.Action then
        local action = GameData.GetRow("Action", content.Id)
        names[#names + 1] = slot .. " " .. tostring(action and action.Name)
    end
end
log("Hotbar 1: " .. table.concat(names, ", "))]],
    },
    {
        id = "MacroOnHotbar",
        title = "Put a macro on a hotbar",
        summary = "A function that writes a macro into the first empty place and shows it in the first empty slot of a hotbar.",
        uses = { "Macros.Get", "Macros.Set", "Hotbars.GetSlot", "Hotbars.Set" },
        example = [[
-- lines: a list of chat commands. Returns the macro's number, or nil without a free place.
local function AddMacro(hotbar, name, lines)
    for number = 0, 99 do
        if not Macros.Get(number) then
            if not Macros.Set(number, { Name = name, Lines = lines }) then
                return nil
            end
            for slot = 1, 12 do
                if Hotbars.GetSlot(hotbar, slot) == HotbarSlotType.Empty then
                    Hotbars.Set(hotbar, slot, HotbarSlotType.Macro, number) -- a shared macro is 256 + number
                    break
                end
            end
            return number
        end
    end
    return nil
end]],
    },
})
end
