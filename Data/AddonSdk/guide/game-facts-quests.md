# Game facts: quests, leves, FATEs and allied societies

Purpose: how quest objectives, objects, escorts, vehicles, quest battles, leves and dailies behave in the live game, and how to handle them with the public API.

Observed: 2026-11-03 to 2026-12-09, game 7.57 to 7.58 (Global). Facts may change with game patches. Quest IDs are Quest row IDs. Talking and menus: [game-facts-interaction.md](game-facts-interaction.md). Quest battles as duties: [game-facts-duties-and-fights.md](game-facts-duties-and-fights.md).

## Objectives and their places

- A journal marker is an area, not the object. Quest objects can stand 100
  yalms or more apart inside it, or even beside it, and the game lists
  objects only within about 100 yalms of the player. Walk through the marked
  area and look again; one marker sat 12 yalms below a deck.
- A journal line can name several targets (`Quest.GetSteps`, each step's
  locations). Visit all of them.
- A used quest object usually turns untargetable or changes its
  `TargetCategory`; it can stay in the entity list. Try each object once per
  visit, prefer untried ones, and never repeat a one-shot item on the same
  object.
- The spots of a counted objective (`Quest.GetTrackedQuestLevel`, one per
  creature) are not where the creatures roam (one was caught 300 yalms from
  its spot). Do not use them as enemy locations or as done checks; use the
  objective count or the quest sequence (`Quest.GetSequence`).
- `entity.NamePlateIconId` is the icon over an NPC's name. For a quest marker it
  is a value of the `EventIconType` sheet: `NpcIconAvailable` plus 1 to
  `IconRange` when you can take the quest (71201 main scenario, 71221 side
  quest, 71341 feature quest), `NpcIconInvalid` plus 1 to `IconRange` when you
  do not qualify yet (71351). Other icons, such as 61391, are not quest markers.
- Some enemies appear only after an interaction at a point. The objective
  then needs those enemies killed; a walk that rides past them leaves it
  open.
- Some quest data and guides name enemies by BNpcName, not BNpcBase: match
  `entity.NameId` as well as `entity.BaseId` (`World.GetEnemyNameId` maps a
  base to its name).

## Quest items

- Key items: see [game-facts-items-and-markets.md](game-facts-items-and-markets.md)
  (IDs from 2000000, `ActionType.EventItem`).
- Thrown items: when the quest objects are untargetable and the carried key
  item's action is ground-targeted, throw it at the object with
  `Actions.UseOnGround(ActionType.EventItem, id, x, y, z)`. There is often
  exactly one item per object. `UseOnGround` returned `Submitted` while the
  game dropped the throw, probably because the player was still moving:
  stand still, then confirm a cast or a lower item count.
- Weaken-and-capture items: the item on a full-HP enemy returns `Submitted`
  and does nothing. Bring the enemy down to the item's threshold (often 50%,
  some about 10%) first. A character far above the enemy's level kills it
  before the item lands: attack with auto-attack only,
  `Actions.Use(ActionType.GeneralAction, 1, enemy)` (Action 7 is `Rejected`).
- An item used on an already counted creature is `Rejected`.

## Escorts and follows

- An NPC that follows the player (its menu offers "Part ways"; no marker) is
  an escort: the player leads. It stops when the player strays too far and
  then drops out of the entity list. Enemies may attack it alone; it stands
  still meanwhile, and its fight keeps the player `InCombat` from any
  distance.
- Walk escorts on foot. A ride or flight loses the NPC.
- Some escort stops count only when the player stands on the exact spot
  (within about 0.25 yalms); the NPC's marker changes only then.
- A lost escort resets: the NPC is back at its start and must be talked to
  again. Check the escort NPC, not one marker icon, to know where you are.
- Do not start side work during an escort; the escorted NPC can despawn.
- An NPC that leads (stealth follows) must not be overtaken. A Lua reload in
  the middle resets the sneak and the NPC never walks again.

## Quest vehicles and transformations

- A mount whose Mount sheet `Order` is -1 is a quest vehicle (magitek armor,
  a lent horse, a hamsa). Never dismount it and never teleport while riding:
  the vehicle ends, its targets despawn and the quest may need to start the
  step again. Some vehicles must reach the next NPC mounted.
- Some vehicles cannot fight. When attacked, keep walking; stopping to fight
  killed the character.
- Some vehicles fly (`Movement.GetFlightPermission()` reads CanFly while
  riding); others must stay on the ground.
- In role-play quest battles (`Player.HasCondition("RolePlaying")`) the
  hotbar can still list the job's actions while every one returns use status
  579. Read `entity.TransformationId` and that Transformation row's Action
  columns for the real kit; the duty action slot is
  `Actions.GetDutyActionId`.

## Quest battles

- A solo quest battle offers Easy and Very Easy only after it was lost once:
  `Duty.ProceedQuestBattle(2)` picks Very Easy. Status 1547 (Indomitable
  Spirit) appears on some retries; never make logic depend on it.
- A battle can span several territories under one duty ID, and a lost stage
  sends the player back to that stage's start. A repeated step can be a stage
  reset; read the territory first.
- Typical fail conditions: an ally must live, an enemy must never be attacked
  (one hit fails a stealth duty), a bind needs button mashing (see the duties
  file). Read a guide for the battle's fail conditions first.

## FATE quests

- A quest step "Participate in the FATE" needs that FATE running. The game
  starts FATEs on its own schedule: when it is not in `World.IterateFates()`,
  do other work and come back.
- A FATE enemy above your level cannot be attacked ("Unable to attack FATE
  target. Your level is too high."): `World.SetFateLevelSync(fateId, true)`
  when the FATE's `CanLevelSync` holds. This also applies to quest enemies
  that happen to belong to a running FATE.
- `World.FindLevelZones` knows only FATEs whose spawn was observed, so its
  `FateIds` are incomplete. Use it to rank zones, never to rule out a FATE;
  `World.IterateFates()` tells what runs in the current zone.

## Shared FATEs

- `World.GetSharedFates` lists the rank of every zone. The game prepares the
  list when its Shared FATE window opens for the first time after login:
  `GameGUI.RunMainCommand(84)`, then `GameGUI.CloseSharedFates`. After that
  `World.RequestSharedFates` refreshes it without the window.

## Abandoning

- `Quest.Abandon` and `Quest.AbandonLeve` work without the journal, from
  anywhere, and nothing asks for confirmation. During an event, such as an open
  levemete menu, the game drops the request: check `Player.GetBusyReason`
  first and confirm with `Quest.IsAccepted` or `Quest.FindLeve` a second later.

## Prerequisites the sheet does not show

- Some quests are gated by their script, not the Quest sheet: Up in Arms
  (66971) needs one of the ten "A Relic Reborn" quests; A Flare for the
  Dramatic (67641) needs the side quest A Striking Opportunity (67654). An
  accept that ends with no quest taken, or a target on a part of the map no
  walk reaches, points to such a gate: check a wiki before blaming your code.
- Relic and weapon-enhancement chains ask for melded weapons, trials and long
  item hunts.

## Leves

- Levemetes offer a rotating subset of leves. A menu with a finished leve
  starts with "Collect Reward." before the leve kinds.
- A running leve sets the `BoundByDuty` condition. Tell a real duty with
  `Duty.GetCurrentContentFinderConditionId()`, not with that condition.
- Leve enemies carry nameplate icon 71244 (`entity.IconId`); wild enemies of
  the same base roam beside them. Leve objects carry the leve director's
  `EventId` (0x8001xxxx).
- Kinds seen live: Hunt leves want a dropped key item used on the prime
  location (interacting does nothing). Conciliate leves pacify one marked
  enemy with an item at low HP; the pacified enemy gets status 213
  (Pacification), keeps its marker and stays your target: skip it from then
  on. One Conciliate leve without an item wants the `/soothe` emote. Guide
  leves want `/beckon` within about 15 yalms of the charge, on foot, with the
  charge targeted; walk the charge on foot, or it is left behind.
- The difficulty can be lowered but not raised once a leve runs. The "Return
  to levemete?" question teleports away from treasure coffers that appear
  mid-leve and after the clear.
- A leve leaves the journal one update after its hand-in talk.
- After `Quest.InitiateLeve` a `JournalDetail` window can stay open and take
  the next levemete's Accept; close it (`GameGUI.CloseJournalDetail`).

## Allied societies

- Daily quests keep `Quest.IsComplete` true after the first completion; use
  `Quest.IsDailyQuestCompleted` for today.
- While an accepted daily from an earlier day is still open, the game prints
  "<quest> accepted." for today's offers but the server silently refuses
  them. Finish or abandon the old daily first.
- `Quest.GetAlliedSocietyDailies` computes today's offers from the daily
  seed; the draw matched the game on a live check.

## Hunt bills, Wondrous Tails and achievements

- A hunt bill stays on the board until it is taken: `OfferedOrderId` is the
  board's, `TakenOrderId` the last taken one. They differ once the board has a
  new bill, so read kills from `Targets`, which belong to the carried bill.
- `IsUnlocked` tells whether the character may take a kind. Most kinds need
  their hunt quest (`QuestId`), the first ones a Grand Company.
- `Quest.AcceptHuntBill` replaces an unfinished bill of the kind without the
  game's question; check `IsTaken` first.
- A Wondrous Tails duty is `Done` when it was cleared and its seal is not placed
  yet; placing it makes it `Sealed`.
- An expired Wondrous Tails journal stays readable: compare `ExpiresAt` with
  `World.GetServerTime`.
- The game knows nothing of the week's Fashion Report after login:
  `Quest.GetFashionReport` is nil until `GameGUI.OpenFashionReport` was answered.
  That opens the window, and a second call closes it.
- The game knows no achievements after login. Ask with
  `Unlock.RequestAchievements` once, and wait until
  `Unlock.IsAchievementComplete` stops answering nil. It keeps the progress of
  one achievement only, so read them one after another.

## Treasure maps

- Only one deciphered map can be carried. It is a key item; the undeciphered
  map is a tradeable item.
- Decipher (general action 19) with a deciphered map carried opens that map.
  Without one it opens a list; `Quest.DecipherTreasureMap` skips the windows.
- The server tells the treasure's place when the map is deciphered or opened.
  After a login open it once, then read `Quest.GetTreasureMap`.
- At the spot, on foot, Dig (general action 20) shows a coffer
  (`ObjectKind.Treasure`). Interacting asks a Yes/No question; Yes uses up the
  map and calls the guards. After the fight interact once more:
  `TreasureState` goes from 0 to 1, then 5. A party map can be dug alone.

## Island Sanctuary

- "Seeking Sanctuary" (quest 70179) unlocks the island, territory 1055. The
  ferry leaves from Lower La Noscea.
- The visions (`Duty.IslandSanctuary.GetState().Vision` and `.Objective`) are
  the island's tutorial. Each opens functions: the crafting log, the cropland,
  the pasture, the workshops and the granaries.
- `Player.HasCondition("BoundByDuty")` is false on the island.
- Gathering points are objects with base 2012985, whatever they give. Set the
  Gather mode (1) and interact on foot; there is no gathering window. Read the
  mode again before you gather: talking to a character of the island ends it.
- Mode IDs are not `MJIHudMode` rows: Capture is 5, Feed 6, Pet 7, Beckon 8.
- Plots are objects with base 2013159. Set the Sow mode with the seeds
  or the Water mode, then interact.
- Animals are event NPCs, not enemies. A wild one is targetable only in Free or
  Capture mode, one in the pasture in Feed mode. Capture takes
  the net as the mode's item and can miss; a miss costs no net.
- A building or a cleared area changes the ground. If no way is found
  afterwards, call `Navigation.RebuildMesh()` once on the island.
- `Inventory.GetItemCount(itemId, InventoryType.Currency)` counts an item of the
  isleventory; without the second argument the count is 0.
- `Duty.IslandSanctuary.Craft` needs no window, but the player must be off the
  mount. Tools are made once; only the
  feeds take "any produce", everything else fixed materials.
- Supply and demand, favors and the workshop schedule are only known after a
  request (`RequestDemand`, `RequestFavors`, `RequestSchedule`).
- A new building plays a scene of up to 40 seconds before the vision moves on.
- `ScheduleCraft` and `CancelCraft` work anywhere on the island. The server
  ignores what it does not accept without a message; ask for the cycle again
  and read `GetSchedule`.
- The export window sells materials for cowries. A bulk export sells from the
  tab the window shows, also when the tab changed after the list opened.

## Cosmic Exploration

- `CosmicExploration.GetMissions(classJobId)` lists what any crafter or gatherer
  is offered, without the mission window and without changing job. The list is
  the window's: up to three missions of each class D to A, then the sequential,
  weather or time bound, critical and master ones.
- The rating of a mission is kept: `IsMissionCompleted` answers for every
  mission, also those not on offer.
- `GetResearch(classJobId)`: `UnlockedStage` above `Stage` means the analysis
  data is enough to improve the cosmic tool. `Types` names only the data
  the stage uses.
- Everything is nil outside Cosmic Exploration.

## Scope minigames

- `Quest.Snipe.GetState()` lists targets with a `Kind`. While a kind 4
  marker stands on the target, a shot fails ("spotted"); wait until it moves
  away (it moves for about 6 s at a time).
