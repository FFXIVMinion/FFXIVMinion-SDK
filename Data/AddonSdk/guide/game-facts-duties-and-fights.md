# Game facts: duties, enemies, allies and mechanics

Purpose: live behaviour of the Duty Finder, duty routes, enemy and ally detection, fight mechanics and deep dungeons, with what to do through the public API and fight plans.

Observed: 2026-11-04 to 2026-12-16, game 7.57 to 7.58 (Global). Facts may change with game patches. Fight plan fields: `MinionCore.md` "Fight plans". Event ranges and teleport boxes: [game-facts-movement.md](game-facts-movement.md).

## Duty Finder

- Never cancel or restart a queue the player holds. Raid queues can run 30
  minutes to over 2 hours; a lost queue starts over. Read the queue state
  (`Duty.ContentsFinder.QueueInfo`) before queueing anything.
- `Duty.ConfirmCommence` / `Duty.ConfirmWithdraw` answer the ready check.
  After Withdraw a `SelectYesno` asks to confirm; three withdrawals a day
  (timeouts included) block registering.
- `Duty.InstanceContent.GetRouletteRoleInNeed` names the role a roulette pays the
  "Adventurer in Need" reward for, without opening the Duty Finder. It changes
  during the day.
- "Move immediately to sealed area?" is answered by `Duty.AnswerSealedArea`,
  which answers only that question. Never answer every `SelectYesno` blindly.
- "The duty ended before it was complete" after a death in a solo duty is the
  normal exit, not a fault.
- Blue Mage (ClassJob 36, highest level 80) and Beastmaster (43, highest level 50)
  are limited jobs: Duty Support, Trusts, deep dungeons and duty matchmaking
  take neither. `ClassJob.IsLimitedJob` names them; the sheets do not hold the caps.
- A Blue Mage spell can be cast only while it is in one of the 24 slots; unset
  it answers use status 9301. The bot fills empty slots with learned spells and
  never replaces one the player set.
- A Blue Mage learns a spell by defeating an enemy that used it in that fight:
  hit the enemy once, wait for the spell, then defeat it. The enemy's version is
  another Action row of the same name (Bomb Toss: enemy 405, spell 11396).
  `Unlock.IsLinkOrQuestComplete(Action.UnlockLink)` of the spell reads whether
  it is learned. Whalaqee totems teach others: Wayward Gaheel Ja in Ul'dah hands
  them out for free once the shop entry's achievement is earned (`Shop.GetFreeShop`,
  then `Shop.Exchange` and `Shop.ConfirmPurchase`); using the totem teaches the spell.
- Most Blue Mage quests also need one learned spell, and the game refuses Accept
  without it: Blood Drain at level 10, Mind Blast at 20, Faze at 30, 1000 Needles
  at 40, Glower at 50. The quest sheet does not say so; the quest's script text
  does (`Quest.GetScriptText`, the row whose key ends in `_SYSTEM_100_001`).

## Routes inside a duty

- Duty scripts keep their progress in director bytes: `Duty.HasDataBit(index,
  bit)` (often one bit per finished stage) and the duty's last text. Gate
  route steps on them instead of on positions.
- Barriers close behind the party. A closed barrier makes the mesh say "no
  way" until it opens; test reachability only after that area's boss died.
- A ranged character attacking a boss from outside its arena barrier sees
  the boss reset at high HP again and again. Walk inside the arena first.
- A door the navigation reports as closed is not always solid. If the
  objective is plainly reachable and the route says no way, a short
  `Movement.MoveTo` straight at it may pass.
- Duties that forbid mounts build their mesh on every entry (about 10 s in one
  dungeon; larger maps can take longer). Wait until `Navigation.GetState()`
  reads ready and neither building nor rebuilding before you judge a route.
- Sections of a duty are often joined only by a barrier that opens or by a
  teleport box, so a far point can have no route although its floor is in the
  mesh. Rebuilding the mesh does not help: look for the closed barrier, or walk
  into the teleport box (`World.GetEventRanges()`). The query's `FindRouteBreak`
  names where the route ends.
- Collapsing floors: the game drops the player through tiles by script while
  the collision stays. Stay off tiles that a mechanic opens.
- Mid-phase, NPCs on both sides can turn untargetable at 1 HP until the player
  arrives. That is scripted. Leave an enemy that turned untargetable after
  about 10 s and go on with the route.
- Treasure coffers in alliance raids: only your alliance's coffer opens, all
  stay targetable. Try twice, then leave them.
- The object at a duty's start that takes a revived player back to the group
  is named "Shortcut" in many duties. The YoRHa alliance raids use an access
  point instead (EObj 2010799, 2011120, 2011471), and their checkpoints on the
  way carry the same name: match the ID there.

## Enemies

- `TargetType` is not "can be attacked". Some enemies read `TargetType`
  Object (6) and still take damage (a final story duel). Test an attack:
  `Actions.GetAction(ActionType.Action, 7):CanUseOnTarget(enemy)`. Some FATE
  bosses read Object between phases and take no damage: run from them.
- Enemies with a no-damage status (213 Pacification and every
  Invincibility or Invulnerability status) waste your actions; skip them.
- Never-attack enemies exist: in stealth quest battles one hit fails the
  duty. Keep such enemies out of every attack path (fight plan priority -1,
  mode target hints `Modes.SetTargetHint(entity, "avoid")`).
- A full-HP target with `InCombat` false while you "fight" is a stall. Read
  `GameGUI.GetErrorText()` (for example the FATE level sync refusal).
- Equal-priority enemies: switching to another one that needs a walk makes
  the character run back and forth. Switch only when the new walk is shorter
  by path, or when the new enemy is already in reach.

## Allies and companions

- Never use `IsHostile` to tell a companion from an enemy. Scions in one
  duty read `IsHostile` true. Solo-duty companions are battle NPCs with
  `TargetType` Object (6), targetable. Duty Support and Trust members are
  `ObjectType.NpcPartyMember`.
- Inside a solo duty without party members, count friendly, targetable
  `TargetType` Object battle NPCs as the party for heals.
- In Duty Support and Trust fights the NPC companions do the mechanics
  right. A non-tank that stays near a non-tank companion survives more often
  than one on hand-made spots.
- `Player.GetCompanionDetails` reads the chocobo companion's skills and barding
  while it is not summoned; `Player.GetCompanion` needs it out.
- Doom (status 1769) ends only at full HP: heal that ally to 100%, not to
  90%.

## Mechanics

- Record before you tune: subscribe to `Event.SpellGeometry` (casts,
  tethers, head markers), `Event.Entities` status changes and
  `Event.Combat` action effects from your addon, play one whole attempt, then
  write the fight plan. One probe per attempt wastes hours.
- Read a guide for the fight first (shapes, timings, fail conditions); use
  live traces to confirm.
- A mechanic can use another trigger than you expect: one chain sent no
  tether at all, only a status on the chained players. Plan on the trigger
  the recording shows.
- A small circle whose ground omen has "trap" in its file name is a tower to
  stand in (`Mechanic` "soak"). The dodge takes a free one by itself. A
  raid-wide hit right after a small circle every few seconds means nobody
  soaked it and its omen does not say so: correct it with
  `SetMechanicOverride("action", id, { Kind = "soak" })`, not an avoid zone.
- Most gazes show an eye on the caster; the dodge turns away from a circle cast
  that does (`SpellGeometry.GetGazes`). For one it misses, set
  `SetMechanicOverride("action", id, { Kind = "gaze" })`, with
  `Look = "toward"` for a gaze to be faced.
- Some bosses turn or jump after a cast starts; a line fixed at cast start
  then points the wrong way. Re-read the caster's facing until the cast ends.
- A cast's danger area ends with the cast, before its action effect arrives.
  "Not in danger" read at the effect proves nothing; check positions at
  cast end.
- Steady HP loss with no visible hit: read the player's statuses. A lasting
  burn from a ring at the arena edge stops a few seconds after stepping back
  inside.
- `Combat.FindReachableSafePosition` searches 15 yalms by default
  (`maxDistance`); pass a larger value for arena-wide mechanics. A reason
  `tooFar` with safe ground nearby means the search, not the floor.
- Active Time Maneuvers: the player is bound (a status with LockControl, such
  as Fetters 1460, 1614, 2407) and a window `_QTEMash`, `QTE` or
  `_QTEKeepTime` exists. Press a key repeatedly
  (`Input.Press(Input.Id.JUMP)` about every 150 ms) until the bind ends;
  without it the battle fails. `_QTEMash` stays loaded for the whole duty, so
  check the bind status too.
- Open-world dangers: out of duties only game-telegraphed casts and omens are
  known. Strong field enemies can kill a travelling low-level character;
  walk on rather than fight enemies far above the player.

## Deep dungeons

- Every floor needs `Navigation.RebuildMesh()` (rooms change); never save a
  floor mesh. Read the territory right before the call.
- Never delete a save slot (`Duty.GetDeepDungeonSaves`): it is the player's
  run. If no slot fits, stop and say so.
- `DeepDungeonSaveData` and `DeepDungeonMenu` left open keep the player in an
  event and every teleport fails: close them (`Duty.CloseDeepDungeonSaves`,
  `Duty.CloseDeepDungeonMenu`).
- A coffer holding a pomander you already carry three of refuses and stays
  targetable. Do not retry it every frame; retry after minutes at most.
- Landmines took 70 to 80% of max HP in one hit. A trap's real position shows
  only when it fires; pomanders of Safety or Sight are the protection.
- Regen potions of the dungeons (Sustaining Potion 20309, Empyrean Potion
  23163) are not sold; they come only from coffers.
- Heaven-on-High, Eureka Orthos and Pilgrim's Traverse open after Palace of
  the Dead floor 50; their floor gates live in quest scripts, so the game
  data shows them as available earlier.
