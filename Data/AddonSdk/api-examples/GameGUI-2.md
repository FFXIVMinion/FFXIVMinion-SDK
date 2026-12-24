# GameGUI (part 2 of 2)

Continues `GameGUI.md`, which has the orientation and recipes.

## Shown in recipes (continued)

- `GameGUI.GetWorkshopQuestion(index)`: Which workshop question the visible SelectYesno asks, by its sheet text: "enterEstate" (Warp 131148), "repair" (Addon 6587) or "buyCredit" (Addon 3473). See recipe "Read the prompts on screen".
- `GameGUI.GetWorkshopMaps(index)`: Reads the submarine map selection (SubmarineExplorationMapSelect). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopPlanner(index)`: Reads the submarine voyage planner (AirShipExploration). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopVoyagePreview(index)`: Reads the voyage preview (AirShipExplorationDetail) before deploying. See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopVoyageResult(index)`: Reads a returned voyage's report (AirShipExplorationResult). See recipe "Send a submarine and collect its report".
- `GameGUI.GetWorkshopParts(index)`: Reads a vessel's parts window (CompanyCraftSupply). See recipe "Repair parts and spend company credits".
- `GameGUI.GetCompanyCreditShop(index)`: Reads the company credit shop (FreeCompanyCreditShop): the credits and its first row. See recipe "Repair parts and spend company credits".
- `GameGUI.SelectWorkshopMap(mapId, index)`: Chooses a map in the submarine map selection; its planner opens. See recipe "Send a submarine and collect its report".
- `GameGUI.SelectWorkshopSectors(rows)`: Selects the planner's sectors in voyage order: the game's click on the last row with the earlier ones selected (an event to the SubmersibleExploration agent). See recipe "Send a submarine and collect its report".
- `GameGUI.PreviewWorkshopVoyage(rows)`: Opens the preview (AirShipExplorationDetail) of the selected sectors. See recipe "Send a submarine and collect its report".
- `GameGUI.DeployWorkshopVoyage(index)`: Deploys the previewed voyage: the vessel leaves and the ceruleum tanks are used. See recipe "Send a submarine and collect its report".
- `GameGUI.FinalizeWorkshopVoyage(index)`: Finalizes a returned voyage's report: the rewards go to the bags. See recipe "Send a submarine and collect its report".
- `GameGUI.RepairWorkshopPart(part)`: Repairs a part of the parts window in repair mode (an event to the SubmersibleParts agent); the game asks to confirm (GameGUI.GetWorkshopQuestion "repair"). See recipe "Repair parts and spend company credits".
- `GameGUI.CloseWorkshopParts(index)`: Closes a vessel's parts window (CompanyCraftSupply). See recipe "Repair parts and spend company credits".
- `GameGUI.BuyCompanyCreditItem(row, quantity)`: Buys items of a company credit shop row (an event to the FreeCompanyCreditShop agent); the game asks to confirm ("buyCredit"). See recipe "Repair parts and spend company credits".
- `GameGUI.CloseCompanyCreditShop(index)`: Closes the company credit shop (FreeCompanyCreditShop). See recipe "Repair parts and spend company credits".
- `GameGUI.CloseQuickSynthesis(index)`: Closes the quick synthesis window (SynthesisSimple, its close callback). See recipe "Close windows by name".
- `GameGUI.GetSupplyMissions(index)`: Reads the Grand Company supply list (GrandCompanySupplyList), which the Personnel Officer's first menu option opens. See recipe "Deliver supplies and exchange seals".
- `GameGUI.SelectSupplyTab(tab, index)`: Shows a tab of the Grand Company supply list. See recipe "Deliver supplies and exchange seals".
- `GameGUI.SelectSupplyMission(row, index)`: Chooses a row of the shown supply tab. See recipe "Deliver supplies and exchange seals".
- `GameGUI.DeliverSupply(index)`: Presses Deliver in the Grand Company reward window (GrandCompanySupplyReward) that the hand-over opens. See recipe "Deliver supplies and exchange seals".
- `GameGUI.CloseSupplyList(index)`: Closes the Grand Company supply list (its close callback). See recipe "Deliver supplies and exchange seals".
- `GameGUI.GetCollectablesShop(index)`: Reads the Collectable Appraiser's turn-in window (CollectablesShop), which opens when an appraiser (Shop.FindShopVendors(3866626)) is spoken to. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.SelectCollectablesTab(tab, index)`: Shows a job tab of the Collectable Appraiser window. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.SelectCollectableItem(itemIndex, index)`: Chooses a collectable of the shown tab; the window then lists its carried pieces. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.TradeCollectable(index)`: Presses Trade: hands in the first carried piece of the chosen collectable. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.CloseCollectablesShop(index)`: Closes the Collectable Appraiser window. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.GetFirmamentSupply(index)`: Reads the Firmament's Collectable Appraiser window (HWDSupply), which opens on the current job's tab after the greeting (Talk) of the appraiser (Shop.FindShopVendors(721545)), once the Firmament's introduction is done. See recipe "Hand in at the Firmament".
- `GameGUI.SelectFirmamentSupplyTab(tab, index)`: Shows a job tab of the Firmament appraiser window. See recipe "Hand in at the Firmament".
- `GameGUI.SelectFirmamentSupplyItem(itemIndex, index)`: Chooses a row's collectable to hand in. See recipe "Hand in at the Firmament".
- `GameGUI.CloseFirmamentSupply(index)`: Closes the Firmament appraiser window. See recipe "Hand in at the Firmament".
- `GameGUI.SelectGathererInspectionTab(tab, index)`: Shows a job tab of the Firmament's gatherer inspection window (HWDGathereInspect), which opens after the inspector's greeting (Shop.FindShopVendors(721556)). See recipe "Hand in at the Firmament".
- `GameGUI.FillGathererInspection(index)`: Fills the empty slots of the gatherer inspection window (five) with carried Diadem materials of the shown tab. See recipe "Hand in at the Firmament".
- `GameGUI.RequestGathererInspection(index)`: Hands in the materials in the gatherer inspection window's slots for approved items, skybuilders' scrips and experience. See recipe "Hand in at the Firmament".
- `GameGUI.CloseGathererInspection(index)`: Closes the gatherer inspection window. See recipe "Hand in at the Firmament".
- `GameGUI.GetCustomDelivery(index)`: Reads the Custom Delivery window (SatisfactionSupply), which a client's delivery option opens. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.SelectCustomDelivery(row, index)`: Chooses a request of the Custom Delivery window. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.CloseCustomDelivery(index)`: Closes the Custom Delivery window. See recipe "Trade collectables and serve custom deliveries".
- `GameGUI.ConfirmPromotion(index)`: Presses Confirm in the Grand Company promotion window (GrandCompanyRankUp). See recipe "Deliver supplies and exchange seals".
- `GameGUI.GetCompanyExchange(index)`: Reads the Grand Company seal exchange (GrandCompanyExchange), which the Quartermaster opens. See recipe "Deliver supplies and exchange seals".
- `GameGUI.SelectExchangeTier(tier, index)`: Shows a rank tier of the seal exchange. See recipe "Deliver supplies and exchange seals".
- `GameGUI.SelectExchangeCategory(category, index)`: Shows an item category of the seal exchange: Api.Shop.GrandCompanyOffer.SubCategory (1 Materiel; the others are not checked live yet). See recipe "Deliver supplies and exchange seals".
- `GameGUI.ExchangeCompanyItem(row, quantity, index)`: Exchanges seals for a row of the shown list. See recipe "Deliver supplies and exchange seals".
- `GameGUI.CloseCompanyExchange(index)`: Closes the Grand Company seal exchange (its close callback). See recipe "Deliver supplies and exchange seals".
- `GameGUI.GetMiniCactpot(index)`: Reads the Mini Cactpot ticket (LotteryDaily) the Mini Cactpot broker sells. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.RevealMiniCactpotSpot(spot, index)`: Uncovers a spot of the Mini Cactpot ticket. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.ChooseMiniCactpotLine(line, index)`: Chooses the Mini Cactpot line to add up; the game credits its payout at once. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.CloseMiniCactpot(index)`: Closes the Mini Cactpot ticket. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.BuyJumboCactpotTicket(number, index)`: Enters a Jumbo Cactpot ticket number in LotteryWeeklyInput, which the Jumbo Cactpot broker's Purchase opens. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.CloseJumboCactpotResults(index)`: Closes the Jumbo Cactpot ticket list with its prizes (LotteryWeeklyRewardList), which the broker's View the payout and the Cactpot cashier show. See recipe "Play the Mini and Jumbo Cactpot".
- `GameGUI.GetShownLeve(index)`: The leve a levemete's list (GuildLeve) shows in its detail pane. See recipe "Read the prompts on screen".
- `GameGUI.ShowGuildLeve(leveId, index)`: Shows a leve in the levemete list's detail pane (the menu's Battlecraft, Fieldcraft or Tradecraft Leves opens the list). See recipe "Take a leve from a levemete".
- `GameGUI.SelectGuildLeveCategory(category, index)`: Chooses one of the levemete list's (GuildLeve) three category buttons. See recipe "Take a leve from a levemete".
- `GameGUI.SelectGuildLeveClass(tab, index)`: Shows one class tab of the levemete's list (GuildLeve). See recipe "Take a leve from a levemete".
- `GameGUI.AcceptLeve(leveId, index)`: Accepts the leve the levemete's list shows (JournalDetail's Accept); the game takes its leve allowances. See recipe "Take a leve from a levemete".
- `GameGUI.CloseGuildLeve(index)`: Closes the levemete's list of leves, back to the levemete's menu. See recipe "Take a leve from a levemete".
- `GameGUI.SelectJournalLeve(leveId, index)`: Selects an accepted leve in the open journal (Agent.QuestJournal.Show opens it). See recipe "Take a leve from a levemete".
- `GameGUI.CloseJournalDetail(index)`: Closes the JournalDetail window. See recipe "Close windows by name".
- `GameGUI.CloseHowTo(index)`: Closes the HowTo tutorial pages (a first leve opens them). See recipe "Close windows by name".
- `GameGUI.SelectMenuOption(position, index)`: Chooses a SelectString option by its position. See recipe "Answer menus, talk and prompts".
- `GameGUI.SelectIconMenuOption(position, index)`: Chooses a SelectIconString option (menus with icons, such as ferries and lifts) by its position. See recipe "Answer menus, talk and prompts".
- `GameGUI.SelectCutsceneOption(position, index)`: Chooses a response in a cutscene's CutSceneSelectString menu ("How will you respond?") by its position. See recipe "Answer menus, talk and prompts".
- `GameGUI.AdvanceTalk(index)`: Advances the visible Talk window to its next line through its callback, as the game's own click does. See recipe "Answer menus, talk and prompts".
- `GameGUI.GetPointCount(index)`: The number of points the visible PointMenu window offers: spots of a quest event's scene the player is asked to look at, such as "View the stone pillars." API-Lib helper. See recipe "Answer menus, talk and prompts".
- `GameGUI.ChoosePoint(point, index)`: Looks at a point of the PointMenu window, as the game's own click does; the event then talks about it and shows the menu again until every point was seen. See recipe "Answer menus, talk and prompts".

## No example yet

- `GameGUI.CloseOceanFishingResult(index)`: Closes the result window of an ocean fishing voyage (IKDResult). (Needs API-Lib)
- `GameGUI.AcceptCustomDeliveryRank(index)`: Presses Accept in the reward window of a Custom Delivery client's new rank (SatisfactionSupplyResult), which follows the client's scene after the delivery that filled the satisfaction. (Needs API-Lib)
