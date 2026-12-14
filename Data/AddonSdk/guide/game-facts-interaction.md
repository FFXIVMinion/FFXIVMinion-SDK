# Game facts: interaction and game windows

Purpose: how talking, interacting, menus, event windows and cutscenes behave in the live game, and how to drive and verify them with the public API.

Observed: 2026-10-12 to 2026-12-08, game 7.56 to 7.58 (Global). Facts may change with game patches. Read `Target.Interact` and the `GameGUI` declarations first.

## Interacting

- `Target.Interact(target, checkLineOfSight)`: with the default `true` the
  game refuses an object that is not in the camera's view ("Cannot see
  target."), even right beside the player and even when the character faces
  it. Pass `false` for objects next to the player (market boards, NPCs
  behind counters, gathering points); the game still checks range.
- `false, "Turning"`: the call turned the camera toward an off-screen object.
  `false, "NotReady"`: the player jumps, mounts, dismounts or changes zones.
  Call again on a later update; neither counts as a try.
- `Submitted` is not success. After "Unable to execute action from this
  location." the call still returns `Submitted` and nothing opens. Check in
  the next updates that a window or event started
  (`Player.HasCondition("OccupiedInEvent")` or `"OccupiedInQuestEvent"`,
  `GameGUI.IsWindowVisible`). If nothing opened, walk to about 1.5 yalms and
  try once more.
- Dismount before interacting. A mount causes refusals and fit problems; the
  game's own automatic dismount is not reliable for every target. Dismount is
  general action 23 (`Actions.Use(ActionType.GeneralAction, 23)`); wait until
  `Player.HasCondition("Mounted")` is false. Exception: quest vehicles (see
  [game-facts-quests.md](game-facts-quests.md)).
- Items with a use cast (`EventItem` cast time above 0) are used on quest
  objects; collected quest parts have cast time 0 and are only carried.

## Menus and answers

- `GameGUI.GetMenuOptions` / `GameGUI.ChooseMenuOption` drive `SelectString`
  menus; `GameGUI.SelectIconMenuOption` drives an NPC's list of quests
  (`SelectIconString`); `GameGUI.AnswerYesNo` answers `SelectYesno`.
- An NPC's quest list opens about 240 ms after the talk and sets no
  `OccupiedInEvent` condition. Code that closes "stray" windows must leave
  menus alone for some seconds after its own interaction, or it closes the
  menu it asked for.
- A wrong answer can end the talk with nothing counted, while the NPC keeps
  its marker. Some quest scenes are scored quizzes (a series of
  `CutSceneSelectString` choices judged at the end, no re-ask). Dialogue text
  is not in the game data; take answers from a guide and store them.
- Accept a quest by its name in the menu (`Quest.GetQuestName`), not by
  position; everyday options ("Nothing", guild business) sit beside it.

## Event windows that hold the player

`OccupiedInQuestEvent` with no dialogue visible blocks movement and every
teleport ("Unable to execute command", then the teleport is not accepted).
List what is open with `GameGUI.GetWindows()` and `IsVisible`, never a
guessed set of names. Seen so far:

| Window | When | Way out |
| --- | --- | --- |
| `InventoryEvent` (key item list) | Talking to a quest object that wants a key item | Use the key item on the object (`Actions.Use(ActionType.EventItem, id, object)`); the list closes once the item is used. A `Request` window beside it is a hand-in: `GameGUI.HandOverRequest`. |
| `EventTutorial` | Tutorial pages in some quest duties | `GameGUI.CloseEventTutorial`; Close is disabled before the last page. |
| `DeepDungeonSaveData`, `DeepDungeonMenu` | Deep dungeon entry NPC | `Duty.CloseDeepDungeonSaves`, `Duty.CloseDeepDungeonMenu` |
| `DifficultySelectYesNo` | Solo quest battle start or retry | `Duty.ProceedQuestBattle(difficulty)` |

A talk has no overall timeout in the game. An event window nobody answers
stalls forever: same position, no new log rows across two checks is a stall.

## Unknown windows

- Record the game's own clicks with `GameGUI.Monitor.SetCallbacks(true,
  { "<Window>" })`, click by hand once, read
  `GameGUI.Monitor.GetCallbackHistory()`; each entry prints a replay line.
  Replay with `GameGUI.GetWindow(name):FireCallback(values, close)`.
- A disabled button does nothing. A close callback (`{ -1 }`) may end the
  event but leave a list window visible.
- `Input.ClickAt` works with the game window in the background. Prefer a
  recorded callback where one exists: `Input.Press(Input.Id.CANCEL)` did not
  close a deep dungeon menu.
- Callback values change with game patches and differ per region. Keep them
  in one table, and prefer named `GameGUI` actions (`GameGUI.GetActions`).

## Refusals and error text

- `GameGUI.GetErrorText()` returns the red mid-screen message ("Too far
  away.", "Unable to attack FATE target. Your level is too high."). It fades
  after a few seconds: read it in the updates right after your command.
- Several commands return `Submitted` although the game refused them (see
  [testing-and-verification.md](testing-and-verification.md)). When an action
  loops without progress, read the error text before anything else.

## Cutscenes and credits

- Call `Cutscene.Skip()` every update while scenes should be skipped; do not
  write your own Escape logic. Escape pressed during the end credits before
  they run crashed the game; `Cutscene.Skip` waits per scene.
- "Skip cutscene?" is a plain menu: `GameGUI.IsSkipCutscenePrompt`,
  `GameGUI.AnswerSkipCutscene`. Some scenes ask in a `SelectYesno` instead.
- `Core.GetCutsceneSkip()` tells whether the player wants scenes skipped.
