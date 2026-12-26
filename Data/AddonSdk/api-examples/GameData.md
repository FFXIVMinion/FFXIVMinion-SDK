# GameData

GameData reads the game's static sheets from Data.bin (Item, Action, Quest, TerritoryType ...):
rows by ID, pages, subrows, prepared indexes and text search. `GameData.GetCachedRow(sheet, id)` is
the usual read: shared and copied once. The native readers (`GetRow`, `GetPage`, `FindRows`,
`SearchText`) return new tables; name the fields of wide sheets. `GameData.Describe(sheet)` lists a
sheet's fields and indexes. Data.bin matches one game build and client language.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Read rows of a game sheet

The blob's build and language, the Item sheet's fields and indexes, one row cached and copied, a batch, a page with chosen fields, a text search, subrows and raw text.

Read-only. Uses `GameData.IsInitialized`, `GameData.GetContext`, `GameData.Describe`, `GameData.GetCachedRow`, `GameData.GetRow`, `GameData.GetBatch`, `GameData.GetPage`, `GameData.SearchText`, `GameData.FindRows`, `GameData.GetSubrows`, `GameData.GetRawString`.

```lua
if not GameData.IsInitialized() then
    log("Data.bin build none: static data unavailable")
    return
end
local context = GameData.GetContext()
local sheet = GameData.Describe("Item")
log(string.format("Data.bin build %s, region %s, language %s; Item: %d rows, %d fields, indexes %s", tostring(context.Build),
    tostring(context.Region), tostring(context.Language), sheet.RowCount, #sheet.Fields, table.concat(sheet.Indexes, ", ")))
local FIRE_SHARD = 2 -- Item row 2: a stable ID
local cached = GameData.GetCachedRow("Item", FIRE_SHARD) -- shared, read-only
local copy = GameData.GetRow("Item", FIRE_SHARD) -- a new table you may change
local batch = GameData.GetBatch("Item", { 2, 3, 4 }, { "Name" })
local page = GameData.GetPage("Item", 0, 10, { "Name", "LevelItem" })
local found = GameData.SearchText("Item", "Name", cached.Name, 0, 5)
log(string.format("%s (copy %s), batch %d, page %d, search %d", cached.Name, tostring(copy.Name), #batch, #page, #found))
if sheet.Indexes[1] then
    local matches = GameData.FindRows("Item", sheet.Indexes[1], "1", 0, 3) -- key is decimal text
    log(string.format("Index %s key 1: %d rows", sheet.Indexes[1], #matches))
end
local shop = GameData.GetPage("GilShop", 0, 1)[1]
local wares = shop and GameData.GetSubrows("GilShopItem", shop.RowId, 0, 5) or {}
log(string.format("Gil shop %s sells %d items here; raw name %d bytes", tostring(shop and shop.RowId), #wares,
    #(GameData.GetRawString("Item", FIRE_SHARD, "Name") or "")))
```

## Shown in recipes

- `GameData.IsInitialized()`: Reports whether the selected Data.bin was verified and loaded during startup. See recipe "Read rows of a game sheet".
- `GameData.GetContext()`: Returns metadata for the selected static-data blob. See recipe "Read rows of a game sheet".
- `GameData.Describe(sheet)`: Returns the exported fields and prepared indexes for one sheet. See recipe "Read rows of a game sheet".
- `GameData.GetRow(sheet, rowId, subrowId)`: Copies one row from a sheet into a new table you may change. See recipe "Open a window of the main menu" in `GameGUI.md`.
- `GameData.GetBatch(sheet, rowIds, fields)`: Copies several rows in input order. See recipe "Read rows of a game sheet".
- `GameData.GetPage(sheet, offset, limit, fields)`: Copies rows in source order from a bounded page. See recipe "Read rows of a game sheet".
- `GameData.GetSubrows(sheet, rowId, offset, limit)`: Copies subrows for one row ID, ordered by SubrowId. See recipe "Read rows of a game sheet".
- `GameData.FindRows(sheet, index, key, offset, limit)`: Copies rows matched by a sheet index and an unsigned decimal key. See recipe "Read rows of a game sheet".
- `GameData.SearchText(sheet, field, text, offset, limit)`: Copies rows whose text field contains a text, in sheet order: items by name, for example. See recipe "Read rows of a game sheet".
- `GameData.GetRawString(sheet, rowId, field, subrowId)`: Returns exact raw SeString bytes for one exported string field. See recipe "Read rows of a game sheet".
- `GameData.GetCachedRow(sheet, rowId)`: Returns one row of any sheet from the shared cache; the usual way to read a row. See recipe "Read a plot's placard" in `World.md`.
