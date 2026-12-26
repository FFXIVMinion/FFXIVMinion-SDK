# FFXIVMinion Lua API examples

One file per API table: a short orientation, recipes (several calls doing
one realistic task) and each function's example. Read this index, then
open only the file of the table you need; never load the folder whole.
A large table is split into parts (`GUI.md`, `GUI-2.md`); the index says
what each part holds. The declarations `../FFXIVMinion.d.lua`
and `../FFXIVMinion.GUI.d.lua` are the authority for parameters, returns
and failures.

Methods are listed with the table that gives out their object and named
by class: call `Api.Navigation.Query:FindPathAsync` as
`query:FindPathAsync(...)`. Generated from API-Explorer by
`scripts/api_examples.py`; do not edit by hand.

| File | Purpose | Functions | With example |
| --- | --- | ---: | ---: |
| [Entities.md](Entities.md) | Entities lists the game objects around the player (players, NPCs, enemies, objects) with filtered queries, and reads one object's position, movement, cast and statuses. | 21 | 20 |
| [Target.md](Target.md) | Target reads and sets the player's targets (hard, soft, focus, mouse-over) and interacts with objects. | 12 | 11 |
| [Party.md](Party.md) | Party reads the party and alliance roster (slots with job, level, HP, statuses and position), raid positions (MT, OT, H1 ...), the game's party list, cross-realm groups, the ready check and invitations, and sends party commands (invite, promote, kick, leave, ready check). | 36 | 36 |
| [Player.md](Player.md) | Player reads the local character's state and progression. | 40 | 35 |
| [Unlock.md](Unlock.md) | Unlock answers the character's unlock and completion checks the game keeps as bits. | 21 | 21 |
| [Social.md](Social.md) | Social reads the friend list, the members of your Free Company and your linkshells; the server sends the lists again when you ask. | 8 | 4 |
| [PartyFinder.md](PartyFinder.md) | The Party Finder. | 3 | 1 |
| [World.md](World.md) | World describes where and when the player is. | 39 | 39 |
| [Mail.md](Mail.md) | The mailbox. | 4 | 2 |
| [Inventory.md](Inventory.md) | Inventory reads the character's containers (bags, crystals, armoury chest, equipped gear, saddlebags and retainer pages while their window is open) and sends item operations. | 57 | 53 |
| [GameGUI.md](GameGUI.md) | GameGUI reads and operates the game's own windows. Part 1 of 2: 27 recipes, 1 function example, 34 functions shown in recipes. | 183 | 170 |
| [GameGUI-2.md](GameGUI-2.md) | Part 2 of 2: 135 functions shown in recipes, 13 functions without an example. |  |  |
| [ActionEffects.md](ActionEffects.md) | ActionEffects reads what already hit a character on the server but does not show yet. | 2 | 2 |
| [Actions.md](Actions.md) | Actions reads and uses the local player's actions. | 41 | 41 |
| [Combat.md](Combat.md) | Combat holds the API-Lib helpers a combat routine needs. | 59 | 59 |
| [Markers.md](Markers.md) | Markers reads and sets the target signs (attack 1 to 8, bind, ignore, shapes) on objects. | 4 | 4 |
| [Reactions.md](Reactions.md) | Reactions runs rules of the form "on this event, when this matches, show an alert, mark an area or run a function", with delays and cooldowns. | 13 | 13 |
| [SpellGeometry.md](SpellGeometry.md) | SpellGeometry reads the telegraphs around you, refreshed once per update. | 49 | 36 |
| [Timeline.md](Timeline.md) | Timeline runs an encounter script. | 15 | 15 |
| [Cactbot.md](Cactbot.md) | Cactbot reads cactbot's public raid data, bundled with API-Lib. | 8 | 8 |
| [Event.md](Event.md) | Event delivers native events to callbacks. | 4 | 4 |
| [Waymarks.md](Waymarks.md) | Waymarks reads and places the field markers A, B, C, D and 1 to 4 (marker numbers 1 to 8 in that order), alone or all at once as a preset, and reads and places the presets saved in the game's Waymark window. | 7 | 7 |
| [Camera.md](Camera.md) | Camera reads and sets the gameplay camera. | 5 | 5 |
| [Movement.md](Movement.md) | Movement reads and sets how the player moves right now. | 11 | 11 |
| [Navigation.md](Navigation.md) | Navigation plans and walks routes inside the current zone on its navigation mesh, and answers spatial questions (nearest walkable point, reachability, random points). | 50 | 48 |
| [Travel.md](Travel.md) | Travel gets the player between zones. | 53 | 53 |
| [Agent.md](Agent.md) | Agent reads the game's UI agents, which hold a window's data even while it is closed. | 62 | 62 |
| [GameData.md](GameData.md) | GameData reads the game's static sheets from Data.bin (Item, Action, Quest, TerritoryType ...). | 11 | 11 |
| [CosmicExploration.md](CosmicExploration.md) | CosmicExploration reads the current Stellar Mission and Mech Op on the moon, the missions on offer, your class scores and cosmic tool research, a mission's static requirements, and drives the mission windows (list, choose, report, abandon), the planet window and Mech Op sign-up. | 21 | 20 |
| [Crafting.md](Crafting.md) | Crafting covers the crafting log and the synthesis. | 31 | 31 |
| [Cutscene.md](Cutscene.md) | Cutscene tells whether a movie or an event scene plays, whether a duty's cutscene can be skipped, and skips one step at a time (`Cutscene.Skip`. | 3 | 3 |
| [Duty.md](Duty.md) | Duty reads and drives instanced content. Part 1 of 2: 20 recipes, 93 functions shown in recipes. | 127 | 123 |
| [Duty-2.md](Duty-2.md) | Part 2 of 2: 30 functions shown in recipes, 4 functions without an example. |  |  |
| [Fishing.md](Fishing.md) | Fishing covers rod fishing and spearfishing. | 23 | 23 |
| [Gathering.md](Gathering.md) | Gathering covers miner and botanist nodes. | 25 | 25 |
| [Loot.md](Loot.md) | Loot reads the need/greed window's slots (item, quantity, HQ, roll state and result, time left, materia and dyes) and rolls on them. | 6 | 6 |
| [Quest.md](Quest.md) | Quest reads the journal. | 64 | 63 |
| [Glamour.md](Glamour.md) | Glamour is the glamour dresser, the glamour plates and the armoire. | 12 | 7 |
| [Gearsets.md](Gearsets.md) | Gearsets reads the saved gearsets (name, job, item level and the item in each equipment position) and the equipped one, equips a gearset with its glamour plate, and saves the worn gear into one. | 10 | 6 |
| [Items.md](Items.md) | Items answers static questions about an item from the game data. | 14 | 14 |
| [Retainers.md](Retainers.md) | Retainers reads the hired retainers (name, class, level, gil, venture) and what their inventories held when last summoned. | 6 | 6 |
| [Market.md](Market.md) | Market reads and drives the market board (search results, purchases), the retainer market (listings and their prices), the price book every character on this PC shares, Universalis prices and the sale history. | 17 | 17 |
| [Shop.md](Shop.md) | Shop finds where to buy, sell, exchange and repair (vendors, menders, market boards and summoning bells, from static data and the travel graph) and drives the open shop windows. | 38 | 38 |
| [Workshop.md](Workshop.md) | Workshop is Free Company submarines. | 10 | 10 |
| [Alerts.md](Alerts.md) | Alerts shows short messages over the game in the runtime's own alert area (info, success, warning, error), optionally sticky until the player closes them, and plays game UI sounds. | 4 | 4 |
| [Chat.md](Chat.md) | Chat reads the retained chat history (the last 128 lines with channel, sender and text), sends text or slash commands through the chat box, adds local lines only you see, and strips game markup from names (`Chat.GetPlainText`). | 8 | 8 |
| [Hotbars.md](Hotbars.md) | Hotbars reads and changes the hotbar slots of the current job, Macros the character's macros and the shared ones. | 5 | 3 |
| [Macros.md](Macros.md) | The macros of the character and the shared ones, numbered 0 to 99 as in the macro window. | 6 | 2 |
| [Input.md](Input.md) | Input presses game input actions (Input.Id. | 5 | 5 |
| [Core.md](Core.md) | Core describes this launch (addon name, account, region, start reason), the clocks, the interface size and the profile settings other addons read (Lang, Profile). | 26 | 26 |
| [Addon.md](Addon.md) | Addon holds services of the addon's own environment. | 9 | 9 |
| [Globals.md](Globals.md) | Globals are what every addon file sees without a table. | 15 | 15 |
| [LocalDB.md](LocalDB.md) | LocalDB is SQLite storage owned by the addon. | 21 | 21 |
| [GUI.md](GUI.md) | GUI is Dear ImGui 1.91.5 for addon windows. Part 1 of 2: 11 recipes, 20 function examples, 79 functions shown in recipes. | 262 | 262 |
| [GUI-2.md](GUI-2.md) | Part 2 of 2: 163 functions shown in recipes. |  |  |
| [Http.md](Http.md) | Http sends HTTPS requests to Universalis, XIVAPI, Teamcraft and HusbandoMax and nothing else. | 3 | 2 |
| [Modes.md](Modes.md) | Modes are the bot modes MinionCore runs. | 21 | 20 |
| [Modifications.md](Modifications.md) | Modifications change the game on this client. | 15 | 14 |
| [Overlay.md](Overlay.md) | Overlay draws in the 3D world. | 24 | 24 |
| [Plans.md](Plans.md) | Plans are MinionCore's fight plans. | 14 | 14 |
| [QuestModules.md](QuestModules.md) | QuestModules are the quest catalog's module files in four folders. | 11 | 11 |
| [QuestProfiles.md](QuestProfiles.md) | QuestProfiles are MinionCore's quest profiles. | 10 | 10 |
| [Routines.md](Routines.md) | Routines are the combat routines MinionCore runs beside the active mode. | 17 | 17 |
| [SettingRows.md](SettingRows.md) | Settings rows that look like MinionCore's own: a gray bar, the label at the left, the control from one shared column. Draw calls inside a window; no call makes a table. | 8 | 8 |
| [System.md](System.md) | System.Config reads and changes the game's own settings (SystemConfig). | 5 | 5 |
