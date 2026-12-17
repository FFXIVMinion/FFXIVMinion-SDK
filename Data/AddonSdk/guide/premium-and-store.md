# Premium and the store

Purpose: what runs on a Free account, how an addon checks features and handles locked content, and the rules for publishing.

Sources: [MinionCore.md](../MinionCore.md) "Premium" and [AGENTS.md](../../../AGENTS.md#publishing-to-the-store). Those are authoritative; this is a summary for decisions while coding. Checked 2026-12-13.

## What runs on Free

- A local addon in `LuaMods/` is free and stays on the user's machine.
- Your own bot mode, combat routine, section, settings and windows run on
  Free. Neither the runtime nor MinionCore gates another addon's mode by
  features.
- A MinionCore plan whose steps are all free steps (`move`, `interact`,
  `say`, `wait`, `target`, `useAction`, `useItem`, `useObject`, `defeat`,
  `defeatAttackers`, `follow`, `equip`, `gear`, `switchJob`,
  `switchCharacter`, `manual`, `runProfile`) runs on Free.
- Each activity step (quests, duties, FATEs, gathering, crafting, travel and
  the others) needs its feature. Building, editing and browsing plans are
  free; the run is refused with "This module needs a Premium subscription."
  A plan your addon registers follows the same rule.
- A Free launcher account runs one game at a time: a second launch answers
  `free_instance_limit`.
- Free accounts work without Premium; Premium is optional and adds features
  and more games at once.

## Checking features

- `Addon.FeatureState(id)`: `"on"`, `"premium"` (exists, this account lacks
  it) or `"off"` (off for everyone). `Addon.HasFeature(id)` is true only for
  `"on"`. `Addon.FeatureEndsIn(id)` and `Addon.TrialEndsIn()` give seconds
  left. No addon can change them.
- Feature IDs: `quests`, `duties`, `deep-dungeon`, `fates`, `level-up`,
  `hunting-log`, `leves`, `societies`, `gc-missions`, `get-items`,
  `retainers`, `workshop`, `ishgard-restoration`, `cosmic-exploration`,
  `gold-saucer`, `travel`, `assist`, `party-follow`, `community`, and
  `auto-restart` (the launcher's own restart after a crash or lost
  connection; nothing for an addon to check).
- Check the state before offering a button that starts a MinionCore plan.
  For "Get Premium" open the store with `Core.OpenWebsite("store")`.
- The `plans` surface's `start` and `test` answer `premium` or `off` with
  `feature` and `why` instead of starting. Show that reason to the player.
- `minion_launcher_status` reports the account's tier, features and trial.
  A 7-day Premium trial is started by the user in the launcher and is bound
  to one game account; no MCP tool starts it.
- Developer accounts have every feature on: test the Free path with a normal
  account before you claim it works there.

## Locked content

`QuestModules.Read(source, name)` returns nil and a reason (the
`taskCatalog` surface's `get` answers `premium` for the same case):

| Reason | Meaning | Do |
| --- | --- | --- |
| `locked` | Premium content; this account has no key, or the caller is not MinionCore's engine (only the engine reads packs). | Show as "Premium", never as missing. Never retry in a loop. |
| `pending` | The key is on its way. | Read again later (the runtime asks at most every 5 s). |
| `readFailed` | Damaged file or a pack this client cannot read. | Final. Tell the player to update the game data. |

`QuestModules.ContentAccess()` gives the state of all packs. Never try to read
around protected content.

## Publishing

- Selling or sharing goes through the FFXIVMinion store as a protected package.
  Store developers are invited; there is no open sign-up.
- Admitted: addons that extend MinionCore (endgame and PvP combat routines,
  raid tools for the current tier, finite side content MinionCore does not
  cover). Not admitted as paid addons: questing, levelling, story and normal
  duty routes, crafting, gathering, retainers, market and casual combat
  routines. Utilities and developer libraries are free only.
- An addon that runs unattended (relic chains, Blue Mage farming, field
  operations) is marked "Needs Premium" and is delivered only while the buyer
  has Premium; without it the addon pauses and the licence stays. One the
  player drives (combat routines, raid reactions, PvP) is not marked.
- The same code runs local and published. Published routines and plans are
  read-only to other addons and copied only with `allowCopy`.
- `Addon.ShareWith` / `Addon.GetShared` work only between published addons
  with store product IDs; a local addon gets nil.
- FFXIVMinion reviews every addon before it is listed; terms are agreed when
  a developer is admitted. The developer must hold the rights to everything
  published and describe the addon accurately (AGENTS.md "Publishing to the
  store").
