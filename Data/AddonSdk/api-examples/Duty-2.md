# Duty (part 2 of 2)

Continues `Duty.md`, which has the orientation and recipes.

## Shown in recipes (continued)

- `Api.Duty.IslandSanctuary.CloseBuilding(index)`: Closes the construction window without building. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.GetBuildingOffer(index)`: What the construction window shows for the selected facility or landmark. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.SelectExportTab(tab, index)`: Selects a tab of the export window (MJIDisposeShop). See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.SelectExportItem(position, index)`: Opens the export quantity (MJIDisposeShopShipping) of a row of the shown tab. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.ConfirmExport(quantity, index)`: Exports that many of the chosen item for cowries. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.SelectBulkExport(keep, index)`: Opens the bulk export of the shown tab (MJIDisposeShopShippingBulk): everything above `keep` of each item. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.CloseSchedule(index)`: Closes the workshops' agenda window. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.CloseExport(index)`: Closes the export window. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.ConfirmBulkExport(index)`: Exports what the bulk export window lists for cowries. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.CancelExport(index)`: Closes the export quantity without exporting. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.CancelBulkExport(index)`: Closes the bulk export without exporting. See recipe "Build on the island and export materials".
- `Api.Duty.IslandSanctuary.GetExportItems(index)`: The rows of the export window's shown tab. See recipe "Build on the island and export materials".
- `Duty.GetDutyAvailability(contentFinderConditionId, classJobId)`: Whether the character meets a duty's requirements with a job: the expansion, the unlock, the job category, the level and the average item level. See recipe "Check whether a duty can be entered".
- `Duty.RegisterDutySupport(contentFinderConditionId)`: Registers for a duty with Duty Support the way the player does: opens the Duty Support window, chooses the duty's expansion and the duty, and presses Register, which takes the party the window shows. See recipe "Queue for a duty and answer the ready check".
- `Duty.EnterDeepDungeon(index)`: Presses Enter in a deep dungeon's menu (DeepDungeonMenu); its save slots open next. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseDeepDungeonMenu(index)`: Closes a deep dungeon's menu (DeepDungeonMenu) and ends the NPC's event. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseDeepDungeonSaves(index)`: Closes a deep dungeon's save slots (DeepDungeonSaveData) without choosing one; its menu shows again. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.ExitDeepDungeonResult(index)`: Presses Exit in a deep dungeon's results, shown when a run ended; the game also leaves by itself when their timer runs out. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.AppraiseHoard(index)`: Picks the first sack in a bishop's Lockbox list (ItemInspectionList). See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseHoardList(index)`: Closes a bishop's Lockbox list. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.NextHoardResult(index)`: Presses Next in an appraisal's result (ItemInspectionResult). See recipe "Enter a deep dungeon and use pomanders".
- `Duty.CloseHoardResult(index)`: Presses Close in an appraisal's result. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.SelectDeepDungeonSave(slot)`: Chooses a deep dungeon save slot like the player. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.GetDeepDungeonSaves()`: The save slots of the open deep dungeon save window. See recipe "Enter a deep dungeon and use pomanders".
- `Duty.GetPomanderSlot(deepDungeonItemId)`: Pomander slot (0-15) holding a DeepDungeonItem in the current deep dungeon, for Duty.DeepDungeon:UsePomander. See recipe "Read a deep dungeon floor".
- `Duty.GetDeepDungeonStoneRow(slot)`: Static row of a stone slot: DeepDungeonMagicStone for type 1, DeepDungeonDemiclone for type 2. See recipe "Read a deep dungeon floor".
- `Duty.GetDeepDungeonFloorMessages()`: LogMessage text of the current floor's status, ban and danger effects. See recipe "Read a deep dungeon floor".
- `Duty.FindDynamicEvent(dynamicEventId)`: Critical-engagement slot (1-16) listing a DynamicEvent, or nil. See recipe "List critical engagements and support jobs".
- `Duty.IterateDynamicEvents()`: Iterate listed critical engagements, skipping empty slots. See recipe "List critical engagements and support jobs".
- `Duty.GetDynamicEventEnemyTypeName(dynamicEventId)`: Enemy type name of a DynamicEvent (joins DynamicEventEnemyType). See recipe "List critical engagements and support jobs".

## No example yet

- `Duty.ClearLogosMnemes()`: Takes every mneme out of the Logos Manipulator again. (Needs API-Lib)
- `Duty.ReplaceLogosActions(slot)`: Chooses the held logos actions the mixed ones replace, after Duty.StoreLogosActions without a free slot. (Needs API-Lib)
- `Duty.DiscardLogosResult()`: Throws the mixed logos actions away. (Needs API-Lib)
- `Duty.CloseLogosManipulator()`: Closes the Logos Manipulator. (Needs API-Lib)
