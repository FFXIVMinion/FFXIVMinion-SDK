-- Crafting recipes: several calls doing one task, for the Recipes section and
-- the generated api-examples file. Opening recipes, synthesis and solves are
-- functions you call.
do
ApiExplorerRegistry.AddRecipes("Crafting", [[
Crafting covers the crafting log and the synthesis: recipe data from Data.bin, what blocks a
crafter from a recipe, the open notebook and its ingredient rows, the running synthesis (progress,
quality, condition) and quick synthesis, and a pure simulator and planner (`Crafting.PlanCraft`,
stored macros, a macro solver on a worker thread). Most tasks start with `Crafting.FindRecipes`
(what makes an item) and `Crafting.GetCrafter`, then `Crafting.CreateCraftState` for planning.
Crafting actions are used with `Actions.Use` and the IDs from `Crafting.GetCraftActionId`.]], {
    {
        id = "PlanOffline",
        title = "Plan a synthesis without crafting",
        summary = "A recipe from Data.bin, a crafter built by hand, the starting state, one simulated action, the planner's next action and a stored macro.",
        uses = { "Crafting.GetRecipe", "Crafting.FindRecipes", "Crafting.CreateCraftState", "Crafting.SimulateCraftAction",
            "Crafting.PlanCraft", "Crafting.FindStoredMacro", "Crafting.GetCraftActionInfo", "Crafting.GetCraftActionId" },
        safe = true,
        expect = "^Recipe %d+ makes %d+: plan %a+",
        example = [[
-- The first Recipe row that exists; a real addon starts from Crafting.FindRecipes(itemId).
local recipe
for recipeId = 1, 100 do
    recipe = Crafting.GetRecipe(recipeId)
    if recipe then
        break
    end
end
-- A crafter for planning; Crafting.GetCrafter() reads the current job's real values.
local crafter = { ClassJobId = recipe.ClassJobId, Level = 100, Craftsmanship = 4000, Control = 4000, CP = 600,
    IsSpecialist = false, Delineations = 0, MissingActions = {} }
local state = Crafting.CreateCraftState(recipe, crafter)
local plan = Crafting.PlanCraft(state) -- target nil: finish with the least CP
local after = Crafting.SimulateCraftAction(state, "BasicSynthesis")
local macro = Crafting.FindStoredMacro(state)
log(string.format("Recipe %d makes %d: plan %s, next %s, %s steps; Basic Synthesis gives %d progress; stored macro %s",
    recipe.RecipeId, recipe.ItemId, plan.Reason, tostring(plan.Action), tostring(plan.Steps), after and after.Progress or 0,
    macro and (macro.Steps .. " steps") or "none"))
local info = Crafting.GetCraftActionInfo("BasicSynthesis")
local actionType, actionId = Crafting.GetCraftActionId("BasicSynthesis", recipe.ClassJobId)
log(string.format("Basic Synthesis: level %d, %d durability, action %s/%s; %d recipes make item %d", info.Level,
    info.Durability, tostring(actionType), tostring(actionId), #Crafting.FindRecipes(recipe.ItemId), recipe.ItemId))]],
    },
    {
        id = "CanCraft",
        title = "Check what blocks a recipe",
        summary = "The current job's crafter values and the blockers of the first recipe for that job, for normal and quick synthesis.",
        uses = { "Crafting.GetCrafter", "Crafting.CheckRecipe", "Crafting.GetRecipe" },
        safe = true,
        needs = "character",
        expect = "^Crafter: ",
        example = [[
local CARPENTER = 8 -- ClassJob row 8; values are known only for the current job
local crafter = Crafting.GetCrafter() or Crafting.GetCrafter(CARPENTER)
log(string.format("Crafter: job %d level %s, craftsmanship %s, control %s, CP %s", crafter.ClassJobId,
    tostring(crafter.Level), tostring(crafter.Craftsmanship), tostring(crafter.Control), tostring(crafter.CP)))
for recipeId = 1, 500 do
    local recipe = Crafting.GetRecipe(recipeId)
    if recipe and recipe.ClassJobId == crafter.ClassJobId then
        local reasons = {}
        for _, blocker in ipairs(Crafting.CheckRecipe(recipe, crafter)) do
            reasons[#reasons + 1] = blocker.Reason .. (blocker.Id and (" " .. blocker.Id) or "")
        end
        local quick = Crafting.CheckRecipe(recipe, crafter, Crafting.Mode.Quick)
        log(string.format("Recipe %d: %s; quick synthesis blockers %d", recipeId,
            #reasons > 0 and table.concat(reasons, ", ") or "craftable", #quick))
        break
    end
end]],
    },
    {
        id = "Notebook",
        title = "Read the open crafting log",
        summary = "The notebook's list and selection, the selected recipe's ingredient rows with what you have, and the quick synthesis limit.",
        uses = { "Crafting.GetRecipeNote", "Api.RecipeNote:GetRecipeId", "Api.RecipeNote:GetMaterial",
            "Crafting.HasAllMaterialsSelected", "Crafting.GetMaxQuickSynthesisCount" },
        safe = true,
        needs = "notebook",
        expect = "^Notebook: %d+ recipes",
        example = [[
local note = Crafting.GetRecipeNote()
log(string.format("Notebook: %d recipes, first %s, selected %s makes %s, busy %s", note.RecipeCount or 0,
    tostring(note:GetRecipeId(1)), tostring(note.RecipeId), tostring(note.ResultItemId), tostring(note.IsBusy)))
for slot = 1, note.MaterialCount do
    local material = note:GetMaterial(slot)
    if material then
        log(string.format("  %s: %d needed, %d NQ + %d HQ set, have %d NQ %d HQ", Items.GetItemName(material.ItemId) or
            tostring(material.ItemId), material.Required or 0, material.NQ or 0, material.HQ or 0, material.AvailableNQ or 0,
            material.AvailableHQ or 0))
    end
end
log(string.format("All set %s, quick synthesis up to %s", tostring(Crafting.HasAllMaterialsSelected()),
    tostring(Crafting.GetMaxQuickSynthesisCount())))]],
    },
    {
        id = "SynthesisState",
        title = "Follow a running synthesis",
        summary = "Step, condition, progress, quality and durability of the synthesis, copied into a craft state and planned from there.",
        uses = { "Crafting.GetSynthesis", "Crafting.UpdateCraftState", "Crafting.GetCrafter", "Crafting.GetRecipe",
            "Crafting.CreateCraftState", "Crafting.PlanCraft" },
        safe = true,
        needs = "crafting",
        expect = "^Synthesis: step %d+",
        example = [[
local synthesis = Crafting.GetSynthesis()
log(string.format("Synthesis: step %d, condition %s, progress %s/%s, quality %s/%s, durability %s/%s", synthesis.Step or 0,
    tostring(synthesis.Condition), tostring(synthesis.Progress), tostring(synthesis.MaxProgress), tostring(synthesis.Quality),
    tostring(synthesis.MaxQuality), tostring(synthesis.Durability), tostring(synthesis.MaxDurability)))
-- Keep one state per synthesis in an addon; here a fresh one is synced to the window.
local crafter = Crafting.GetCrafter()
local recipe = Crafting.GetRecipe(synthesis.RecipeId, crafter and crafter.Level)
local state = recipe and crafter and Crafting.CreateCraftState(recipe, crafter)
if state then
    local updated, status = Crafting.UpdateCraftState(state)
    local plan = Crafting.PlanCraft(state)
    log(string.format("Synced %s (%s); next %s", tostring(updated), status, tostring(plan.Action)))
end]],
    },
    {
        id = "CraftItem",
        title = "Open a recipe and craft it",
        summary = "Functions that open and select a recipe, set the ingredients, start a normal, trial or quick synthesis, use the planned action each step, and quit.",
        uses = { "Crafting.OpenRecipe", "Crafting.SelectRecipe", "Crafting.SetMaterial", "Crafting.CanStart",
            "Crafting.Start", "Crafting.StartTrial", "Crafting.StartQuickSynthesis", "Crafting.GetQuickSynthesis",
            "Crafting.CancelSynthesis", "Crafting.CancelQuickSynthesis", "Crafting.GetCraftActionId",
            "Crafting.UpdateCraftState", "Crafting.PlanCraft" },
        example = [[
local function OpenAndSelect(recipeId)
    return Crafting.OpenRecipe(recipeId, Crafting.Context.Normal) -- the log opens it in its class tab
end

-- Picks NQ items first for every row, then starts; one call per update until it starts.
local function StartCraft(quick, quantity)
    local note = Crafting.GetRecipeNote()
    if not note or note.IsBusy then
        return false, "notebook not ready"
    end
    if not note.RecipeId then
        return Crafting.SelectRecipe(1)
    end
    for slot = 1, note.MaterialCount do
        local material = note:GetMaterial(slot)
        if material and (material.NQ or 0) + (material.HQ or 0) < (material.Required or 0) then
            local nq = math.min(material.Required, material.AvailableNQ or 0)
            return Crafting.SetMaterial(slot, nq, material.Required - nq)
        end
    end
    if quick then
        return Crafting.StartQuickSynthesis(quantity, false)
    end
    if not Crafting.CanStart(Crafting.Mode.Normal) then -- may print the game's own error
        return Crafting.StartTrial()
    end
    return Crafting.Start()
end

-- One synthesis step: sync the state, plan, use the action. state: from Crafting.CreateCraftState.
local function CraftStep(state, classJobId)
    local updated = Crafting.UpdateCraftState(state)
    if not updated then
        return false -- an action is pending or the window is not updated yet
    end
    local plan = Crafting.PlanCraft(state)
    if not plan.Action then
        return Crafting.CancelSynthesis() -- CannotFinish: give up the materials safely
    end
    local actionType, actionId = Crafting.GetCraftActionId(plan.Action, classJobId)
    return Actions.Use(actionType, actionId)
end

local function StopQuick()
    local quick = Crafting.GetQuickSynthesis()
    if quick and quick.IsRunning then
        return Crafting.CancelQuickSynthesis() -- after the current item
    end
    return false
end]],
    },
    {
        id = "SolveMacro",
        title = "Solve a macro on the worker thread",
        summary = "Functions that start a solve from a fresh craft state, poll it once per update and cancel it.",
        uses = { "Crafting.StartCraftSolve", "Crafting.GetCraftSolve", "Crafting.CancelCraftSolve" },
        example = [[
-- Large expert recipes take up to a minute and much memory; a known solve is instant.
local function StartSolve(state, targetQuality)
    return Crafting.StartCraftSolve(state, { TargetQuality = targetQuality, AllowLowerQuality = true })
end

-- Returns the action list once; nil while running.
local function PollSolve(id)
    local status, result, reason = Crafting.GetCraftSolve(id)
    if status == "Running" then
        return nil
    elseif status == "Solved" then
        return result.Actions
    end
    return false, reason or status
end

local function StopSolve(id)
    return Crafting.CancelCraftSolve(id)
end]],
    },
    {
        id = "FirmamentSupplies",
        title = "List the Firmament crafter collectables",
        summary = "The collectables a Carpenter turns in at the Firmament with level range and reward tiers.",
        uses = { "Crafting.GetFirmamentSupplies" },
        safe = true,
        expect = "^Carpenter supplies: [1-9]%d*",
        example = [[
local CARPENTER = 8 -- ClassJob row 8
local supplies = Crafting.GetFirmamentSupplies(CARPENTER) or {}
local first = supplies[1]
log(string.format("Carpenter supplies: %d; first item %s for levels %s to %s, %d tiers", #supplies,
    tostring(first and first.ItemId), tostring(first and first.LevelMin), tostring(first and first.LevelMax),
    first and #first.Tiers or 0))]],
    },
})
end
