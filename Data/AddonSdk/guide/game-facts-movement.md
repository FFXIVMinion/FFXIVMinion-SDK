# Game facts: movement and travel

Purpose: how walking, jumping, flying, swimming and travel behave in the live game, and what to do about it with the public API.

Observed: 2026-10-18 to 2026-12-11, game 7.57 to 7.58 (Global). Facts may change with game patches. Read the `Navigation`, `Movement` and `Travel` declarations first; this file adds what they do not say.

## Navigation basics

- Use `Navigation.CreateController` for walks: it plans, follows, retries and
  recovers (jumps, sidesteps, dismount). `Movement.MoveTo` is a straight line
  without pathfinding; use it only for the last yalm or for tests.
- Never wait in Lua for a query. Submit, return, check in a later update.
- `NavigationError.MapBusy`: the mesh loads, builds or rebuilds. Wait and ask
  again. Right after a zone change, loading screen or cutscene, give the
  screen about 3 s before you judge any "not on the mesh" answer.
- In a zone change (a teleport, an exit) the game has no player character for
  a few updates, about 0.3 s: `Entities.GetPlayer()` is nil, `World.GetContext`
  has no territory, `Player.HasCondition` answers nil for every condition
  (also `BetweenAreas`), job levels are nil, and inventory reads are empty with
  their second return (`complete`) false: 0 free slots, 0 items. Do nothing on
  such an update; `BetweenAreas` is true before and after it, with correct
  reads. Check `complete` wherever an empty bag or a missing item makes a
  decision.
- Route searches run in small slices per frame. A game in the background can
  drop to 11 to 16 frames per second, and a long search then takes tens of
  seconds of wall time while the character stands still. Check the query's
  state and `minion_performance` fps before calling it stuck.
- Routes vary a little per character (lane variation). To reproduce an exact
  route, call `query:SetVariation(0)` on your own query.
- For a stuck or wandering walk, read `Navigation.GetFollowerTrace()`: its
  last rows say why the follow ended.
- `Stuck` from a controller means the follower already tried jumps, escape
  moves, dismount and side jumps. The spot is avoided next time. Do not
  retry the same route at once.

- A housing plot is not on the mesh: every plot has its own house and garden.
  From the ward's street or the estate teleport, find the last yalms to the
  door with `World.Raycast` and walk them with `Movement.MoveTo`.

## Ground movement

- `Movement.MoveTo` on the ground ends exactly on the point, on foot and
  mounted. A stop short of the point is a physical block, not an arrival
  radius.
- Run speed: about 6 yalms/s in the open world, 7.2 in towns, 7.8 with
  Sprint, about 9 mounted. Walk mode (`Movement.SetWalking`): about 2.4
  on foot, 3.1 on a ground mount.

## Jumps

- `Input.Press(Input.Id.JUMP)`: the feet leave the ground about 80 ms after
  the press. The jump peaks 1.8 yalms up after about 0.34 s and lasts about
  0.7 s on flat ground.
- There is no air control. Horizontal speed and direction at lift-off are
  kept. The lift-off speed comes from the held movement input, not from the
  body's speed: a character pressed against a fence that holds forward and
  jumps goes over at run speed; one whose input stopped jumps straight up.
- `entity.IsJumping` turns true about 55 ms before lift-off. Detect lift-off
  by height.

## Flight

- `Movement.GetFlightPermission()` reports `AreaNoFlight` only while mounted.
  On foot, `World.GetContext().FlyingDisabled` tells the same. An area that
  forbids flight does so whatever the zone allows.
- Zones from Heavensward on need their aether currents for flight; the Aether
  Currents menu itself opens with the Heavensward quest Divine Intervention
  (67133, level 50). `Travel.CanAttuneAetherCurrent` says whether the story
  has opened a current yet; the game takes no interaction from a mount.
- `Movement.MoveTo` while flying follows the straight 3D line at any pitch
  and stops on the point. A point exactly above the player (no horizontal
  offset) does not move it at all. Level speed is about 15 yalms/s.
- A zone has a flight ceiling. A flight that stops at a constant height far
  above the ground has reached it; it is not an obstacle.
- `Movement.Land` comes straight down. The game refuses landing ground it
  marks as unlandable and a mount pressed against a wall only sinks a little
  and stays in flight. Over a one-yalm strip of landable ground the mount can
  hover for minutes. Let the navigation controller choose landing spots.
- `World.Raycast` also hits colliders that flight passes through (and spells
  pass through). A hit is not proof of a flight blocker.

## Water

- `Movement.Land` does not dive. Diving needs the dive input
  (`Input.Id.MOVE_DESCENT`, the player's binding, Ctrl+Space by default);
  Jump does not dive. Diving is unlocked by the Stormblood quest "In Soroban
  We Trust" (68020).
- `Movement.MoveTo` toward a point straight below the water surface does not
  move. Underwater, `MoveTo` steers a true 3D line (about 5 yalms/s on a
  diagonal). Use a navigation query with diving enabled
  (`query:SetModes(walk, swim, fly, dive)`) rather than steering yourself.
- No actions are usable while swimming. A character attacked in the water
  must reach land to fight.

## Event ranges

- Many quest and duty triggers are invisible boxes (event ranges). Standing
  one yalm outside does nothing. `World.GetEventRanges()` lists them (centre,
  half-extents, rotation); `World.IsInEventRange` and
  `World.FindEventRangeWalkPoint` find a point well inside.
- In duties, a "No way on foot" to a far point right after a walk and a wait
  usually means the character stopped just outside a teleport box. Walk to
  the box centre; the party is moved at once. Such boxes are often about 9
  yalms high (half-height 4.5).
- A mounted arrival inside a quest range did not fire it in one quest; a walk
  out and back in on foot did. When a walk step ends and nothing happens,
  try that.

## Travel

- Teleport prices come from the game's teleport list. A crystal attuned
  after the list was built has no `GilCost` until the list is rebuilt: call
  `Travel.UpdateDestinations()` and read the price in a later update.
- Some crystals say "temporarily disabled" although the Aetheryte sheet has
  no required quest (Radz-at-Han, Tertium, others from Heavensward on). Check
  `Travel.CanAttuneAetheryte` before walking there to attune.
- Carrying a quest object (`Player.HasCondition("Carrying")`) refuses mounts
  and teleports. Such statuses run out (about 120 s in one quest): compare
  the route time with the timer first.
- Chocobo porters: the first talk at a stand registers it and opens the ride
  menu, so only the destination must be registered
  (`Travel.IsChocoboPorterRegistered`). Nine stands are summoning-stone
  objects, not NPCs (Dravania, Sea of Clouds, Il Mheg). A ride into a city
  may end outside its gate. Long rides cross zones with loading screens;
  `UsingChocoboTaxi` holds throughout, and dismounting ends the ride.
  "1 minute" rides took 45 to 77 s, "2 minutes" 82 to 117 s, "3 minutes"
  about 181 s.
- Solution Nine has walk-in lifts between its levels that no travel route
  knows. Without the upper aethernet shards, walk to the lift spots: about
  (5.05, 0.5, -117.16) toward Resolution and (146.58, 0.55, 5.12) toward the
  Neon Stein level.
- Mor Dhona's two parts (The Eight Sentinels side and the Saint Coinach's
  Find bowl) connect through a crystal passage, not by air.
- An instanced zone (TerritoryType intended use 7, such as Phantom Village)
  can hold the player until the story lets go; zone data cannot tell. A
  usable Teleport (`Actions.GetAction(ActionType.Action, 5)`, use status 0)
  tells that the player may leave.
