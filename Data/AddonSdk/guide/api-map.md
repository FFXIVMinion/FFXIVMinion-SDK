# API map

Purpose: which declared SDK group to use for a job, its main functions, and the example to copy.

Declarations: [FFXIVMinion.d.lua](../FFXIVMinion.d.lua) (game and runtime) and [FFXIVMinion.GUI.d.lua](../FFXIVMinion.GUI.d.lua) (windows). Recipes and each function's example, one file per API table: read the short index [api-examples/README.md](../api-examples/README.md), then open only the table file you need (such as `api-examples/Navigation.md`), never the whole folder. Whole addons: [examples/](../examples/). The names below are a map, not the contract: read the declaration before you call anything.

## Where the worked examples are

| Need | Copy from |
| --- | --- |
| Addon skeleton, lifecycle, timers | `examples/MinimalAddon`; SDK section "Writing an addon: worked examples" |
| Saved settings | SDK worked example "SETTINGS THAT SURVIVE RELOADS" (`LocalDB.Open`) |
| Events | SDK worked example "EVENTS" (`Event.On`, `Event.Once`, `Event.Off`) |
| Walk in a zone, travel to another zone | SDK worked example "MOVING: A POINT IN THIS ZONE, OR ANOTHER ZONE" |
| Sidebar window | `examples/SidePanelExample`; GUI file "A SIDEBAR PANEL" |
| Bot mode with choices and settings rows | `examples/BotModeExample`; SDK "A MODE ADDON"; `MinionCore.md` |
| Combat routine (Lua or data) | SDK "A COMBAT ROUTINE ADDON"; `MinionCore.md` "Combat routines" |
| Fight plan, plan, task | `MinionCore.md` "Fight plans", "Plans and tasks" |

## Groups by job

| Job | Groups | Main functions |
| --- | --- | --- |
| Lifecycle, timing, reporting | globals, `Core`, `Addon`, `Alerts` | `OnLoad`/`OnUpdate`/`OnRender`/`OnUnload`, `MonotonicNow`, `Core.GetStartReason`, `Addon.SetState`, `Addon.Report`, `Addon.Log`, `Alerts.Show` |
| Settings storage | `LocalDB` | `LocalDB.Open` |
| Game events | `Event` | `Event.On`, `Event.Once`, `Event.Off`; selectors under `Event.World`, `Event.Entities`, `Event.SpellGeometry`, `Event.Combat`, `Event.Duty`, `Event.Quest`, `Event.Navigation`, `Event.Chat` |
| Static game data | `GameData`, `Items`, `Lang` | `GameData.GetCachedRow`, `GameData.FindRows`, `GameData.SearchText`, `GameData.GetBatch`, `GameData.Describe`; `Items.GetItemName` |
| Player and objects | `Player`, `Entities`, `Target` | `Entities.GetPlayer`, `Entities.CreateQuery` + `Entities.Iterate`, `Entities.Get`, `Player.HasCondition`, `Player.GetBusyReason`, `Target.Get`, `Target.Set`, `Target.SetFocus`, `Target.Interact` |
| Walking in a zone | `Navigation` | `Navigation.CreateController` (retries, recovery), `Navigation.NavigateTo` (one-off), `Navigation.CreateQuery` (paths, distances, `SamplePosition`), `Navigation.GetState`, `Navigation.SetAvoidedAreas` |
| Straight steering, mount, flight | `Movement`, `Camera`, `Input` | `Movement.MoveTo`, `Movement.Stop`, `Movement.Mount`, `Movement.Land`, `Movement.GetFlightPermission`, `Input.Press` |
| Travel between zones | `Travel`, `World` | `Travel.CreateJourney`, `Travel.PrepareRoutes`, `Travel.FindRoute`, `Travel.Teleport`, `Travel.FindDestination`, `Travel.CanAttuneAetheryte`, `World.GetContext` |
| Map window and flag | `Agent.Map` | `Agent.Map.GetFlag`, `Agent.Map.SetFlag`, `Agent.Map.ShowFlag` (opens the map on it), `Agent.Map.ClearFlag`, `Agent.Map.Open`, `Agent.Map.GetWorldAt` |
| Zone facts | `World` | `World.GetEventRanges`, `World.FindEventRangeWalkPoint`, `World.GetNpcPlacements`, `World.FindEnemySpawns`, `World.IterateFates`, `World.SetFateLevelSync`, `World.GetSharedFates`, `World.Raycast`, `World.GetWeatherForecast` |
| Actions and combat | `Actions`, `Combat`, `ActionEffects` | `Actions.GetAction` (`:GetUseStatus`, `:GetInRangeOrLoS`, `:CanUseOnTarget`), `Actions.Use`, `Actions.UseOnGround`, `Actions.GetGauge`, `Actions.GetLimitBreak`, `Combat.GetHitboxDistance`, `Combat.GetLowestHpMember`, `Combat.FindReachableSafePosition` |
| Danger areas, casts, tethers | `SpellGeometry`, `Overlay` | `SpellGeometry.IterateCasts`, `SpellGeometry.IterateDangerAreas`, `SpellGeometry.IterateTethers`, `SpellGeometry.SetScriptedArea`, `Combat.GetDangerAt`; `Overlay.Circle`, `Overlay.Label` |
| Bot modes, routines, fight plans | `Modes`, `Routines`, `Plans`, `SettingRows` | `Modes.Register`, `Modes.SetChoices`, `Modes.HoldCombat`, `Modes.SetTargetHint`, `Routines.Register`, `Routines.SetAvoidance`, `Routines.CallEngine`, `Plans.Register`, `SettingRows.Switch`, `SettingRows.IconButton` |
| MinionCore plans and tasks | `QuestProfiles`, `QuestModules`, `Routines.CallEngine` | `QuestProfiles.Register`, `QuestModules.Read`, `QuestModules.Write` (`"mine"` only), surfaces `plans`, `taskCatalog` |
| Inventory | `Inventory`, `Items` | `Inventory.Iterate`, `Inventory.GetItemCount`, `Inventory.GetEquippedItemCount`, `Inventory.GetFreeSlots`, `Inventory.MoveItem`, `Inventory.OpenSaddlebags`, `Inventory.SplitItem`, `Inventory.DiscardItem`, `Inventory.FindRemembered` (saddlebags, dresser and retainers), `Items.GetUseStatus`, `Items.GetItemSources` |
| Gear | `Gearsets`, `Player` | `Gearsets.Equip`, `Gearsets.Update`, `Gearsets.Create`, `Gearsets.SetGlamourPlate`, `Player.EquipRecommendedGear`, `Player.GetItemLevel`, `Shop.GetGearScore` |
| Gil shops, exchanges, repairs | `Shop` | `Shop.GetGilShop`, `Shop.Buy`, `Shop.SellItem`, `Shop.Exchange`, `Shop.ConfirmPurchase`, `Shop.FindNearestVendor`, `Shop.FindNearestMender`, `Shop.RepairAll` |
| Market board | `Market`, `Shop` | `Market.Search`, `Market.Purchase`, `Market.ListItem`, `Market.WithdrawListing`, `Market.RequestPrices`, `Shop.FindNearestMarketBoard` |
| Retainers | `Retainers`, `GameGUI` | `Retainers.Iterate`, `Retainers.GetInventories`, `Shop.FindNearestSummoningBell`, `GameGUI.SelectRetainer`, `GameGUI.AssignVenture`, `GameGUI.SetRetainerSellPrice`, `GameGUI.OpenEntrustDuplicates` |
| Loot | `Loot` | `Loot.GetItem`, `Loot.CanRoll`, `Loot.Roll` |
| Quests, leves, dailies | `Quest`, `GameGUI` | `Quest.IsAccepted`, `Quest.GetSequence`, `Quest.GetSteps`, `Quest.IterateTrackedQuests`, `Quest.GetTrackedQuestLevel`, `Quest.InitiateLeve`, `Quest.Abandon`, `Quest.AbandonLeve`, `GameGUI.AcceptQuest`, `GameGUI.CompleteQuest`, `GameGUI.HandOverRequest` |
| Duties | `Duty`, `Cutscene` | `Duty.GetCurrentContentFinderConditionId`, `Duty.GetContentDirector`, `Duty.HasDataBit`, `Duty.ConfirmCommence`, `Duty.LeaveCurrentContent`, `Duty.ProceedQuestBattle`, `Cutscene.Skip` |
| Field operations | `Duty` | `Duty.IterateDynamicEvents`, `Duty.OccultCrescent`, `Duty.Eureka` (progress, mnemes and logos actions), `Duty.Bozja`; the Logos Manipulator: `Duty.AddLogosMneme`, `Duty.MixLogosMnemes`, `Duty.StoreLogosActions` |
| Island Sanctuary | `Duty` | `Duty.IslandSanctuary` (state, mode, plots, animals, expeditions, workshop schedule, recipes and crafting, and the buttons) |
| Cosmic Exploration | `CosmicExploration`, `GameGUI` | `CosmicExploration.GetMission`, `CosmicExploration.GetMissions` (what a class is offered), `CosmicExploration.IsMissionCompleted`, `CosmicExploration.GetProgress`, `CosmicExploration.GetResearch`, `CosmicExploration.GetMissionRequirements`, `CosmicExploration.GetMechaEvent` |
| Blue Mage spells | `Actions` | `Actions.BlueMage.GetSlot`, `Actions.BlueMage.SetSpells` |
| PvP | `Duty`, `Player` | `Duty.PvP:GetMatch` (state, score and objectives of the match), `Player.GetPvPProfile` |
| Free Company | `Player`, `World` | `Player.GetFreeCompany` (with its `Estate`), `Player.RequestFreeCompany`, `Player.HasFreeCompanyPermission`, `Player.GetFreeCompanyActions`, `Player.RequestFreeCompanyActions`, `World.GetHousing` |
| Company chest | `Inventory`, `GameGUI` | `Inventory.GetFreeCompanyChest`, `GameGUI.SelectFreeCompanyChestCompartment`, `GameGUI.SelectFreeCompanyChestCrystals`, `Inventory.GetFreeCompanyChestHistory`, `Inventory.MoveItem`, `Inventory.DepositFreeCompanyChestGil`, `Inventory.WithdrawFreeCompanyChestGil` |
| Glamour dresser, plates, armoire | `Glamour`, `GameGUI` | `Glamour.GetDresser`, `Glamour.StoreItem`, `Glamour.StoreOutfit`, `Glamour.SavePlate`, `Glamour.ApplyPlate`, `Glamour.GetArmoire`, `Glamour.StoreInArmoire`, `GameGUI.CloseGlamourDresser`, `GameGUI.CloseArmoire` |
| Squadron, Doman Enclave, weekly tomestones | `Player`, `Inventory` | `Player.GetSquadron`, `Player.GetDomanEnclave`, `Inventory.GetWeeklyTomestones` |
| Chocobo companion | `Player` | `Player.GetCompanion` (summoned), `Player.GetCompanionDetails`, `Player.LearnCompanionSkill`, `Player.SetCompanionBarding` |
| Residential wards | `World`, `GameGUI` | `GameGUI.SelectWard`, `World.GetSelectedWard`, `GameGUI.TravelToWard`, `GameGUI.CloseWardList`, `World.GetPlacard`, `GameGUI.ClosePlacard`, `World.GetHousing` |
| Placed furniture | `World` | `World.GetFurniture`, `World.GetHousing` |
| Estate garden and wheels | `World`, `GameGUI` | `World.GetGardenBeds`, `GameGUI.GetGardenBedMenu`, `World.GetPlanting`, `GameGUI.OpenPlantingItems`, `GameGUI.GetAetherialWheels` |
| Company workshop | `Workshop`, `GameGUI` | `Workshop.GetSubmarines`, `Workshop.GetSectorProgress`, `Workshop.ChooseRoute`, `GameGUI.GetWorkshopMenu`, `GameGUI.GetWorkshopPlanner`, `GameGUI.GetCompanyProject` |
| Crafting | `Crafting` | `Crafting.FindRecipes`, `Crafting.CheckRecipe`, `Crafting.OpenRecipe`, `Crafting.Start`, `Crafting.StartQuickSynthesis`, `Crafting.GetSynthesis`, `Crafting.StartCraftSolve` |
| Gathering, fishing | `Gathering`, `Fishing` | `Gathering.GetNode`, `Gathering.GatherItem`, `Gathering.FindPointsByBase`, `Gathering.PlanGathering`, `Fishing.FindSpotsByFish`, `Fishing.SetBait` |
| Unlocks | `Unlock` | `Unlock.IsLinkOrQuestComplete`, `Unlock.IsAetherCurrentUnlocked`, `Unlock.CheckCondition`, `Unlock.RequestAchievements`, `Unlock.IsAchievementComplete`, `Unlock.GetAchievementProgress` |
| Fashion Report | `GameGUI`, `Quest` | `GameGUI.OpenFashionReport`, `Quest.GetFashionReport` |
| Hunt bills, Wondrous Tails, relic book, treasure map | `Quest` | `Quest.GetTreasureMap`, `Quest.DecipherTreasureMap`, `Quest.GetHuntBills`, `Quest.GetHuntOrder`, `Quest.AcceptHuntBill`, `Quest.GetWondrousTails`, `Quest.GetRelicBook` |
| Hotbars and macros | `Hotbars`, `Macros` | `Hotbars.Get`, `Hotbars.Set`, `Hotbars.Clear`, `Macros.Get`, `Macros.Set`, `Macros.Run` |
| Friends, company members, linkshells, examining players | `Social` | `Social.GetFriends`, `Social.RequestFriends`, `Social.GetCompanyMembers`, `Social.RequestCompanyMembers`, `Social.GetLinkshells`, `Social.RequestExamine`, `Social.GetExamined` |
| Mail | `Mail`, `GameGUI` | `Mail.GetUnreadCount`, `Mail.GetLetters`, `Mail.TakeAttachments`, `Mail.Delete`, `GameGUI.CloseMail` |
| Party Finder | `PartyFinder`, `GameGUI` | `PartyFinder.GetListings`, `PartyFinder.RequestListings`, `PartyFinder.OpenListing`, `GameGUI.ClosePartyFinder`, `GameGUI.ClosePartyFinderListing` |
| Map allowance, challenge log reset | `Player` | `Player.RequestResetTimes`, `Player.GetResetTimes` |
| Signs and waymarks | `Markers`, `Waymarks` | `Markers.Get`, `Markers.Set`, `Markers.Clear`, `Waymarks.Get`, `Waymarks.Place`, `Waymarks.PlacePreset` |
| Party | `Party` | `Party.IterateMembers`, `Party.GetMember`, `Party.RespondToInvitation`, `Party.GetReadyCheck` |
| Game windows (any) | `GameGUI`, `Agent` | `GameGUI.GetWindow`, `GameGUI.GetWindows`, `window:FireCallback`, `GameGUI.GetMenuOptions`, `GameGUI.ChooseMenuOption`, `GameGUI.OpenItemMenu`, `GameGUI.GetItemMenu`, `GameGUI.AnswerYesNo`, `GameGUI.RunMainCommand`, `GameGUI.GetErrorText`, `GameGUI.GetActions`, `GameGUI.Monitor.SetCallbacks` |
| Chat | `Chat` | `Chat.Send`, `Chat.AppendLocalMessage`; `Event.Chat.NewMessage` |
| Your own windows | `GUI`, sidebar functions | `RegisterSidebarPanel`, `IsSidebarPanelVisible`, `GUI.Begin`/`GUI.End` in `OnRender` |
| Timelines and triggers | `Timeline`, `Reactions`, `Cactbot` | `Timeline.Create`, `Reactions.Create`, `Cactbot.RequestTimeline` |
| Account features | `Addon` | `Addon.FeatureState`, `Addon.HasFeature`, `Addon.TrialEndsIn` |
| Web services (Premium) | `Http` | `Http.Get`, `Http.Post`, `Http.Poll` (Universalis, XIVAPI, Teamcraft, HusbandoMax) |

## Rules that hold across groups

- `Entities.Iterate(query)` and the other `Iterate` functions return iterator
  state. Use them directly in a `for` loop. Do not pass the call as a
  non-last argument of another call: Lua keeps only its first value, and the
  native iterator then fails.
- `GameData.GetCachedRow` returns a read-only userdata view, not a table:
  `type(row) == "table"` is false. Read fields directly; copy before editing.
  Name the fields you need in `GetBatch`/`GetPage` on wide sheets (Quest has
  over 1600 fields).
- Handles go stale. Keep the `ObjectId`, call `Entities.Get` again, check
  `IsValid` on a kept entity.
- Fields are PascalCase (`entity.Hp`, `action.AdjustedId`); a lowercase read
  returns nil silently.
- `Distance3D` exists only as an `EntityValue` query filter, not as an entity
  field. Use `Combat.GetHitboxDistance` or positions.
- Window button values (callbacks) change with game patches and differ per
  region. Prefer the named `GameGUI` actions (`GameGUI.GetActions` lists
  them); record new ones with `GameGUI.Monitor.SetCallbacks` and keep them in
  one table in your addon.
- An `Event.On` subscription ends when its callback raises an error. Read the
  diagnostics, fix, reload; it does not come back by itself.
