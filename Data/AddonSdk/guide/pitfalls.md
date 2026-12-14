# Pitfalls

Purpose: the mistakes that disconnected, crashed or stalled the game or cost the player progress, and how to avoid each.

Observed: 2026-10-12 to 2026-12-12, game 7.56 to 7.58 (Global). Facts may change with game patches.

## Disconnects

The server drops the connection instead of refusing some bad requests. The
game shows 90002 and returns to the title screen; the action is rolled back.

| Cause | Avoid |
| --- | --- |
| An item moved into or out of a saddlebag while its window was closed | `Inventory.OpenSaddlebags()`, wait for the `InventoryBuddy` window, read the contents, then move. The API refuses a closed-window move as `Unavailable`. |
| A market listing above 99 units (9999 for crystals) | Never list more; the API refuses it as `Rejected`. |
| Retainer page moves with the retainer's inventory window closed | Open "Entrust or withdraw items" first; the API refuses otherwise. |

Treat any new raw inventory or market operation the same way: only with the
owning window open and its contents read after opening.

## Crashes and lost Lua state

- Escape during the end credits before they run crashed the game. Use
  `Cutscene.Skip()`; do not press Escape yourself in cutscenes.
- An iterator call (`Entities.Iterate(query)`, `Actions.Iterate(query)`)
  passed as a non-last argument of another call loses its state and fails
  natively. Use it directly in `for ... in`, and always pass a query from
  `CreateQuery`.
- A Lua error in a mode's or routine's `OnStart`, `OnUpdate` or `OnStop`
  stops MinionCore with a sticky alert. Guard code that wraps or observes
  other systems with `pcall`.
- An error inside an `Event.On` callback ends that subscription for the rest
  of the load. Mechanics that depend on it silently stop.

## Stalls (the game runs, nothing progresses)

- A Lua loop that waits for something (`while query.IsPending do end`)
  freezes the game; nothing can interrupt it. Submit, return, check later.
- Heavy work in one update (scanning a whole sheet, many path searches)
  stutters the game. Spread it, cache results that do not change, read static
  lists once.
- A command that returns `Submitted` but never takes effect, repeated every
  frame, looks busy and achieves nothing (refused exchange, dropped throw,
  interact refused from where you stand, item on a full-HP enemy). Check the
  effect, read `GameGUI.GetErrorText()`, limit tries.
- An event window nobody answers (key item list, tutorial, deep dungeon
  menu) keeps `OccupiedInQuestEvent` and blocks movement and teleports. List
  visible windows.
- After a quick synthesis the open crafting windows keep the `Crafting`
  condition: no walking, teleport ignored. Close both windows.
- A carry status, a quest vehicle or an escort changes what movement is
  allowed; a generic travel routine that mounts or teleports breaks them.
- A route search in a background game (11 to 16 fps) can take minutes of
  wall time. Read the query state before declaring it stuck.
- `MapBusy` is a wait, not an error. Rebuilding the mesh or teleporting in
  reaction to it makes things worse.
- A step that reports "Running" with the same position and no new log rows
  across two checks is a stall, not progress. Find what resets its timeout.

## Losing the player's progress or settings

- Reloading Lua (`minion_addon_reload` of a mode's addon, `minion_reload_lua`,
  `minion_reset_lua_state`) stops a running mode or plan. In a fight or a deep
  dungeon the character can die before anyone restarts it. Read
  `minion_plans` status and `minion_modes` right before; status from earlier
  in your turn is too old.
- Reloading during a synthesis leaves a synthesis the new load cannot handle.
- Reloading during a stealth follow resets the sneak; the NPC never walks.
- Starting a MinionCore plan (even Travel) can first run the profile's
  inventory work: equip recommended gear, sell at a retainer bell, teleport.
  Do not start one only to move the character.
- `Profile.Login.Set` overwrites the user's saved login choice. Do not call
  it.
- Cancelling or re-queueing the player's Duty Finder queue loses their wait.
- Deleting a deep dungeon save loses the player's run.
- Selling, discarding or listing items the user did not name. Items the
  player keeps in the saddlebags are theirs.
- Leaving or failing a duty with other players. Commands that leave
  (`Duty.LeaveCurrentContent`) need a clear request.

## Wrong conclusions

- An empty `Retainers.Iterate()` before a bell visit does not mean "no
  retainers".
- A missing row in `minion_lua_diagnostics` proves nothing; the log keeps
  recent rows only.
- `Inventory.GetItemCount(id, InventoryType.Currency)` already includes the
  bags; adding it to a bag count doubles it.
- `IsHostile` does not separate companions from enemies; `TargetType`
  Enemy does not cover every attackable enemy.
- A teleport list price of nil right after an attunement is stale data, not
  "unreachable".
- A raycast hit is not a flight blocker; a closed door is not always solid.
- Successful `minion_mode_control` or `minion_plan_control` means the mode
  changed, not that it did anything useful.
