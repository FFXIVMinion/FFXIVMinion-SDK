# Game facts: items, inventory, shops, market, retainers, crafting

Purpose: live behaviour of inventory, item use, shops, the market board, retainers and crafting, with the safe way to handle each through the public API.

Observed: 2026-10-21 to 2026-12-17, game 7.57 to 7.58 (Global). Facts may change with game patches. Some mistakes here disconnect the game: read [pitfalls.md](pitfalls.md) too.

## Item use

- `Actions.Use(ActionType.Item, id)` returned `false, "Rejected"` for a gear
  set and a coffer while the game used the item ("You use ..." in chat, item
  gone). Judge item use by the bag count in a later update, never by the
  return value.
- A use sent right after another item use can be dropped. Re-read the count
  and try again, at most about 3 times.
- Use status 579 ("Cannot execute at this time") also shows while mounted;
  582 is "Not yet ready". Do not read either as a fact about the item.
- Gear sets and level-N weapon coffers put their pieces into the Armoury
  Chest, not the bags. Weapon coffers open without a question after a 2 s
  cast.
- A job gear-set coffer stays closed while a unique piece of it is carried
  ("You cannot carry more than one ..."). Stop after a few tries.
- `Inventory.IsItemObtained(itemId)` tells whether an unlock item (minion,
  orchestrion roll, card, facewear and similar) was already used.

## Counting and finding items

- Key items have IDs from 2000000 and live in the `EventItem` sheet:
  `GameData.GetCachedRow("Item", id)` is nil for them. `Items.GetItemName`
  and `Items.GetItemIconId` read them. Count them with
  `Inventory.GetEquippedItemCount`; a bag count reads 0.
- `Inventory.GetItemCount(id, InventoryType.Currency)` is the game's general
  count of the item, bags included, not the currency tab alone. Do not add it
  to a bag count; use it only for items with no bag slot (currencies,
  Ventures).
- `Inventory.GetSortedSlot(InventoryType.InventoryN, position)` is page N of
  the game's mixed bag view (positions 1 to 35) and returns a slot of any of
  the four bags.
- For 0.1 to 0.3 s shortly after a zone change the game's own market test
  answers "not marketable" for every stack, then for fewer and fewer: it needs
  each item's data row, which the game loads again after the change. A slot's
  `IsMarketable` is wrong in that window; `Inventory.GetDisposals` returns nil
  then. Do not decide vendor or market on a slot's flag right after arriving.

- `Inventory.FindRemembered(itemId)` tells which saddlebag, dresser or retainer
  holds an item, from anywhere, as the game's own item search does. The game
  keeps the list in a file on the computer: `IsCurrent` false means it was not
  read in this session, so a move made on another computer is missing.

## Moving items

- Saddlebags: open them first with `Inventory.OpenSaddlebags()`, wait until
  `GameGUI.IsWindowVisible("InventoryBuddy")` and a moment more, read the
  contents, then move. A move with the window closed made the server drop the
  connection; the API now refuses it as `Unavailable`. The game refuses to
  open the saddlebags in flight.
- Retainer pages likewise need the retainer's inventory window open.
- Free Company chest pages (`InventoryType.FreeCompanyPage1` to `5`, crystals)
  have slots but read as empty until the player selects that compartment in
  the `FreeCompanyChest` window. Each page loads when its compartment is
  selected and stays readable while the window is open; an unselected page is
  not an empty one. `Inventory.GetFreeCompanyChest` tells what is loaded and
  your access to each part; select with
  `GameGUI.SelectFreeCompanyChestCompartment`. Loading takes 3 seconds, one
  part at a time; wait for `IsLoaded` before you select the next.
- Access is per part and often one-way: `Deposit` lets you put in but not take
  out again. Items and gil in the chest belong to the company's members.
- The chest's history holds the last 100 moves with member, item, amount and
  date. The window must be open (`GameGUI.OpenFreeCompanyChestHistory`), and
  the date is only text in the client's format.
- A chest move is carried out only when the server answered. Until then
  `IsBusy` is true and the next move is refused with result 6.
- A move right after another one is `Rejected` with result 6: wait a moment.

## Glamour dresser and armoire

- Both stand in every inn room. The glamour dresser needs the quests "If I Had
  a Glamour" (68553) and "Absolutely Glamourous" (68554, taken as a crafter of
  level 15); without them it only shows a message.
- `Glamour.RequestArmoire` loads the armoire's list from anywhere and it stays
  loaded. Storing and taking out need one of the armoire's windows open; which
  of the two does not matter.
- The armoire takes the item from the bags or the armoury chest and gives it
  back to the armoury chest. It refuses worn condition (`damaged`): repair
  first.
- The dresser loads when its window opens, the plates also after
  `Glamour.RequestPlates` from anywhere. Both are gone after a zone change;
  `Glamour.GetDresser` and `Glamour.GetPlates` are nil until then.
- `Glamour.SavePlate` needs the dresser's window open. An item taken out of the
  dresser goes to the armoury chest.
- The dresser costs one Glamour Prism (item 21800) per item. The item loses its
  spiritbond and signature, and the API refuses one with materia, because the
  materia would be lost.

## Mail

- Mailboxes stand in housing areas, delivery moogles in the main cities (Ul'dah
  - Steps of Nald, NPC 1005989). A moogle says a few lines first:
  `GameGUI.AdvanceTalk` until `LetterList` opens.
- `Mail.GetUnreadCount` works everywhere; the letters only while the list is
  open.
- The server hands out a letter's attachments only all at once. Leave a bag slot
  free for each, and wait until `Attachments` is empty before the next letter.
- Letters move up when one is deleted. Read the list again after `Mail.Delete`;
  an old letter table answers `Stale`.

## Gil shops and exchanges

- Some sales (unique or untradable items) ask to confirm in a `SelectYesno`.
  Answer it, or the shop stays busy.
- `Shop.Exchange` returns `Submitted` even when the game refuses the exchange
  (for example "Insufficient Allagan tomestones of poetics"). The refusal
  shows only in `GameGUI.GetErrorText()`. Check the owned count after each
  exchange and stop after a couple of tries that bring nothing; repeating a
  refused purchase every second also loads the server.
- An exchange offer's `Index` counts the selected tab only; `ShopRow` counts the
  whole shop, every tab. `Shop.Exchange` takes the item ID and finds the offer
  itself. If you drive the window by callback instead, its row is the whole-shop
  position: a tab position asks for a different item.
- Repair NPCs: `Shop.FindMenders` / `Shop.FindNearestMender`.
- Grand Company supply list: after a delivery the window still shows the
  delivered row, while `GameGUI.SelectSupplyMission` counts the rows without
  it. The next row sent from that list is another mission (with three rows
  shown, row 2 after delivering row 1 handed in the third). Call
  `GameGUI.SelectSupplyTab` with the shown tab and wait until
  `GameGUI.GetSupplyMissions` has one row fewer.

## Market board

- Interact with a board with `Target.Interact(board, false)`; with the view
  check the game refused even while facing it. `Shop.FindNearestMarketBoard`
  finds one.
- `Market.Search` needs no board: away from one it sends the game's search
  request directly, and the server answered it in a field zone without a
  board or bell. The listings show in `Market.GetItemSearch` within about
  5 seconds. Right after a search the last item's listings can still show
  (with the new `ItemId`): read after about 1.5 seconds and check each
  listing's `ItemId`. Searches sent back to back can be rejected; keep 2
  seconds between them.
- `Market.ListItem` takes at most 99 units per listing, 9999 from a crystal
  container. A larger listing made the server drop the connection; the API
  refuses it as `Rejected`. A quantity below the stack splits the stack:
  confirm the listing by the market slot filling, not by the stack vanishing.
- Free trial accounts have no market board.

## Retainers

- `Retainers.Iterate()` is empty until the player used a summoning bell this
  session; the server sends the roster only there. An empty roster never
  means "no retainers". `Retainers.GetInventories()` records persist across
  sessions once read at a bell.
- MinionCore's plans visit the retainers by themselves (gil, listings,
  prices, ventures). A plan whose addon does that itself turns it off with
  `"globalOverwatchOff": ["retainers"]` ([MinionCore.md](../MinionCore.md#turning-global-overwatch-off)).
- Stopping a workflow at the bell can leave `RetainerSellList` and
  `RetainerSell` open; close them (`GameGUI.CloseRetainerSellList`,
  `GameGUI.CloseRetainerList`) before moving on.
- The retainer's inventory window has two names, by the character's Retainer
  Inventory Interface setting: `InventoryRetainer` (Normal) or
  `InventoryRetainerLarge` (Expanded). Check it with
  `GameGUI.IsRetainerInventoryOpen()`, not by one window name;
  `GameGUI.CloseRetainerInventory()` closes either.
- Entrust Duplicates moves every stackable the retainer already holds:
  `GameGUI.OpenEntrustDuplicates()`, untick what stays with
  `GameGUI.ToggleEntrustItem(row)`, `GameGUI.ConfirmEntrustDuplicates()`. The
  items move one after the other, about three a second; at
  `GameGUI.GetEntrustProgress() == 1` close the window with
  `GameGUI.CloseEntrustProgress()`.
- The retainer greets in a Talk window before its menu shows; advance it with
  `GameGUI.AdvanceTalk()`.
- A retainer with `IsAvailable == false` cannot be summoned (for example one
  beyond a lapsed extra-retainer subscription). Skip it, but keep counting it:
  the `Retainers.Iterate()` index is the bell list's row.

## Gear

- `Player.EquipRecommendedGear` compares stats only among worn pieces and the
  Armoury Chest. It never looks at the bags and ignores item condition. Move
  bag gear to the Armoury Chest first if it should count.
- A combat job's piece must carry the job's main attribute (or none) and no
  crafting or gathering stats. Item level alone picked "All Classes" crafting
  gloves for a caster.
- Item-level gates count the item level of worn gear only; wear owned pieces
  before buying.
- The soul crystal decides the job inside a class; a class weapon never changes
  it. Moving a sibling job's crystal from `InventoryType.ArmorySoulCrystal` to
  slot 13 of `InventoryType.EquippedItems` swaps the job directly (Scholar to
  Summoner); taking the crystal off leaves the class.

## Treasure maps

- Decipher is general action 19 (`Actions.Use(ActionType.GeneralAction, 19)`).
  Only one deciphered map can be held: while one is, the action just opens that
  map, and a second use with its windows open is `Rejected`.
- A timeworn map can be sold on the market board; deciphering turns it into an
  untradable key item. Decipher only when the player asked for it.
- Reading the spot and digging: [quest facts](game-facts-quests.md#treasure-maps).

## Fishing

- `FishingRod.BiteStrength` is the bite's exclamation marks. Under Patience a
  weak bite takes Precision Hookset and a strong one Powerful Hookset. A
  ferocious one mostly takes Powerful, but about one fish in five needs
  Precision: use the fish's `Hookset` from `Fishing.GetSpotFishSources`.
- Ocean fishing boats leave every two hours, at even hours UTC; boarding is
  open for 15 minutes. `IKDRouteTable` row `floor((time - 57600) / 7200) %
  144` names the Indigo and Ruby route (`IKDRoute`) of that boat.
- `Fishing.GetVoyage()` describes the voyage aboard. The game refuses casts
  unless `Status` is `Fishing.VoyageStatus.Fishing`, and in the last 30
  seconds of a stop. You keep your place at the railing across all three
  stops.
- With no free bag slot the game refuses every cast. A voyage brings about 20
  to 35 kinds of fish, one slot each.
- The ninth fish of a stop's normal `FishingSpot` brings the spectral current.
- A large ocean fish pays twice the points of a normal-sized one.
- Casting from a script does not count as player input: the game expels an
  idle player from a duty after a while. MinionCore prevents that only while
  one of its modes runs.

## Crafting

- Bought or crafted gear lands in the Armoury Chest. The crafting log counts
  it, but the synthesis refuses it ("You do not have the required
  materials"): move it to a bag slot first, with the log closed. An NPC
  `Request` window takes it from the Armoury Chest.
- After a quick synthesis the `SynthesisSimple` window stays open and the
  game reopens the crafting log. While either is open the character keeps the
  `Crafting` condition: it cannot walk or shop, and a teleport is accepted
  but ignored. Close `GameGUI.CloseQuickSynthesis()`, then
  `GameGUI.CloseCraftingLog()`.
- The last action of a synthesis stays pending for about 1.6 s while the
  `Synthesis` window shows the final progress and quality; read the outcome
  then, before the window goes.
- A trial synthesis (`Crafting.StartTrial`) uses no materials and starts at
  quality 0. `Crafting.CancelSynthesis` ends a trial safely.
- Never reload Lua while a synthesis runs: the new load cannot take over the
  open synthesis.
- Some recipes need a status from an NPC first (`Crafting.CheckRecipe`
  reports a status blocker): the Ixal quest crafts need "Facility Access"
  statuses 547 to 554, which end on a zone change.
- Retainer stock needs a bell visit before it is known (see Retainers).
