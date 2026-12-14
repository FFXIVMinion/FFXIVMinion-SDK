-- Crafting: the open notebook, the running synthesis and notebook commands.
-- Live values refresh at the panel rate; commands and the game's recipe check
-- run only from their Run button.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
CraftingApiExplorer = {}

local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Crafting", icon = Icons.Wrench or Icons.Flask or Icons.Cube,
    source = "FFXIVMinion.d.lua / Crafting",
    summary = "Recipe notebook, synthesis values and crafting commands.",
    tabs = {
        { id = "live", label = "Live" },
        { id = "data", label = "Data" },
        { id = "commands", label = "Commands" },
    },
    members = {},
}

local function add(tab, id, name, kind, signature, summary, parameters, returns, action, liveKey)
    local member = {
        tab = tab, id = id, name = name, kind = kind,
        signature = signature, summary = summary, parameters = parameters,
        returns = returns, action = action, liveKey = liveKey,
    }
    group.members[#group.members + 1] = member
    return member
end

local function commandResult(statuses)
    return { row("submitted", "boolean", "Request sent."), row("status", "string", statuses) }
end

-- Live ------------------------------------------------------------------------
add("live", "Crafting.GetRecipeNote", "GetRecipeNote", "function",
    "Crafting.GetRecipeNote(): Api.RecipeNote?", "Open notebook handle, or nil.",
    nil, { row("note", "Api.RecipeNote?", "Reused handle.") }, nil, "Crafting.GetRecipeNote")
local noteProperties = {
    { "Kind", "integer?", "Crafting.Context value." },
    { "RecipeCount", "integer?", "Recipes in the list." },
    { "IsBusy", "boolean?", "The notebook is loading." },
    { "SelectedIndex", "integer?", "Selected list position, 1-based." },
    { "RecipeId", "integer?", "Selected Recipe row ID." },
    { "ResultItemId", "integer?", "Item the recipe makes." },
}
for _, spec in ipairs(noteProperties) do
    add("live", "RecipeNote." .. spec[1], spec[1], "property",
        "note." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "RecipeNote." .. spec[1])
end
add("live", "RecipeNote.GetMaterial", "GetMaterial", "function",
    "note:GetMaterial(slot: integer): Api.RecipeMaterial?",
    "Ingredient row handle; the live value lists ItemId NQ/HQ of Required per row.",
    { row("slot", "integer", "1 to MaterialCount.") },
    { row("material", "Api.RecipeMaterial?", "Nil for an empty row.") }, nil, "RecipeNote.GetMaterial")
add("live", "Crafting.HasAllMaterialsSelected", "HasAllMaterialsSelected", "function",
    "Crafting.HasAllMaterialsSelected(): boolean?", "Every row fully allocated. API-Lib.",
    nil, { row("complete", "boolean?", "Nil without a selection.") }, nil, "Crafting.HasAllMaterialsSelected")

add("live", "Crafting.GetSynthesis", "GetSynthesis", "function",
    "Crafting.GetSynthesis(): Api.Synthesis?", "The running normal or trial synthesis with the Synthesis window's live values. API-Lib.",
    nil, { row("synthesis", "Api.Synthesis?", "Reused read-only view; nil while no synthesis runs.") }, nil, "Crafting.GetSynthesis")
local synthesisProperties = {
    { "RecipeId", "integer?", "Recipe row ID." },
    { "Step", "integer?", "Current step." },
    { "Condition", "integer?", "Crafting.Condition value." },
    { "IsTrial", "boolean?", "Trial synthesis." },
    { "IsActionPending", "boolean?", "An action is unanswered." },
    { "Progress", "integer?", "Window value; nil until the window shows the current step." },
    { "MaxProgress", "integer?", "Window value." },
    { "Quality", "integer?", "Window value." },
    { "MaxQuality", "integer?", "Window value." },
    { "Durability", "integer?", "Window value." },
    { "MaxDurability", "integer?", "Window value." },
    { "HqChance", "integer?", "Percent; nil when the recipe cannot be high quality." },
    { "Collectability", "integer?", "Nil when the recipe is not collectable." },
}
for _, spec in ipairs(synthesisProperties) do
    add("live", "Synthesis." .. spec[1], spec[1], "property",
        "synthesis." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "Synthesis." .. spec[1])
end

add("live", "Crafting.GetQuickSynthesis", "GetQuickSynthesis", "function",
    "Crafting.GetQuickSynthesis(): Api.QuickSynthesis?", "The running quick synthesis with the SynthesisSimple window's results. API-Lib.",
    nil, { row("quick", "Api.QuickSynthesis?", "Reused read-only view; nil while none exists.") }, nil, "Crafting.GetQuickSynthesis")
local quickProperties = {
    { "RecipeId", "integer?", "Recipe row ID." },
    { "Requested", "integer?", "Items requested." },
    { "Processed", "integer?", "Items finished." },
    { "IsRunning", "boolean?", "Processed below Requested." },
    { "NQ", "integer?", "Window value; nil until the window shows the current count." },
    { "HQ", "integer?", "Window value." },
    { "Failed", "integer?", "Window value." },
}
for _, spec in ipairs(quickProperties) do
    add("live", "QuickSynthesis." .. spec[1], spec[1], "property",
        "quick." .. spec[1] .. ": " .. spec[2], spec[3], nil,
        { row("value", spec[2], spec[3]) }, nil, "QuickSynthesis." .. spec[1])
end

-- Data ------------------------------------------------------------------------
add("data", "Crafting.FindRecipes", "FindRecipes", "function",
    "Crafting.FindRecipes(itemId: integer): Api.Crafting.Recipe[]",
    "The recipes that make an item: crafter, level, yield and ingredients. API-Lib.",
    { row("itemId", "integer", "Item row ID.") },
    { row("recipes", "Api.Crafting.Recipe[]", "RecipeId, ClassJobId, Level, Yield, Ingredients; empty when nothing makes it.") }, "FindRecipes")
add("data", "Crafting.GetFirmamentSupplies", "GetFirmamentSupplies", "function",
    "Crafting.GetFirmamentSupplies(classJobId?: integer): Api.Crafting.FirmamentSupply[]?",
    "Firmament collectables of a crafter job: item, level range, term, and per tier the rating with experience, scrips and points (also after the restoration phase). Static data; the live turn-in window is not read. API-Lib.",
    { row("classJobId", "integer?", "8 to 15; 0 here means every job.") },
    { row("supplies", "Api.Crafting.FirmamentSupply[]?", "New tables; nil when Data.bin lacks the sheet.") }, "GetFirmamentSupplies")
add("data", "RecipeNote.GetRecipeId", "GetRecipeId", "function",
    "note:GetRecipeId(index: integer): integer?", "Recipe row ID at a list position.",
    { row("index", "integer", "1-based list position.") },
    { row("recipeId", "integer?", "Nil past RecipeCount.") }, "GetRecipeId")
add("data", "Crafting.GetMaxQuickSynthesisCount", "GetMaxQuickSynthesisCount", "function",
    "Crafting.GetMaxQuickSynthesisCount(useHQ?: boolean): integer?", "Largest allowed quick synthesis quantity.",
    { row("useHQ", "boolean?", "Count HQ ingredients.") },
    { row("maximum", "integer?", "Nil without a selection.") }, "GetMaxQuickSynthesisCount")
add("data", "Crafting.GetRecipe", "GetRecipe", "function",
    "Crafting.GetRecipe(recipeId: integer, crafterLevel?: integer): Api.Crafting.Recipe?",
    "One recipe from Data.bin: maxima, requirements, flags and ingredients. API-Lib.",
    { row("recipeId", "integer", "Recipe row ID."), row("crafterLevel", "integer?", "For level-adjusted recipes; 0 here means none.") },
    { row("recipe", "Api.Crafting.Recipe?", "New table; nil for a missing row.") }, "GetRecipe")
add("data", "Crafting.GetCraftActionId", "GetCraftActionId", "function",
    "Crafting.GetCraftActionId(action: Api.Crafting.ActionName, classJobId: integer): integer?, integer?",
    "The action type and ID a crafter job uses for an action. API-Lib.",
    { row("action", "Api.Crafting.ActionName", "Action name."), row("classJobId", "integer", "Crafter ClassJob, 8 to 15.") },
    { row("actionType", "integer?", "ActionType.CraftAction or ActionType.Action."), row("actionId", "integer?", "Nil for a Data.bin mismatch.") }, "GetCraftActionId")
add("data", "Crafting.GetCraftActionInfo", "GetCraftActionInfo", "function",
    "Crafting.GetCraftActionInfo(action: Api.Crafting.ActionName): Api.Crafting.ActionInfo?",
    "Level, CP, durability, efficiency and success rate of an action. API-Lib.",
    { row("action", "Api.Crafting.ActionName", "Action name.") },
    { row("info", "Api.Crafting.ActionInfo?", "New table; nil for an unknown name.") }, "GetCraftActionInfo")
add("data", "Crafting.GetCrafter", "GetCrafter", "function",
    "Crafting.GetCrafter(classJobId?: integer): Api.Crafting.Crafter?",
    "A crafter job's level, stats, specialist state, Delineations and missing unlocks, read now. API-Lib.",
    { row("classJobId", "integer?", "8 to 15; 0 here means the current job.") },
    { row("crafter", "Api.Crafting.Crafter?", "Stats only for the current job.") }, "GetCrafter")
add("data", "Crafting.CheckRecipe", "CheckRecipe", "function",
    "Crafting.CheckRecipe(recipe: Api.Crafting.Recipe, crafter: Api.Crafting.Crafter, mode?: integer): Api.Crafting.Blocker[]",
    "What keeps the character from crafting the recipe now; CurrentJob means a job switch is needed. Uses the Recipe ID, the crafter of its job and the Mode. API-Lib.",
    { row("recipe", "Api.Crafting.Recipe", "From the Recipe ID."), row("crafter", "Api.Crafting.Crafter", "Crafting.GetCrafter of the recipe's job."),
      row("mode", "integer?", "Crafting.Mode value.") },
    { row("blockers", "Api.Crafting.Blocker[]", "Empty when nothing blocks.") }, "CheckRecipe")
add("data", "Crafting.CreateCraftState", "CreateCraftState", "function",
    "Crafting.CreateCraftState(recipe: Api.Crafting.Recipe, crafter: Api.Crafting.Crafter, options?: Api.Crafting.CraftStateOptions): Api.Crafting.CraftState?, string?",
    "The recipe's starting state with the crafter of its job: base progress and quality. Pure. API-Lib.",
    { row("recipe", "Api.Crafting.Recipe", "From the Recipe ID."), row("crafter", "Api.Crafting.Crafter", "Its job; stats only while it is the current job."),
      row("options", "Api.Crafting.CraftStateOptions?", "Here only the first Condition.") },
    { row("state", "Api.Crafting.CraftState?", "Nil with UnknownStats.") }, "CreateCraftState")
add("data", "Crafting.SimulateCraftAction", "SimulateCraftAction", "function",
    "Crafting.SimulateCraftAction(state: Api.Crafting.CraftState, action: Api.Crafting.ActionName): Api.Crafting.CraftState?, string?",
    "One action from the recipe's starting state, in the chosen Condition. Pure. API-Lib.",
    { row("state", "Api.Crafting.CraftState", "The starting state."), row("action", "Api.Crafting.ActionName", "Action name.") },
    { row("next", "Api.Crafting.CraftState?", "New table."), row("reason", "Api.Crafting.Refusal?", "Why it cannot be used.") }, "SimulateCraftAction")
add("data", "Crafting.PlanCraft", "PlanCraft", "function",
    "Crafting.PlanCraft(state: Api.Crafting.CraftState, targetQuality?: integer, options?: Api.Crafting.PlanOptions): Api.Crafting.Plan",
    "Plans the recipe from its start for a quality target, with Normal conditions assumed. Pure. API-Lib.",
    { row("state", "Api.Crafting.CraftState", "The starting state."), row("targetQuality", "integer?", "0 finishes with the least CP; raised to the recipe's RequiredQuality.") },
    { row("plan", "Api.Crafting.Plan", "Next action and the predicted sequence.") }, "PlanCraft")
add("data", "Crafting.FindStoredMacro", "FindStoredMacro", "function",
    "Crafting.FindStoredMacro(state: Api.Crafting.CraftState, targetQuality?: integer): Api.Crafting.StoredMacro?, string?",
    "The shortest stored macro that the simulator completes at the target from the recipe's start. API-Lib.",
    { row("state", "Api.Crafting.CraftState", "The starting state."), row("targetQuality", "integer?", "Default the recipe's max quality.") },
    { row("macro", "Api.Crafting.StoredMacro?", "New table: Actions, Steps and end values."), row("reason", "string?", "NotAtStart or NoMacro.") }, "FindStoredMacro")
add("data", "Crafting.StartCraftSolve", "StartCraftSolve", "function",
    "Crafting.StartCraftSolve(state: Api.Crafting.CraftState, options?: Api.Crafting.SolveOptions): integer?, string?",
    "Starts a macro solve of the recipe from its start on a DLL thread: the shortest macro to the target quality. API-Lib.",
    { row("state", "Api.Crafting.CraftState", "The starting state."),
      row("options", "Api.Crafting.SolveOptions?", "TargetQuality, AllowLowerQuality, Adversarial, BackloadProgress, StellarSteadyHandCharges, Threads.") },
    { row("id", "integer?", "Solve ID for GetCraftSolve."), row("reason", "string?", "NotAtStart, busy, or a refused settings range.") }, "StartCraftSolve")
add("data", "Crafting.GetCraftSolve", "GetCraftSolve", "function",
    "Crafting.GetCraftSolve(id: integer): string, Api.Crafting.SolveResult?, string?",
    "The state of a solve. A final status is returned once. API-Lib.",
    { row("id", "integer", "Solve ID.") },
    { row("status", "string", "Running, Solved, NoSolution, Cancelled, Failed or Unknown."),
      row("result", "Api.Crafting.SolveResult?", "New table when Solved: Actions, Steps, Duration and end values."),
      row("reason", "string?", "The error when Failed.") }, "GetCraftSolve")
add("data", "Crafting.CancelCraftSolve", "CancelCraftSolve", "function",
    "Crafting.CancelCraftSolve(id: integer): boolean",
    "Cancels a queued or running solve. API-Lib.",
    { row("id", "integer", "Solve ID.") },
    { row("cancelled", "boolean", "False for an unknown or finished solve.") }, "CancelCraftSolve")
add("data", "Crafting.UpdateCraftState", "UpdateCraftState", "function",
    "Crafting.UpdateCraftState(state: Api.Crafting.CraftState): boolean, string, string[]?",
    "Copies the running synthesis into a new starting state of its recipe and lists what differed. API-Lib.",
    { row("state", "Api.Crafting.CraftState", "A starting state of the running recipe.") },
    { row("updated", "boolean", "Values copied."), row("status", "string", "Updated, NoSynthesis, RecipeChanged, Pending, Unavailable or UnsupportedStatus."),
      row("differences", "string[]?", "Fields that differed; Result when the live end differs.") }, "UpdateCraftState")
add("data", "Agent.CraftActionSimulator.GetAction", "GetAction", "function",
    "Agent.CraftActionSimulator.GetAction(actionId: integer): Api.Agent.CraftAction?",
    "Previewed progress and quality of an action for the current step.",
    { row("actionId", "integer", "Crafting action ID.") },
    { row("action", "Api.Agent.CraftAction?", "New table, or nil.") }, "GetAction")

-- Commands --------------------------------------------------------------------
add("commands", "Crafting.CanStart", "CanStart", "function",
    "Crafting.CanStart(mode: integer): boolean?",
    "The game's check for the selected recipe. It may print a game error.",
    { row("mode", "integer", "Crafting.Mode value.") },
    { row("allowed", "boolean?", "Nil without a selection.") }, "CanStart")
add("commands", "Crafting.OpenRecipe", "OpenRecipe", "function",
    "Crafting.OpenRecipe(recipeId: integer, context?: integer): boolean, string",
    "Open a recipe in the crafting log or the WKS notebook.",
    { row("recipeId", "integer", "Recipe row ID."), row("context", "integer?", "Crafting.Context value.") },
    commandResult("Submitted, Unavailable or NativeFault."), "OpenRecipe")
add("commands", "Crafting.SelectRecipe", "SelectRecipe", "function",
    "Crafting.SelectRecipe(index: integer): boolean, string",
    "Select a list position of the open notebook. API-Lib.",
    { row("index", "integer", "1-based list position.") },
    commandResult("Submitted, Unavailable or NativeFault."), "SelectRecipe")
add("commands", "Crafting.SetMaterial", "SetMaterial", "function",
    "Crafting.SetMaterial(slot: integer, nq: integer, hq: integer): boolean, string",
    "Allocate NQ and HQ items to an ingredient row.",
    { row("slot", "integer", "Ingredient row."), row("nq", "integer", "NQ count."), row("hq", "integer", "HQ count.") },
    commandResult("Submitted, Rejected, Unavailable or NativeFault."), "SetMaterial")
add("commands", "Crafting.Start", "Start", "function",
    "Crafting.Start(): boolean, string", "Start a normal synthesis. API-Lib.",
    nil, commandResult("Submitted, Rejected, Pending, Unavailable or NativeFault."), "Start").sideEffect = "Starts crafting and uses materials."
add("commands", "Crafting.StartTrial", "StartTrial", "function",
    "Crafting.StartTrial(): boolean, string", "Start a trial synthesis. API-Lib.",
    nil, commandResult("Submitted, Pending, Unavailable or NativeFault."), "StartTrial")
add("commands", "Crafting.StartQuickSynthesis", "StartQuickSynthesis", "function",
    "Crafting.StartQuickSynthesis(quantity: integer, useHQ: boolean): boolean, string",
    "Start a quick synthesis. API-Lib.",
    { row("quantity", "integer", "Items to make."), row("useHQ", "boolean", "Use HQ ingredients.") },
    commandResult("Submitted, Rejected, Pending, Unavailable or NativeFault."), "StartQuickSynthesis").sideEffect = "Uses materials."
add("commands", "Crafting.CancelSynthesis", "CancelSynthesis", "function",
    "Crafting.CancelSynthesis(): boolean, string", "Ask to end the synthesis. API-Lib.",
    nil, commandResult("Submitted, Pending, Unavailable or NativeFault."), "CancelSynthesis").sideEffect = "Can lose materials."
add("commands", "Crafting.CancelQuickSynthesis", "CancelQuickSynthesis", "function",
    "Crafting.CancelQuickSynthesis(): boolean, string", "Stop a quick synthesis after the current item. API-Lib.",
    nil, commandResult("Submitted, Unavailable or NativeFault."), "CancelQuickSynthesis")

-- The Data and Commands sections put their members into those tabs. Calls that
-- read the game now or simulate are functions; the solver calls change addon state.
local roles = {
    ["RecipeNote.GetRecipeId"] = "functions", ["Crafting.GetMaxQuickSynthesisCount"] = "functions",
    ["Crafting.GetCrafter"] = "functions", ["Crafting.CheckRecipe"] = "functions",
    ["Crafting.CreateCraftState"] = "functions", ["Crafting.SimulateCraftAction"] = "functions",
    ["Crafting.PlanCraft"] = "functions", ["Crafting.FindStoredMacro"] = "functions",
    ["Crafting.GetCraftSolve"] = "functions", ["Crafting.UpdateCraftState"] = "functions",
    ["Agent.CraftActionSimulator.GetAction"] = "functions", ["Crafting.CanStart"] = "functions",
    ["Crafting.StartCraftSolve"] = "commands", ["Crafting.CancelCraftSolve"] = "commands",
}
for _, member in ipairs(group.members) do
    member.role = roles[member.id]
    if member.role == "commands" or (member.tab == "commands" and not member.role) then
        member.command = true
    end
end

ApiExplorerRegistry.Register(group)

local function describeMaterials(note)
    local parts = {}
    for slot = 1, note.MaterialCount do
        local material = note:GetMaterial(slot)
        if material then
            parts[#parts + 1] = tostring(slot) .. ": " .. tostring(material.ItemId) .. " " ..
                tostring(material.NQ) .. "/" .. tostring(material.HQ) .. " of " .. tostring(material.Required) ..
                (material.IsSpecial and " special" or "")
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "no ingredients"
end

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function named(value, names)
    return names[value] and (tostring(value) .. " (" .. names[value] .. ")") or value
end

-- Crafting action names for the action choice.
local ACTION_NAMES = {
    "BasicSynthesis", "BasicTouch", "MastersMend", "HastyTouch", "RapidSynthesis", "Observe", "TricksOfTheTrade",
    "WasteNot", "Veneration", "StandardTouch", "GreatStrides", "Innovation", "FinalAppraisal", "WasteNot2",
    "ByregotsBlessing", "PreciseTouch", "MuscleMemory", "CarefulObservation", "CarefulSynthesis", "Manipulation",
    "PrudentTouch", "AdvancedTouch", "Reflect", "PreparatoryTouch", "Groundwork", "DelicateSynthesis",
    "IntensiveSynthesis", "TrainedEye", "HeartAndSoul", "PrudentSynthesis", "TrainedFinesse", "RefinedTouch",
    "DaringTouch", "QuickInnovation", "ImmaculateMend", "TrainedPerfection",
}
local RECIPE_FIELDS = {
    "RecipeId", "ItemId", "Yield", "ClassJobId", "Level", "RecipeLevel", "Stars", "MaxProgress", "MaxQuality",
    "MaxDurability", "ConditionsFlag", "RequiredQuality", "RequiredCraftsmanship", "RequiredControl",
    "SecretRecipeBookId", "QuestId", "StatusId", "EquipmentItemId", "MaxAdjustableJobLevel",
    "CanHq", "CanQuickSynth", "IsExpert", "IsCollectable", "IsSpecializationRequired", "IsLevelAdjusted",
}
local CRAFT_STATE_FIELDS = {
    "RecipeId", "Step", "Condition", "Result", "Progress", "MaxProgress", "Quality", "MaxQuality", "RequiredQuality",
    "Durability", "MaxDurability", "CP", "MaxCP", "BaseProgress", "BaseQuality", "InnerQuiet", "LastAction",
}
local CONDITION_LABELS = { "1 Normal", "2 Good", "3 Excellent", "4 Poor", "5 Centered", "6 Sturdy", "7 Pliant",
    "8 Malleable", "9 Primed", "10 GoodOmen", "11 Robust" }
local CONDITION_VALUES = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }

-- The named fields of a table as rows; a list of values is joined.
local function fieldsResult(value, names, prefix)
    local result = App.TableResult({ "Field", "Value" })
    for _, name in ipairs(names) do
        local item = value[name]
        if type(item) == "table" then
            local parts = {}
            for index, part in ipairs(item) do parts[index] = tostring(part) end
            item = table.concat(parts, ", ")
        end
        App.AddRow(result, (prefix or "") .. name, item)
    end
    return result
end

local function ingredientsText(recipe)
    local ingredients = {}
    for _, ingredient in ipairs(recipe.Ingredients) do
        ingredients[#ingredients + 1] = ingredient.Amount .. "x " .. ingredient.ItemId .. (ingredient.CanBeHq and " HQ" or "")
    end
    return table.concat(ingredients, ", ")
end

-- The recipe (level-adjusted to its crafter) and the crafter of its job.
local function recipeAndCrafter(recipeId)
    local recipe = Crafting.GetRecipe(recipeId)
    if not recipe then
        return nil, "No recipe " .. tostring(recipeId)
    end
    local crafter = Crafting.GetCrafter(recipe.ClassJobId)
    if not crafter then
        return nil, "No character"
    end
    if recipe.MaxAdjustableJobLevel > 0 and crafter.Level and crafter.Level > 0 then
        recipe = Crafting.GetRecipe(recipeId, crafter.Level)
    end
    return recipe, crafter
end

local function startState(state)
    local recipe, crafter = recipeAndCrafter(state.recipeId)
    if not recipe then
        return nil, crafter
    end
    local craft, reason = Crafting.CreateCraftState(recipe, crafter, { Condition = state.condition })
    if not craft then
        return nil, tostring(reason) .. ": switch to job " .. recipe.ClassJobId .. " for its stats"
    end
    return craft
end

function CraftingApiExplorer.Create(app, state)
    state.recipeIndex = 1
    state.recipeId = 1
    state.context = 1
    state.slot = 1
    state.nq = 0
    state.hq = 0
    state.mode = 0
    state.quantity = 1
    state.useHQ = false
    state.actionId = 100001
    state.itemId = 5056
    state.crafterLevel = 0
    state.classJobId = 0
    state.actionIndex = 0
    state.condition = 1
    state.targetQuality = 0
    state.solveId = 0
    state.lastResult = ""
end

function CraftingApiExplorer.Apply(app, state, pending)
    if pending.itemId ~= nil then state.itemId = clamp(pending.itemId, 0, 4294967295) end
    if pending.recipeIndex ~= nil then state.recipeIndex = clamp(pending.recipeIndex, 1, 65535) end
    if pending.recipeId ~= nil then state.recipeId = clamp(pending.recipeId, 0, 65535) end
    if pending.context ~= nil then state.context = clamp(pending.context, 1, 2) end
    if pending.slot ~= nil then state.slot = clamp(pending.slot, 1, 6) end
    if pending.nq ~= nil then state.nq = clamp(pending.nq, 0, 255) end
    if pending.hq ~= nil then state.hq = clamp(pending.hq, 0, 255) end
    if pending.mode ~= nil then state.mode = clamp(pending.mode, 0, 2) end
    if pending.quantity ~= nil then state.quantity = clamp(pending.quantity, 1, 255) end
    if pending.useHQ ~= nil then state.useHQ = pending.useHQ == true end
    if pending.actionId ~= nil then state.actionId = clamp(pending.actionId, 0, 4294967295) end
    if pending.crafterLevel ~= nil then state.crafterLevel = clamp(pending.crafterLevel, 0, 100) end
    if pending.classJobId ~= nil then state.classJobId = clamp(pending.classJobId, 0, 15) end
    if pending.actionIndex ~= nil then state.actionIndex = clamp(pending.actionIndex, 0, #ACTION_NAMES - 1) end
    if pending.condition ~= nil then state.condition = clamp(pending.condition, 1, 11) end
    if pending.targetQuality ~= nil then state.targetQuality = clamp(pending.targetQuality, 0, 99999) end
    if pending.solveId ~= nil then state.solveId = clamp(pending.solveId, 0, 4294967295) end
end

local function refreshHandle(app, liveKey, getter, properties, prefix)
    local ok, handle = app:CheckedCall("Crafting", liveKey, getter)
    handle = ok and handle or nil
    app.live[liveKey] = handle and "Available" or "nil"
    for _, spec in ipairs(properties) do
        app.live[prefix .. spec[1]] = handle and App.Display(handle[spec[1]]) or "nil"
    end
    return handle
end

function CraftingApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Crafting" or app.selectedTabId ~= "live" then return end
    local note = refreshHandle(app, "Crafting.GetRecipeNote", Crafting.GetRecipeNote, noteProperties, "RecipeNote.")
    local materialsOk, materials = app:CheckedCall("Crafting", "RecipeNote.GetMaterial", function()
        return note and note.RecipeId and describeMaterials(note) or "nil"
    end)
    app.live["RecipeNote.GetMaterial"] = materialsOk and materials or "Unavailable"
    local completeOk, complete = app:CheckedCall("Crafting", "Crafting.HasAllMaterialsSelected", Crafting.HasAllMaterialsSelected)
    app.live["Crafting.HasAllMaterialsSelected"] = completeOk and App.Display(complete) or "Unavailable"

    refreshHandle(app, "Crafting.GetSynthesis", Crafting.GetSynthesis, synthesisProperties, "Synthesis.")
    refreshHandle(app, "Crafting.GetQuickSynthesis", Crafting.GetQuickSynthesis, quickProperties, "QuickSynthesis.")
end

-- Each run builds its result inside one protected call; a returned string is a message.
local runs = {}

function runs.FindRecipes(app, state)
    local result = App.TableResult({ "RecipeId", "ClassJobId", "Level", "Yield", "Ingredients" })
    result.empty = "No recipe makes this item."
    for _, recipe in ipairs(Crafting.FindRecipes(state.itemId)) do
        App.AddRow(result, recipe.RecipeId, recipe.ClassJobId, recipe.Level, recipe.Yield, ingredientsText(recipe))
    end
    return result
end

function runs.GetFirmamentSupplies(app, state)
    local job = state.classJobId >= 8 and state.classJobId or nil
    local supplies = Crafting.GetFirmamentSupplies(job)
    if not supplies then
        return app:ReturnsResult("Crafting", "GetFirmamentSupplies", nil)
    end
    local result = App.TableResult({ "ItemId", "ClassJobId", "Level", "Term", "Tiers: rating exp/scrips/points (after the phase)" })
    result.empty = "No supplies."
    for _, supply in ipairs(supplies) do
        local tiers = {}
        for _, tier in ipairs(supply.Tiers) do
            tiers[#tiers + 1] = string.format("%d: %d/%d/%d (%d/%d/%d)", tier.Rating, tier.Exp, tier.Scrips, tier.Points,
                tier.PostPhaseExp, tier.PostPhaseScrips, tier.PostPhasePoints)
        end
        App.AddRow(result, supply.ItemId, supply.ClassJobId, tostring(supply.LevelMin) .. "-" .. tostring(supply.LevelMax),
            supply.Term, table.concat(tiers, "; "))
    end
    return result
end

function runs.GetRecipe(app, state)
    local level = state.crafterLevel > 0 and state.crafterLevel or nil
    local recipe = Crafting.GetRecipe(state.recipeId, level)
    if not recipe then
        return app:ReturnsResult("Crafting", "GetRecipe", nil)
    end
    local result = fieldsResult(recipe, RECIPE_FIELDS, "recipe.")
    App.AddRow(result, "recipe.Ingredients", ingredientsText(recipe))
    return result
end

function runs.GetCraftActionId(app, state)
    local kind, id = Crafting.GetCraftActionId(ACTION_NAMES[state.actionIndex + 1], math.max(state.classJobId, 8))
    return app:ReturnsResult("Crafting", "GetCraftActionId", named(kind, ActionTypeNames), id)
end

function runs.GetCraftActionInfo(app, state)
    local info = Crafting.GetCraftActionInfo(ACTION_NAMES[state.actionIndex + 1])
    if not info then
        return app:ReturnsResult("Crafting", "GetCraftActionInfo", nil)
    end
    return fieldsResult(info, { "Name", "Level", "Cost", "Durability", "Progress", "Quality", "SuccessRate",
        "IsSpecialist", "AdvancesStep", "Unverified" }, "info.")
end

function runs.GetCrafter(app, state)
    local job = state.classJobId >= 8 and state.classJobId or nil
    local crafter = Crafting.GetCrafter(job)
    if not crafter then
        return app:ReturnsResult("Crafting", "GetCrafter", nil)
    end
    local result = fieldsResult(crafter, { "ClassJobId", "Level", "Craftsmanship", "Control", "CP", "IsSpecialist",
        "Delineations" }, "crafter.")
    local missing = {}
    for name in pairs(crafter.MissingActions) do
        missing[#missing + 1] = name
    end
    table.sort(missing)
    App.AddRow(result, "crafter.MissingActions", table.concat(missing, ", "))
    return result
end

function runs.CheckRecipe(app, state)
    local recipe, crafter = recipeAndCrafter(state.recipeId)
    if not recipe then
        return crafter
    end
    local result = App.TableResult({ "Reason", "Id", "Unknown" })
    result.empty = "Nothing blocks."
    for _, blocker in ipairs(Crafting.CheckRecipe(recipe, crafter, state.mode)) do
        App.AddRow(result, blocker.Reason, blocker.Id, blocker.Unknown)
    end
    return result
end

function runs.CreateCraftState(app, state)
    local craft, problem = startState(state)
    return craft and fieldsResult(craft, CRAFT_STATE_FIELDS, "state.") or problem
end

function runs.SimulateCraftAction(app, state)
    local craft, problem = startState(state)
    if not craft then
        return problem
    end
    local nextState, reason = Crafting.SimulateCraftAction(craft, ACTION_NAMES[state.actionIndex + 1])
    if not nextState then
        return app:ReturnsResult("Crafting", "SimulateCraftAction", nil, reason)
    end
    return fieldsResult(nextState, CRAFT_STATE_FIELDS, "next.")
end

function runs.PlanCraft(app, state)
    local craft, problem = startState(state)
    if not craft then
        return problem
    end
    return fieldsResult(Crafting.PlanCraft(craft, state.targetQuality), { "Reason", "Action", "Target", "Completes",
        "MeetsTarget", "Progress", "Quality", "Durability", "CP", "Steps", "Actions" }, "plan.")
end

function runs.FindStoredMacro(app, state)
    local craft, problem = startState(state)
    if not craft then
        return problem
    end
    local target = state.targetQuality > 0 and state.targetQuality or nil
    local macro, reason = Crafting.FindStoredMacro(craft, target)
    if not macro then
        return app:ReturnsResult("Crafting", "FindStoredMacro", nil, reason)
    end
    return fieldsResult(macro, { "Steps", "Progress", "Quality", "Durability", "CP", "Actions" }, "macro.")
end

function runs.StartCraftSolve(app, state)
    local craft, problem = startState(state)
    if not craft then
        return problem
    end
    local target = state.targetQuality > 0 and state.targetQuality or nil
    local id, reason = Crafting.StartCraftSolve(craft, { TargetQuality = target })
    if id then
        state.solveId = id
    end
    return app:ReturnsResult("Crafting", "StartCraftSolve", id, reason)
end

function runs.GetCraftSolve(app, state)
    local status, solved, reason = Crafting.GetCraftSolve(state.solveId)
    if not solved then
        return app:ReturnsResult("Crafting", "GetCraftSolve", status, nil, reason)
    end
    local result = fieldsResult(solved, { "Steps", "Duration", "Progress", "Quality", "Durability", "CP", "Nodes",
        "Cached", "Actions" }, "result.")
    table.insert(result.rows, 1, { "status", App.Display(status) })
    return result
end

function runs.CancelCraftSolve(app, state)
    return app:ReturnsResult("Crafting", "CancelCraftSolve", Crafting.CancelCraftSolve(state.solveId))
end

function runs.UpdateCraftState(app, state)
    local synthesis = Crafting.GetSynthesis()
    if not synthesis then
        return "No synthesis runs."
    end
    local recipe, crafter = recipeAndCrafter(synthesis.RecipeId)
    if not recipe then
        return crafter
    end
    local craft, reason = Crafting.CreateCraftState(recipe, crafter)
    if not craft then
        return tostring(reason)
    end
    local updated, status, differences = Crafting.UpdateCraftState(craft)
    local result = app:ReturnsResult("Crafting", "UpdateCraftState", updated, status, differences and table.concat(differences, ", "))
    for _, field in ipairs(CRAFT_STATE_FIELDS) do
        App.AddRow(result, "state." .. field, craft[field])
    end
    return result
end

function runs.GetRecipeId(app, state)
    local note = Crafting.GetRecipeNote()
    if not note then
        return "No notebook is open."
    end
    return app:ReturnsResult("Crafting", "GetRecipeId", note:GetRecipeId(state.recipeIndex))
end

function runs.GetMaxQuickSynthesisCount(app, state)
    return app:ReturnsResult("Crafting", "GetMaxQuickSynthesisCount", Crafting.GetMaxQuickSynthesisCount(state.useHQ))
end

function runs.GetAction(app, state)
    local action = Agent.CraftActionSimulator.GetAction(state.actionId)
    if type(action) ~= "table" then
        return app:ReturnsResult("Crafting", "GetAction", action)
    end
    local names = {}
    for name in pairs(action) do names[#names + 1] = tostring(name) end
    table.sort(names)
    return fieldsResult(action, names, "action.")
end

function runs.CanStart(app, state)
    return app:ReturnsResult("Crafting", "CanStart", Crafting.CanStart(state.mode))
end

function runs.OpenRecipe(app, state)
    return app:ReturnsResult("Crafting", "OpenRecipe", Crafting.OpenRecipe(state.recipeId, state.context))
end

function runs.SelectRecipe(app, state)
    return app:ReturnsResult("Crafting", "SelectRecipe", Crafting.SelectRecipe(state.recipeIndex))
end

function runs.SetMaterial(app, state)
    return app:ReturnsResult("Crafting", "SetMaterial", Crafting.SetMaterial(state.slot, state.nq, state.hq))
end

function runs.StartQuickSynthesis(app, state)
    return app:ReturnsResult("Crafting", "StartQuickSynthesis", Crafting.StartQuickSynthesis(state.quantity, state.useHQ))
end

for _, name in ipairs({ "Start", "StartTrial", "CancelSynthesis", "CancelQuickSynthesis" }) do
    runs[name] = function(app)
        return app:ReturnsResult("Crafting", name, Crafting[name]())
    end
end

-- The member each run reports its errors on.
local runMemberIds = {
    GetRecipeId = "RecipeNote.GetRecipeId",
    GetAction = "Agent.CraftActionSimulator.GetAction",
}

function CraftingApiExplorer.Execute(app, state, action)
    local run = runs[action]
    if not run then
        state.lastResult = "Unknown Crafting action."
        return
    end
    local ok, result = app:CheckedCall("Crafting", runMemberIds[action] or ("Crafting." .. action), run, app, state)
    state.lastResult = ok and result or App.FormatResult(result)
end

-- The inputs of each call.
local recipeIdInput = { key = "recipeId", label = "recipeId", type = "int", tooltip = "Recipe row ID" }
local recipeIndexInput = { key = "recipeIndex", label = "index", type = "int", tooltip = "List position, from 1" }
local actionInput = { key = "actionIndex", label = "action", type = "choice", options = ACTION_NAMES }
local modeInput = { key = "mode", label = "mode", type = "choice", options = { "0 Normal", "1 Quick", "2 Trial" },
    tooltip = "Crafting.Mode" }
local conditionInput = { key = "condition", label = "options.Condition", type = "choice", options = CONDITION_LABELS,
    values = CONDITION_VALUES, tooltip = "Crafting.Condition of the first step" }
local targetInput = { key = "targetQuality", label = "targetQuality", type = "int" }
local solveIdInput = { key = "solveId", label = "id", type = "int", tooltip = "StartCraftSolve fills it" }
local useHqInput = { key = "useHQ", label = "useHQ", type = "bool" }
local function jobInput(tooltip)
    return { key = "classJobId", label = "classJobId", type = "int", tooltip = tooltip }
end
group.inputs = {
    FindRecipes = { { key = "itemId", label = "itemId", type = "int", tooltip = "Item row ID" } },
    GetFirmamentSupplies = { jobInput("8 Carpenter to 15 Culinarian; 0 here means every job") },
    GetRecipe = { recipeIdInput, { key = "crafterLevel", label = "crafterLevel", type = "int", tooltip = "0 here means none" } },
    GetCraftActionId = { actionInput, jobInput("8 Carpenter to 15 Culinarian; lower values use 8") },
    GetCraftActionInfo = { actionInput },
    GetCrafter = { jobInput("8 Carpenter to 15 Culinarian; 0 here means the current job") },
    CheckRecipe = { recipeIdInput, modeInput },
    CreateCraftState = { recipeIdInput, conditionInput },
    SimulateCraftAction = { recipeIdInput, conditionInput, actionInput },
    PlanCraft = { recipeIdInput, conditionInput, targetInput },
    FindStoredMacro = { recipeIdInput, conditionInput, targetInput },
    StartCraftSolve = { recipeIdInput, conditionInput, targetInput },
    GetCraftSolve = { solveIdInput },
    CancelCraftSolve = { solveIdInput },
    GetRecipeId = { recipeIndexInput },
    SelectRecipe = { recipeIndexInput },
    GetMaxQuickSynthesisCount = { useHqInput },
    GetAction = { { key = "actionId", label = "actionId", type = "int", tooltip = "Crafting action ID" } },
    CanStart = { modeInput },
    OpenRecipe = { recipeIdInput, { key = "context", label = "context", type = "choice",
        options = { "1 Normal: crafting log", "2 WKS: cosmic exploration notebook" }, values = { 1, 2 } } },
    SetMaterial = {
        { key = "slot", label = "slot", type = "int", tooltip = "Ingredient row, 1 to 6" },
        { key = "nq", label = "nq", type = "int" },
        { key = "hq", label = "hq", type = "int" },
    },
    StartQuickSynthesis = { { key = "quantity", label = "quantity", type = "int" }, useHqInput },
}

group.create = CraftingApiExplorer.Create
group.apply = CraftingApiExplorer.Apply
group.refresh = CraftingApiExplorer.Refresh
group.execute = CraftingApiExplorer.Execute
end
