# Cutscene

Cutscene tells whether a movie or an event scene plays, whether a duty's cutscene can be skipped,
and skips one step at a time (`Cutscene.Skip`: answers "Skip cutscene?" or presses Escape after
2.5 seconds). Call Skip once per update while `Cutscene.IsPlaying()` returns a kind.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Skip cutscenes

A step to call every update that skips whatever plays.

Changes game state. Uses `Cutscene.IsPlaying`, `Cutscene.Skip`.

```lua
local function SkipStep()
    if not Cutscene.IsPlaying() then
        return false
    end
    return Cutscene.Skip() -- one step: Yes to "Skip cutscene?", else Escape when allowed
end
```

### Tell whether a cutscene plays

What plays now and whether Sastasha's cutscene can be skipped.

Read-only; needs a character in game. Uses `Cutscene.IsPlaying`, `Cutscene.GetDutyCutscene`.

```lua
local SASTASHA = 4 -- ContentFinderCondition row 4
local cutsceneId, skippable = Cutscene.GetDutyCutscene(SASTASHA)
log(string.format("Cutscene: %s now; Sastasha's %s, skippable %s", Cutscene.IsPlaying() or "none", tostring(cutsceneId),
    tostring(skippable)))
```

## Shown in recipes

- `Cutscene.IsPlaying()`: What plays now. See recipe "Skip cutscenes".
- `Cutscene.GetDutyCutscene(contentFinderConditionId)`: A duty's cutscene (InstanceContent Cutscene) and whether the game lets it be skipped (CutsceneWorkIndex WorkIndex not 0). See recipe "Tell whether a cutscene plays".
- `Cutscene.Skip()`: One step of skipping what plays: answers "Skip cutscene?" with Yes when it shows, else presses Escape once the scene has played 2.5 seconds, then at most every 3 seconds. See recipe "Skip cutscenes".
