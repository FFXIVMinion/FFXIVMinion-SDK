-- Cutscene: API-Lib's cutscene handler. Shown live: what plays and the duty's
-- cutscene; the action skips one step.
-- One lexical scope per file, so the merged package stays under LuaJIT's local limit.
do
local function row(name, valueType, description)
    return { name = name, type = valueType, description = description }
end

local group = {
    id = "Cutscene", icon = Icons.Film or Icons.Play or Icons.Info,
    source = "FFXIVMinion.d.lua / Cutscene (API-Lib)",
    summary = "Whether a cutscene plays, a duty's cutscene, and skipping as the player does.",
    members = {
        { id = "Cutscene.IsPlaying", name = "IsPlaying", kind = "function", liveKey = "cutscene.playing",
            signature = "Cutscene.IsPlaying(): \"movie\"|\"event\"|nil",
            summary = "What plays now. A movie asks \"Skip cutscene?\"; an event scene, such as a duty's intro, ends on Escape.",
            returns = { row("kind", "string?", "movie, event, or nil when nothing plays.") } },
        { id = "Cutscene.GetDutyCutscene", name = "GetDutyCutscene", kind = "function", liveKey = "cutscene.duty",
            signature = "Cutscene.GetDutyCutscene(contentFinderConditionId?: integer): integer?, boolean?",
            summary = "A duty's cutscene and whether the game lets it be skipped. Shown: the duty you are in.",
            parameters = { row("contentFinderConditionId", "integer?", "ContentFinderCondition row; default the duty you are in.") },
            returns = { row("cutsceneId", "integer?", "Cutscene row ID; nil without one, or for a quest battle."),
                row("skippable", "boolean?", "The game tracks it as skippable (CutsceneWorkIndex). Whether you saw it is not read.") } },
        { id = "Cutscene.Skip", name = "Skip", kind = "function", action = "skip", command = true,
            signature = "Cutscene.Skip(): boolean, string",
            summary = "One step of skipping what plays: Yes in \"Skip cutscene?\", else Escape once the scene has played 2.5 seconds, then at most every 3 seconds. Closes a System menu its Escape opened; stops after three refusals (that menu, or \"This scene cannot be skipped.\"). Never presses Escape over a SelectYesno or SelectString. Call it every update.",
            sideEffect = "Presses Escape or answers the question; ends the cutscene when the game allows it.",
            returns = { row("submitted", "boolean", "Escape pressed or Yes sent."),
                row("status", "string", "Submitted, Pending (the scene just began, pressed a moment ago, waiting after a refusal, or a question is open), ClosingMenu (its Escape opened the System menu; closed again), Unavailable (nothing plays, or the scene refused three times) or NativeFault.") } },
    },
}
ApiExplorerRegistry.Register(group)

local CutsceneApiExplorer = {}

function CutsceneApiExplorer.Create(app, state)
    state.lastResult = ""
end

function CutsceneApiExplorer.Refresh(app, state)
    if app.selectedGroupId ~= "Cutscene" then
        return
    end
    local ok, kind = app:CheckedCall("Cutscene", "Cutscene.IsPlaying", Cutscene.IsPlaying)
    app.live["cutscene.playing"] = ok and App.Display(kind) or "Unavailable"
    local dutyOk, cutsceneId, skippable = app:CheckedCall("Cutscene", "Cutscene.GetDutyCutscene", Cutscene.GetDutyCutscene)
    if not dutyOk then
        app.live["cutscene.duty"] = "Unavailable"
    elseif cutsceneId then
        app.live["cutscene.duty"] = tostring(cutsceneId) .. ", " .. App.Display(skippable)
    else
        app.live["cutscene.duty"] = "nil"
    end
end

function CutsceneApiExplorer.Execute(app, state, action)
    if action ~= "skip" then
        return
    end
    local ok, submitted, status = app:CheckedCall("Cutscene", "Cutscene.Skip", Cutscene.Skip)
    state.lastResult = ok and app:ReturnsResult("Cutscene", action, submitted, status) or App.FormatResult(submitted)
end

group.create = CutsceneApiExplorer.Create
group.refresh = CutsceneApiExplorer.Refresh
group.execute = CutsceneApiExplorer.Execute
end
