# Game facts: title screen, login and error dialogs

Purpose: how the title screen, character selection, login queue and error dialogs behave, and the rules for touching the player's login.

Observed: 2026-10-12 to 2026-12-01, game 7.56 to 7.58 (Global and European data centers). Facts may change with game patches. Starting a game through MCP: [AGENTS.md](../../../AGENTS.md#starting-a-game-through-mcp).

## Rules

- MinionCore logs in with the choice the user saved in its panel. Never
  change it to keep a test game alive or to reach a character.
  `Profile.Login.Set` replaces the whole saved choice (missing fields become
  0, "" or false); a wrong write cannot be undone from any file. If a value
  really must change, read `Profile.Login.Get()` first, keep the copy and
  restore it exactly. Better: ask the user to switch automatic login off in
  the panel.
- Never pick a character the user did not name, never ask for a password or
  one-time code, and never claim a login happened unless
  `minion_game_state` shows `in_game`.
- `minion_plan_control start` answers `start_unavailable` outside the game.
  After a Lua reload outside the game, start the plan again once logged in.

## Character selection

- `Agent.Lobby.GetCharacter` / `GetCharacterCount` hold only the selected
  world's characters. The game reloads them about 1 s after a world change.
  The world last played is preselected; choose another with
  `Agent.Lobby.SelectWorld` first (find its position with `GetWorld` every
  time: the game shuffles the list).
- From the title menu: `Agent.Lobby.Start()`, then
  `Agent.Lobby.SelectCharacter(position)`, then `GameGUI.AnswerYesNo(true)`.
- Logging out from the game: `GameGUI.LogOut()` (one step per call; call it
  each update until done). `Actions.Use(ActionType.MainCommand, 23)` does not
  log out.
- Login queue: a `SelectOk` "The server is currently congested. Players in
  queue: N." whose only button is Cancel. Leave it alone; Cancel ends the
  login. `Agent.Lobby.GetQueueTimeSinceLastUpdate()` is not 0 while queued;
  the window stays about 1.5 s after the queue ends.
- A notice after Start can say the last character is not on the current data
  center: `GameGUI.ConfirmOk()` closes it.

## Error dialogs

The `Dialogue` window shows the message, OK and the error code.
`GameGUI.GetDialogueError()` reads message and code;
`GameGUI.ConfirmDialogue()` presses OK (works with the game in the
background).

| Code | Text | Where | OK does |
| --- | --- | --- | --- |
| 90002 | Connection with the server was lost. | In game | Back to the title screen; the game keeps running. |
| 90001 | (same text) | In game | As 90002. |
| 2002 | The lobby server connection has encountered an error. | Title screen while connecting | Closes the game. |
| 1015 | All Worlds are currently undergoing maintenance. | Title screen while connecting | Closes the game. |

- After 90002 there is no player: `Agent.Lobby.IsLoggedIn()` is false and
  data center and world read 0.
- The launcher may start a game again by itself after a crash or error 2002;
  never after maintenance (1015), which needs a game update first. Do not
  launch the account yourself while `automaticStarts` shows it waiting.

## Free trial accounts

- The `OnFreeTrial` condition reads false for a moment after a zone change;
  keep a true reading.
- Trial accounts have no market board and no Delivery Moogle quests. The
  trial covers content up to level 80 (Shadowbringers) since patch 7.5.
- The launcher's game updater patches only the expansions the logged-in
  account owns; update with a full account (see AGENTS.md "Updating a game
  without starting it").
