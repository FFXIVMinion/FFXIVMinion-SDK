# Game facts: items, inventory, shops, market, retainers, crafting

Purpose: live behaviour of inventory, item use, shops, the market board, retainers and crafting, with the safe way to handle each through the public API.

Observed: 2026-10-21 to 2026-12-11, game 7.57 to 7.58 (Global). Facts may change with game patches. Some mistakes here disconnect the game: read [pitfalls.md](pitfalls.md) too.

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

## Moving items

- Saddlebags: open them first with `Inventory.OpenSaddlebags()`, wait until
  `GameGUI.IsWindowVisible("InventoryBuddy")` and a moment more, read the
  contents, then move. A move with the window closed made the server drop the
  connection; the API now refuses it as `Unavailable`. The game refuses to
  open the saddlebags in flight.
- Retainer pages likewise need the retainer's inventory window open.
- A move right after another one is `Rejected` with result 6: wait a moment.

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

## Market board

- Interact with a board with `Target.Interact(board, false)`; with the view
  check the game refused even while facing it. `Shop.FindNearestMarketBoard`
  finds one.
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
- Stopping a workflow at the bell can leave `RetainerSellList` and
  `RetainerSell` open; close them (`GameGUI.CloseRetainerSellList`,
  `GameGUI.CloseRetainerList`) before moving on.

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
