# Testing and verification

Purpose: what counts as evidence that an addon works in the game, which return values lie, and how to test without harming the player's character.

Observed: 2026-10-12 to 2026-12-12, game 7.56 to 7.58 (Global). Facts may change with game patches.

## Evidence, strongest first

1. **Game state after the fact**, read in a later update: item counts,
   `Quest.GetSequence`, `Player.HasCondition`, the player's position, the
   target's HP, visible windows, `minion_combat_state`,
   `minion_nearby_objects`, `minion_nav_probe`.
2. **Game messages**: `GameGUI.GetErrorText()`, chat lines
   (`Event.Chat.NewMessage`), `GameGUI.GetDialogueError()`.
3. **Native console** (`minion_console_log`): navigation, obstacle and game
   messages.
4. **Your addon's reports** (`minion_addon_observations`): what the addon
   believes. Useful for correlation, never proof.
5. **Command status**: `Submitted` means the request went out. Nothing more.

A reload that succeeds proves only that the Lua state started. A tool or
build that passes proves nothing about the game.

## Return values that mislead

| Call | Seen | Check instead |
| --- | --- | --- |
| `Actions.Use(ActionType.Item, id)` | `false, "Rejected"` while the item was used | Item count in a later update |
| `Actions.UseOnGround(...)` | `Submitted`, throw dropped (player moving) | Cast started, item count |
| `Target.Interact(...)` | `Submitted` after "Unable to execute action from this location." | Event condition or window |
| `Shop.Exchange(...)` | `Submitted`, game refused (not enough currency) | Owned count, `GameGUI.GetErrorText()` |
| Capture item on a full-HP enemy | `Submitted`, no effect | Objective count |
| `minion_mode_control` / `minion_plan_control` | Success | Observations, game readings |
| Reads during a zone change | `Entities.GetPlayer()` nil, empty lists | Read again once in the zone; nil is "not observed", not zero |

## Live test rules

- Test on the user's request and with their character's state in mind.
  Prefer reads; every `minion_lua_execute` is a mutation.
- Before any reload or reset: read `minion_plans` status and `minion_modes`
  in the same step. If the user's run is live, do not reload; say the change
  loads with the next reload.
- Do not start MinionCore plans only to get the character somewhere: a start
  may run the profile's inventory work first.
- Move for tests with your own `Navigation.CreateController` or a
  `Travel.CreateJourney`, and stop it when done.
- One change, one test. Record the attempt (positions, statuses, casts,
  HP) and read it after; do not tune from a single probe.
- When a fight fails twice for the same reason, stop and read a guide or the
  recording before the next attempt.

## Recording a fight or a run

From your addon (subscriptions work only in addon code):

```lua
local rows = {}
local function note(kind, a, b, c)
    if #rows < 500 then
        local p = Entities.GetPlayer()
        local x, _, z
        if p then x, _, z = p:GetPosition() end
        rows[#rows + 1] = string.format("%.0f %s %s %s %s %.1f %.1f %s",
            MonotonicNow(), kind, tostring(a), tostring(b), tostring(c),
            x or 0, z or 0, tostring(p and p.Hp))
    end
end
```

Subscribe `note` to the selectors you need (`Event.SpellGeometry` casts and
tethers, `Event.Entities` status changes, `Event.Combat` action effects) in
`OnLoad`, publish a summary with `Addon.SetState`, and read it through
`minion_addon_observations` or `minion_lua_execute` in your addon's
environment. Keep the buffer bounded. A callback error ends its
subscription: when rows stop, read the diagnostics.

## Diagnosing a stall

Read in this order, all in one look:

1. `minion_lua_diagnostics` and `minion_watch` rows (errors, your logs).
2. Visible windows (`GameGUI.GetWindows()`, `IsVisible`).
3. Player conditions (`Mounted`, `InCombat`, `OccupiedInEvent`,
   `OccupiedInQuestEvent`, `Casting`, `Carrying`, `BetweenAreas`).
4. `GameGUI.GetErrorText()`.
5. `minion_nearby_objects`: zone, position, what stands around (targetable?).
6. For movement: `Navigation.GetState()`, the query's `IsPending` and
   `Status`, `Navigation.GetFollowerTrace()`, `minion_nav_probe` at the
   destination, `minion_performance` fps, `minion_console_log` category nav.

Same position and no new log rows across two checks is a stall. Name what
you saw; do not guess past it.

## Reporting

Tell the user separately: what was loaded and compiled cleanly, what was
observed live in the game (with the readings), and what remains untested.
