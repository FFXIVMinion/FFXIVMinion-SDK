---@meta

-- FFXIVMinion Lua addon SDK -- game and runtime API
--
-- This is the canonical editor declaration for the game and runtime Lua API.
-- FFXIVMinion.GUI.d.lua in this directory declares the companion window, widget
-- and sidebar-panel surface an addon draws with.
-- Add API groups only after their C++ behavior has been reviewed.
-- This file describes runtime globals. Addons must not load or execute it.
--
-- API tables are read-only userdata views. pairs, ipairs, # and normal reads work;
-- next, rawget and table functions that write (table.insert) do not.
--
-- Conventions used by every reviewed group:
-- * Group functions use `.` (Party.GetMember(1)); handle objects use `:` for methods
--   (entity:GetPosition()) and `.` for read-only properties (entity.Hp).
-- * A value that is unavailable (no player, stale handle, game data not loaded) is nil.
--   0 and false are always real values.
-- * Lists are walked with an Iterate function: for index, item in Group.Iterate...() do ... end.
--   The index is the one the matching Get function takes; empty positions are skipped and a
--   warm loop allocates nothing. There is no separate count function.
-- * A getter returns nil while the thing it names is absent; call it again instead of
--   keeping the handle and checking it. Only Entity, ChatMessage and Duty.Director keep
--   IsValid, because a stale one loses the key you would look it up by.
-- * List positions are 1-based. Native slot numbers and IDs keep their game values
--   and are named Slot or Id (inventory slots, gearset IDs, AgentModule slots).
-- * Commands return `submitted, status`. status is one of Submitted, Unavailable,
--   Rejected, Pending, Stale or NativeFault; a few commands add documented words
--   (Movement commands: Dodging, while the DLL's dodge walks the character).
--   A submitted command takes effect in a later update.
-- * Bad arguments raise a Lua error.
-- * IDs above 2^53 (ContentId, AccountId) are exact decimal strings.
--
-- Naming: runtime globals keep the exact names the Lua API exposes (GameData,
-- Input, Event ...) and must never be renamed here. Editor-only type names use a
-- dotted `Api.` root that mirrors the runtime path of the value they describe,
-- and leaf types hang off the path that returns or consumes them:
--   Api.GameData, Api.GameData.Row, Api.Input.Id, Api.Input.MouseButton,
--   Api.Event, Api.Event.Selector, Api.Event.Handle, Api.Event.Input,
--   Api.Event.Input.KeyDownCallback.
-- The root exists only to keep every type unique in the flat type namespace the
-- editor indexes across all addons; it is never a runtime table.

---@class Api.GameData.Context
---@field Backend "blob" # Static-data backend name. Always present.
---@field Available boolean # True only when the selected Data.bin passed startup validation. Always present.
---@field Generation? integer # Data blob generation when Available is true.
---@field Region? string # Selected region, such as "global", when Available is true.
---@field Language? integer # Selected language code when Available is true.
---@field Build? string # Exact game build accepted by the blob when Available is true.

---@class Api.GameData.Field
---@field Name string # Exported field name.
---@field Type integer # Internal Data.bin value-type code.
---@field Named boolean # True when the field has an exported name.

---@class Api.GameData.Sheet
---@field Name string # Exported sheet name.
---@field Alias string # Alternate source name, possibly empty.
---@field RowCount integer # Number of source rows in the sheet.
---@field MinRowId? integer # Lowest stored row ID; nil for an empty sheet.
---@field MaxRowId? integer # Highest stored row ID; nil for an empty sheet.
---@field Fields Api.GameData.Field[] # Exported fields in source order.
---@field Indexes string[] # Prepared index names.

---@class Api.GameData.Row
---@field RowId integer # Source row ID.
---@field SubrowId integer # Source subrow ID.
---Additional named fields depend on the requested sheet. Values are booleans, numbers, strings, or decimal strings for integers Lua cannot represent exactly.

---Static game-sheet reader backed by the verified Data.bin selected during startup.
---The GameData table is read-only for addons. To read a row, use GameData.GetCachedRow:
---the row is read once and shared, so repeated reads cost nothing. GetRow and the other
---native readers return a new table you may change, at the cost of a copy per call.
---@class Api.GameData
---@type Api.GameData
GameData = {}

---Reports whether the selected Data.bin was verified and loaded during startup.
---@return boolean available # False when Data.bin is absent, malformed, incompatible with the game build, or for the wrong region or language.
function GameData.IsInitialized() end

---Returns metadata for the selected static-data blob. This is not live game session state.
---@return Api.GameData.Context context # A new caller-owned metadata table.
function GameData.GetContext() end

---Returns the exported fields and prepared indexes for one sheet.
---@param sheet string # Exact exported sheet name, for example "Item".
---@return Api.GameData.Sheet description # A new caller-owned sheet description.
---@raise string # When static data is unavailable or the sheet does not exist.
function GameData.Describe(sheet) end

---Copies one row from a sheet into a new table you may change. To only read a row, use
---GameData.GetCachedRow.
---@param sheet string # Exact exported sheet name.
---@param rowId integer # Unsigned whole row ID from 0 through 4294967295.
---@param subrowId? integer # Unsigned whole subrow ID from 0 through 65535. Defaults to 0.
---@return Api.GameData.Row|nil row # A new mutable row table, or nil when the row is absent.
---@raise string # When static data is unavailable, the sheet is unknown, or an ID is not an unsigned whole value.
function GameData.GetRow(sheet, rowId, subrowId) end

---Copies several rows in input order. A missing row is represented by false in the matching result position.
---Copying costs per field, so a read of many wide rows (Quest has over 1600 fields) should name the fields it uses.
---@param sheet string # Exact exported sheet name.
---@param rowIds integer[] # At most 4096 unsigned whole row IDs.
---@param fields? string[] # Exported field names to copy; each row then holds only these plus RowId and SubrowId. Defaults to every field.
---@return (Api.GameData.Row|false)[] rows # New mutable row tables or false, aligned with rowIds.
---@raise string # When static data is unavailable, the sheet is unknown, an ID is invalid, more than 4096 IDs are supplied, or a field name is unknown.
function GameData.GetBatch(sheet, rowIds, fields) end

---Copies rows in source order from a bounded page.
---Copying costs per field, so a scan of a wide sheet (Quest has over 1600 fields) should name the fields it uses.
---@param sheet string # Exact exported sheet name.
---@param offset integer # Zero-based source-row offset.
---@param limit? integer # Number of rows from 1 through 4096. Defaults to 256.
---@param fields? string[] # Exported field names to copy; each row then holds only these plus RowId and SubrowId. Defaults to every field.
---@return Api.GameData.Row[] rows # New mutable row tables in source order.
---@raise string # When static data is unavailable, the sheet is unknown, an argument is outside its unsigned range, or a field name is unknown.
function GameData.GetPage(sheet, offset, limit, fields) end

---Copies subrows for one row ID, ordered by SubrowId.
---@param sheet string # Exact exported sheet name.
---@param rowId integer # Unsigned whole row ID.
---@param offset? integer # Zero-based subrow offset. Defaults to 0.
---@param limit? integer # Number of subrows from 1 through 4096. Defaults to 256.
---@return Api.GameData.Row[] rows # New mutable subrow tables.
---@raise string # When static data is unavailable, the sheet is unknown, or an argument is outside its unsigned range.
function GameData.GetSubrows(sheet, rowId, offset, limit) end

---Copies rows matched by a sheet index and an unsigned decimal key. Besides Data.bin's
---prepared indexes, GilShopItem ByItem, GatheringPointBase ByItem and GatheringPoint ByBase
---are built on their first lookup.
---@param sheet string # Exact exported sheet name.
---@param index string # Index name from GameData.Describe(sheet).Indexes.
---@param key string # Unsigned decimal integer text. Use a string to preserve values above Lua's exact integer range.
---@param offset? integer # Zero-based match offset. Defaults to 0.
---@param limit? integer # Maximum matching rows, 0 through 4096. Zero returns an empty list; default is 256.
---@return Api.GameData.Row[] rows # New mutable matching row tables.
---@raise string # When static data, the sheet, or the index is unavailable, or when an argument is invalid.
function GameData.FindRows(sheet, index, key, offset, limit) end

---Copies rows whose text field contains a text, in sheet order: items by name, for example.
---ASCII letters match either case; other characters match exactly. The first search of a
---sheet's field copies that column once (Item names: about 30 ms); later searches take well
---under a millisecond plus the rows returned.
---@param sheet string # Exact exported sheet name.
---@param field string # Name of an exported string field, such as "Name".
---@param text string # Text to find. Must not be empty.
---@param offset? integer # Zero-based match offset. Defaults to 0.
---@param limit? integer # Maximum matching rows, 1 through 4096. Defaults to 50.
---@return Api.GameData.Row[] rows # New mutable matching row tables.
---@raise string # When static data or the sheet is unavailable, the field is not text, the text is empty, or an argument is invalid.
function GameData.SearchText(sheet, field, text, offset, limit) end

---Returns exact raw SeString bytes for one exported string field. The bytes can contain control data and are not formatted text.
---@param sheet string # Exact exported sheet name.
---@param rowId integer # Unsigned whole row ID.
---@param field string # Name of an exported string field.
---@param subrowId? integer # Unsigned whole subrow ID. Defaults to 0.
---@return string|nil bytes # Raw SeString bytes, or nil when the row or raw string value is absent.
---@raise string # When static data is unavailable, the sheet is unknown, the field is not an exported string field, or an ID is invalid.
function GameData.GetRawString(sheet, rowId, field, subrowId) end

---An immutable API-Lib view of one cached Data.bin row.
---It has RowId, SubrowId and exported fields (for example, row.Name). It supports pairs(row); copy values before editing them.
---@class Api.GameData.CachedRow
---@field RowId integer
---@field SubrowId integer

---Returns one row of any sheet from the shared cache; the usual way to read a row. API-Lib helper.
---The row is read-only and shared by every addon; the first read copies it from
---Data.bin and later reads reuse it. IDs outside the sheet's row range return nil.
---@param sheet string # Exact exported sheet name, for example "Item".
---@param rowId integer # Unsigned whole row ID.
---@return Api.GameData.CachedRow? row # Nil when the row does not exist.
---@raise string # When static data is unavailable, the sheet is unknown, or the ID is invalid.
function GameData.GetCachedRow(sheet, rowId) end

---Names of game actions that can be passed to the Input functions.
---The table is read-only at runtime. These values are game input IDs, not Windows virtual-key codes.
---@class Api.Input.Id
---@field ATTACK integer # Runtime value: 347.
---@field AUTORUN_KEY integer # Runtime value: 349.
---@field AUTORUN_PAD integer # Runtime value: 350.
---@field BOTTOM integer # Runtime value: 15.
---@field BUDDY_TARGET integer # Runtime value: 473.
---@field CAM_TILT_DOWN integer # Runtime value: 431.
---@field CAM_TILT_UP integer # Runtime value: 430.
---@field CAMERA_BACKWARD integer # Runtime value: 343.
---@field CAMERA_DOWN integer # Runtime value: 329.
---@field CAMERA_FOCUS integer # Runtime value: 341.
---@field CAMERA_FORWARD integer # Runtime value: 342.
---@field CAMERA_LEFT integer # Runtime value: 330.
---@field CAMERA_LOAD integer # Runtime value: 338.
---@field CAMERA_LOOKING integer # Runtime value: 434.
---@field CAMERA_MODE integer # Runtime value: 335.
---@field CAMERA_MOUSE_CANCEL integer # Runtime value: 340.
---@field CAMERA_MOUSE_OK integer # Runtime value: 339.
---@field CAMERA_RESET integer # Runtime value: 336.
---@field CAMERA_RIGHT integer # Runtime value: 331.
---@field CAMERA_SAVE integer # Runtime value: 337.
---@field CAMERA_UP integer # Runtime value: 328.
---@field CAMERA_ZOOMIN integer # Runtime value: 332.
---@field CAMERA_ZOOMMODE integer # Runtime value: 334.
---@field CAMERA_ZOOMOUT integer # Runtime value: 333.
---@field CANCEL integer # Runtime value: 2.
---@field CIRCLE_ALL integer # Runtime value: 353.
---@field CIRCLE_ENEMY integer # Runtime value: 356.
---@field CIRCLE_PARTY integer # Runtime value: 355.
---@field CIRCLE_PC integer # Runtime value: 354.
---@field CMD_ALLIANCE integer # Runtime value: 300.
---@field CMD_ALLIANCE_ALWAYS integer # Runtime value: 319.
---@field CMD_BEGINNER integer # Runtime value: 301.
---@field CMD_BEGINNER_ALWAYS integer # Runtime value: 320.
---@field CMD_CHAT integer # Runtime value: 281.
---@field CMD_COMMAND integer # Runtime value: 282.
---@field CMD_CWLINKSHELL integer # Runtime value: 487.
---@field CMD_CWLINKSHELL_1 integer # Runtime value: 494.
---@field CMD_CWLINKSHELL_1_ALWAYS integer # Runtime value: 503.
---@field CMD_CWLINKSHELL_2 integer # Runtime value: 495.
---@field CMD_CWLINKSHELL_2_ALWAYS integer # Runtime value: 504.
---@field CMD_CWLINKSHELL_3 integer # Runtime value: 496.
---@field CMD_CWLINKSHELL_3_ALWAYS integer # Runtime value: 505.
---@field CMD_CWLINKSHELL_4 integer # Runtime value: 497.
---@field CMD_CWLINKSHELL_4_ALWAYS integer # Runtime value: 506.
---@field CMD_CWLINKSHELL_5 integer # Runtime value: 498.
---@field CMD_CWLINKSHELL_5_ALWAYS integer # Runtime value: 507.
---@field CMD_CWLINKSHELL_6 integer # Runtime value: 499.
---@field CMD_CWLINKSHELL_6_ALWAYS integer # Runtime value: 508.
---@field CMD_CWLINKSHELL_7 integer # Runtime value: 500.
---@field CMD_CWLINKSHELL_7_ALWAYS integer # Runtime value: 509.
---@field CMD_CWLINKSHELL_8 integer # Runtime value: 501.
---@field CMD_CWLINKSHELL_8_ALWAYS integer # Runtime value: 510.
---@field CMD_CWLINKSHELL_ALWAYS integer # Runtime value: 488.
---@field CMD_CWLINKSHELL_ALWAYS_REV integer # Runtime value: 502.
---@field CMD_CWLINKSHELL_REV integer # Runtime value: 493.
---@field CMD_FREECOM integer # Runtime value: 299.
---@field CMD_FREECOM_ALWAYS integer # Runtime value: 318.
---@field CMD_LINKSHELL integer # Runtime value: 287.
---@field CMD_LINKSHELL_1 integer # Runtime value: 289.
---@field CMD_LINKSHELL_1_ALWAYS integer # Runtime value: 308.
---@field CMD_LINKSHELL_2 integer # Runtime value: 290.
---@field CMD_LINKSHELL_2_ALWAYS integer # Runtime value: 309.
---@field CMD_LINKSHELL_3 integer # Runtime value: 291.
---@field CMD_LINKSHELL_3_ALWAYS integer # Runtime value: 310.
---@field CMD_LINKSHELL_4 integer # Runtime value: 292.
---@field CMD_LINKSHELL_4_ALWAYS integer # Runtime value: 311.
---@field CMD_LINKSHELL_5 integer # Runtime value: 293.
---@field CMD_LINKSHELL_5_ALWAYS integer # Runtime value: 312.
---@field CMD_LINKSHELL_6 integer # Runtime value: 294.
---@field CMD_LINKSHELL_6_ALWAYS integer # Runtime value: 313.
---@field CMD_LINKSHELL_7 integer # Runtime value: 295.
---@field CMD_LINKSHELL_7_ALWAYS integer # Runtime value: 314.
---@field CMD_LINKSHELL_8 integer # Runtime value: 296.
---@field CMD_LINKSHELL_8_ALWAYS integer # Runtime value: 315.
---@field CMD_LINKSHELL_ALWAYS integer # Runtime value: 306.
---@field CMD_LINKSHELL_REV integer # Runtime value: 288.
---@field CMD_LINKSHELL_REV_ALWAYS integer # Runtime value: 307.
---@field CMD_PARTY integer # Runtime value: 286.
---@field CMD_PARTY_ALWAYS integer # Runtime value: 305.
---@field CMD_REPLY integer # Runtime value: 283.
---@field CMD_REPLY_ALWAYS integer # Runtime value: 302.
---@field CMD_REPLY_REV integer # Runtime value: 284.
---@field CMD_REPLY_REV_ALWAYS integer # Runtime value: 303.
---@field CMD_SAY integer # Runtime value: 285.
---@field CMD_SAY_ALWAYS integer # Runtime value: 304.
---@field CMD_SHOUT integer # Runtime value: 297.
---@field CMD_SHOUT_ALWAYS integer # Runtime value: 316.
---@field CMD_YELL integer # Runtime value: 298.
---@field CMD_YELL_ALWAYS integer # Runtime value: 317.
---@field COPY integer # Runtime value: 22.
---@field CTRL integer # Runtime value: 0.
---@field DELETE integer # Runtime value: 20.
---@field DOWN integer # Runtime value: 11.
---@field ESC integer # Runtime value: 3.
---@field FACE integer # Runtime value: 344.
---@field GROUP_POSE integer # Runtime value: 456.
---@field HIDE integer # Runtime value: 21.
---@field HIDE_GUI integer # Runtime value: 44.
---@field HOT_PAD_CHANGE integer # Runtime value: 193.
---@field HOT_PAD_CONTENT integer # Runtime value: 210.
---@field HOT_PAD_LD integer # Runtime value: 197.
---@field HOT_PAD_LD_L integer # Runtime value: 205.
---@field HOT_PAD_LD_R integer # Runtime value: 214.
---@field HOT_PAD_LEFT_TRG integer # Runtime value: 191.
---@field HOT_PAD_LL integer # Runtime value: 194.
---@field HOT_PAD_LL_L integer # Runtime value: 202.
---@field HOT_PAD_LL_R integer # Runtime value: 211.
---@field HOT_PAD_LR integer # Runtime value: 196.
---@field HOT_PAD_LR_L integer # Runtime value: 204.
---@field HOT_PAD_LR_R integer # Runtime value: 213.
---@field HOT_PAD_LU integer # Runtime value: 195.
---@field HOT_PAD_LU_L integer # Runtime value: 203.
---@field HOT_PAD_LU_R integer # Runtime value: 212.
---@field HOT_PAD_RD integer # Runtime value: 201.
---@field HOT_PAD_RD_L integer # Runtime value: 209.
---@field HOT_PAD_RD_R integer # Runtime value: 218.
---@field HOT_PAD_RIGHT_TRG integer # Runtime value: 192.
---@field HOT_PAD_RL integer # Runtime value: 198.
---@field HOT_PAD_RL_L integer # Runtime value: 206.
---@field HOT_PAD_RL_R integer # Runtime value: 215.
---@field HOT_PAD_RR integer # Runtime value: 200.
---@field HOT_PAD_RR_L integer # Runtime value: 208.
---@field HOT_PAD_RR_R integer # Runtime value: 217.
---@field HOT_PAD_RU integer # Runtime value: 199.
---@field HOT_PAD_RU_L integer # Runtime value: 207.
---@field HOT_PAD_RU_R integer # Runtime value: 216.
---@field HOT_PAD_TOPAGE1 integer # Runtime value: 219.
---@field HOT_PAD_TOPAGE2 integer # Runtime value: 220.
---@field HOT_PAD_TOPAGE3 integer # Runtime value: 221.
---@field HOT_PAD_TOPAGE4 integer # Runtime value: 222.
---@field HOT_PAD_TOPAGE5 integer # Runtime value: 223.
---@field HOT_PAD_TOPAGE6 integer # Runtime value: 224.
---@field HOT_PAD_TOPAGE7 integer # Runtime value: 225.
---@field HOT_PAD_TOPAGE8 integer # Runtime value: 226.
---@field HOTBAR_1_0 integer # Runtime value: 66.
---@field HOTBAR_1_1 integer # Runtime value: 57.
---@field HOTBAR_1_2 integer # Runtime value: 58.
---@field HOTBAR_1_3 integer # Runtime value: 59.
---@field HOTBAR_1_4 integer # Runtime value: 60.
---@field HOTBAR_1_5 integer # Runtime value: 61.
---@field HOTBAR_1_6 integer # Runtime value: 62.
---@field HOTBAR_1_7 integer # Runtime value: 63.
---@field HOTBAR_1_8 integer # Runtime value: 64.
---@field HOTBAR_1_9 integer # Runtime value: 65.
---@field HOTBAR_1_A integer # Runtime value: 67.
---@field HOTBAR_1_B integer # Runtime value: 68.
---@field HOTBAR_10_0 integer # Runtime value: 174.
---@field HOTBAR_10_1 integer # Runtime value: 165.
---@field HOTBAR_10_2 integer # Runtime value: 166.
---@field HOTBAR_10_3 integer # Runtime value: 167.
---@field HOTBAR_10_4 integer # Runtime value: 168.
---@field HOTBAR_10_5 integer # Runtime value: 169.
---@field HOTBAR_10_6 integer # Runtime value: 170.
---@field HOTBAR_10_7 integer # Runtime value: 171.
---@field HOTBAR_10_8 integer # Runtime value: 172.
---@field HOTBAR_10_9 integer # Runtime value: 173.
---@field HOTBAR_10_A integer # Runtime value: 175.
---@field HOTBAR_10_B integer # Runtime value: 176.
---@field HOTBAR_2_0 integer # Runtime value: 78.
---@field HOTBAR_2_1 integer # Runtime value: 69.
---@field HOTBAR_2_2 integer # Runtime value: 70.
---@field HOTBAR_2_3 integer # Runtime value: 71.
---@field HOTBAR_2_4 integer # Runtime value: 72.
---@field HOTBAR_2_5 integer # Runtime value: 73.
---@field HOTBAR_2_6 integer # Runtime value: 74.
---@field HOTBAR_2_7 integer # Runtime value: 75.
---@field HOTBAR_2_8 integer # Runtime value: 76.
---@field HOTBAR_2_9 integer # Runtime value: 77.
---@field HOTBAR_2_A integer # Runtime value: 79.
---@field HOTBAR_2_B integer # Runtime value: 80.
---@field HOTBAR_3_0 integer # Runtime value: 90.
---@field HOTBAR_3_1 integer # Runtime value: 81.
---@field HOTBAR_3_2 integer # Runtime value: 82.
---@field HOTBAR_3_3 integer # Runtime value: 83.
---@field HOTBAR_3_4 integer # Runtime value: 84.
---@field HOTBAR_3_5 integer # Runtime value: 85.
---@field HOTBAR_3_6 integer # Runtime value: 86.
---@field HOTBAR_3_7 integer # Runtime value: 87.
---@field HOTBAR_3_8 integer # Runtime value: 88.
---@field HOTBAR_3_9 integer # Runtime value: 89.
---@field HOTBAR_3_A integer # Runtime value: 91.
---@field HOTBAR_3_B integer # Runtime value: 92.
---@field HOTBAR_4_0 integer # Runtime value: 102.
---@field HOTBAR_4_1 integer # Runtime value: 93.
---@field HOTBAR_4_2 integer # Runtime value: 94.
---@field HOTBAR_4_3 integer # Runtime value: 95.
---@field HOTBAR_4_4 integer # Runtime value: 96.
---@field HOTBAR_4_5 integer # Runtime value: 97.
---@field HOTBAR_4_6 integer # Runtime value: 98.
---@field HOTBAR_4_7 integer # Runtime value: 99.
---@field HOTBAR_4_8 integer # Runtime value: 100.
---@field HOTBAR_4_9 integer # Runtime value: 101.
---@field HOTBAR_4_A integer # Runtime value: 103.
---@field HOTBAR_4_B integer # Runtime value: 104.
---@field HOTBAR_5_0 integer # Runtime value: 114.
---@field HOTBAR_5_1 integer # Runtime value: 105.
---@field HOTBAR_5_2 integer # Runtime value: 106.
---@field HOTBAR_5_3 integer # Runtime value: 107.
---@field HOTBAR_5_4 integer # Runtime value: 108.
---@field HOTBAR_5_5 integer # Runtime value: 109.
---@field HOTBAR_5_6 integer # Runtime value: 110.
---@field HOTBAR_5_7 integer # Runtime value: 111.
---@field HOTBAR_5_8 integer # Runtime value: 112.
---@field HOTBAR_5_9 integer # Runtime value: 113.
---@field HOTBAR_5_A integer # Runtime value: 115.
---@field HOTBAR_5_B integer # Runtime value: 116.
---@field HOTBAR_6_0 integer # Runtime value: 126.
---@field HOTBAR_6_1 integer # Runtime value: 117.
---@field HOTBAR_6_2 integer # Runtime value: 118.
---@field HOTBAR_6_3 integer # Runtime value: 119.
---@field HOTBAR_6_4 integer # Runtime value: 120.
---@field HOTBAR_6_5 integer # Runtime value: 121.
---@field HOTBAR_6_6 integer # Runtime value: 122.
---@field HOTBAR_6_7 integer # Runtime value: 123.
---@field HOTBAR_6_8 integer # Runtime value: 124.
---@field HOTBAR_6_9 integer # Runtime value: 125.
---@field HOTBAR_6_A integer # Runtime value: 127.
---@field HOTBAR_6_B integer # Runtime value: 128.
---@field HOTBAR_7_0 integer # Runtime value: 138.
---@field HOTBAR_7_1 integer # Runtime value: 129.
---@field HOTBAR_7_2 integer # Runtime value: 130.
---@field HOTBAR_7_3 integer # Runtime value: 131.
---@field HOTBAR_7_4 integer # Runtime value: 132.
---@field HOTBAR_7_5 integer # Runtime value: 133.
---@field HOTBAR_7_6 integer # Runtime value: 134.
---@field HOTBAR_7_7 integer # Runtime value: 135.
---@field HOTBAR_7_8 integer # Runtime value: 136.
---@field HOTBAR_7_9 integer # Runtime value: 137.
---@field HOTBAR_7_A integer # Runtime value: 139.
---@field HOTBAR_7_B integer # Runtime value: 140.
---@field HOTBAR_8_0 integer # Runtime value: 150.
---@field HOTBAR_8_1 integer # Runtime value: 141.
---@field HOTBAR_8_2 integer # Runtime value: 142.
---@field HOTBAR_8_3 integer # Runtime value: 143.
---@field HOTBAR_8_4 integer # Runtime value: 144.
---@field HOTBAR_8_5 integer # Runtime value: 145.
---@field HOTBAR_8_6 integer # Runtime value: 146.
---@field HOTBAR_8_7 integer # Runtime value: 147.
---@field HOTBAR_8_8 integer # Runtime value: 148.
---@field HOTBAR_8_9 integer # Runtime value: 149.
---@field HOTBAR_8_A integer # Runtime value: 151.
---@field HOTBAR_8_B integer # Runtime value: 152.
---@field HOTBAR_9_0 integer # Runtime value: 162.
---@field HOTBAR_9_1 integer # Runtime value: 153.
---@field HOTBAR_9_2 integer # Runtime value: 154.
---@field HOTBAR_9_3 integer # Runtime value: 155.
---@field HOTBAR_9_4 integer # Runtime value: 156.
---@field HOTBAR_9_5 integer # Runtime value: 157.
---@field HOTBAR_9_6 integer # Runtime value: 158.
---@field HOTBAR_9_7 integer # Runtime value: 159.
---@field HOTBAR_9_8 integer # Runtime value: 160.
---@field HOTBAR_9_9 integer # Runtime value: 161.
---@field HOTBAR_9_A integer # Runtime value: 163.
---@field HOTBAR_9_B integer # Runtime value: 164.
---@field HOTBAR_CONTENTS_ACT_L integer # Runtime value: 189.
---@field HOTBAR_CONTENTS_ACT_R integer # Runtime value: 190.
---@field HOTBAR_DOWN integer # Runtime value: 46.
---@field HOTBAR_EX_0 integer # Runtime value: 186.
---@field HOTBAR_EX_1 integer # Runtime value: 177.
---@field HOTBAR_EX_2 integer # Runtime value: 178.
---@field HOTBAR_EX_3 integer # Runtime value: 179.
---@field HOTBAR_EX_4 integer # Runtime value: 180.
---@field HOTBAR_EX_5 integer # Runtime value: 181.
---@field HOTBAR_EX_6 integer # Runtime value: 182.
---@field HOTBAR_EX_7 integer # Runtime value: 183.
---@field HOTBAR_EX_8 integer # Runtime value: 184.
---@field HOTBAR_EX_9 integer # Runtime value: 185.
---@field HOTBAR_EX_A integer # Runtime value: 187.
---@field HOTBAR_EX_B integer # Runtime value: 188.
---@field HOTBAR_SET_1 integer # Runtime value: 47.
---@field HOTBAR_SET_10 integer # Runtime value: 56.
---@field HOTBAR_SET_2 integer # Runtime value: 48.
---@field HOTBAR_SET_3 integer # Runtime value: 49.
---@field HOTBAR_SET_4 integer # Runtime value: 50.
---@field HOTBAR_SET_5 integer # Runtime value: 51.
---@field HOTBAR_SET_6 integer # Runtime value: 52.
---@field HOTBAR_SET_7 integer # Runtime value: 53.
---@field HOTBAR_SET_8 integer # Runtime value: 54.
---@field HOTBAR_SET_9 integer # Runtime value: 55.
---@field HOTBAR_UP integer # Runtime value: 45.
---@field JUMP integer # Runtime value: 348.
---@field KEY_SCREENSHOT integer # Runtime value: 554.
---@field LEFT integer # Runtime value: 8.
---@field MASTER_VOLUME_MUTE integer # Runtime value: 459.
---@field MENU integer # Runtime value: 4.
---@field MENU_ACHIVE integer # Runtime value: 246.
---@field MENU_ACTION integer # Runtime value: 244.
---@field MENU_ARMORY integer # Runtime value: 261.
---@field MENU_BAG integer # Runtime value: 251.
---@field MENU_BLACK_LIST integer # Runtime value: 274.
---@field MENU_BUDDY integer # Runtime value: 267.
---@field MENU_CIRCLE_LIST integer # Runtime value: 277.
---@field MENU_CIRCLE_RECRUIT integer # Runtime value: 278.
---@field MENU_CONFIG integer # Runtime value: 241.
---@field MENU_CONTENT integer # Runtime value: 242.
---@field MENU_CONTENT_INFO integer # Runtime value: 266.
---@field MENU_CRAFT integer # Runtime value: 252.
---@field MENU_EMOTE integer # Runtime value: 254.
---@field MENU_EVENT_BAG integer # Runtime value: 275.
---@field MENU_FISH integer # Runtime value: 239.
---@field MENU_FISH_GUIDE integer # Runtime value: 269.
---@field MENU_FREECOM integer # Runtime value: 245.
---@field MENU_FRIEND_LIST integer # Runtime value: 273.
---@field MENU_GATHER integer # Runtime value: 248.
---@field MENU_HOUSING integer # Runtime value: 432.
---@field MENU_HOWTO integer # Runtime value: 263.
---@field MENU_JOURNAL integer # Runtime value: 247.
---@field MENU_KEYBIND integer # Runtime value: 264.
---@field MENU_LAYOUT integer # Runtime value: 258.
---@field MENU_LFG integer # Runtime value: 276.
---@field MENU_LINKSHELL integer # Runtime value: 249.
---@field MENU_LOGCOLOR integer # Runtime value: 265.
---@field MENU_MACRO integer # Runtime value: 259.
---@field MENU_MAIN integer # Runtime value: 237.
---@field MENU_MAP integer # Runtime value: 253.
---@field MENU_MARK integer # Runtime value: 257.
---@field MENU_MCGUFFIN integer # Runtime value: 279.
---@field MENU_MONSTER integer # Runtime value: 260.
---@field MENU_OPTION integer # Runtime value: 5.
---@field MENU_PAD_SCALE integer # Runtime value: 7.
---@field MENU_PADCUSTOMIZE integer # Runtime value: 268.
---@field MENU_PARTY_MEMBER integer # Runtime value: 271.
---@field MENU_PC_SEARCH integer # Runtime value: 272.
---@field MENU_PVP_PROFILE integer # Runtime value: 433.
---@field MENU_QUEST_REPLAY integer # Runtime value: 280.
---@field MENU_RECOMMEND_LIST integer # Runtime value: 270.
---@field MENU_RETURN integer # Runtime value: 255.
---@field MENU_SCALE integer # Runtime value: 6.
---@field MENU_SOCIAL integer # Runtime value: 243.
---@field MENU_STATUS integer # Runtime value: 250.
---@field MENU_SUPPORT integer # Runtime value: 262.
---@field MENU_SYSCONFIG integer # Runtime value: 240.
---@field MENU_SYSTEM integer # Runtime value: 238.
---@field MENU_TELEPO integer # Runtime value: 256.
---@field MOUSE_CANCEL integer # Runtime value: 37.
---@field MOUSE_OK integer # Runtime value: 36.
---@field MOVE_AND_STEER integer # Runtime value: 327.
---@field MOVE_ANGLE_DESCENT integer # Runtime value: 451.
---@field MOVE_ANGLE_RISING integer # Runtime value: 450.
---@field MOVE_BACK integer # Runtime value: 322.
---@field MOVE_DESCENT integer # Runtime value: 448.
---@field MOVE_FORE integer # Runtime value: 321.
---@field MOVE_LEFT integer # Runtime value: 323.
---@field MOVE_RETENTION integer # Runtime value: 449.
---@field MOVE_RIGHT integer # Runtime value: 324.
---@field MOVE_STRIFE_L integer # Runtime value: 325.
---@field MOVE_STRIFE_R integer # Runtime value: 326.
---@field NOTARGET_SWORD integer # Runtime value: 346.
---@field NotFound integer # Runtime value: -1.
---@field NUM_0 integer # Runtime value: 23.
---@field NUM_1 integer # Runtime value: 24.
---@field NUM_2 integer # Runtime value: 25.
---@field NUM_3 integer # Runtime value: 26.
---@field NUM_4 integer # Runtime value: 27.
---@field NUM_5 integer # Runtime value: 28.
---@field NUM_6 integer # Runtime value: 29.
---@field NUM_7 integer # Runtime value: 30.
---@field NUM_8 integer # Runtime value: 31.
---@field NUM_9 integer # Runtime value: 32.
---@field OK integer # Runtime value: 1.
---@field OPTION integer # Runtime value: 42.
---@field OPTION_PAD integer # Runtime value: 43.
---@field PAD_CANCEL integer # Runtime value: 34.
---@field PAD_DISMOUNT integer # Runtime value: 538.
---@field PAD_ENTER integer # Runtime value: 35.
---@field PAD_HIDE integer # Runtime value: 41.
---@field PAD_JUMPANDCANCELCAST integer # Runtime value: 525.
---@field PAD_LOCKANDSWARD integer # Runtime value: 526.
---@field PAD_MAP integer # Runtime value: 524.
---@field PAD_MAP_MENU integer # Runtime value: 551.
---@field PAD_MAP_RESET integer # Runtime value: 550.
---@field PAD_MAP_ZOOM integer # Runtime value: 549.
---@field PAD_MOD integer # Runtime value: 38.
---@field PAD_MOUSE_L integer # Runtime value: 39.
---@field PAD_MOUSE_R integer # Runtime value: 40.
---@field PAD_OK integer # Runtime value: 33.
---@field PAD_SCREENSHOT integer # Runtime value: 555.
---@field PAD_SWARD integer # Runtime value: 527.
---@field PAGEDOWN integer # Runtime value: 13.
---@field PAGEUP integer # Runtime value: 12.
---@field PVPTEAM_CHAT integer # Runtime value: 482.
---@field PVPTEAM_CHAT_ALWAYS integer # Runtime value: 483.
---@field QUICK_PANEL integer # Runtime value: 523.
---@field REST integer # Runtime value: 352.
---@field RIGHT integer # Runtime value: 9.
---@field SWARD integer # Runtime value: 345.
---@field TAB_BOTH_NEXT integer # Runtime value: 18.
---@field TAB_BOTH_PREV integer # Runtime value: 19.
---@field TAB_NEXT integer # Runtime value: 16.
---@field TAB_PREV integer # Runtime value: 17.
---@field TARGET integer # Runtime value: 361.
---@field TARGET_CLICK_FILTER integer # Runtime value: 395.
---@field TARGET_CLOSEST_ENEMY integer # Runtime value: 392.
---@field TARGET_CLOSEST_NPC integer # Runtime value: 394.
---@field TARGET_CLOSEST_PC integer # Runtime value: 393.
---@field TARGET_FOCUS integer # Runtime value: 363.
---@field TARGET_GROUND_POINT_RESET integer # Runtime value: 396.
---@field TARGET_LASTATTACKER integer # Runtime value: 389.
---@field TARGET_LASTENEMY integer # Runtime value: 388.
---@field TARGET_LASTTARGET integer # Runtime value: 387.
---@field TARGET_LEFT integer # Runtime value: 364.
---@field TARGET_LIST_DOWN integer # Runtime value: 369.
---@field TARGET_LIST_UP integer # Runtime value: 368.
---@field TARGET_LOCK integer # Runtime value: 362.
---@field TARGET_NEXT integer # Runtime value: 366.
---@field TARGET_PET integer # Runtime value: 390.
---@field TARGET_PREV integer # Runtime value: 367.
---@field TARGET_RIGHT integer # Runtime value: 365.
---@field TARGET_SELECT integer # Runtime value: 391.
---@field TARGET_TTOT integer # Runtime value: 386.
---@field TOP integer # Runtime value: 14.
---@field UP integer # Runtime value: 10.
---@field VIRTUAL_PAD_CIRCLE integer # Runtime value: 667.
---@field VIRTUAL_PAD_CROSS integer # Runtime value: 665.
---@field VIRTUAL_PAD_DOWN integer # Runtime value: 661.
---@field VIRTUAL_PAD_L1 integer # Runtime value: 654.
---@field VIRTUAL_PAD_L2 integer # Runtime value: 655.
---@field VIRTUAL_PAD_L3 integer # Runtime value: 656.
---@field VIRTUAL_PAD_LEFT integer # Runtime value: 662.
---@field VIRTUAL_PAD_LSTICK_DOWN integer # Runtime value: 671.
---@field VIRTUAL_PAD_LSTICK_LEFT integer # Runtime value: 672.
---@field VIRTUAL_PAD_LSTICK_RIGHT integer # Runtime value: 673.
---@field VIRTUAL_PAD_LSTICK_UP integer # Runtime value: 670.
---@field VIRTUAL_PAD_R1 integer # Runtime value: 657.
---@field VIRTUAL_PAD_R2 integer # Runtime value: 658.
---@field VIRTUAL_PAD_R3 integer # Runtime value: 659.
---@field VIRTUAL_PAD_RIGHT integer # Runtime value: 663.
---@field VIRTUAL_PAD_RSTICK_DOWN integer # Runtime value: 675.
---@field VIRTUAL_PAD_RSTICK_LEFT integer # Runtime value: 676.
---@field VIRTUAL_PAD_RSTICK_RIGHT integer # Runtime value: 677.
---@field VIRTUAL_PAD_RSTICK_UP integer # Runtime value: 674.
---@field VIRTUAL_PAD_SELECT integer # Runtime value: 669.
---@field VIRTUAL_PAD_SQUARE integer # Runtime value: 666.
---@field VIRTUAL_PAD_START integer # Runtime value: 668.
---@field VIRTUAL_PAD_TRIANGLE integer # Runtime value: 664.
---@field VIRTUAL_PAD_UP integer # Runtime value: 660.
---@field WALK integer # Runtime value: 351.

---Mouse button values used by Input mouse events.
---@class Api.Input.MouseButton
---@field Left 1 # Left mouse button.
---@field Right 2 # Right mouse button.
---@field Middle 3 # Middle mouse button.
---@field X1 4 # First extra mouse button.
---@field X2 5 # Second extra mouse button.

---Input state, configured game actions, and synthetic input operations.
---@class Api.Input
---@field Id Api.Input.Id # Read-only game input ID table.
---@field MouseButton Api.Input.MouseButton # Mouse button values used by Input events.

---@type Api.Input
Input = {}

---Returns whether the game currently reports an input action as pressed.
---Raises for an unknown Input.Id value; returns nil while the game's input data is unavailable.
---@param id integer A value from Input.Id.
---@return boolean? pressed
function Input.IsPressed(id) end

---Presses the first configured keyboard binding for a game input action.
---Configured Shift, Ctrl, and Alt modifiers are pressed first. A matching release is scheduled at least 100 milliseconds later.
---Calling this again for the same pending action does not send another key-down; it moves the scheduled release later.
---Raises for an unknown Input.Id value. Unavailable when no keyboard binding exists or the game input data or window is unavailable.
---@param id integer A value from Input.Id.
---@return boolean submitted True when the key-down is active or its pending release was extended.
---@return string status Submitted or Unavailable.
function Input.Press(id) end

---Releases the first configured keyboard binding for a game input action.
---The action key is released before its configured Alt, Ctrl, and Shift modifiers. A successful call also cancels any scheduled release for this action.
---Raises for an unknown Input.Id value.
---@param id integer A value from Input.Id.
---@return boolean submitted True when the key-up messages were sent.
---@return string status Submitted or Unavailable.
function Input.Release(id) end

---Starts one synthetic left or right mouse click at client-area coordinates.
---The button-down message is sent immediately. The cursor is held at `x`, `y` for the requested game input-update frames, then the button-up message is sent.
---`requestedFrames` defaults to 2 and is clamped to the range 2 through 120.
---It also works while the game window is in the background: the game's own check for the active window is skipped for this click only.
---A submitted click was accepted for delivery; it does not prove that the game UI handled it.
---@param x integer Horizontal client-area coordinate in pixels. Zero is the left edge.
---@param y integer Vertical client-area coordinate in pixels. Zero is the top edge.
---@param rightButton? boolean Use the right button when true. Defaults to false.
---@param requestedFrames? integer Number of game input-update frames to hold the click. Defaults to 2.
---@return boolean submitted
---@return string status Submitted; Rejected outside the client area; Pending while another click is active; Unavailable without a game window or input hook.
function Input.ClickAt(x, y, rightButton, requestedFrames) end

---Returns whether a synthetic click started by Input.ClickAt is still between its button-down and button-up messages.
---This does not report physical mouse clicks and does not prove that the game UI accepted a click.
---@return boolean active
function Input.IsClicked() end

---Flight permission results returned by Movement.GetFlightPermission.
---The game also returns 7, whose meaning is not verified.
---@class Api.Movement.FlightPermission
---@field CanFly integer # Flight is allowed (0).
---@field AreaNoFlight integer # Mounted, but the area the player stands in forbids flight, whatever the zone allows. World.GetContext().FlyingDisabled also tells this on foot.
---@field Dismounting integer # A UIState check is true.
---@field NotMounted integer # The character is not mounted.
---@field ZoneNoFlight integer # Mounted, but this zone does not allow flight.
---@field IncompleteFlyQuest integer # The mount's flying unlock quest is incomplete.
---@field NoPlayerOrMount integer # The game has no player or mount for this check.

---Local player movement state and commands. Reads and commands need a loaded
---character; reads return nil otherwise. Commands return `submitted, status`
---(Submitted, Unavailable or NativeFault) and raise for non-finite coordinates.
---@class Api.Movement
---@field FlightPermission Api.Movement.FlightPermission
---@type Api.Movement
Movement = {}

---@return boolean? walking # Slow walking mode.
function Movement.IsWalking() end

---@return boolean? active # Auto-run movement mode.
function Movement.IsAutoRun() end

---@return integer? status # A FlightPermission value, or an unnamed game code.
function Movement.GetFlightPermission() end

---Steers toward a world position through the game's follow mode, in a straight line
---without pathfinding (Navigation finds paths). The game controls facing and speed and
---stops at its arrival radius.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
---@return string status
function Movement.MoveTo(x, y, z) end

---Ends programmatic movement (follow, auto-run or landing) without a chat message.
---@return boolean submitted
---@return string status
function Movement.Stop() end

---Descends from flight. Does not dive from the water surface.
---@return boolean submitted
---@return string status
function Movement.Land() end

---Summons a mount on foot, as the navigation follower does: `mountId` when the game
---allows it, else a random unlocked mount no larger than the company chocobo (mounted
---hitbox radius for the player's race), so the rider fits where the chocobo fits. Unlike Mount Roulette
---it never picks a wide mount. The mount appears after the cast; check Player.HasCondition("Mounted").
---@param mountId? integer Mount sheet row, 0 to 65535; 0 or nil for the random choice. Raises otherwise.
---@return boolean submitted # False where mounts are not allowed, when mounted or when no mount is usable.
---@return string status
function Movement.Mount(mountId) end

---Starts or ends auto-run. False ends auto-run only; follow and landing keep running.
---@param enabled boolean True starts auto-run. Raises for a non-boolean.
---@return boolean submitted
---@return string status
function Movement.SetAutoRun(enabled) end

---@param walking boolean True for slow walking. Raises for a non-boolean.
---@return boolean submitted
---@return string status
function Movement.SetWalking(walking) end

---Faces the local player toward a world position.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
---@return string status
function Movement.SetFacing(x, y, z) end

---Faces the local player toward a heading in radians: 0 is north (-Z), pi/2 east (+X),
---pi or -pi south, -pi/2 west. API-Lib, on top of SetFacing and the player position.
---@param angle number Any finite value.
---@return boolean submitted
---@return string status
function Movement.SetRotation(angle) end

---Camera.ControlMode values (the game's CameraControlMode).
---@class Api.Camera.ControlMode
---@field FirstPerson integer # 0
---@field ThirdPersonLegacy integer # 1. Legacy controls; the game keeps the camera behind the character itself.
---@field ThirdPersonFixed integer # 2. Standard controls; the only mode where SetDirection works.
---@field LockonFirstPerson integer # 3
---@field FirstPersonUnk integer # 4
---@field LockonThirdPerson integer # 5
---@field LockonUnk6 integer # 6

---The ordinary gameplay camera. Reads return nil while a cutscene, lobby, spectator or
---aiming camera is active, or without a loaded character. Distances are yalms, angles
---radians. The commands change only the client view, the same as mouse input; limits
---beyond the game's own are opt-in Modifications.
---
---Heading: DirH points from the player to the camera in the entity Rotation convention
---(forward = (sin h, 0, cos h)), so the camera is behind the player when
---heading = player Rotation + pi. Pitch is negative while looking down.
---@class Api.Camera
---@field ControlMode Api.Camera.ControlMode
---@type Api.Camera
Camera = {}

---@return number? distance # Target zoom; the view eases toward it.
---@return number? minimum
---@return number? maximum
function Camera.GetZoom() end

---@return number? fov # Target field of view in radians.
---@return number? minimum
---@return number? maximum
function Camera.GetFoV() end

---@return number? heading # Radians, -pi to pi.
---@return number? pitch # Radians.
---@return integer? controlMode # A Camera.ControlMode value.
function Camera.GetDirection() end

---Sets the target zoom once; the game eases the view toward it and mouse-wheel zoom keeps
---working. Rejected outside the current limits.
---@param distance number
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Camera.SetZoom(distance) end

---Turns the camera once. Works only in Camera.ControlMode.ThirdPersonFixed (standard
---controls); other modes report Unavailable. Native navigation already keeps the camera
---behind the player while it follows a path.
---@param heading number Radians; wrapped to -pi..pi.
---@param pitch? number Radians; nil keeps the current pitch. Clamped to the current pitch limits.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Camera.SetDirection(heading, pitch) end


---Changes to game state. Each modification has a getter and a setter: Set with values
---turns it on (or updates it), Set with no values turns it off and restores the game's own
---values. Get returns the game's current values, whether the modification is on or off.
---NoMisdirection is on by default (every Lua load turns it on); every other modification is
---opt-in: off by default, and on until a Set call turns it off or until a Lua reload, DLL
---unload or authentication loss, which also restore the game's values. While on, a
---modification is reapplied every update when the game resets it (for example the zoom limit
---on a zone change). A UI that offers a modification must explain it and its risk in a tooltip.
---@class Api.Modifications
---@type Api.Modifications
Modifications = {}

---@return number? minimum # Current zoom limits of the gameplay camera in yalms; nil while another camera is active.
---@return number? maximum
function Modifications.GetCameraZoomLimits() end

---Sets the camera zoom limits; mouse-wheel zoom keeps working inside them. No values: off,
---which returns to the profile's maximum camera zoom when the user set one.
---Raises unless both are from 0.1 to 500 and minimum < maximum. Only 25 was tested live.
---@param minimum? number
---@param maximum? number
---@return boolean submitted
---@return string status Submitted or NativeFault.
function Modifications.SetCameraZoomLimits(minimum, maximum) end

---@return number? fov # Current field of view of the gameplay camera in radians; nil while another camera is active.
function Modifications.GetCameraFoV() end

---Sets the camera field of view and widens the game's FoV limits to include it. No value: off.
---Raises unless 0.35 <= fov <= 1.75. Not tested live.
---@param fov? number
---@return boolean submitted
---@return string status Submitted or NativeFault.
function Modifications.SetCameraFoV(fov) end

---@return number? minimum # Current pitch limits of the gameplay camera in radians; nil while another camera is active.
---@return number? maximum
function Modifications.GetCameraPitchLimits() end

---Sets how far the camera can tilt down (minimum) and up (maximum). No values: off.
---Raises unless -1.55 <= minimum < maximum <= 1.55. Not tested live.
---@param minimum? number
---@param maximum? number
---@return boolean submitted
---@return string status Submitted or NativeFault.
function Modifications.SetCameraPitchLimits(minimum, maximum) end

---@return number scale # The scale in effect; 1 while off.
---@return number? runSpeed # The game's current run speed (BaseMoveSpeed) in yalms per second, including the scale; nil without a loaded character.
function Modifications.GetMovementSpeed() end

---Scales running, walking, backpedal and flight speed; 1 is normal and sprint still applies on
---top. Swimming and diving are not changed. No value: off. Raises unless 0.1 <= scale <= 5.
---Visible to the server: position updates show the changed speed, which breaks the game's
---terms of service and can lead to action against the account.
---@param scale? number
---@return boolean submitted
---@return string status Submitted or NativeFault.
function Modifications.SetMovementSpeed(scale) end

---@return boolean enabled # True while NoKnockback is on.
function Modifications.GetNoKnockback() end

---Keeps the local player in place on knockbacks, draw-ins and launches into the air. Other
---characters' knockbacks are not animated either. false or nil: off. Unavailable on a game build
---whose code differs. Visible to the server: the player stays where the game expects it to be
---moved, which breaks the game's terms of service and can lead to action against the account.
---@param enabled? boolean Raises unless a boolean or nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Modifications.SetNoKnockback(enabled) end

---@return boolean enabled # True while NoFloorFall is on.
function Modifications.GetNoFloorFall() end

---Keeps the local player standing on floor that a duty opens under it (The Interphos tiles).
---Leaving the arena still kills: the server checks that. Navigation still follows the floor the
---duty opens. false or nil: off. Visible to the server: the player stands where the game expects
---it to fall, which breaks the game's terms of service and can lead to action against the account.
---@param enabled? boolean Raises unless a boolean or nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Modifications.SetNoFloorFall(enabled) end

---@return boolean enabled # True while NoMisdirection is on (on by default).
function Modifications.GetNoMisdirection() end

---Keeps Temporary Misdirection (and the statuses that share its handler) from stopping the
---local player's movement and from forcing it along the status heading; the status, its timer
---and its arrow stay. On by default: every Lua load turns it on again. false or nil: off for
---this Lua session. Unavailable on a game build whose code differs. Visible to the server: the
---player moves where the game expects it to be turned, which breaks the game's terms of service
---and can lead to action against the account.
---@param enabled? boolean Raises unless a boolean or nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Modifications.SetNoMisdirection(enabled) end

---Moves the local player to a world position in the current zone through the game's
---GameObject.SetPosition. Find a ground height first (World.Raycast). Submitted confirms the
---local call only; the server may move the player back. Visible to the server: jumps through
---walls or across large distances break the game's terms of service and can lead to action
---against the account.
---@param x number
---@param y number
---@param z number Each a finite world coordinate within +-100000; raises otherwise.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Modifications.SetPlayerPosition(x, y, z) end

---Game object kinds; numeric values come from the native game enum table.
---@class Api.ObjectKind
---@field None integer
---@field Pc integer
---@field BattleNpc integer
---@field EventNpc integer
---@field Treasure integer
---@field Aetheryte integer
---@field GatheringPoint integer
---@field EventObj integer
---@field Mount integer
---@field Companion integer
---@field Retainer integer
---@field AreaObject integer
---@field HousingEventObject integer
---@field Cutscene integer
---@field MjiObject integer
---@field Ornament integer
---@field CardStand integer
---@field FollowMount integer

---@type Api.ObjectKind
ObjectKind = {}

---Names indexed by the matching ObjectKind numeric values.
---@type table<integer, string>
ObjectKindNames = {}

---Action identifiers used by cast data; numeric values come from the native game enum table.
---@class Api.ActionType
---@field None integer
---@field Action integer
---@field Item integer
---@field EventItem integer
---@field EventAction integer
---@field GeneralAction integer
---@field BuddyAction integer
---@field MainCommand integer
---@field Companion integer
---@field CraftAction integer
---@field Unk10 integer
---@field PetAction integer
---@field Unk12 integer
---@field Mount integer
---@field PvPAction integer
---@field FieldMarker integer
---@field ChocoboRaceAbility integer
---@field ChocoboRaceItem integer
---@field Unk18 integer
---@field BgcArmyAction integer
---@field Ornament integer

---@type Api.ActionType
ActionType = {}

---Names indexed by the matching ActionType numeric values.
---@type table<integer, string>
ActionTypeNames = {}

---Language variants for GUI.GetIconTextureEx. None uses the base icon.
---@class Api.TextureLanguage
---@field None 0
---@field HQ 1
---@field JA 2
---@field EN 3
---@field DE 4
---@field FR 5
---@field CHS 6
---@field CHT 7
---@field KO 8
---@field TC 9
---@type Api.TextureLanguage
TextureLanguage = {}

---Names indexed by TextureLanguage values.
---@type table<integer, string>
TextureLanguageNames = {}
---Fields accepted by ActionQuery:Add. Values match ActionValue.
---@class Api.ActionValue
---@field ActionId 1 # Base action ID.
---@field ActionType 2 # ActionType value.
---@field AdjustedId 3 # Trait-adjusted action ID.
---@field SpellId 4 # Resolved spell ID.
---@field CooldownGroup 5 # Recast group ID.
---@field CurrentCharges 6 # Current action charges.
---@field MaxCharges 7 # Maximum action charges.
---@field AdjustedCastTime 8 # Adjusted cast time in milliseconds.
---@field AdjustedCooldown 9 # Adjusted recast time in milliseconds.
---@field CooldownElapsed 10 # Elapsed recast time in milliseconds.
---@field IsOnCooldown 11 # Whether the action is on cooldown.
---@field IsHighlighted 12 # Whether the action is highlighted on a hotbar.
---@field IsGroundTargeted 13 # Whether the action is in ground-targeting mode.
---@field IsInRange 14 # Whether the current target is in range.
---@field UseStatus 15 # The game's usability code for the query target; 0 means usable.
---@field IsUsable 16 # UseStatus is 0 for the query target: the action can be used now.

---@type Api.ActionValue
ActionValue = {}

---A read-only handle to one action type and ID. Every value of one action lives here.
---The handle stays valid until Lua unloads, so keep it instead of calling Actions.GetAction
---again; the same type and ID always return the same handle. Live values are read once per
---Lua frame and are nil while no character is loaded.
---@class Api.Action
---@field ActionId integer? # Action ID, as passed to Actions.GetAction.
---@field ActionType integer? # An ActionType value.
---@field Name string? # From the type's Data.bin sheet (Action, Item, GeneralAction, CraftAction, PetAction); nil for other types.
---@field IconId integer? # From the same sheet as Name.
---@field Cost integer? # Action cost.
---@field AdjustedId integer? # Trait-adjusted action ID; the ID the game shows after an upgrade trait.
---@field SpellId integer? # The Action sheet row the game resolves for this type and ID. Equal to ActionId for ActionType.Action; differs for types such as GeneralAction.
---@field CooldownGroup integer? # Recast group ID.
---@field CurrentCharges integer? # 1 for an action without a recast group for the current job, and for an ID without a sheet row.
---@field MaxCharges integer? # As CurrentCharges.
---@field AdjustedCastTime integer? # Milliseconds.
---@field AdjustedCooldown integer? # Milliseconds.
---@field CooldownElapsed integer? # Milliseconds.
---@field IsOnCooldown boolean?
---@field IsHighlighted boolean? # Highlighted on a hotbar.
---@field IsGroundTargeted boolean? # In ground-targeting mode.
---@field IsInRange boolean? # The current target is in range.
local ApiAction = {}

---Returns the game's usability code: 0 means usable; nil when unavailable. Range and line of
---sight are not part of it (IsInRange, GetInRangeOrLoS).
---@param target? integer|Api.Entity Game object ID or Entity; only a few actions check it.
---@return integer? status
function ApiAction:GetUseStatus(target) end

---Returns whether the action may target this object, such as an enemy for an attack.
---@param target? integer|Api.Entity Game object ID or Entity; nil means you.
---@return boolean? canUse # Nil when the object is missing or the handle is not ActionType.Action.
function ApiAction:CanUseOnTarget(target) end

---Checks range, facing and line of sight from source to target, as the game does before a cast.
---On yourself only range counts, so the result is 0.
---@param target integer|Api.Entity Game object ID or Entity.
---@param source? integer|Api.Entity Game object ID or Entity; nil means you.
---@return integer? status # 0 in range and in sight, 562 sight blocked, 565 not facing the target, 566 out of range (LogMessage rows). Nil when an object is missing or the handle is not ActionType.Action.
function ApiAction:GetInRangeOrLoS(target, source) end

---A reusable AND query over unique combat actions currently present on live hotbars.
---A query can hold at most 32 conditions. It starts without a target.
---@class Api.ActionQuery
local ActionQuery = {}

---Adds one condition. Use a field from ActionValue and a comparison from ValueCompare.
---Boolean fields accept Equal or NotEqual and require a boolean value. Other fields require an integer.
---CooldownGroup is signed; other numeric fields are unsigned. Raises for invalid fields, values, comparisons, or more than 32 conditions.
---@param field integer An ActionValue field.
---@param comparison integer A ValueCompare value.
---@param value boolean|integer
function ActionQuery:Add(field, comparison, value) end

---Removes every condition for one ActionValue field.
---@param field integer An ActionValue field.
function ActionQuery:Remove(field) end

---Removes all conditions from this query.
function ActionQuery:Clear() end

---Sets the target used by UseStatus and IsUsable conditions.
---@param target? integer|Api.Entity Game object ID or Entity; nil means no target.
function ActionQuery:SetTarget(target) end

---Returns the target used by UseStatus and IsUsable conditions.
---@return integer? targetId # Nil while no target is set.
function ActionQuery:GetTarget() end

---Returns the number of conditions, from zero through 32.
---@return integer count
function ActionQuery:GetConditionCount() end

---The active Blue Mage spell slots.
---@class Api.Actions.BlueMage
---@field SlotCount integer # Active spell slots.
local ActionBlueMage = {}

---Returns the Blue Mage spell ID in a slot: 0 for an empty slot, nil while no character is loaded.
---@param slot integer Slot from 1 to Actions.BlueMage.SlotCount.
---@return integer? actionId
function ActionBlueMage.GetSlot(slot) end

---Replaces the active Blue Mage spells, as a player as Blue Mage and out of combat. The
---server confirms later; read GetSlot. API-Lib helper.
---@param spells integer[] Action row IDs in slot order, up to SlotCount; the slots after the list become empty.
---@return boolean submitted
---@return string status Submitted, WrongJob, InCombat, NotLearned, Unavailable or NativeFault.
---@return integer? actionId The spell that is not learned.
---@raise string # For more than SlotCount entries, an ID that is no Blue Mage spell or a spell listed twice.
function ActionBlueMage.SetSpells(spells) end

---The current job's gauge. One reused handle: every property is nil unless the gauge
---belongs to one of the jobs named after it. Values are copied once per update. Field
---meanings are not all live verified; KinshipState is the
---raw byte because no game code splits it.
---@class Api.JobGauge
---@field ClassJobId integer? # ClassJob row of the current gauge.
---@field Oath integer? # Paladin.
---@field ConfiteorComboTimer integer? # Paladin, milliseconds.
---@field ConfiteorComboStep integer? # Paladin.
---@field Chakra integer? # Monk.
---@field BeastChakra1 integer? # Monk.
---@field BeastChakra2 integer? # Monk.
---@field BeastChakra3 integer? # Monk.
---@field OpoOpoFury integer? # Monk.
---@field RaptorFury integer? # Monk.
---@field CoeurlFury integer? # Monk.
---@field Nadi integer? # Monk.
---@field BlitzTimer integer? # Monk, milliseconds.
---@field Beast integer? # Warrior.
---@field LotdTimer integer? # Dragoon, milliseconds.
---@field LotdState integer? # Dragoon.
---@field EyeCount integer? # Dragoon.
---@field FirstmindsFocus integer? # Dragoon.
---@field SongTimer integer? # Bard, milliseconds.
---@field Repertoire integer? # Bard.
---@field SoulVoice integer? # Bard.
---@field RadiantFinaleCoda integer? # Bard.
---@field SongFlags integer? # Bard, raw bit field.
---@field LilyTimer integer? # White Mage, milliseconds.
---@field Lily integer? # White Mage.
---@field BloodLily integer? # White Mage.
---@field EnochianTimer integer? # Black Mage, milliseconds.
---@field AstralFire integer? # Black Mage.
---@field UmbralIce integer? # Black Mage.
---@field UmbralHearts integer? # Black Mage.
---@field Polyglot integer? # Black Mage.
---@field Enochian boolean? # Black Mage.
---@field Paradox boolean? # Black Mage.
---@field AstralSoul integer? # Black Mage.
---@field SummonTimer integer? # Summoner and Machinist, milliseconds.
---@field AttunementTimer integer? # Summoner, milliseconds.
---@field AttunementCount integer? # Summoner.
---@field AttunementType integer? # Summoner.
---@field AetherFlags integer? # Summoner, raw bit field.
---@field Aetherflow integer? # Scholar.
---@field Fairy integer? # Scholar.
---@field SeraphTimer integer? # Scholar, milliseconds.
---@field DismissedFairy integer? # Scholar.
---@field Ninki integer? # Ninja.
---@field Kazematoi integer? # Ninja.
---@field OverheatTimer integer? # Machinist, milliseconds.
---@field Heat integer? # Machinist.
---@field Battery integer? # Machinist.
---@field TimerActive integer? # Machinist.
---@field Blood integer? # Dark Knight.
---@field DarkArts integer? # Dark Knight.
---@field DarksideTimer integer? # Dark Knight, milliseconds.
---@field ShadowTimer integer? # Dark Knight, milliseconds.
---@field DeliriumStep integer? # Dark Knight.
---@field Card1 integer? # Astrologian.
---@field Card2 integer? # Astrologian.
---@field Card3 integer? # Astrologian.
---@field Card4 integer? # Astrologian.
---@field CurrentDraw integer? # Astrologian.
---@field Kaeshi integer? # Samurai.
---@field Kenki integer? # Samurai.
---@field Meditation integer? # Samurai.
---@field SenFlags integer? # Samurai, raw bit field.
---@field WhiteMana integer? # Red Mage.
---@field BlackMana integer? # Red Mage.
---@field ManaStacks integer? # Red Mage.
---@field Ammo integer? # Gunbreaker.
---@field MaxTimerDuration integer? # Gunbreaker, milliseconds.
---@field AmmoComboStep integer? # Gunbreaker.
---@field Feathers integer? # Dancer.
---@field Esprit integer? # Dancer.
---@field Step1 integer? # Dancer.
---@field Step2 integer? # Dancer.
---@field Step3 integer? # Dancer.
---@field Step4 integer? # Dancer.
---@field StepIndex integer? # Dancer.
---@field Soul integer? # Reaper.
---@field Shroud integer? # Reaper.
---@field EnshroudedTimer integer? # Reaper, milliseconds.
---@field LemureShroud integer? # Reaper.
---@field VoidShroud integer? # Reaper.
---@field AddersgallTimer integer? # Sage, milliseconds.
---@field Addersgall integer? # Sage.
---@field Addersting integer? # Sage.
---@field Eukrasia boolean? # Sage.
---@field RattlingCoil integer? # Viper.
---@field AnguineTribute integer? # Viper.
---@field SerpentOffering integer? # Viper.
---@field DreadCombo integer? # Viper.
---@field ReawakenedTimer integer? # Viper, milliseconds.
---@field SerpentComboState integer? # Viper.
---@field Palette integer? # Pictomancer.
---@field Paint integer? # Pictomancer.
---@field CanvasFlags integer? # Pictomancer, raw bit field.
---@field CreatureFlags integer? # Pictomancer, raw bit field.
---@field Tp integer? # Beastmaster.
---@field FamiliarTp integer? # Beastmaster.
---@field FamiliarTpAtLastUse integer? # Beastmaster.
---@field ActiveBattlehorn integer? # Beastmaster.
---@field InstinctualComboState integer? # Beastmaster.
---@field CurrentAffinity integer? # Beastmaster.
---@field ChainCount integer? # Beastmaster.
---@field KinshipState integer? # Beastmaster.
---@field InstinctState integer? # Beastmaster.
---@field NaturalInstinct integer? # Beastmaster.
---@field MasteredInstinct integer? # Beastmaster.

---@class Api.Actions.Beastmaster.PetListState
---@field None integer # Not requested in this session.
---@field Requested integer # Request sent; waiting for the server.
---@field Received integer # The unlock list is readable.

---Beastmaster pet list and selected pet slots (the gauge is Actions.GetGauge). The DLL copies each once
---per update, on first use. API-Lib adds single-slot edits and the unlocked list.
---@class Api.Actions.Beastmaster
---@field MaxPetId integer # Highest pet ID the game's unlock test accepts (56 in 7.56).
---@field SlotCount integer # Selected pet slots (3 in 7.56).
---@field PetListState Api.Actions.Beastmaster.PetListState
local ActionBeastmaster = {}

---@return integer? state # A PetListState value, or nil while the pet list is unreadable.
function ActionBeastmaster.GetPetListState() end

---@return integer? count # The game's unlocked pet counter; nil until the list is received.
function ActionBeastmaster.GetUnlockedPetCount() end

---Raises outside 1..MaxPetId.
---@param petId integer
---@return boolean? unlocked # Nil until the list is received.
function ActionBeastmaster.IsPetUnlocked(petId) end

---Returns the unlocked pet IDs in ascending order as a new table. API-Lib.
---@return integer[]? petIds # Nil until the list is received.
function ActionBeastmaster.GetUnlockedPets() end

---Raises outside 1..SlotCount.
---@param slot integer
---@return integer? petId # 0 for an empty slot; nil while unreadable.
function ActionBeastmaster.GetSelectedPet(slot) end

---Asks the server for the pet list. The game sends one request per session.
---@return boolean submitted
---@return string status # Submitted, Pending (already requested), Rejected (already received), Unavailable or NativeFault.
function ActionBeastmaster.RequestPetList() end

---Replaces all slots; 0 empties a slot. The pet list must be received. Raises for an ID
---outside 0..MaxPetId, a missing argument or a pet in two slots. The game writes the slots
---locally and sends them to the server.
---@param first integer
---@param second integer
---@param third integer
---@return boolean submitted
---@return string status # Submitted, Rejected (a locked pet, or the game refused), Unavailable or NativeFault.
function ActionBeastmaster.SetSelectedPets(first, second, third) end

---Puts a pet into one slot and keeps the others; a pet in another slot moves. API-Lib.
---@param slot integer # 1..SlotCount.
---@param petId integer # 1..MaxPetId.
---@return boolean submitted
---@return string status # As SetSelectedPets; Unavailable while the slots are unreadable.
function ActionBeastmaster.SetSelectedPet(slot, petId) end

---Empties one slot and keeps the others. API-Lib.
---@param slot integer # 1..SlotCount.
---@return boolean submitted
---@return string status # As SetSelectedPets; Unavailable while the slots are unreadable.
function ActionBeastmaster.ClearSelectedPet(slot) end

---The live action API. Values of one action are on its handle (Actions.GetAction); this table
---holds the handle lookups, hotbar queries, commands and player-wide action state. Native
---members are read-only to addons; API-Lib adds GetActionData.
---@class Api.Actions
---@field BlueMage Api.Actions.BlueMage
---@field Beastmaster Api.Actions.Beastmaster
---@field GaugeFields table<integer, string[]> # Api.JobGauge property names per ClassJob row, in game order. Static.
---@type Api.Actions
Actions = {}

---Returns the action handle for a nonzero action type and ID.
---Returns nil for zero IDs.
---@param actionType integer An ActionType value.
---@param actionId integer Unsigned action ID from 1 through 4294967295.
---@return Api.Action? action
function Actions.GetAction(actionType, actionId) end

---Creates an empty reusable ActionQuery.
---@return Api.ActionQuery query
function Actions.CreateQuery() end

---Use directly in a for loop to visit matching actions without a result array.
---for action in Actions.Iterate(query) do ... end
---Visits unique combat actions on live hotbars, at most 288. Conditions are ANDed and checked cheapest first.
---Raises if query is not from the current Action manager.
---@param query Api.ActionQuery
---@return fun(...): Api.Action? iterator
function Actions.Iterate(query) end

---Use directly in a for loop to visit unique action IDs on live hotbars.
---for index, actionId in Actions.GetHotbarActions() do ... end
---The 1-based index is the position in the unique hotbar action list, not a hotbar slot.
---@return fun(...): integer?, integer? iterator
function Actions.GetHotbarActions() end

---Uses an action. Without a target the game chooses: actions that can target you or need no
---target go on you. Items use any inventory slot that holds them. ActionType.MainCommand
---opens no window: use GameGUI.RunMainCommand.
---@param actionType integer An ActionType value.
---@param actionId integer Action ID.
---@param target? integer|Api.Entity Game object ID or Entity; nil lets the game choose (you, where the action allows it).
---@param extraParam? integer The game's extra number of the action, such as a map's place for Decipher; default 0.
---@return boolean submitted
---@return string status Submitted, Rejected or Unavailable.
function Actions.Use(actionType, actionId, target, extraParam) end

---Plays the press animation on hotbar slots (hotbars 1 to 10) that hold the action, also
---through its trait upgrade. Does not use it; cross hotbars are not pulsed. Actions.Use does
---this by itself inside a running MinionCore routine, and for actions (ActionType 1) of any
---addon while the player's streamer mode is on.
---@param actionId integer
---@return boolean pulsed True when a visible hotbar holds the action.
function Actions.PulseHotbarAction(actionId) end

---One action of a job kit. Read-only.
---@class Api.JobKitAction
---@field actionId integer
---@field name string
---@field iconId integer
---@field classJobId integer # The row's ClassJob: the job, its base class, or a role action's value. Follow-ups carry the kit's job.
---@field level integer # ClassJobLevel.
---@field category integer # ActionCategory row: 2 spell, 3 weaponskill, 4 ability.
---@field isRoleAction boolean
---@field isPvP boolean
---@field isFollowUp boolean # An action the game offers only in a job state (ActionIndirection), such as Paradox, Verflare or the Dancer steps. Pet actions are not listed.
---@field followUpOf integer # The kit button the game puts the follow-up on; 0 for a button of its own (the Dancer steps) and for other actions.
---@field comboFrom integer # Action that must come directly before this one; 0 when none.
---@field comboNext integer[] # Kit actions that follow this one in a combo.
---@field cooldownGroup integer
---@field additionalCooldownGroup integer
---@field maxCharges integer
---@field castSeconds number
---@field recastSeconds number # Base recast before speed stats.
---@field range integer # Yalms; -1 is the weapon's auto-attack range.
---@field effectRange integer
---@field castType integer # 1 single target; other values are area shapes.
---@field targetArea boolean # Ground-targeted.
---@field canTargetSelf boolean
---@field canTargetParty boolean
---@field canTargetHostile boolean
---@field canTargetAlly boolean
---@field primaryCostType integer
---@field primaryCostValue integer
---@field statusGainSelf integer # Status the action grants its user; 0 when none.
---@field tags string[] # gcd when recast group 58 is cooldownGroup or additionalCooldownGroup, else ogcd. Sheet tags only: gcd, ogcd, spell, weaponskill, ability, role, pvp, followUp, aoe, groundTarget, charges, comboStep, comboStarter, selfBuff, targetsSelf, targetsParty, targetsHostile.

---The actions of a job with their tags, sorted by level: job, base class and role actions and
---follow-ups such as Paradox, including ones not unlocked yet. API-Lib. Live values such as
---trait upgrades are on the action handle (Actions.GetAction(...).AdjustedId).
---@param classJobId? integer ClassJob row ID; defaults to the current job.
---@param pvp? boolean PvP actions instead of PvE.
---@return Api.JobKitAction[]? kit Nil while no character is loaded and no job was given. Raises when Data.bin is unavailable.
function Actions.GetJobKit(classJobId, pvp) end

---One action of a job kit by action ID. API-Lib.
---@param actionId integer
---@param classJobId? integer ClassJob row ID; defaults to the current job.
---@param pvp? boolean
---@return Api.JobKitAction? action Nil when the kit does not list the action.
function Actions.GetJobKitAction(actionId, classJobId, pvp) end

---Uses an action at a world position.
---@param actionType integer An ActionType value.
---@param actionId integer Action ID.
---@param x number World X coordinate.
---@param y number World Y coordinate.
---@param z number World Z coordinate.
---@param target? integer|Api.Entity Game object ID or Entity; nil lets the game choose (you, where the action allows it).
---@return boolean submitted
---@return string status Submitted, Rejected or Unavailable.
function Actions.UseOnGround(actionType, actionId, x, y, z, target) end

---Returns whether the queued action is ready to execute, or nil when the ActionManager is unavailable.
---@return boolean? ready
function Actions.IsQueuedReady() end

---Returns cooldown details for a recast group, or nothing when the detail is unavailable. Times are milliseconds.
---The index is the game's 0-based one: the Action sheet's CooldownGroup (as in
---Actions.GetJobKit) minus 1, so the GCD (sheet group 58) is 57. Combat.ToRecastIndex converts.
---@param group integer Recast group 0x00 through 0x4F, or duty slot 0x50 through 0x56.
---@return boolean? active
---@return integer? elapsedMs
---@return integer? totalMs
---@return integer? actionId
function Actions.GetCooldownGroupDetail(group) end

---Returns the active combo timer in seconds and action ID, or nothing when unavailable.
---@return number? timerSeconds
---@return integer? actionId
function Actions.GetCombo() end

---The local player's last action whose effect the game received: a finished cast or an
---instant, whether it hit or not. Kept by the DLL for every action, no subscription needed.
---@return integer? actionType # ActionType value; nothing before the first action.
---@return integer? actionId
---@return number? secondsAgo
function Actions.GetLastUsed() end

---Returns the remaining animation lock in seconds, or nil when unavailable.
---@return number? seconds
function Actions.GetAnimationLock() end

---Returns the queued action. queued is false when nothing is queued; nothing is returned when unavailable.
---@return boolean? queued
---@return integer? actionType An ActionType value.
---@return integer? actionId
---@return integer? targetId
function Actions.GetQueued() end

---The current job's gauge handle, the same one on every call, or nil while the job has no
---gauge (base classes) or no character is loaded. Read values by name: gauge.SoulVoice.
---@return Api.JobGauge? gauge
function Actions.GetGauge() end

---@class Api.LimitBreak
---@field Level integer # Full bars: the limit break you can use now, 0 to Bars.
---@field Bars integer # Bars the gauge has: 1 in a light party, up to 3.
---@field Units integer # Filled units over all bars.
---@field UnitsPerBar integer
---@field IsPvP boolean # Your own PvP gauge instead of the party's.

---The limit gauge, a new table each call. Use a limit break with
---Actions.Use(ActionType.GeneralAction, 3, target).
---@return Api.LimitBreak? gauge Nil without a gauge, as when alone.
function Actions.GetLimitBreak() end

---Returns the duty action ID for a slot, or nil when unavailable or past the current duty's slots.
---@param slot integer Duty action slot, 1 and up (normally 1 or 2).
---@return integer? actionId
function Actions.GetDutyActionId(slot) end

---Uses left and the most uses of the duty action in a slot (In from the Cold's Medical
---Kit: 9 of 99), as the Duty Action bar shows them. Nil, nil while the slot holds no action.
---@param slot integer Duty action slot, 1 or 2. Raises outside 1 and 2.
---@return integer? current Uses left.
---@return integer? max The most uses; 0 for an action without limited uses.
function Actions.GetDutyActionCharges(slot) end

---Attempts to cancel the current cast.
---@return boolean submitted
---@return string status Submitted or Unavailable.
function Actions.CancelCast() end

---Returns cached static data for an action. API-Lib helper.
---Action, CraftAction, and PetAction handles use their matching sheet; other action types return nil.
---For a PetAction row, pass its Action field to GameData.GetCachedRow("Action", id) for combat action data.
---@raise string # When the required sheet is unavailable.
---@param action Api.Action
---@return Api.GameData.CachedRow? row Immutable sheet row, or nil for other action types or a missing row.
function Actions.GetActionData(action) end


---Character movement states; numeric values come from the native game enum table.
---@class Api.MovementState
---@field Walking integer
---@field Flying integer
---@field Diving integer
---@field Spectating integer

---@type Api.MovementState
MovementState = {}

---Names indexed by the matching MovementState numeric values.
---@type table<integer, string>
MovementStateNames = {}

---Character target types; numeric values come from the native game enum table.
---@class Api.TargetType
---@field NonPartyPc integer
---@field Party integer
---@field Alliance integer
---@field Pet integer
---@field Enemy integer
---@field Minion integer
---@field Object integer

---@type Api.TargetType
TargetType = {}

---Names indexed by the matching TargetType numeric values.
---@type table<integer, string>
TargetTypeNames = {}

---Game object subtypes; numeric values come from the native game enum table.
---@class Api.ObjectType
---@field None integer
---@field NpcPart integer
---@field Pet integer
---@field Companion integer
---@field Player integer
---@field Enemy integer
---@field RaceChocobo integer
---@field LovmMinion integer
---@field NpcPartyMember integer
---@field UnknownMinionType integer

---@type Api.ObjectType
ObjectType = {}

---Names indexed by the matching ObjectType numeric values.
---@type table<integer, string>
ObjectTypeNames = {}

---Character modes; numeric values come from the native game enum table.
---@class Api.CharacterMode
---@field None integer
---@field Normal integer
---@field Dead integer
---@field EmoteLoop integer
---@field Mounted integer
---@field Crafting integer
---@field Gathering integer
---@field MateriaAttach integer
---@field AnimLock integer
---@field Carrying integer
---@field RidingPillion integer
---@field InPositionLoop integer
---@field RaceChocobo integer
---@field TripleTriad integer
---@field Lovm integer
---@field CustomMatch integer
---@field Performance integer

---@type Api.CharacterMode
CharacterMode = {}

---Names indexed by the matching CharacterMode numeric values.
---@type table<integer, string>
CharacterModeNames = {}

---Target relationship categories; numeric values come from the native game enum table.
---@class Api.TargetCategory
---@field Self integer
---@field Party integer
---@field Alliance integer
---@field Enemy integer
---@field Friendly integer
---@field OwnPet integer
---@field PartyPet integer
---@field UnkPVP integer

---@type Api.TargetCategory
TargetCategory = {}

---Names indexed by the matching TargetCategory numeric values.
---@type table<integer, string>
TargetCategoryNames = {}

---Static status categories; numeric values come from the native game enum table.
---@class Api.StatusCategory
---@field Beneficial integer
---@field Detrimental integer
---@field Special integer

---@type Api.StatusCategory
StatusCategory = {}

---Names indexed by the matching StatusCategory numeric values.
---@type table<integer, string>
StatusCategoryNames = {}

---Static action cast shapes; numeric values come from the native game enum table.
---@class Api.CastType
---@field Single integer
---@field AoE integer
---@field Ground integer
---@field Self integer

---@type Api.CastType
CastType = {}

---Names indexed by the matching CastType numeric values.
---@type table<integer, string>
CastTypeNames = {}

---Static Action sheet category values; numeric values come from the native game enum table.
---@class Api.ActionCategory
---@field AutoAttack integer
---@field WeaponSkill integer
---@field Spell integer
---@field Ability integer
---@field Item integer
---@field KeyItem integer
---@field Limit integer
---@field Sprint integer
---@field PvP integer

---@type Api.ActionCategory
ActionCategory = {}

---Names indexed by the matching ActionCategory numeric values.
---@type table<integer, string>
ActionCategoryNames = {}

---Static action category-type values; numeric values come from the native game enum table.
---@class Api.ActionCategoryType
---@field AutoAttack integer
---@field Weaponskill integer
---@field Spell integer
---@field Ability integer
---@field Item integer
---@field GeneralAction integer
---@field BuddyAction integer
---@field MainCommand integer
---@field CompanionAction integer
---@field CraftAction integer
---@field FieldMarker integer
---@field Mount integer
---@field SpecialAction integer
---@field LimitBreak integer
---@field PvPAction integer

---@type Api.ActionCategoryType
ActionCategoryType = {}

---Names indexed by the matching ActionCategoryType numeric values.
---@type table<integer, string>
ActionCategoryTypeNames = {}
---Fields accepted by EntityQuery:Add.
---@class Api.EntityValue
---@field ObjectId integer
---@field EntityId integer
---@field ObjectKind integer
---@field ObjectType integer
---@field TargetType integer
---@field ObjectIndex integer
---@field BaseId integer
---@field OwnerId integer
---@field AccountId integer
---@field ContentId integer # Filter with an exact decimal string.
---@field HomeWorldId integer
---@field LayoutId integer
---@field Distance3D integer # 3D distance from the local player, in world units.
---@field PositionX integer
---@field PositionY integer
---@field PositionZ integer
---@field Rotation integer
---@field IsMoving integer
---@field Hp integer
---@field HpPercent integer # Current HP as a percentage.
---@field Mp integer
---@field MpPercent integer # Current MP as a percentage.
---@field GatheringPoints integer
---@field GatheringPercent integer # Current gathering points as a percentage.
---@field CraftingPoints integer
---@field CraftingPercent integer # Current crafting points as a percentage.
---@field IsHostile integer
---@field InCombat integer
---@field ShieldValue integer
---@field CombatTagType integer
---@field CombatTaggerId integer
---@field IsTargetable integer
---@field TargetId integer
---@field SoftTargetId integer
---@field CharacterMode integer
---@field MovementState integer
---@field IsJumping integer
---@field Height integer
---@field HitboxRadius integer
---@field IconId integer
---@field MountId integer
---@field ClassJobId integer
---@field Level integer
---@field CurrentWorldId integer
---@field Battalion integer
---@field Role integer
---@field TransformationId integer
---@field OnlineStatus integer
---@field ClaimedById integer
---@field FateId integer
---@field EventId integer
---@field EventState integer
---@field TargetCategory integer
---@field Enmity integer
---@field IsOnScreen integer
---@field IsCasting integer
---@field CastActionId integer
---@field CastActionType integer
---@field CastTargetId integer
---@field CastProgress integer # Current cast progress.
---@field CastInterruptible integer
---@field HasStatus integer # Status ID to require; use ValueCompare.Equal.
---@field MissingStatus integer # Status ID to exclude; use ValueCompare.Equal.
---@field NameId integer # BNpcName row ID of a battle NPC; 0 for other kinds.

---@type Api.EntityValue
EntityValue = {}

---Comparisons accepted by EntityQuery:Add.
---@class Api.ValueCompare
---@field Equal 1
---@field NotEqual 2
---@field Less 3
---@field LessOrEqual 4
---@field Greater 5
---@field GreaterOrEqual 6

---@type Api.ValueCompare
ValueCompare = {}
---A DLL-owned handle to a game object observed in the current Lua frame.
---A handle you keep goes stale when the object disappears: IsValid is then false and every
---property, ObjectId included, is nil. Keep the ObjectId yourself to find the object again.
---Every property is nil while the handle does not resolve or the value is unavailable.
---A handle can stay in the Entities list while its properties read nil for one update, for
---example when the object could not be read safely; guard string and number use accordingly.
---@class Api.Entity
---@field IsValid boolean # True while the object still exists. The only check for a kept handle, because its ObjectId is nil once stale.
---@field Name string?
---@field ObjectId integer? # 64-bit game object ID; exact in Lua.
---@field ObjectKind integer? # ObjectKind value.
---@field ObjectType integer? # ObjectType value.
---@field TargetType integer? # TargetType value.
---@field ObjectIndex integer? # Game object-list index.
---@field BaseId integer? # Base data ID.
---@field OwnerId integer?
---@field AccountId integer?
---@field ContentId string? # Exact decimal content ID; nil for entities without one.
---@field HomeWorldId integer? # World row ID.
---@field CurrentWorldId integer? # World row ID.
---@field ClassJobId integer? # ClassJob row ID.
---@field Level integer?
---@field Battalion integer?
---@field Role integer?
---@field TransformationId integer?
---@field ModelId integer? # ModelChara row a character shows (its override while one is set); 0 for players and other kinds.
---@field NameId integer? # BNpcName row ID of a battle NPC (legacy quest data names enemies by it); 0 for other kinds.
---@field OnlineStatus integer?
---@field LayoutId integer?
---@field MountId integer?
---@field IconId integer?
---@field Rotation number? # World heading in radians.
---@field Height number? # Visual height in world units.
---@field HitboxRadius number?
---@field MovementState integer? # MovementState value.
---@field IsMoving boolean? # The last two usable position samples show movement.
---@field IsJumping boolean?
---@field Hp integer?
---@field MaxHp integer?
---@field Mp integer?
---@field MaxMp integer?
---@field GatheringPoints integer?
---@field MaxGatheringPoints integer?
---@field CraftingPoints integer?
---@field MaxCraftingPoints integer?
---@field ShieldValue integer?
---@field IsHostile boolean?
---@field InCombat boolean?
---@field CombatTagType integer?
---@field CombatTaggerId integer?
---@field Enmity integer? # Your enmity on this entity, from Entities.PlayerEnmity.
---@field IsTargetable boolean?
---@field TargetId integer? # Character target ID.
---@field SoftTargetId integer?
---@field ClaimedById integer?
---@field TargetCategory integer? # TargetCategory value.
---@field CharacterMode integer? # CharacterMode value.
---@field CharacterModeParam integer?
---@field IsCasting boolean?
---@field CastResponseActionId integer?
---@field CastResponseActionType integer?
---@field CastResponseFlags integer?
---@field StatusCount integer? # Number of nonempty statuses, 0 through 60.
---@field FateId integer?
---@field EventId integer? # The object's event handler: EventHandlerContent in the high 16 bits, its row in the low 16 (0x80030004: the instance content director of InstanceContent 4, Sastasha); 0 for none.
---@field EventState integer?
---@field NamePlateIconId integer? # Icon over the name, 0 without one. An NPC's quest marker is a row of the EventIconType sheet: NpcIconAvailable + 1 to IconRange, or NpcIconInvalid + 1 to IconRange while you do not qualify (71221 a side quest, 71201 the main scenario, 71341 a feature quest).
---@field IsVisible boolean? # The game draws the object (its render flags are 0); an enemy can be present and targetable-off yet hidden.
---@field TreasureState integer? # Coffer state of an ObjectKind.Treasure object: 0 unopened, 1 opening, 2 opened, 3 changing, 4 fading out, 5 faded out. Nil for other objects.
---@field IsOnScreen boolean?
local EntityHandle = {}

---Returns the world position, or nothing while the handle is invalid.
---@return number? x
---@return number? y
---@return number? z
function EntityHandle:GetPosition() end

---Returns position change per second in world units, or nothing while the handle is invalid.
---@return number? x
---@return number? y
---@return number? z
function EntityHandle:GetMovementVelocity() end

---Returns the normalized movement direction, or nothing while the handle is invalid.
---@return number? x
---@return number? y
---@return number? z
function EntityHandle:GetMovementDirection() end

---Returns the active cast observation, or nothing when none is available.
---Times are seconds and target coordinates are world-space values.
---@return boolean? casting
---@return integer? actionId
---@return integer? actionType An ActionType value.
---@return integer? targetId Full 64-bit game object ID.
---@return number? elapsedSeconds
---@return number? totalSeconds
---@return boolean? interruptible
---@return number? targetX
---@return number? targetY
---@return number? targetZ
function EntityHandle:GetCastInfo() end

---Returns the active cast target location, or nothing when unavailable.
---@return number? x
---@return number? y
---@return number? z
function EntityHandle:GetCastTargetLocation() end

---Returns zero to 32 cast response target IDs as separate Lua results, not a table.
---@return integer ... Target object IDs.
function EntityHandle:GetCastResponseTargetIds() end

---Whether nothing blocks the game's sight test from `viewer` to this object: the test the
---game runs before an action ("sight blocked", LogMessage 562), a ray from 2 yalms above the
---viewer's position to 2 yalms above this object's. Bushes, fences and other objects spells
---pass do not block it. Cached per frame for the last four viewers.
---@param viewer? integer|Api.Entity Object ID or Entity; nil means you.
---@return boolean? inSight # Nil while either object is missing or the handle is invalid.
function EntityHandle:IsInLineOfSight(viewer) end

---Returns whether this entity currently has the given status, or nil while the handle is invalid.
---@param statusId integer Status row ID from 0 through 65535.
---@return boolean? present
function EntityHandle:HasStatus(statusId) end

---The animation a character plays in one of its 14 timeline slots (ActionTimeline row IDs).
---Slot 0 is the base animation (idle, movement, a cast's stance); others overlay it.
---@param slot integer 0 to 13.
---@return integer? playing # 0 while the slot plays nothing; nil for another kind of object or slot.
---@return integer? last # The row the slot played last, kept after it ended.
function EntityHandle:GetTimeline(slot) end

---Returns the first matching status as four values, or nothing when absent.
---The parameter carries stack or countdown data. Source ID zero means self or unknown.
---@param statusId integer Status row ID from 0 through 65535.
---@return integer? id
---@return integer? parameter
---@return number? remainingTime Seconds.
---@return integer? sourceObjectId
function EntityHandle:GetStatus(statusId) end

---Returns the status at a position, or nothing when none exists.
---@param index integer Status position, 1 to 60.
---@return integer? id
---@return integer? parameter
---@return number? remainingTime Seconds.
---@return integer? sourceObjectId
function EntityHandle:GetStatusAt(index) end

---Use directly in a for loop to read current statuses without a result table.
---for index, statusId, parameter, remainingTime, sourceObjectId in entity:IterateStatuses() do ... end
---Finish the loop in one callback.
---@return fun(...): integer?, integer?, integer?, number?, integer? iterator
function EntityHandle:IterateStatuses() end

---A reusable AND query created by Entities.CreateQuery.
---The query belongs to the current Lua entity manager and holds at most 32 conditions.
---@class Api.EntityQuery
local EntityQueryHandle = {}

---Adds one condition. Boolean fields accept Equal or NotEqual; numeric fields accept all six comparisons.
---HasStatus and MissingStatus require Equal and a status ID. Distance3D uses a nonnegative radius from the player.
---Raises for an unknown field, invalid comparison or value, or when 32 conditions already exist.
---@param field integer A value from EntityValue.
---@param comparison integer A value from ValueCompare.
---@param value boolean|number|string A boolean, a number, or an exact decimal string for unsigned ID fields. Use a string for ContentId; numbers above 2^53-1 raise an error.
function EntityQueryHandle:Add(field, comparison, value) end

---Removes every condition for one EntityValue field.
---@param field integer A value from EntityValue.
function EntityQueryHandle:Remove(field) end

---Removes every condition from this query.
function EntityQueryHandle:Clear() end

---Returns the number of conditions currently held, from zero through 64.
---@return integer count
function EntityQueryHandle:GetConditionCount() end

---A live, manager-owned enmity list. Count and TargetId are nil when the native list is unavailable.
---@class Api.EnmityCollection
---@field Count integer?
---@field TargetId integer? # Entities.TargetEnmity only: the target the list belongs to.

local EnmityCollectionHandle = {}

---Returns one enmity entry or two nil values when unavailable or past Count.
---Raises unless index is a whole number from 1 through 32.
---@param index integer Entry index (1 to 32).
---@return integer? entityId
---@return integer? enmity
function EnmityCollectionHandle:GetAt(index) end

---The current game object list and entity-query API.
---@class Api.Entities
---@field Count integer # Number of current entity records, at most 1024.
---@field TargetEnmity Api.EnmityCollection # Party members ranked by enmity on your current target.
---@field PlayerEnmity Api.EnmityCollection # Enemies that have you on their enmity list, with your enmity on each.

---@type Api.Entities
Entities = {}

---Creates an empty reusable EntityQuery.
---@return Api.EntityQuery query
function Entities.CreateQuery() end

---Use directly in a for loop to read matching entities without a result array.
---for entity in Entities.Iterate(query) do ... end
---Finish the loop in one callback. Conditions are ANDed and evaluated cheapest first.
---Raises when query is not an EntityQuery from the current entity manager.
---@param query Api.EntityQuery
---@return fun(...): Api.Entity? iterator
function Entities.Iterate(query) end

---Looks up the current entity by game object ID or 32-bit entity ID.
---Returns nil when no current record matches.
---@param objectOrEntityId integer
---@return Api.Entity? entity
function Entities.Get(objectOrEntityId) end

---Returns the current local-player entity, or nil when unavailable.
---@return Api.Entity? entity
function Entities.GetPlayer() end

---Native-supported local-player condition names.
---@alias Api.PlayerConditionName
---| "Normal"
---| "Dead"
---| "Emoting"
---| "Mounted"
---| "Crafting"
---| "Gathering"
---| "MeldingMateria"
---| "AnimLock"
---| "Carrying"
---| "RidingPillion"
---| "ChocoboRacing"
---| "PlayingLordOfVerminion"
---| "ParticipatingInCustomMatch"
---| "Performing"
---| "Occupied"
---| "InCombat"
---| "Casting"
---| "OccupiedInEvent"
---| "OccupiedInQuestEvent"
---| "BoundByDuty"
---| "OccupiedInCutSceneEvent"
---| "InDuelingArea"
---| "TradeOpen"
---| "ExecutingCraftingAction"
---| "PreparingToCraft"
---| "ExecutingGatheringAction"
---| "Fishing"
---| "BetweenAreas"
---| "Stealthed"
---| "Jumping"
---| "UsingChocoboTaxi"
---| "OccupiedSummoningBell"
---| "SystemError"
---| "LoggingOut"
---| "WaitingForDuty"
---| "MountOrOrnamentTransition"
---| "WatchingCutscene"
---| "WaitingForDutyFinder"
---| "CreatingCharacter"
---| "GimmickJump" # The game moves the player through a scripted jump (jump pads, dungeon paths); set beside Jumping.
---| "PvPDisplayActive"
---| "Mounting"
---| "CarryingItem"
---| "UsingPartyFinder"
---| "UsingHousingFunctions"
---| "Transformed"
---| "OnFreeTrial"
---| "BeingMoved" # The game moves the player: a knockback or a draw-in.
---| "RegisteringForRaceOrMatch"
---| "WaitingForRaceOrMatch"
---| "WaitingForTripleTriadMatch"
---| "InFlight"
---| "WatchingCutscene78"
---| "InDeepDungeon"
---| "Swimming"
---| "Diving"
---| "RegisteringForTripleTriadMatch"
---| "ParticipatingInCrossWorldPartyOrAlliance"
---| "DutyRecorderPlayback"
---| "MountImmobile"
---| "RolePlaying"
---| "InDutyQueue"
---| "ReadyingVisitOtherWorld"
---| "WaitingToVisitOtherWorld"
---| "UsingFashionAccessory"
---| "Disguised"
---| "RecruitingWorldOnly"
---| "EditingPortrait"
---| "ClientPath" # An event moves the player along a path: lifts, the Cosmoliner.
---| "PilotingMech"
---| "EditingStrategyBoard"
---Local-player state, progression and commands. Reads return nil while player data is unavailable.
---@class Api.Player

---@type Api.Player
Player = {}

---Returns the named local-player condition flag, or nil when the condition flags are unavailable.
---These are local-player flags, not per-entity statuses. Raises for an unknown condition name.
---@param name Api.PlayerConditionName Established player condition name.
---@return boolean? active
function Player.HasCondition(name) end

---Names for the native revive lifecycle.
---@class Api.ReviveState
---@field Alive 0
---@field Dying 1
---@field Revivable 2
---@field Reviving 3
---@type Api.ReviveState
ReviveState = {}

---Persistent companion (chocobo) handle. Player.GetCompanion returns the same
---handle every time; its properties are nil while no companion is summoned. While the
---summoned chocobo is ridden, TimeLeft runs on and EntityId can be the empty ID 0xE0000000.
---@class Api.Player.Companion
---@field EntityId integer? Companion entity ID.
---@field CurrentXP integer? Current companion XP.
---@field TimeLeft number? Remaining summon time in seconds.
---@field Rank integer? Companion rank.
---@field SkillPoints integer? Unspent companion skill points.
---@field DefenderLevel integer? Defender skill level.
---@field AttackerLevel integer? Attacker skill level.
---@field HealerLevel integer? Healer skill level.
---@field ActiveCommand integer? Native companion command ID.
---@field Mounted boolean? Player is mounted on the companion.

---Return the companion handle, or nil while no companion is summoned.
---@return Api.Player.Companion? companion
function Player.GetCompanion() end

---The chocobo companion as the game keeps it, summoned or not.
---@class Api.Player.CompanionDetails
---@field Name string
---@field Rank integer
---@field Stars integer # Ranks above the normal highest one, from training.
---@field CurrentXP integer # XP of the current rank.
---@field SkillPoints integer # Unspent.
---@field DefenderLevel integer
---@field AttackerLevel integer
---@field HealerLevel integer
---@field HeadBardingId integer # BuddyEquip row ID; 0 without one.
---@field BodyBardingId integer
---@field LegsBardingId integer
---@field StainId integer # Stain row ID of the plumage.

---@return Api.Player.CompanionDetails? details # New table; nil without a companion.
function Player.GetCompanionDetails() end

---@class Api.CompanionSkill
---@field Defender 0
---@field Attacker 1
---@field Healer 2
---@type Api.CompanionSkill
CompanionSkill = {}

---CompanionSkill names by value.
---@type table<integer, string>
CompanionSkillNames = {}

---@class Api.CompanionBardingSlot
---@field Head 0
---@field Body 1
---@field Legs 2
---@type Api.CompanionBardingSlot
CompanionBardingSlot = {}

---CompanionBardingSlot names by value.
---@type table<integer, string>
CompanionBardingSlotNames = {}

---Learns the next level of a companion skill, up to 10. A level costs as many skill
---points as its number; a spent point comes back only with an item. Confirm with
---Player.GetCompanionDetails.
---@param skill integer CompanionSkill.
---@return boolean submitted
---@return string status Submitted, Rejected (at level 10 or too few points), Unavailable or NativeFault.
function Player.LearnCompanionSkill(skill) end

---Puts a barding on the companion.
---@param slot integer CompanionBardingSlot.
---@param bardingId integer BuddyEquip row ID; 0 takes the slot's barding off.
---@return boolean submitted
---@return string status Submitted, Rejected (barding not unlocked, not for this slot, or of another Grand Company), Unavailable or NativeFault.
function Player.SetCompanionBarding(slot, bardingId) end

---@return integer? itemLevel Current item level.
function Player.GetItemLevel() end

---@return integer? state ReviveState value; nil while player data or the revive state is unavailable.
function Player.GetReviveState() end

---@return integer? expansionId ExVersion row ID; zero is valid.
function Player.GetMaxExpansion() end

---@return integer? raceId Race row ID.
function Player.GetRace() end

---@return integer? level Effective level: the synced level while level-synced.
function Player.GetSyncedLevel() end

---@param baseParamRowId integer BaseParam row ID.
---@return integer? value Current attribute value.
---@raise string # When the ID is not a whole number.
function Player.GetAttribute(baseParamRowId) end

---@return integer? level Highest attained ClassJob level.
function Player.GetHighestClassJobLevel() end

---@param grandCompanyId integer 1 Maelstrom, 2 Twin Adder, 3 Immortal Flames.
---@return integer? rank Grand Company rank.
---@raise string # When the ID is outside the native Grand Company range.
function Player.GetGrandCompanyRank(grandCompanyId) end

---@return integer? grandCompanyId GrandCompany row ID; 0 when not enlisted.
function Player.GetGrandCompany() end

---@class Api.FreeCompany
---@field Id string Decimal digits; the ID does not fit a Lua number.
---@field Name string Empty for a name over 22 bytes until Player.RequestFreeCompany was answered.
---@field Tag string? Without its brackets; nil until Player.RequestFreeCompany was answered.
---@field Credits integer? Company credits; nil until Player.RequestFreeCompany was answered.
---@field Reputation integer? Standing with its Grand Company, 0 to 8 (Allied); nil until Player.RequestFreeCompany was answered.
---@field OwnRankId integer Your rank in the company; 0 is the master.
---@field OwnRankName string Name of your rank.
---@field MasterName string Character name of the company master.
---@field GrandCompany integer GrandCompany row ID the company is allied with.
---@field Rank integer
---@field OnlineMembers integer Can be out of date; Player.RequestFreeCompany refreshes it.
---@field TotalMembers integer Can be out of date; Player.RequestFreeCompany refreshes it.
---@field HasEstate boolean True when the company owns an estate.
---@field Estate { TerritoryId: integer, Ward: integer, Plot: integer }? The company's estate: TerritoryType row of its housing area, ward and plot from 1; nil without one.

---Return the character's own Free Company as a new table.
---@return Api.FreeCompany? company Nil without a Free Company or while it cannot be read.
function Player.GetFreeCompany() end

---Ask the server for the own Free Company's details, as opening its window does. The answer
---fills Tag, Credits and Reputation of Player.GetFreeCompany and the member counts a moment later.
---@return boolean submitted
---@return string status Submitted, Pending within one second of the last request, Unavailable without a Free Company, or NativeFault.
function Player.RequestFreeCompany() end

---@class Api.FreeCompanyActions
---@field Active { Id: integer, TimeLeft: integer }[] Running actions: CompanyAction row ID and seconds left.
---@field Stored integer[] CompanyAction row IDs of the stored actions; one entry per copy.

---The Free Company's running and stored actions, as the server last sent them, as a new
---table. Names and seal costs are in the CompanyAction sheet; how many can run and be stored
---at once is in the FCRank row of the company's rank (FCActionActiveNum, FCActionStockNum).
---@return Api.FreeCompanyActions? actions Nil without a Free Company and until Player.RequestFreeCompanyActions was answered once.
function Player.GetFreeCompanyActions() end

---Unix seconds of the character's own timers.
---@class Api.ResetTimes
---@field MapAllowance integer When the next treasure map may be gathered; in the past when one may be gathered now.
---@field ChallengeLog integer When the challenge log resets.

---@return Api.ResetTimes? times A new table; nil until Player.RequestResetTimes was answered.
function Player.GetResetTimes() end

---Ask the server for the times of Player.GetResetTimes, as the Timers window does.
---@return boolean submitted
---@return string status Submitted, Pending within one second of the last request, Unavailable or NativeFault.
function Player.RequestResetTimes() end

---Ask the server for the Free Company's actions, as the Actions tab of its window does.
---The answer fills Player.GetFreeCompanyActions a moment later.
---@return boolean submitted
---@return string status Submitted, Pending within one second of the last request, Unavailable without a Free Company, or NativeFault.
function Player.RequestFreeCompanyActions() end

---Start a stored action of the Free Company. It is used up, and it belongs to the company's
---members. Needs permission 13 (Player.HasFreeCompanyPermission) and a free place among the
---running actions; the server refuses otherwise. Read the list again afterwards. Not checked
---in the game yet.
---@param actionId integer CompanyAction row ID from Player.GetFreeCompanyActions().Stored.
---@return boolean submitted
---@return string status Submitted, Pending within one second of the last request, Unavailable when the last list does not hold the action, or NativeFault.
---@raise string # When the ID is not a whole number from 0 to 65535.
function Player.ExecuteFreeCompanyAction(actionId) end

---Whether your rank in the Free Company has a permission. The server refuses company
---actions the rank may not do; check before starting one.
---@param permissionId integer FCAuthority row ID, 0 to 255, such as 12 company credits, 13 starting company actions, 72 Voyage Deployment/Recall, 73 Voyage Finalization. The names are in the FCAuthority sheet.
---@return boolean? allowed Nil without a Free Company or while it cannot be read.
---@raise string # When the ID is not a whole number from 0 to 255.
function Player.HasFreeCompanyPermission(permissionId) end

---Matches of the Frontline campaigns.
---@class Api.DomanEnclave
---@field Donated integer # Value donated this week, in gil.
---@field Allowance integer # Value the enclave takes per week, in gil.
---@field PricePercent integer # Gil paid for a donation, in percent of its value.
---@field IsAcceptingDonations boolean

---The weekly donations of the Doman Enclave.
---@return Api.DomanEnclave? enclave # A new table; nil until the server sent it, which it does in the enclave.
function Player.GetDomanEnclave() end

---@class Api.Squadron.Member
---@field NpcId integer # ENpcResident row ID.
---@field ClassJobId integer
---@field Level integer
---@field Experience integer
---@field IsOnMission boolean
---@field IsInTraining boolean

---@class Api.Squadron
---@field ProgressId integer # GcArmyProgress row ID, the squadron's rank.
---@field Physical integer # Attribute bonus from the training.
---@field Mental integer
---@field Tactical integer
---@field Members Api.Squadron.Member[] # Up to 8.

---The Adventurer Squadron of the character's Grand Company.
---@return Api.Squadron? squadron # A new table; nil until the server sent it, which it does in the barracks.
function Player.GetSquadron() end

---@class Api.PvPProfile.Frontline
---@field Matches integer
---@field FirstPlaces integer
---@field SecondPlaces integer
---@field ThirdPlaces integer
---@field WeeklyMatches integer
---@field WeeklyFirstPlaces integer
---@field WeeklySecondPlaces integer
---@field WeeklyThirdPlaces integer

---@class Api.PvPProfile.RivalWings
---@field Matches integer
---@field Wins integer
---@field WeeklyMatches integer
---@field WeeklyWins integer

---@class Api.PvPProfile.CrystallineConflict
---@field CasualMatches integer
---@field CasualWins integer
---@field RankedMatches integer
---@field RankedWins integer
---@field TierId integer ColosseumMatchRank row ID; 0 while unranked.
---@field TierName string? Such as "Bronze"; nil while unranked.
---@field Riser integer Step of the tier.
---@field RisingStars integer
---@field CrystalCredit integer Counts in the highest tiers.

---@class Api.PvPProfile
---@field Rank integer PvP rank.
---@field RankExperience integer
---@field RankNeededExperience integer For the next rank.
---@field SeriesId integer The running PvP series.
---@field SeriesRank integer Series level.
---@field SeriesClaimedRank integer Series level up to which the rewards are claimed.
---@field SeriesExperience integer
---@field SeriesNeededExperience integer For the next series level; 0 when none is known.
---@field Frontline Api.PvPProfile.Frontline
---@field RivalWings Api.PvPProfile.RivalWings
---@field CrystallineConflict Api.PvPProfile.CrystallineConflict

---Return the character's PvP profile as a new table. API-Lib helper.
---@return Api.PvPProfile? profile Nil until the server sent it.
function Player.GetPvPProfile() end

---Starts the game's recommended gear calculation; the equip completes on a later frame.
---The equip is skipped when the character or job changes, the character unloads, or the game
---has not finished within 5 seconds.
---@return boolean submitted
---@return string status Submitted, Pending while an earlier calculation runs, Unavailable or NativeFault.
function Player.EquipRecommendedGear() end

---Return a ClassJob's experience through the game's own getter; 0 when the job has no experience slot.
---The current job is Entities.GetPlayer().ClassJobId.
---@param classJobId? integer ClassJob row ID below the native class-job count; nil is the current job.
---@return integer? experience Nil while player data is unavailable.
---@raise string # When the ID is outside the native class-job range.
function Player.GetClassJobExp(classJobId) end

---Return the experience a ClassJob needs for its next level.
---@param classJobId? integer ClassJob row ID below the native class-job count; nil is the current job.
---@return integer? experience Nil while player data is unavailable.
---@raise string # When the ID is outside the native class-job range.
function Player.GetClassJobNeededExp(classJobId) end

---The rested bonus left, as experience of the current job's level: the light part of the
---experience bar. It grows while the character rests in a sanctuary, logged in or out.
---@return integer? experience Nil while player data is unavailable.
function Player.GetRestedExp() end

---Return a ClassJob's level through the game's own getter; 0 when the job has no level slot.
---The game applies level sync only to the current job; other jobs return their unsynced level.
---@param classJobId? integer ClassJob row ID below the native class-job count; nil is the current job.
---@param synced boolean? True for the level-synced value. Defaults to false.
---@return integer? level Nil while player data is unavailable.
---@raise string # When the ID is outside the native class-job range or synced is not a boolean.
function Player.GetClassJobLevel(classJobId, synced) end

---Return the desynthesis level for a crafting ClassJob, or nil for other jobs. API-Lib helper.
---@param classJobId integer ClassJob row ID.
---@return number? level
function Player.GetDesynthesisLevel(classJobId) end

---@return string? name Highest unlocked expansion name. API-Lib helper.
function Player.GetMaxExpansionName() end

---@return string? name Current Grand Company name, or nil when not enlisted. API-Lib helper.
function Player.GetCurrentGrandCompanyName() end

---@return string? name ReviveState name. API-Lib helper.
function Player.GetReviveStateName() end

---How far an interaction of the player got, by the test the game itself makes before it
---starts another: "Dismounting" (an interaction waits until the player is off the mount),
---"Selecting" (the game's own list of an object's events, such as an NPC's quests, is open
---or opening; it sets no condition), "Starting" (the game sent an event start and the
---server has not answered), "Running" (an event runs: a talk, a menu, a shop, a cutscene's
---event). Nil when none is under way. After Target.Interact returned "Submitted" the state
---is "Starting" at once and "Running" a few updates later, before the event's window
---shows; back to nil with no event, the server refused the start. Read from the game on
---every call; cheap enough for every update.
---@return "Dismounting"|"Selecting"|"Starting"|"Running"|nil state
function Player.GetInteractionState() end

---What keeps the player from acting now, or nil when the game takes commands: the
---condition BetweenAreas, WatchingCutscene, WatchingCutscene78, OccupiedInCutSceneEvent,
---Occupied, OccupiedInEvent, OccupiedInQuestEvent, OccupiedSummoningBell, BeingMoved,
---GimmickJump, ClientPath (the game moves the player), LoggingOut or Dead, checked in that order, else "LockActions" while a status locks
---actions (Player.GetStatusLock). An action sent while one holds is refused ("Invalid
---target", "Unable to execute command"). Cheap enough for every update. API-Lib helper.
---@return Api.PlayerConditionName|"LockActions"|nil reason
---@return integer? statusId Status row ID for "LockActions".
function Player.GetBusyReason() end

---The strongest lock a status on the player holds now, from its Status row: "Actions"
---(LockActions: Stun, Sleep, Down for the Count; most also lock movement) or "Movement"
---(LockMovement only: Bind). LockControl alone does not count: quest transformations and
---Confused set it while the player still acts. Cheap enough for every update. API-Lib helper.
---@return "Actions"|"Movement"|nil lock # Nil without a locking status or a player.
---@return integer? statusId Status row ID of the returned lock.
function Player.GetStatusLock() end

---The revive question the SelectYesno window asks: "Return to <home point>?"
---after death (ReturnHome; its buttons read OK and Wait) or "Accept Raise from
---<name>?" (AcceptRaise). Matched in the client language; ReturnHome only while
---the player is dead, because the Return action asks the same text. API-Lib.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return "ReturnHome"|"AcceptRaise"|nil kind # Nil while no revive question is shown.
function Player.GetRevivePrompt(index) end

---Answers "Return to <home point>?" after death: true presses OK (return to the home
---point), false presses Wait (stay and wait for a raise). Another question is not
---answered. A GameGUI action. API-Lib.
---@param returnHome boolean
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (no return question shown) or NativeFault.
function Player.AnswerReturnHome(returnHome, index) end

---Accepts or declines a raise ("Accept Raise from <name>?"). Another question is not
---answered. A GameGUI action. API-Lib.
---@param accept boolean
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (no raise question shown) or NativeFault.
function Player.AnswerRaise(accept, index) end

---Persistent handle of one gearset slot. Gearsets.Get returns the same handle for
---a slot every time; its properties are nil once the slot is empty or unavailable.
---@class Api.Gearset
---@field Index integer In-game gearset number, 1 to Gearsets.Capacity.
---@field Name string? Gearset name.
---@field ClassJobId integer? ClassJob row ID.
---@field ItemLevel integer? Saved item level.
---@field GlamourPlate integer? Linked glamour plate, 1 to 20; 0 without one.
local GearsetHandle = {}

---Return one saved item by equipment position. All results are nil while the slot is empty.
---@param position integer Item position, 1 (main hand) to Gearsets.ItemCount (soul crystal).
---@return integer? baseId Item sheet ID, or zero for an empty position.
---@return boolean? hq
---@return boolean? collectable
---@return integer? encodedId Saved item ID including quality encoding.
---@raise string # When the position is out of range.
function GearsetHandle:GetItem(position) end

---Saved gearsets of the local player. Every slot is copied once per frame on first use.
---@class Api.Gearsets
---@field Capacity integer Number of gearsets the game accepts.
---@field ItemCount integer Item positions per gearset.
---@type Api.Gearsets
Gearsets = {}

---Return the handle of a saved gearset, or nil while the slot is empty or unavailable.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@return Api.Gearset? gearset
---@raise string # When the number is out of range.
function Gearsets.Get(gearset) end

---Return the handle of the equipped gearset, or nil while none is equipped or unavailable.
---@return Api.Gearset? gearset
function Gearsets.GetCurrent() end

---Equip one gearset with its linked glamour plate.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@return boolean submitted
---@return string status Submitted, Rejected (the game refused), Unavailable (no character or an empty slot) or NativeFault.
---@return integer? result Native result code: 0 on success, -1 when the game refused; nil for an empty slot.
---@raise string # When the number is out of range.
function Gearsets.Equip(gearset) end

---Save the currently worn gear into a gearset.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@return boolean submitted
---@return string status Submitted, Rejected (the game refused), Unavailable (no character or an empty slot) or NativeFault.
---@return integer? result The gearset number on success, -1 invalid or -2 busy; nil for an empty slot.
---@raise string # When the number is out of range.
function Gearsets.Update(gearset) end

---Save the currently worn gear as a new gearset, named after the job.
---@return boolean submitted
---@return string status Submitted, Unavailable (no character, or no free slot) or NativeFault.
---@return integer? gearset Its number.
function Gearsets.Create() end

---Delete a gearset and the hotbar slots that show it. The gear itself stays.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@return boolean submitted
---@return string status Submitted, Rejected (the game is busy), Unavailable (no character or an empty slot) or NativeFault.
function Gearsets.Delete(gearset) end

---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@param name string 1 to 15 characters.
---@return boolean submitted
---@return string status Submitted, Rejected (the game is busy), Unavailable (no character or an empty slot) or NativeFault.
function Gearsets.Rename(gearset, name) end

---Change a gearset's number. A gearset with that number takes the old one. Hotbar slots follow.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@param to integer New number, 1 to Gearsets.Capacity.
---@return boolean submitted
---@return string status Submitted, Rejected (the game is busy), Unavailable (no character or an empty slot) or NativeFault.
function Gearsets.Move(gearset, to) end

---Link a glamour plate to a gearset; Gearsets.Equip then applies it where the game allows plates.
---@param gearset integer In-game gearset number, 1 to Gearsets.Capacity.
---@param plate integer 1 to 20, or 0 to remove the link.
---@return boolean submitted
---@return string status Submitted, Rejected (the game is busy), Unavailable (no character or an empty slot) or NativeFault.
function Gearsets.SetGlamourPlate(gearset, plate) end

---Inventory container IDs registered by the native API.
---@class Api.InventoryType
---@field Inventory1 0
---@field Inventory2 1
---@field Inventory3 2
---@field Inventory4 3
---@field EquippedItems 1000
---@field Currency 2000
---@field Crystals 2001
---@field MailEdit 2002
---@field Mail 2003
---@field KeyItems 2004
---@field HandIn 2005
---@field BlockedItems 2007
---@field Examine 2009
---@field Reclaim 2010
---@field HousingExteriorAppearanceEdit 2011
---@field HousingInteriorAppearanceEdit 2012
---@field ReconstructionBuyback 2013
---@field ArmoryOffHand 3200
---@field ArmoryHead 3201
---@field ArmoryBody 3202
---@field ArmoryHands 3203
---@field ArmoryWaist 3204
---@field ArmoryLegs 3205
---@field ArmoryFeet 3206
---@field ArmoryEar 3207
---@field ArmoryNeck 3208
---@field ArmoryWrist 3209
---@field ArmoryRings 3300
---@field ArmorySoulCrystal 3400
---@field ArmoryMainHand 3500
---@field SaddleBag1 4000
---@field SaddleBag2 4001
---@field PremiumSaddleBag1 4100
---@field PremiumSaddleBag2 4101
---@field Cosmopouch1 5000
---@field Cosmopouch2 5001
---@field Invalid 9999 # Sentinel; not a valid inventory container.
---@field RetainerPage1 10000
---@field RetainerPage2 10001
---@field RetainerPage3 10002
---@field RetainerPage4 10003
---@field RetainerPage5 10004
---@field RetainerPage6 10005
---@field RetainerPage7 10006
---@field RetainerEquippedItems 11000
---@field RetainerGil 12000
---@field RetainerCrystals 12001
---@field RetainerMarket 12002
---@field FreeCompanyPage1 20000
---@field FreeCompanyPage2 20001
---@field FreeCompanyPage3 20002
---@field FreeCompanyPage4 20003
---@field FreeCompanyPage5 20004
---@field FreeCompanyGil 22000
---@field FreeCompanyCrystals 22001
---@field HousingExteriorAppearance 25000
---@field HousingExteriorPlacedItems 25001
---@field HousingInteriorAppearance 25002
---@field HousingInteriorPlacedItems1 25003
---@field HousingInteriorPlacedItems2 25004
---@field HousingInteriorPlacedItems3 25005
---@field HousingInteriorPlacedItems4 25006
---@field HousingInteriorPlacedItems5 25007
---@field HousingInteriorPlacedItems6 25008
---@field HousingInteriorPlacedItems7 25009
---@field HousingInteriorPlacedItems8 25010
---@field HousingInteriorPlacedItems9 25011
---@field HousingInteriorPlacedItems10 25012
---@field HousingInteriorPlacedItems11 25013
---@field HousingInteriorPlacedItems12 25014
---@field HousingExteriorPlacedItems2 25200
---@field HousingExteriorStoreroom 27000
---@field HousingInteriorStoreroom1 27001
---@field HousingInteriorStoreroom2 27002
---@field HousingInteriorStoreroom3 27003
---@field HousingInteriorStoreroom4 27004
---@field HousingInteriorStoreroom5 27005
---@field HousingInteriorStoreroom6 27006
---@field HousingInteriorStoreroom7 27007
---@field HousingInteriorStoreroom8 27008
---@field HousingInteriorStoreroom9 27009
---@field HousingInteriorStoreroom10 27010
---@field HousingInteriorStoreroom11 27011
---@field HousingExteriorStoreroom2 27200

---@type Api.InventoryType
InventoryType = {}

---Names indexed by InventoryType value. Value 3206 resolves to the canonical name "ArmoryFeet".
---@type table<integer, string>
InventoryTypeNames = {}

---Container groups accepted by inventory queries and lookups.
---@class Api.InventoryGroup
---@field PlayerBags -1 # Inventory1 through Inventory4.
---@field Armoury -2 # All armory chest containers.
---@field Saddlebags -3 # Both regular saddlebag containers.
---@field PremiumSaddlebags -4 # Both premium saddlebag containers.
---@field Equipped 1000 # Alias for InventoryType.EquippedItems.
---@type Api.InventoryGroup
InventoryGroup = {}

---Fields available to InventoryQuery:Add.
---@class Api.InventoryValue
---@field ItemId 1 # Encoded slot item ID; HQ and collectable items use different IDs.
---@field Quantity 2 # Stack quantity.
---@field IsHQ 3 # Boolean.
---@field IsCollectable 4 # Boolean.
---@field Collectability 5 # Collectability value, or zero for other items.
---@field Condition 6 # Item condition from 0 to 1.
---@field Spiritbond 7 # Spiritbond from 0 to 1; collectables return zero.
---@type Api.InventoryValue
InventoryValue = {}

---A reusable AND filter over non-empty inventory slots.
---It starts with PlayerBags selected and holds at most 32 conditions.
---@class Api.InventoryQuery
local InventoryQueryHandle = {}

---Selects one container group or physical container. This replaces the current container selection.
---@param container integer InventoryGroup or InventoryType value.
---@raise string When the container value is not supported.
function InventoryQueryHandle:SetContainer(container) end

---Selects the union of the supplied groups and containers.
---With no arguments, selects PlayerBags. This replaces the current selection.
---@param ... integer InventoryGroup or InventoryType values.
---@raise string When any container value is not supported.
function InventoryQueryHandle:SetContainers(...) end

---Returns the selection when exactly one value was selected, or nil for a union of selections.
---@return integer? container InventoryGroup or InventoryType value.
function InventoryQueryHandle:GetContainer() end

---Adds one condition. All conditions must match.
---Boolean fields accept Equal or NotEqual and require a boolean; other fields require a finite number.
---Raises for an invalid field, comparison, value, or when 32 conditions are already set.
---@param field integer InventoryValue value.
---@param comparison integer ValueCompare value.
---@param value boolean|number
function InventoryQueryHandle:Add(field, comparison, value) end

---Removes all conditions for one InventoryValue field.
---@param field integer InventoryValue value.
function InventoryQueryHandle:Remove(field) end

---Removes all conditions.
function InventoryQueryHandle:Clear() end

---@return integer count Number of conditions, 0 through 16.
function InventoryQueryHandle:GetConditionCount() end

---A read-only handle to a physical inventory slot.
---Item properties are nil while the handle is stale (for example after the container reloads);
---ContainerType and Slot stay readable, so get the slot again with Inventory.GetSlot. An empty
---slot reports ItemId 0. Commands return `submitted, status`; status Stale means the slot no
---longer holds the expected item.
---@class Api.InventorySlot
---@field ContainerType integer InventoryType value.
---@field Slot integer Native zero-based slot number in the container.
---@field ItemId integer? Encoded item ID; 0 for an empty slot.
---@field Quantity integer? Stack quantity.
---@field IsEmpty boolean?
---@field IsHQ boolean?
---@field IsCollectable boolean?
---@field Collectability integer? Collectability, or zero for other items.
---@field Flags integer? Item flag bits.
---@field IsRelic boolean?
---@field IsCompanyCrest boolean?
---@field Condition number? Condition from 0 to 1.
---@field ConditionRaw integer? Raw condition value.
---@field Spiritbond number? Spiritbond from 0 to 1; collectables return zero.
---@field SpiritbondRaw integer? Raw spiritbond value.
---@field GlamourId integer? Glamour item ID.
---@field Stain1 integer? First stain ID.
---@field Stain2 integer? Second stain ID.
---@field IsInGearset boolean?
---@field IsMarketable boolean?
local InventorySlotHandle = {}

---Returns five materia row IDs in slot order, or nothing while the slot is stale.
---@return integer? materia1
---@return integer? materia2
---@return integer? materia3
---@return integer? materia4
---@return integer? materia5
function InventorySlotHandle:GetMateriaIds() end

---Returns five materia grades in slot order, or nothing while the slot is stale.
---@return integer? grade1
---@return integer? grade2
---@return integer? grade3
---@return integer? grade4
---@return integer? grade5
function InventorySlotHandle:GetMateriaGrades() end

---Requests materia retrieval from this item.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventorySlotHandle:RetrieveMateria() end

---Requests desynthesis for this item.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventorySlotHandle:Desynthesize() end

---Requests reduction for this item.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventorySlotHandle:Reduce() end

---Extracts materia from this item.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
---@return integer? result Native result code.
function InventorySlotHandle:ExtractMateria() end

---Opens the materia melding UI for this item. Rejected while the character has not learned
---Materia Melding (the quest "Waking the Spirit") or the window is already open.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventorySlotHandle:OpenMelding() end

---Melds a materia into this item, as the melding window does, without its confirm dialog. Only
---while that window is open for this item (OpenMelding) and lists the materia, which the game does
---only for one the item can take (a free slot), and its item level (Item.LevelItem) must not be
---above this item's: the window lists such materia greyed out and the server ignores the meld.
---The first call enters melding (Pending: call again once Player.HasCondition("MeldingMateria"));
---then the meld is sent, and the game leaves melding when the server answers. Submitted is a
---request: the materia leaves the bags and shows in GetMateriaIds.
---@param materia Api.InventorySlot The materia's slot in the bags.
---@return boolean submitted
---@return string status Submitted, Pending (melding begun; call again), Unavailable (the window is not open, or Materia Melding not learned), Rejected (another item selected, the materia not listed or above the item level, or the game refused), Stale or NativeFault.
function InventorySlotHandle:MeldMateria(materia) end

---Lowers item quality by one step.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventorySlotHandle:LowerQuality() end

---Requests repair for this item.
---The status shows whether the game accepted the request, not whether repair finished.
---@param useDarkMatter boolean True: self-repair with Dark Matter. False: a mender's repair for gil, in the mender's open repair window (see Shop.RepairAll).
---@return boolean submitted
---@return string status Submitted, Rejected, Stale, Unavailable or NativeFault.
function InventorySlotHandle:Repair(useDarkMatter) end

---@class Api.Inventory.TransmutationItem
---@field ContainerType integer InventoryType value.
---@field Slot integer Native zero-based slot number in the container.
---@field ItemId integer Item ID.
---@field Quantity integer Item quantity.

---Copied state for the current transmutation selection.
---@class Api.Inventory.TransmutationData
---@field IsActive boolean
---@field HasHandler boolean
---@field ShowErrorMessages boolean
---@field InputNumericAddonId integer
---@field SelectYesnoAddonId integer
---@field PendingAdd integer
---@field MaxQuantity integer
---@field RemainingQuantity integer
---@field InventoryFilterIndex integer
---@field PendingItem Api.Inventory.TransmutationItem? Item awaiting the quantity dialog, if any.
local TransmutationDataHandle = {}

---Returns one of the five selected items, or nil if that position is empty.
---@param index integer Position, 1 through 5.
---@return Api.Inventory.TransmutationItem? item
function TransmutationDataHandle:GetSlot(index) end

---Operations for the game's item transmutation window.
---@class Api.Inventory.Transmutation
local InventoryTransmutation = {}

---Returns copied state, or nil when the transmutation agent is unavailable.
---@return Api.Inventory.TransmutationData? data
function InventoryTransmutation.GetData() end

---Adds a valid inventory item to the current selection.
---@param slot Api.InventorySlot
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventoryTransmutation.Add(slot) end

---Removes one selected item by position.
---@param index integer Position, 1 through 5.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventoryTransmutation.Remove(index) end

---Confirms the current selection with the game.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
function InventoryTransmutation.Confirm() end

---Inventory containers, slot queries, and inventory operations.
---@class Api.Inventory
---@field Transmutation Api.Inventory.Transmutation
---@type Api.Inventory
Inventory = {}

---Creates an empty query. Conditions are ANDed and only non-empty slots are returned.
---@return Api.InventoryQuery query
function Inventory.CreateQuery() end

---Returns a slot handle, including for an empty slot, or nil when the container or slot is unavailable.
---@param containerType integer InventoryType value.
---@param slot integer Native zero-based slot number.
---@return Api.InventorySlot? item
function Inventory.GetSlot(containerType, slot) end

---Iterates non-empty slots in one container selection. Defaults to PlayerBags.
---Pass an InventoryQuery to filter, or an InventoryGroup or InventoryType value to select containers.
---Use the returned iterator in a generic for loop: for cursor, slot in Inventory.Iterate(selection) do ... end.
---The cursor and selection are iterator state and must not be reused after the current Lua update.
---@param selection? integer|Api.InventoryQuery InventoryGroup, InventoryType, or query.
---@return fun(...): integer?, Api.InventorySlot? iterator
---@return integer|Api.InventoryQuery state
---@return integer cursor
function Inventory.Iterate(selection) end

---Counts matching items by quantity.
---Encoded IDs set the HQ or collectable filter automatically and are normalized to the base Item ID.
---InventoryType.Currency asks the game's own count, which also holds currencies without a
---slot, such as MGC (Item 52322).
---@param itemId integer Base or encoded item ID.
---@param selection? integer InventoryGroup or InventoryType value; defaults to PlayerBags. Any other type raises.
---@param hq? boolean Filter by HQ state; nil does not filter.
---@param collectable? boolean Filter by collectable state; nil does not filter.
---@return integer count
---@return boolean complete Whether every selected container was read successfully.
function Inventory.GetItemCount(itemId, selection, hq, collectable) end

---Counts an item the character carries: the bags, crystals, key items, the armoury chest
---and the equipped gear. Saddlebags, retainers and currencies are not counted.
---Encoded IDs set the HQ or collectable filter automatically. API-Lib helper.
---@param itemId integer Base or encoded item ID.
---@param hq? boolean Filter by HQ state; nil does not filter.
---@param collectable? boolean Filter by collectable state; nil does not filter.
---@return integer count
---@return boolean complete Whether every carried container was read successfully.
function Inventory.GetEquippedItemCount(itemId, hq, collectable) end

---Counts empty slots in one group or container. Defaults to PlayerBags.
---@param selection? integer InventoryGroup or InventoryType value; any other type raises.
---@return integer count
---@return boolean complete Whether every selected container was read successfully.
function Inventory.GetFreeSlots(selection) end

---Returns the slot count for one loaded physical container, or nil when it is not loaded.
---@param containerType integer InventoryType value.
---@return integer? count
function Inventory.GetContainerSize(containerType) end

---Converts an encoded HQ or collectable item ID to its base Item ID.
---@param itemId integer Encoded or base item ID.
---@return integer baseItemId
function Inventory.NormalizeItemId(itemId) end

---The game's "Obtained" mark of an unlock item: whether the character already has the
---minion, mount, orchestrion roll, Triple Triad card, unlock link (emote, hairstyle and
---the like), barding, fashion accessory or facewear its ItemAction teaches. Nil for an
---item that unlocks none of these, a framer's kit or while no character is loaded.
---@param itemId integer Item row ID, 1 to 999999 (HQ offset removed).
---@return boolean? obtained
function Inventory.IsItemObtained(itemId) end

---Returns the currency item of a special currency ID, such as a scrip. Exchange shop
---costs with CostType 3 and collectable scrip rewards name currencies by this small ID.
---The server sends the list after login.
---@param specialId integer Special currency ID, 0 to 255.
---@return integer? itemId Item row ID; nil for 0, an unknown ID, or before the list arrives.
function Inventory.GetItemIdBySpecialId(specialId) end

---Returns the item in a displayed sort position, or nil while sorting or when unavailable.
---@param containerType integer InventoryType value used by the current sorter.
---@param displayPosition integer Displayed position, starting at 1.
---@return Api.InventorySlot? item
function Inventory.GetSortedSlot(containerType, displayPosition) end

---Returns whether a container is sorting and its progress. Both values are nil when unavailable.
---@param containerType integer InventoryType value.
---@return boolean? sorting
---@return integer? percent Progress from 0 to 100; nil while no progress is available.
function Inventory.GetSortState(containerType) end

---Starts sorting one physical container.
---@param containerType integer InventoryType value.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Inventory.Sort(containerType) end

---Requests a move between native slots, sent to the server as the game's own drag does;
---the game performs its own operation checks. Moving a weapon or tool into the main-hand
---slot changes the class once the server answers. A move right after another one, or
---while the inventory is still loading, is Rejected with result 6; ask again shortly.
---Raises for a missing argument or one that is no whole number.
---@param sourceType integer Source InventoryType value.
---@param sourceSlot integer Source native slot number.
---@param destinationType integer Destination InventoryType value.
---@param destinationSlot integer Destination native slot number.
---@param quantity? integer Only for the Free Company chest: part of the stack; default all of it. Elsewhere it raises an error (Inventory.SplitItem).
---@return boolean submitted
---A move into or out of a saddlebag needs the saddlebag window open (Inventory.OpenSaddlebags):
---the server drops the connection otherwise, so it is Unavailable then. A retainer page
---(RetainerPage1 to 7) likewise needs the retainer's inventory window open (its menu's
---"Entrust or withdraw items"; GameGUI.CloseRetainerInventory closes it).
---The Free Company chest (FreeCompanyPage1 to 5, FreeCompanyCrystals) needs its window open, the
---compartment loaded and access to it (Inventory.GetFreeCompanyChest). Items move between it and
---the four bags, crystals between it and Crystals (the destination slot does not matter); the
---destination slot must be empty or hold the same item with room. Submitted then means that the
---server was asked; the items move when it answers. The chest refuses some items with result 28
---or 29 (unique or untradable), 30 (not fully repaired) or 31 (glamoured).
---@return string status Submitted, Rejected (native code not zero), Stale (slots failed validation), Unavailable (a saddlebag, retainer page or company chest while its window is closed; no access to the chest) or NativeFault.
---@return integer? result Native result code; nil when the game was not called.
function Inventory.MoveItem(sourceType, sourceSlot, destinationType, destinationSlot, quantity) end

---The tomestone with a weekly limit.
---@return { ItemId: integer, Acquired: integer, Limit: integer }? tomestones # A new table with what was got since the weekly reset and the limit; nil without a character.
function Inventory.GetWeeklyTomestones() end

---@class Api.Inventory.RememberedItem
---@field ItemId integer # Base Item ID.
---@field IsHQ boolean
---@field IsCollectable boolean
---@field Quantity integer

---@class Api.Inventory.RememberedStorage
---@field Kind "Saddlebag"|"PremiumSaddlebag"|"Dresser"|"Retainer"
---@field RetainerId string? # Exact decimal retainer ID, as Api.Retainer.Id.
---@field IsCurrent boolean # Read from the server in this session. False: from the game's saved file, so what changed on another computer is missing.
---@field Items Api.Inventory.RememberedItem[] # One entry per filled slot; a retainer's shards, crystals and clusters included.
---@field Worn Api.Inventory.RememberedItem[]? # Gear a retainer wears.

---What the game's item search knows of the saddlebags, the glamour dresser and the
---retainers. Needs no window and no summoned retainer. A storage the game never read
---on this computer is missing.
---@return Api.Inventory.RememberedStorage[]? storages # New tables; nil without a character.
function Inventory.GetRememberedStorages() end

---@class Api.Inventory.RememberedPlace
---@field Kind "Saddlebag"|"PremiumSaddlebag"|"Dresser"|"Retainer"
---@field RetainerId string?
---@field IsCurrent boolean # As Api.Inventory.RememberedStorage.IsCurrent.
---@field Quantity integer

---Which of the remembered storages hold an item. Gear a retainer wears does not count.
---API-Lib helper.
---@param itemId integer Base Item ID.
---@param hq? boolean Filter by HQ state; nil does not filter.
---@return Api.Inventory.RememberedPlace[] places # New list, one entry per storage.
---@return integer total Units in all of them.
function Inventory.FindRemembered(itemId, hq) end

---@class Api.Inventory.FreeCompanyChestContainer
---@field Type integer # InventoryType: FreeCompanyPage1 to 5, FreeCompanyCrystals or FreeCompanyGil.
---@field Access "None"|"View"|"Deposit"|"Full" # What your member rank may do. Deposit: look and put in. Full: also take out.
---@field IsLoaded boolean # It was selected and nothing loads; only then an empty slot is really empty. False for every item part during the 3 s one of them loads.

---@class Api.Inventory.FreeCompanyChest
---@field Containers Api.Inventory.FreeCompanyChestContainer[] # The item compartments the company's rank opened, the crystals and the gil.
---@field IsBusy boolean # A move waits for the server; the next one is refused until then.
---@field Gil integer? # Nil while it loads or without access.

---The open Free Company chest. An item compartment and the crystals load when they are selected
---(GameGUI.SelectFreeCompanyChestCompartment, GameGUI.SelectFreeCompanyChestCrystals). The game
---takes 3 s for each and loads one at a time, so wait for IsLoaded before the next; then read
---them as containers, with Inventory.GetSlot or Inventory.Iterate.
---@return Api.Inventory.FreeCompanyChest? chest # A new table; nil while the chest window is closed.
function Inventory.GetFreeCompanyChest() end

---One move in the history of the Free Company chest.
---@class Api.Inventory.FreeCompanyChestEntry
---@field Container integer? # InventoryType value of the compartment, the crystals or the gil; nil when the window's text is not understood.
---@field ItemId integer # Item row ID (HQ offset removed); 1 is gil.
---@field Quantity integer
---@field IsHQ boolean
---@field IsDeposit boolean # False for a withdrawal.
---@field Name string # The member's.
---@field Date string # As the window shows it, in the client's own format.

---The open history of the Free Company chest (FreeCompanyChestLog;
---GameGUI.OpenFreeCompanyChestHistory), newest first, at most 100 moves. They arrive in
---parts, so read them about a second after the window opened. Moves in parts of the chest
---you may not look at are missing.
---@return Api.Inventory.FreeCompanyChestEntry[]? entries # New tables; nil while the history is closed.
function Inventory.GetFreeCompanyChestHistory() end

---Puts gil into the open Free Company chest. The gil moves when the server answers.
---@param gil integer At least 1; an error otherwise.
---@return boolean submitted
---@return string status Submitted, Unavailable (window closed, gil not loaded, a move still waiting, no Deposit access, or more gil than you hold or the chest takes) or NativeFault.
function Inventory.DepositFreeCompanyChestGil(gil) end

---Takes gil out of the open Free Company chest. The gil moves when the server answers.
---@param gil integer At least 1; an error otherwise.
---@return boolean submitted
---@return string status Submitted, Unavailable (window closed, gil not loaded, a move still waiting, no Full access, or more gil than the chest holds or you can carry) or NativeFault.
function Inventory.WithdrawFreeCompanyChestGil(gil) end

---Opens the saddlebag window (InventoryBuddy) as the Chocobo Saddlebag main command does;
---the game then loads the contents. Read them after the window is visible
---(GameGUI.IsWindowVisible("InventoryBuddy")) and a moment more. The game refuses it in flight.
---@return boolean submitted True also while it is already open.
---@return string status Submitted, Unavailable (not unlocked, or the game would not open it now) or NativeFault.
function Inventory.OpenSaddlebags() end

---A carried stack the active profile's Inventory settings sell.
---@class Api.Inventory.Disposal
---@field ContainerType integer # InventoryType value: a bag page or an armoury chest compartment.
---@field Slot integer # Native zero-based slot number.
---@field ItemId integer # Item row ID (HQ offset removed).
---@field Quantity integer
---@field IsHQ boolean
---@field UnitPrice integer # Item.PriceLow, the gil a vendor pays for one.
---@field Rule integer? # One-based index of the deciding filter; nil when the item's choice or a once-order decided.
---@field MarketPrice integer? # Gil one unit fetches on the home world's market (Market.GetKnownPrice UnitPrice); nil when unknown or not sold there, or the game marks this stack Market Prohibited (such as spiritbonded gear).
---@field ForMarket boolean # Keep it for the market: the item's choice, the filter's Outcome or the once-order's place; with Outcome "best", the item's sold stacks (bags and armoury chest) together beat the vendor by MarketMinGil, and it sells at least 0.2 units a day, or its price after tax is 10 times the vendor's with at least 5,000 gil more. Always false for a Market Prohibited stack.
---@field Sell boolean # The settings sell it (a filter, the item's Vendor or Market choice, or a once-order); false for a crafting material only kept for the saddlebags.
---@field Once boolean # A once-order of the character sells it (Inventory.SetOnceOrder).
---@field Store boolean # A crafting material (a recipe's ingredient) while KeepMaterials is on, whether a filter takes it or not: kept in the saddlebags for later recipes instead of a vendor. Never gear, and not one on the Keep or AlwaysSell list, in a gear set, with materia, collectable or unique.

---The stacks in the bags and the armoury chest (not soul crystals) the active profile's
---Inventory settings (Profile.Inventory) sell or keep for the saddlebags (Sell, Store), in container order. Reads the containers,
---the gear sets, the job levels and Data.bin each call.
---@return Api.Inventory.Disposal[]? disposals # A new list; nil while any of them cannot be read, and for a moment after a zone change while the game's market check is not ready (ForMarket would be wrong).
function Inventory.GetDisposals() end

---The next carried stack the Inventory settings sell, skipping items a caller still needs
---and crafting materials only kept for the saddlebags (Sell false). API-Lib helper.
---@param reserved? table<integer, boolean> Item IDs to leave alone, such as what a running plan still needs.
---@param container? integer InventoryGroup.PlayerBags or one InventoryType (an armoury chest compartment); nil any.
---@return Api.InventorySlot? slot # Nil when none is left or nothing can be read.
---@return Api.Inventory.Disposal? disposal
function Inventory.FindDisposal(reserved, container) end

---The next stack in the bags worth using (the item's ItemAction): one of `always`, whatever
---it does, while one bag slot more than `keepFree` is free; one that unlocks
---something the character does not have yet (a minion, mount, orchestrion roll, Triple
---Triad card, emote or hairstyle, barding, fashion accessory, facewear, master recipe
---book or framer's kit; an unknown state, such as a framer's kit's, counts), a gear
---set that unpacks into its pieces
---(ArchiveItem), a random-prize coffer (Wrapped Present, Venture Coffer, Fete Present,
---Materiel Container 3.0 and 4.0, Sanctuary Materiel Container and Keybound Coffer), job
---quest armor (Valor Armor Coffer and the like) or a quest gear coffer (Level N Weapon Coffer,
---White Oak to Ra'Kaznar), on a class or job it holds gear for that has reached its level.
---Other coffers whose gear depends on the job at opening are left alone. A gear set or coffer
---counts only while at least `keepFree` bag slots stay free after its contents arrive.
---Use it with Actions.Use(ActionType.Item, id), id slot.ItemId plus 1000000 for an HQ
---stack (slot.IsHQ), while standing on foot outside combat and dialogue. API-Lib helper.
---@param skip? table<integer, boolean> Item IDs to leave out, such as ones the game refused.
---@param keepFree? integer Bag slots listed items, gear sets and coffers leave free, such as the Inventory settings' ActBelow. Default 0.
---@param always? table<integer, boolean> Item IDs to use whatever they do, such as the Inventory settings' AlwaysUse.
---@return Api.InventorySlot? slot
---@return string? kind # Listed, Minion, Mount, OrchestrionRoll, Card, Unlock, Barding, FashionAccessory, FramersKit, Facewear, RecipeBook, GearSet or Coffer.
function Inventory.FindItemToUse(skip, keepFree, always) end

---The food in the bags that helps a job most: for gatherers the most GP, Gathering and
---Perception, for crafters the most CP, Craftsmanship and Control (HQ values for HQ
---stacks); with none of those, or for other jobs, any food, the cheapest first. Food
---gives the Well Fed status (48) and its experience bonus. Use it with
---Actions.Use(ActionType.Item, id), id slot.ItemId plus 1000000 for an HQ stack
---(slot.IsHQ); by the base ID an HQ stack is refused ("You do not have that item").
---API-Lib helper.
---@param classJobId integer ClassJob row ID.
---@param keep? table<integer, boolean> Item IDs never to eat, such as the Never sell list.
---@return Api.InventorySlot? slot
---@return number score # The job's stats from it; 0 for food without them.
function Inventory.FindFood(classJobId, keep) end

---The medicine in the bags that raises a combat job's main attribute (ClassJob.PrimaryStat)
---most, by its cap (the HQ cap for an HQ stack): a tincture or gemdraught. It gives the
---Medicated status (49) for 30 s. Use it with Actions.Use(ActionType.Item, id), id
---slot.ItemId plus 1000000 for an HQ stack (slot.IsHQ); the item's action handle
---(Actions.GetAction) tells when the game takes it. API-Lib helper.
---@param classJobId integer ClassJob row ID.
---@param keep? table<integer, boolean> Item IDs never to use.
---@return Api.InventorySlot? slot # Nil without one, and for a job without a main attribute.
---@return number score # The attribute cap of its bonus; 0 without a slot.
function Inventory.FindPotion(classJobId, keep) end

---Whether an item is a crafting material: an ingredient of a recipe, and not gear. Static data.
---@param itemId integer Item row ID; HQ and collectable offsets are removed. Raises for another value.
---@return boolean material False also while the game data cannot be read.
function Inventory.IsCraftingMaterial(itemId) end

---The player's choice for an item in the shared item lists: Keep (never sold), Use (never
---sold, used while carried with UseItems on), Vendor or Market (always sold there); nil
---when the filters decide.
---@param itemId integer Item row ID; HQ and collectable offsets are removed. Raises for another value.
---@return "Keep"|"Use"|"Vendor"|"Market"|nil choice
function Inventory.GetItemChoice(itemId) end

---Sets the player's choice for an item (see Inventory.GetItemChoice), replacing the old one.
---Raises for an invalid item or choice.
---Not available to community addons.
---@param itemId integer Item row ID; HQ and collectable offsets are removed.
---@param choice? "Keep"|"Use"|"Vendor"|"Market" Nil lets the filters decide.
---@return boolean saved False while the settings cannot be saved.
function Inventory.SetItemChoice(itemId, choice) end

---One once-order of the logged-in character.
---@class Api.Inventory.OnceOrder
---@field ItemId integer
---@field IsHQ boolean
---@field Quantity integer # Most units of the stack it sells.
---@field Place "Vendor"|"Market"
---@field Stored boolean # The market stack waits in the saddlebags (a Saddlebags sale record); bag stacks are no longer taken.

---The logged-in character's once-orders, oldest first, as new tables.
---@return Api.Inventory.OnceOrder[] orders # Empty while no character is loaded.
function Inventory.GetOnceOrders() end

---Orders the logged-in character to sell one stack of an item and quality once, at the
---next sale, whatever the item choices and filters say, also with materia, collectable,
---unique or a quest's hand-in; a gear set's item stays. The order takes the largest carried stack of `quantity`
---units or fewer, else the smallest larger one, and follows that stack's size. An order whose
---item and quality is no longer carried (bags and armoury chest) is removed when the bags are read.
---Replaces an order of the same item and quality; quantity 0 removes it. A Vendor sale
---record (Market.AddSaleRecord) ends it, a Retainer record counts it down, a Saddlebags
---record marks it Stored. At most 100 per character.
---@param itemId integer Item row ID; HQ and collectable offsets are removed.
---@param hq? boolean Default false.
---@param quantity integer 0 to 999999.
---@param place? "Vendor"|"Market" Required unless quantity is 0.
---@return boolean saved False without a character or past 100 orders. Raises for invalid values.
function Inventory.SetOnceOrder(itemId, hq, quantity, place) end

---Splits part of a stack into another available slot. Raises for a missing argument or one that is no whole number.
---@param containerType integer InventoryType value.
---@param slot integer Native slot number.
---@param quantity integer Amount to split, at least 1; raises otherwise.
---@return boolean submitted
---@return string status Submitted, Rejected (native code not zero, or the stack is not larger than quantity), Stale or NativeFault.
---@return integer? result Native result code; nil when the game was not called.
function Inventory.SplitItem(containerType, slot, quantity) end

---Requests that an item be discarded. Raises for a missing argument or one that is no whole number.
---@param containerType integer InventoryType value.
---@param slot integer Native slot number.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale or NativeFault.
---@return integer? result Native result code; nil when the game was not called.
function Inventory.DiscardItem(containerType, slot) end

---Requests repair for every repairable item in a physical container.
---@param containerType integer InventoryType value.
---@param useDarkMatter boolean? True: self-repair with Dark Matter. False or nil: a mender's repair for gil, in the mender's open repair window (Shop.RepairAll checks the window and the gil). Other types raise.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable, or NativeFault.
function Inventory.RepairAll(containerType, useDarkMatter) end

---Cached item rows and common localized item values. Rows are immutable and shared across addons.
---@class Api.Items
---@type Api.Items
Items = {}

---Returns one cached Item row. Encoded HQ and collectable IDs are normalized to the base item ID.
---@param itemId integer Base or encoded item ID.
---@return Api.GameData.CachedRow? row
function Items.GetItemRow(itemId) end

---Returns the localized item name; a key item ID (2000000 and up) reads its EventItem row.
---@param itemId integer Base, encoded or key item ID.
---@return string? name
function Items.GetItemName(itemId) end

---Returns the localized item description.
---@param itemId integer Base or encoded item ID.
---@return string? description
function Items.GetItemDescription(itemId) end

---Returns the item icon ID; a key item ID (2000000 and up) reads its EventItem row.
---@param itemId integer Base, encoded or key item ID.
---@return integer? iconId
function Items.GetItemIconId(itemId) end

---Returns the item level.
---@param itemId integer Base or encoded item ID.
---@return integer? itemLevel
function Items.GetItemLevel(itemId) end

---Returns the level required to equip the item.
---@param itemId integer Base or encoded item ID.
---@return integer? requiredLevel
function Items.GetRequiredLevel(itemId) end

---Return the status an item applies when used: its ItemAction applies a status (Action 816;
---the Grand Company and commercial gathering and crafting manuals, for one). Static data.
---API-Lib helper.
---@param itemId integer Base, HQ, or collectable item ID.
---@return integer? statusId # Nil for an item whose use applies no status this way.
function Items.GetUseStatus(itemId) end

---Returns the item's localized UI category name.
---@param itemId integer Base or encoded item ID.
---@return string? name
function Items.GetItemUICategoryName(itemId) end

---Returns the item's localized search category name.
---@param itemId integer Base or encoded item ID.
---@return string? name
function Items.GetItemSearchCategoryName(itemId) end

---One way to get an item that players observed. Immutable shared value.
---@class Api.Items.Source
---@field Kind "Drop"|"Instance"|"Loot"|"Desynth"|"Reduction"|"Fate" # Names the sheet of SourceId.
---@field SourceId integer # Drop: BNpcName; Instance: InstanceContent; Loot: the coffer or map Item; Desynth and Reduction: the Item taken apart; Fate: Fate.

---Where an item comes from besides shops, crafting and gathering: enemy drops, duty chests,
---coffers and maps, desynthesis, aetherial reduction and FATE rewards, as players observed
---them. Community data in Data.bin; not complete and not from the game's files. API-Lib helper.
---@param itemId integer Base or encoded item ID.
---@return Api.Items.Source[]? sources # Shared immutable list; empty when no source is known; nil when Data.bin has no source table.
function Items.GetItemSources(itemId) end

---The items one source gives, such as what an enemy drops. API-Lib helper.
---@param kind "Drop"|"Instance"|"Loot"|"Desynth"|"Reduction"|"Fate"
---@param sourceId integer # The source's row ID in the sheet the kind names.
---@return integer[]? itemIds # A new list of Item IDs; nil when Data.bin has no source table or index.
function Items.FindItemsFromSource(kind, sourceId) end

---What one collectable turn-in shop pays for an item.
---@class Api.Items.CollectableReward
---@field ShopId integer # CollectablesShop row ID.
---@field ShopName string? # Nil when the shop has no name.
---@field Kind "Scrip"|"Item"? # Reward kind; nil for an unknown shop type.
---@field ItemId integer? # Item paid out: the scrip item or the reward item. Nil for a scrip before login.
---@field SpecialId integer? # Scrips only: the special currency ID (see Inventory.GetItemIdBySpecialId).
---@field Tab integer # The appraiser window's job tab: 1 Carpenter to 11 Fisher (GameGUI.SelectCollectablesTab); the job is ClassJob Tab + 7.
---@field LevelMin integer # Class level range the shop lists the item for.
---@field LevelMax integer
---@field LowCollectability integer # Lowest collectability the shop takes.
---@field MidCollectability integer # 0 when the item has no middle tier.
---@field HighCollectability integer # 0 when the item has no high tier.
---@field LowReward integer # Amount paid at each tier.
---@field MidReward integer
---@field HighReward integer
---@field LowExp integer? # Scrips only: the experience each tier pays the job, in thousandths of what the item's level needs for the next one.
---@field MidExp integer?
---@field HighExp integer?
---@field Tier integer? # 1 low, 2 middle, 3 high for the collectability asked about; nil when it is below LowCollectability or none was given.
---@field Amount integer? # Amount paid at Tier.

---What collectable turn-in shops (scrip exchange and item exchanges) pay for an item, with
---the reward tier of a collectability. Static data; a new list each call. API-Lib helper.
---@param itemId integer # Base or collectable item ID.
---@param collectability? integer # Collectability to rate.
---@return Api.Items.CollectableReward[] rewards # Empty when no shop takes the item.
function Items.GetCollectableRewards(itemId, collectability) end

---The collectables a turn-in shop pays with an item: a scrip such as Purple Crafters' Scrip
---(33913), or an item reward. Static data, read once; a new list each call. API-Lib helper.
---@param rewardItemId integer # Item row ID of the scrip or the reward item.
---@return integer[] itemIds # Base item IDs, sorted; empty when no turn-in pays with it.
function Items.FindCollectablesByReward(rewardItemId) end

---Every static way to an item. Shared and read-only, lists included; copy the value before editing.
---@class Api.Items.Ways
---@field ItemId integer # Base item ID.
---@field Name string? # Nil for an unknown item.
---@field PriceMid integer # The usual vendor price of one (Item.PriceMid); 0 unknown.
---@field Recipes Api.Crafting.Recipe[] # Recipes that make it (Crafting.FindRecipes).
---@field Points Api.Gathering.Point[] # Gathering points that yield it, every base and point.
---@field Vendors Api.Shop.Vendor[] # Gil shop NPCs that sell it (Shop.FindVendors; at most 16).
---@field Exchanges Api.Shop.ExchangeOfferInfo[] # Exchange shop entries that hand it out; empty where the game data lacks the lookup.
---@field CompanyOffers Api.Shop.GrandCompanyOffer[] # Grand Company seal shop offers.
---@field IsMarketable boolean # The market board trades it: a search category and not untradable.
---@field Observed Api.Items.Source[] # Drops, chests, coffers, desynthesis, reduction and FATE rewards players observed; empty without the table.

---Every static way to an item: recipes, gathering points, vendors, exchange and company
---seal offers, market board tradability and the observed sources, read once per item.
---Which way fits a character now (levels, gil, reach) is MinionCore's ItemSources.Options.
---API-Lib helper.
---@param itemId integer Base or encoded item ID.
---@return Api.Items.Ways ways
function Items.GetWays(itemId) end

---Roll choices.
---@class Api.Loot.RollType
---@field Need 1
---@field Greed 2
---@field Pass 5

---Need/greed roll availability states.
---@class Api.Loot.RollState
---@field UpToNeed 0
---@field UpToGreed 1
---@field UpToPass 2
---@field Rolled 17
---@field Unavailable 21
---@field Unknown 28

---Need/greed result values.
---@class Api.Loot.RollResult
---@field UnAwarded 0
---@field Needed 1
---@field Greeded 2
---@field Passed 5
---@field Awarded 6
---@field Unknown 7

---Loot mode values.
---@class Api.Loot.Mode
---@field Normal 0
---@field GreedOnly 1
---@field Unavailable 2
---@field LootMasterGreedOnly 3
---@field Unknown 4

---One need/greed slot. The handle names the slot, not the item: the game compacts the
---slots, so compare ItemId and ChestObjectId before acting on a handle kept from an
---earlier update. Properties are nil while the slot is empty.
---@class Api.LootItem
---@field Index integer # One-based slot.
---@field ItemId integer? # Item row ID without the HQ offset.
---@field IsHQ boolean?
---@field Quantity integer?
---@field ChestObjectId integer?
---@field ChestItemIndex integer?
---@field GlamourItemId integer? # Nil without a glamour.
---@field RollState integer? # A Loot.RollState value.
---@field RollResult integer? # A Loot.RollResult value.
---@field RollValue integer?
---@field IsWeekly boolean?
---@field TimeRemaining number? # Seconds.
---@field MaxTime number? # Seconds.
---@field Mode integer? # A Loot.Mode value.
local LootItemHandle = {}

---Materia at one position. Raises outside 1..5.
---@param index integer
---@return integer? materiaId # Nil for an empty position.
---@return integer? grade
function LootItemHandle:GetMateria(index) end

---@return integer? stain1 # Nil for an undyed channel.
---@return integer? stain2
function LootItemHandle:GetStains() end

---Need/greed loot. The DLL copies every slot once per update, on first use; slot handles
---are reused read-only handles. Loot.CanRoll and Loot.Roll (API-Lib) apply the window's
---roll rules.
---@class Api.Loot
---@field SlotCount integer # Need/greed slots (16).
---@field RollType Api.Loot.RollType
---@field RollState Api.Loot.RollState
---@field RollResult Api.Loot.RollResult
---@field Mode Api.Loot.Mode
---@type Api.Loot
Loot = {}

---Returns the reused slot handle, or nil while the slot is empty. Raises outside 1..SlotCount.
---@param slot integer
---@return Api.LootItem? item
function Loot.GetItem(slot) end

---Report whether the need/greed window accepts a choice for a slot: the item is unawarded
---and still open, Need only while Need is offered, Greed only while Greed is offered. API-Lib helper.
---@param slot integer
---@param choice integer A Loot.RollType value. Raises for other values.
---@return boolean allowed
function Loot.CanRoll(slot, choice) end

---Roll on a slot. Rejected when the window does not offer the choice (Loot.CanRoll).
---The server decides; the result arrives later in the slot. API-Lib helper.
---@param slot integer
---@param choice integer A Loot.RollType value.
---@return boolean submitted
---@return string status Submitted, Rejected, Stale (the slot changed this update), Unavailable or NativeFault.
function Loot.Roll(slot, choice) end

---Return the first slot handle holding an item. API-Lib helper.
---@param itemId integer
---@return Api.LootItem? item
function Loot.FindItem(itemId) end

---The open gil shop window. Properties are nil once it has closed.
---@class Api.GilShop
---@field EventId integer?
---@field IsBuyback boolean? # The buyback tab is shown.
---@field IsTradingWithRetainer boolean?
---@field IsBusy boolean? # A purchase, sale or confirmation is in progress.
---@field IsPurchasePending boolean?
---@field OfferCount integer?
local GilShopHandle = {}

---Returns the reused offer handle of a window position, or nil past OfferCount. Raises outside 1..60.
---@param index integer
---@return Api.GilShopOffer? offer
function GilShopHandle:GetOffer(index) end

---One offer position of the gil shop window.
---@class Api.GilShopOffer
---@field Index integer # One-based window position.
---@field ItemId integer?
---@field IsHQ boolean?
---@field UnitPrice integer? # Gil.
---@field Owned integer?
---@field Quantity integer? # Buyback offers sell this quantity; 1 otherwise.
---@field IsBuyback boolean?
---@field StackSize integer? # Largest purchase quantity; nil for buyback offers.
---@field IsUnique boolean? # Nil for buyback offers.
---@field SubRowId integer? # GilShopItem sub-row; nil for buyback offers.

---The open exchange shop window (currency shops and item exchanges). Properties are nil
---once it has closed.
---@class Api.ExchangeShop
---@field EventId integer?
---@field IsCurrencyShop boolean? # Every offer costs CurrencyItemId.
---@field CurrentTab integer? # One-based tab; nil without tabs.
---@field TabCount integer?
---@field CurrencyItemId integer? # Currency shops only.
---@field CurrencyOwned integer?
---@field IsLoading boolean? # The game is still loading item rows.
---@field IsTransactionPending boolean?
---@field IsPurchasePending boolean?
---@field OfferCount integer? # Offers of the selected tab.
local ExchangeShopHandle = {}

---Returns the reused offer handle of a window position, or nil past OfferCount. Raises outside 1..256.
---@param index integer
---@return Api.ExchangeShopOffer? offer
function ExchangeShopHandle:GetOffer(index) end

---One offer of the selected exchange shop tab.
---@class Api.ExchangeShopOffer
---@field Index integer
---@field ShopRow integer? # Position from 1 in the shop's whole list, every tab counted; Index counts the selected tab only.
---@field StackSize integer?
---@field InputLimit integer?
---@field IsUnique boolean?
---@field IsRestricted boolean?
---@field IsLoaded boolean? # Every item row is resolved.
local ExchangeShopOfferHandle = {}

---An item the offer gives. All values are nil for an empty position. Raises outside 1..2.
---@param index integer
---@return integer? itemId
---@return boolean? isHQ
---@return integer? quantity
---@return integer? owned
---@return integer? collectability # Nil when not collectable.
function ExchangeShopOfferHandle:GetReceive(index) end

---An item the offer costs. All values are nil for an empty position. Raises outside 1..3.
---@param index integer
---@return integer? itemId
---@return boolean? isHQ
---@return integer? quantity
---@return integer? owned
---@return integer? collectability
function ExchangeShopOfferHandle:GetCost(index) end

---Shops. The DLL copies the open gil shop and exchange shop once per update, on first use;
---the handles are reused read-only handles. Commands call the gil shop's own purchase and
---sale paths; the game owns dialogs and confirmation. Purchase rules are API-Lib helpers.
---@class Api.Shop
---@type Api.Shop
Shop = {}

---@return Api.GilShop? shop Reused handle, or nil while no gil shop window is open.
function Shop.GetGilShop() end

---@return Api.ExchangeShop? shop Reused handle, or nil while no supported exchange window is open.
function Shop.GetExchangeShop() end

---The open gear vendor exchange window (InclusionShop, such as Foundation's Poetics vendors),
---read from the window's values; Shop.GetExchangeShop does not cover it.
---@class Api.InclusionShop
---@field TabCount integer
---@field CurrentTab integer # Position from 1.
---@field SeriesCount integer # Series of the shown tab, the empty first entry not counted.
---@field CurrentSeries integer # Position from 1; 0 while no series is chosen (the list is empty then).
---@field RowCount integer # Rows of the shown series.
---@field IsPurchasePending boolean # The game asks to confirm an exchange (ShopExchangeItemDialog).
---@field IsTransactionPending boolean # The last exchange has not arrived yet (its owned count unchanged, 3 s at most).

---The open gear vendor exchange window, or nil while it is closed. A new table on every
---call: read it once per update. API-Lib helper.
---@return Api.InclusionShop? shop
function Shop.GetInclusionShop() end

---An item of a free shop's window.
---@class Api.FreeShopItem
---@field ItemId integer
---@field Name string
---@field IsOwned boolean # The window shows it as Owned; it is not handed out again.
---@field IsLocked boolean # The window shows it as Incomplete: its achievement is missing.
---@field Requirement string # The text of what it needs, in the client language.

---The open window of a shop that hands items over without a cost (FreeShop, such as
---Wayward Gaheel Ja's Whalaqee totems); Shop.GetExchangeShop does not cover it.
---@class Api.FreeShop
---@field Items Api.FreeShopItem[]
---@field IsPurchasePending boolean # The game asks to confirm (SelectYesno).
---@field IsTransactionPending boolean # The last item taken has not arrived yet (3 s at most).

---The open free shop, or nil while it is closed. A new table on every call: read it once
---per update. API-Lib helper.
---@return Api.FreeShop? shop
function Shop.GetFreeShop() end

---Sell a whole inventory stack to the open gil shop; the game may ask to confirm.
---@param slot Api.InventorySlot
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Shop.SellItem(slot) end

---Return the gil shop offer of an item. API-Lib helper.
---@param itemId integer
---@param isHQ? boolean Match only this quality.
---@return Api.GilShopOffer? offer
function Shop.FindGilShopOffer(itemId, isHQ) end

---Buy an item from the open gil shop after the window's own rules: the shop is idle, the
---quantity fits the stack, a unique item is not owned, the total price fits and the
---character carries that much gil. Buyback offers are bought whole. The game then asks
---to confirm the purchase (Shop.ConfirmPurchase). API-Lib helper.
---@param itemId integer Item row ID.
---@param quantity? integer Default 1.
---@param isHQ? boolean Buy only this quality; default either.
---@return boolean submitted
---@return string status Submitted, Pending, Rejected, NotEnoughGil, Unavailable (also when the shop does not offer the item) or NativeFault.
function Shop.Buy(itemId, quantity, isHQ) end

---Answer the question the game asks after Shop.Buy ("Purchase 2 Potion for 56 gil?") or
---Shop.Exchange ("Exchange 910 MGC for the following item?", or a gear vendor's
---ShopExchangeItemDialog). Only the shop's own question is answered: the gil, exchange or
---free shop has a purchase pending and the SelectYesno window shows, or the gear vendor's
---question shows. API-Lib helper.
---@param yes? boolean Default true; false cancels the purchase.
---@return boolean submitted
---@return string status Submitted, Pending (the question is not shown yet), Unavailable (no purchase pending) or NativeFault.
function Shop.ConfirmPurchase(yes) end

---Exchange currency for an item in the open currency shop (the ShopExchangeCurrency
---window, ExchangeShop.IsCurrencyShop) after the window's own rules: the shop is idle,
---the quantity fits the offer's InputLimit, a unique item is not owned and the character
---holds the currency. An item on another tab is looked for tab by tab, so call it once
---per update until it returns true. In a gear vendor's window (InclusionShop) the item,
---either quality, is looked for series by series and tab by tab, the quantity must fit what
---the window allows (at most 99), and the shop stays Pending until the last exchange
---arrived (3 s at most). In a free shop's window (FreeShop) one unlocked item not owned yet
---is taken per call. The game then asks to confirm (Shop.ConfirmPurchase).
---A GameGUI action. API-Lib helper.
---@param itemId integer Item row ID.
---@param quantity? integer Default 1, at most 999.
---@return boolean submitted
---@return string status Submitted, Selecting (another tab or series is shown; call again), Pending, NotListed (no tab offers the item), Rejected, NotEnoughCurrency, Unavailable or NativeFault.
function Shop.Exchange(itemId, quantity) end

---Shows a tab of the open currency shop's exchange window. A GameGUI action. API-Lib helper.
---@param tab integer Position from 1, as ExchangeShop.CurrentTab counts it.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Shop.SelectExchangeTab(tab, index) end

---Shows a tab of the open gear or scrip vendor's exchange window (InclusionShop); its series
---list goes back to the placeholder. Shop.Exchange searches the tabs by itself. A GameGUI
---action. API-Lib helper.
---@param tab integer Position from 1, as Api.InclusionShop.CurrentTab counts it.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Shop.SelectInclusionTab(tab, index) end

---Shows a series of the shown tab of a gear or scrip vendor's exchange window
---(InclusionShop). A GameGUI action. API-Lib helper.
---@param series integer List position from 1, the placeholder not counted.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Shop.SelectInclusionSeries(series, index) end

---Closes the open exchange window, a currency shop's, a gear vendor's (InclusionShop) or a
---free shop's (FreeShop),
---which ends the NPC's event. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Shop.CloseExchange(index) end

---The menu texts that lead to a shop or an NPC service, in the client language: its own
---option text (GilShop or SpecialShop Name, CustomTalk MainOption such as "Repair Gear"),
---then those of the submenus and tabbed exchanges that open it (InclusionShop ShopName,
---such as "Scrip Exchange"). An NPC with several services shows a menu first; pass the
---list to GameGUI.ChooseMenuOption in each menu. API-Lib helper.
---@param handlerId integer GilShop, SpecialShop, InclusionShop or CustomTalk row ID, such as Shop.Vendor.ShopId.
---@return string[] texts # A new list; empty when no menu names the handler.
function Shop.GetMenuTexts(handlerId) end

---Where menders stand: NPCs that repair gear for gil, without those marked with
---Shop.MarkVendorAbsent. ShopId is the mender's repair script (a CustomTalk row ID)
---for Shop.GetMenuTexts. Static data. API-Lib helper.
---@param territoryId? integer Only menders in this TerritoryType; default all, at most 256.
---@return Api.Shop.Vendor[] menders # A new list.
function Shop.FindMenders(territoryId) end

---The mender nearest to the player, ranked like Shop.FindNearestVendor. API-Lib helper.
---@param options? Api.Travel.RouteOptions
---@return Api.Shop.Vendor? mender
---@return number? seconds
---@return string status # Here, Reachable, Unreachable, NotReady or NoVendor.
function Shop.FindNearestMender(options) end

---The vendor that sells an item nearest to the player: in the player's zone the nearest
---by distance, else the first of the zone the player reaches soonest (Travel.GetZoneCosts).
---With options.Query, an in-zone vendor the navmesh does not join to the player's area (a
---part of the zone a later quest opens) is left out by the query's IsReachable alone, without
---a route search; one reached only by a lift or another aetheryte of the zone is left out too
---while the player stands on the other side. No check while the mesh loads or rebuilds.
---Vendors in a residential district's subdivision are left out outside the player's zone:
---journeys arrive in its main division, where the same NPCs stand. Up to 256 vendors outside the
---zone are weighed, not only the 16 of Shop.FindVendors. API-Lib helper.
---@param itemId integer Item row ID.
---@param options? Api.Travel.RouteOptions Route options; Query adds the walk check in the player's zone. Default the route search's defaults.
---@return Api.Shop.Vendor? vendor
---@return number? seconds # Travel to it: 0 in the zone, the route's estimate elsewhere.
---@return string status # Here, Reachable, Unreachable (no route to any vendor), NotReady (the travel graph or the player is not loaded; ask again) or NoVendor.
function Shop.FindNearestVendor(itemId, options) end

---The gil shop NPC nearest to the player, ranked like Shop.FindNearestVendor; any gil shop
---also buys items. API-Lib helper.
---@param options? Api.Travel.RouteOptions
---@return Api.Shop.Vendor? vendor
---@return number? seconds
---@return string status # Here, Reachable, Unreachable, NotReady or NoVendor.
function Shop.FindNearestGilShop(options) end

---Marks a vendor as unusable: not standing at its place (an NPC that stands there only in
---some phase of the story), out of reach, or its menu has no option for the shop. Shop.FindNearestVendor
---and Shop.FindNearestGilShop skip it for the rest of the Lua session. API-Lib helper.
---@param vendor Api.Shop.Vendor A vendor one of the searches returned. Raises otherwise.
function Shop.MarkVendorAbsent(vendor) end

---Whether Shop.MarkVendorAbsent marked a vendor this Lua session, for searches over
---Shop.FindShopVendors. API-Lib helper.
---@param vendor Api.Shop.Vendor A vendor record. Raises otherwise.
---@return boolean absent
function Shop.IsVendorAbsent(vendor) end

---Whether a gil shop takes an item: a selling price (Item.PriceLow) and not unique;
---untradable items sell too. API-Lib helper.
---@param itemId integer Item row ID.
---@return boolean sellable
---@return string? reason # Why not: NoPrice, Unique or Unknown (no Item row).
function Shop.IsSellable(itemId) end

---One place where a market board stands.
---@class Api.Shop.MarketBoard
---@field EObjId integer # EObj row ID of the board.
---@field TerritoryId integer # TerritoryType row ID.
---@field X number # World position.
---@field Y number
---@field Z number

---Where market boards stand: the "market board" event objects (EObjName) at their
---layout placements, read once. Static data; a new list. API-Lib helper.
---@param territoryId? integer # Only this TerritoryType; default all.
---@return Api.Shop.MarketBoard[] boards # At most 256.
function Shop.FindMarketBoards(territoryId) end

---The market board nearest to the player: in the player's zone the nearest by distance,
---else by travel route, ranked as Shop.FindNearestVendor. API-Lib helper.
---@param options? Api.Travel.RouteOptions
---@return Api.Shop.MarketBoard? board
---@return number? seconds # Travel to it: 0 in the zone, the route's estimate elsewhere.
---@return string status # Here, Reachable, Unreachable, NotReady or NoVendor (no board is known).
function Shop.FindNearestMarketBoard(options) end

---Where public summoning bells stand: the "summoning bell" event objects (EObjName) at
---their layout placements, read once, such as those in the city markets. Bells inside
---houses are not included. Static data; a new list. API-Lib helper.
---@param territoryId? integer # Only this TerritoryType; default all.
---@return Api.Shop.MarketBoard[] bells # At most 256; EObjId is the bell's EObj row.
function Shop.FindSummoningBells(territoryId) end

---The summoning bell nearest to the player: in the player's zone the nearest by
---distance, else by travel route, ranked as Shop.FindNearestVendor. API-Lib helper.
---@param options? Api.Travel.RouteOptions
---@return Api.Shop.MarketBoard? bell
---@return number? seconds # Travel to it: 0 in the zone, the route's estimate elsewhere.
---@return string status # Here, Reachable, Unreachable, NotReady or NoVendor (no bell is known).
function Shop.FindNearestSummoningBell(options) end

---Where gil shop NPCs stand: NPCs that open any gil shop, which also buys items. The
---first call reads the GilShop sheet once and looks each shop's NPCs up once (about
---1,100 shops). Static data. API-Lib helper.
---@param territoryId? integer Only NPCs in this TerritoryType; default all, at most 64.
---@return Api.Shop.Vendor[] vendors # A new list of at most 64; empty when no placed NPC opens a gil shop there.
function Shop.FindGilShops(territoryId) end

---Repair every equipped item at a mender for gil, in the mender's open repair window
---(choose the repair option first, Shop.GetMenuTexts). Checks that the character carries
---the window's total cost. The game repairs; the items' Condition shows the result.
---API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Done (nothing to repair), NotEnoughGil, Unavailable (no mender's repair window) or NativeFault.
function Shop.RepairAll() end

---One place where an NPC of a shop stands, from the game's data. An NPC with several
---placements gives one record per placement; placements on a festival layer (a seasonal
---event, World.NpcPlacement FestivalId) are left out.
---@class Api.Shop.Vendor
---@field ShopId integer # GilShop, SpecialShop or GCShop row ID; for a mender (Shop.FindMenders) its repair script, a CustomTalk row ID.
---@field NpcBaseId integer # ENpcBase row ID.
---@field TerritoryId integer # TerritoryType row ID.
---@field X number # World position, see World.GetNpcPlacements.
---@field Y number
---@field Z number

---Where the NPCs of a shop stand: NPCs that open it directly or through a menu, a
---quest gate, an exchange tab or a talk script (its Script arguments, or its SpecialLinks
---window: 3866626 gives the collectable appraisers). An NPC whose only way to the shop is a
---gate (PreHandler UnlockQuest, or the PREQUEST line before the NPC's line in that talk
---script) whose quest the character has not completed is left out. API-Lib helper.
---@param shopId integer # GilShop, SpecialShop, GCShop or CollectablesShop row ID.
---@param territoryId? integer # Only NPCs in this TerritoryType; default all.
---@param limit? integer # At most this many records, 1 to 256; default 16 (an NPC standing in many copies of a zone fills them fast).
---@return Api.Shop.Vendor[] vendors # A new list; empty when no placed NPC opens the shop.
function Shop.FindShopVendors(shopId, territoryId, limit) end

---Vendors that sell an item for gil, with where they stand (see Shop.FindShopVendors).
---Gil shops only: an item no gil shop sells, such as the Fire Shard (Item 2), has none; exchange
---shops are Shop.FindExchangeOffers. Static data and the character's quests: needs no travel graph or open window.
---A shop that opens only after a quest (GilShop Quest), and an offer
---the shop shows only after a quest, that the character has not completed, or after an
---achievement (the Calamity Salvager's), are left out. API-Lib
---helper. An item sold widely has more than 16 vendors: ask for the current zone first.
---@param itemId integer Item row ID.
---@param territoryId? integer Only vendors in this TerritoryType; default all.
---@return Api.Shop.Vendor[] vendors # A new list of at most 16; empty when no placed vendor sells the item.
function Shop.FindVendors(itemId, territoryId) end

---Gear a gil shop sells that a job can wear.
---@class Api.Shop.VendorGear
---@field ItemId integer
---@field Slot integer # Equipped-items slot it fills (0 main hand, 1 off hand, 2 head, 3 body, 4 hands, 6 legs, 7 feet, 8 ears, 9 neck, 10 wrists, 11 ring).
---@field Ring boolean # A ring: it fits both ring slots (11 and 12).
---@field LevelEquip integer
---@field LevelItem integer
---@field Score integer # Shop.GetGearScore for the job.
---@field Price integer # PriceMid, gil.

---Return gear a job can wear up to a level that a gil shop sells, scored by the stats the job
---uses (Shop.GetGearScore); items without them (costumes) are left out for gatherers and
---crafters, and for combat jobs gear of another main attribute or with crafting or gathering
---stats; gear of one race or sex is left out. The first call for a job reads the gil shop items' rows once (about a tenth of a
---second) and keeps them. Gear no shop offers this
---character (Shop.FindVendors) is left out. API-Lib helper.
---@param classJobId integer ClassJob row ID.
---@param level integer Highest equip level.
---@return Api.Shop.VendorGear[] gear # A new list of shared records, in item order.
function Shop.FindVendorGear(classJobId, level) end

---Gear a job can wear that can be listed on the market board.
---@class Api.Shop.MarketGear
---@field ItemId integer
---@field Slot integer # Equipped-items slot it fills, as Api.Shop.VendorGear.Slot.
---@field Ring boolean # A ring: it fits both ring slots (11 and 12).
---@field LevelEquip integer
---@field LevelItem integer

---Return gear a job can wear up to a level that can be listed on the market board (an
---ItemSearchCategory, not untradable): of each EquipSlotCategory the 10 pieces of the
---highest item level, without pieces that also block another slot (a two-handed weapon's
---off hand excepted), without gear of one race or sex and without pieces whose main
---attribute (Strength, Dexterity, Intelligence, Mind) is not the job's
---ClassJob.PrimaryStat. The first call for a job and level starts a search on a DLL worker
---thread (it reads every Item row, off the game thread) and answers Pending; ask again on a
---later update. The list is kept for the Lua session. Prices are not included
---(Market.GetKnownPrice). API-Lib helper.
---@param classJobId integer ClassJob row ID.
---@param level integer Highest equip level.
---@return Api.Shop.MarketGear[]? gear # A new list of shared records; nil until found.
---@return string? status # Pending (searching), Busy (four searches queued; ask again), Unavailable (no Data.bin or an older DLL), InvalidJob or Failed.
---@return string? reason # With Failed: what the search missed.
function Shop.FindMarketGear(classJobId, level) end

---Return an item's gear score for a job: the sum of the job's stats (Disciples of the Land
---Gathering, Perception, GP; of the Hand Craftsmanship, Control, CP), else the item level for
---other jobs, 0 for gear of another main attribute, with crafting or gathering stats or of one
---race or sex. Static data. API-Lib helper.
---@param itemId integer Item row ID.
---@param classJobId integer ClassJob row ID.
---@return integer score # 0 for an unknown item or one without the stats.
function Shop.GetGearScore(itemId, classJobId) end

---One cost of an exchange shop entry.
---@class Api.Shop.ExchangeCost
---@field ItemId integer? # Item to pay. Nil for a special currency before login, or an unknown tomestone.
---@field Amount integer
---@field CostType integer # 1 HQ item, 2 tomestone, 3 special currency, 0 the item.
---@field SpecialId integer? # Special currency ID (CostType 3); see Inventory.GetItemIdBySpecialId.
---@field IsHQ boolean # The cost must be high quality.
---@field Collectability integer? # Lowest collectability the cost item needs; nil when not collectable.

---One exchange shop (SpecialShop) entry that hands out an item.
---@class Api.Shop.ExchangeOfferInfo
---@field ShopId integer # SpecialShop row ID; use with Shop.FindShopVendors.
---@field ShopName string? # Nil when the shop has no name.
---@field Entry integer # Entry of the shop, 1 to 60, in data order (not the window position).
---@field ItemId integer # The item asked for.
---@field Quantity integer # How many one exchange gives.
---@field IsHQ boolean
---@field QuestId integer? # Quest the entry needs; nil for none.
---@field AchievementId integer? # Achievement the entry needs (SpecialShop AchievementUnlock); nil for none.
---@field ShopQuestId integer? # Quest the whole shop needs (SpecialShop Quest); nil for none.
---@field FestivalId integer? # Seasonal event the shop belongs to (RequiredFestival); nil for none.
---@field DutyId integer? # ContentFinderCondition the shop needs (RequiredContentFinderCondition); nil for none.
---@field Costs Api.Shop.ExchangeCost[] # One to three costs.

---Exchange shop entries that hand out an item, for scrips, tomestones, other currencies
---or items. Costs name their items like the shop window; special currencies such as
---scrips are known after login. Static data; a new list each call. API-Lib helper.
---@param itemId integer # Base item ID.
---@return Api.Shop.ExchangeOfferInfo[]? offers # Empty when no shop hands it out; nil in the TW region, whose game data lacks this lookup.
function Shop.FindExchangeOffers(itemId) end

---One Grand Company seal exchange entry.
---@class Api.Shop.GrandCompanyOffer
---@field ItemId integer
---@field GrandCompany integer # GrandCompany row ID: 1 Maelstrom, 2 Twin Adder, 3 Immortal Flames.
---@field ShopId integer? # GCShop row ID of that company; use with Shop.FindShopVendors.
---@field Tier integer # Rank tab of the seal shop, from 1.
---@field SubCategory integer # Item tab of the seal shop, from 1.
---@field RequiredRank integer # GrandCompanyRank row ID needed.
---@field Seals integer # Seal cost of one.
---@field SortKey integer # Order within the tab.

---Grand Company seal exchange entries of an item. Static data; a new list. API-Lib helper.
---@param itemId integer # Base item ID.
---@return Api.Shop.GrandCompanyOffer[] offers # Empty when no company sells it.
function Shop.FindGrandCompanyOffers(itemId) end

---Market board search results. Properties are nil while the search proxy is unavailable.
---@class Api.MarketItemSearch
---@field ItemId integer? # Searched item; nil before a search.
---@field ListingCount integer? # General listings loaded: the rows of the current page up to the first blank one.
---@field ListingTotal integer? # General listings the server reported.
---@field IsComplete boolean? # ListingCount equals ListingTotal.
---@field IsSearching boolean? # The game's search flag; it stays set after the listings arrived, so read ListingCount.
---@field RetainerListingCount integer? # The player's own retainer listings.
local MarketItemSearchHandle = {}

---Returns the reused general listing handle, or nil past ListingCount. Raises outside 1..100.
---@param index integer
---@return Api.MarketListing? listing
function MarketItemSearchHandle:GetListing(index) end

---Returns the reused retainer listing handle, or nil past RetainerListingCount. Raises outside 1..20.
---@param index integer
---@return Api.MarketListing? listing
function MarketItemSearchHandle:GetRetainerListing(index) end

---One listing position. The handle names the position; the results change with each search.
---64-bit IDs are exact decimal strings.
---@class Api.MarketListing
---@field Index integer
---@field ItemId integer?
---@field IsHQ boolean?
---@field UnitPrice integer? # Gil.
---@field TotalTax integer?
---@field Quantity integer?
---@field ContainerIndex integer?
---@field Durability integer?
---@field Spiritbond integer?
---@field TownId integer?
---@field MateriaCount integer?
---@field CharacterName string? # Seller character or retainer.
---@field ListingId string?
---@field RetainerId string?
---@field ContentId string?
---@field ArtisanId string? # Nil when the item has no crafter signature.
local MarketListingHandle = {}

---Materia row ID at a position; nil past MateriaCount. Raises outside 1..5.
---@param index integer
---@return integer? materiaId
function MarketListingHandle:GetMateriaId(index) end

---Market board. The DLL copies the search results once per update, on first use. Commands
---call the game's own search, purchase, listing and withdrawal functions; the server decides.
---@class Api.Market
---@field RetainerMarketSlotCount integer # Retainer market slots (20).
---@type Api.Market
Market = {}

---@return Api.MarketItemSearch? search Reused handle, or nil while the proxy is unavailable.
function Market.GetItemSearch() end

---The listing the game last staged for purchase, as a new table; nil when none is staged.
---ListingId and RetainerId are nil when the game holds 0.
---@return { ListingId: string?, RetainerId: string?, ItemId: integer, Quantity: integer, UnitPrice: integer, TotalTax: integer, ContainerIndex: integer, TownId: integer, IsHQ: boolean }? purchase
function Market.GetLastPurchase() end

---Asking price of one of the player's retainer market slots.
---@param slot integer 1..RetainerMarketSlotCount. Raises outside.
---@return integer? price Gil; nil for an empty slot or while unavailable.
function Market.GetRetainerMarketPrice(slot) end

---Search the market board for an item. The market board window need not be open: without it the
---game's search request goes out directly. The listings arrive later in Market.GetItemSearch.
---@param itemId integer
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Market.Search(itemId) end

---Buy a general listing of the current results. New results can arrive at any time, so the
---call names the listing the caller read and returns Stale when the position now holds another.
---@param index integer Listing position.
---@param listingId string The listing's ListingId as the caller read it. Raises for a non-string.
---@return boolean submitted
---@return string status Submitted, Stale, Unavailable or NativeFault.
function Market.Purchase(index, listingId) end

---List an inventory item on a retainer market slot (the first free one, as the game
---fills them). The game validates the request. A listing takes at most 99 units, 9999
---from the Crystals or RetainerCrystals container; a larger quantity is Rejected and not
---sent, because the server drops the connection instead of refusing it. A quantity below
---the stack splits it, so confirm the listing by its market slot filling.
---@param slot Api.InventorySlot
---@param marketSlot integer 1..RetainerMarketSlotCount. Raises outside.
---@param quantity integer 1 to 99 (9999 from a crystal container), at most the stack.
---@param price integer Gil per item.
---@return boolean submitted
---@return string status Submitted, Rejected (above the listing cap), Unavailable or NativeFault.
function Market.ListItem(slot, marketSlot, quantity, price) end

---Move a retainer market listing back to the retainer, or to the player bags.
---@param marketSlot integer 1..RetainerMarketSlotCount. Raises outside.
---@param quantity integer
---@param toPlayerBags? boolean Default false.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Market.WithdrawListing(marketSlot, quantity, toPlayerBags) end

---What narrows the listings Market.FindCheapestListing considers.
---@class Api.Market.ListingOptions
---@field hq boolean? # Only high-quality listings.
---@field maxUnitPrice integer? # At most this many gil per unit.
---@field need integer? # Units still wanted: listings are ranked by their whole price (with tax) over the units of them that are needed, so a small listing beats a large one that is cheaper per unit.

---One general listing, copied from the results. A listing is bought whole.
---@class Api.Market.ListingSummary
---@field Index integer # Listing position, for Market.Purchase.
---@field ListingId string # Exact decimal listing ID, for Market.Purchase.
---@field ItemId integer
---@field IsHQ boolean
---@field UnitPrice integer # Gil per unit.
---@field Quantity integer # Units in the listing.
---@field TotalTax integer # Gil.

---The cheapest general listing of the current results for an item, by unit price (or
---by the gil paid per unit needed with options.need), as a new table. The results are those of the last Market.Search.
---API-Lib helper.
---@param itemId integer Item row ID.
---@param options? Api.Market.ListingOptions
---@return Api.Market.ListingSummary? listing
---@return string status Found, NoListing (none fits), Searching (no results yet while the search runs; ask again), Other (the results belong to another item) or NoSearch (no results: nothing was searched).
function Market.FindCheapestListing(itemId, options) end

---Market prices of one item on one world from Universalis (universalis.app), which
---collects what players' clients see on the market board: a price is as fresh as the
---last upload. Gil; 0 when unknown.
---@class Api.Market.Price
---@field ItemId integer
---@field MinPriceNQ integer # Cheapest NQ listing.
---@field MinPriceHQ integer # Cheapest HQ listing.
---@field AveragePriceNQ number # Average NQ sale of the last sales.
---@field AveragePriceHQ number # Average HQ sale of the last sales.
---@field SalesPerDay number # Units sold per day, NQ and HQ.
---@field UploadedAt integer # Unix time in seconds of the last upload; 0 never.

---Asks Universalis for the market prices of up to 100 items on one world, without
---an API key. Read the answer with Market.PollPrices. Universalis allows about 25
---requests per second; batch items and keep what you learned. API-Lib helper.
---@param itemIds integer[] Item row IDs, 1 to 100. Raises otherwise.
---@param worldId? integer World row ID; default the player's home world, where retainers sell.
---@return integer? requestId
---@return string? reason Why nothing was sent: NoWorld (no home world known yet), Busy (8 requests pending) or another refusal.
function Market.RequestPrices(itemIds, worldId) end

---The answer to Market.RequestPrices. Done and failed answers are returned once.
---API-Lib helper.
---@param requestId integer
---@return string state pending, done, failed or unknown (never issued or already read).
---@return table<integer, Api.Market.Price>? prices Keyed by item ID when done; items Universalis does not know are missing.
---@return string? reason Why it failed, such as "HTTP 429".
function Market.PollPrices(requestId) end

---A price in the price book, per world, item and quality. Gil; Unix seconds.
---@class Api.Market.KnownPrice
---@field Listing integer # Cheapest listing per unit; 0 unknown.
---@field Sold number # Average sale per unit; 0 unknown.
---@field SalesPerDay number? # Units sold a day; nil unknown.
---@field SeenAt integer # When the data is from; 0 never.
---@field AskedAt integer # When Universalis was last asked; 0 never.
---@field UnitPrice integer # The cheaper of Listing and Sold while SeenAt is at most 14 days old; 0 otherwise.

---A price from the price book the Profile Manager's Inventory page shows, kept by the
---DLL under the launcher directory for every character on this PC.
---@param itemId integer Item row ID.
---@param hq? boolean Default false.
---@param worldId? integer Default the home world.
---@return Api.Market.KnownPrice? price A new table; nil when none is known.
function Market.GetKnownPrice(itemId, hq, worldId) end

---Stores a price in the price book, such as a Market.PollPrices answer or what a market
---board search showed. Replaces the stored one. The book keeps at most 100,000 prices.
---@param itemId integer Item row ID, 1 to 999999; an HQ price passes hq, not the HQ item ID.
---@param hq boolean
---@param worldId integer World row ID, 1 or more.
---@param price { Listing: integer, Sold: number, SalesPerDay: number?, SeenAt: integer, AskedAt: integer? } Unix seconds, not more than a day in the future; AskedAt default 0.
---@return boolean stored False while the book is unavailable, and for a new price while it is full. Raises for invalid values.
function Market.SetKnownPrice(itemId, hq, worldId, price) end

---One record of what a bot mode did with a sold stack.
---@class Api.Market.SaleRecord
---@field Time integer # Unix seconds.
---@field WorldId integer
---@field ItemId integer
---@field IsHQ boolean
---@field Quantity integer
---@field Gil integer # Vendor: gil received. Saddlebags and Stored: the market value when stored. Retainer: the asking price times the quantity.
---@field Kind "Vendor"|"Saddlebags"|"Retainer"|"Stored" # Stored: a crafting material put into the saddlebags for later recipes.

---Adds a record to the logged-in character's sale history, which the Profile Manager's
---Inventory page shows (the newest 500 per character are kept). Time is now.
---@param record { ItemId: integer, IsHQ: boolean?, Quantity: integer, Gil: integer, Kind: "Vendor"|"Saddlebags"|"Retainer"|"Stored", WorldId: integer? } WorldId default the home world.
---@return boolean added False while the book is unavailable or no character is loaded. Raises for invalid values.
function Market.AddSaleRecord(record) end

---The logged-in character's sale history, newest first, as new tables; empty while no
---character is loaded.
---@param limit? integer 1 to 500; default all.
---@return Api.Market.SaleRecord[] records
function Market.GetSaleRecords(limit) end

---HTTPS requests to a fixed list of FFXIV services. Needs the `web-requests` feature
---(Premium; `Addon.HasFeature("web-requests")`); a store addon also needs its product
---marked Needs Premium. Allowed with any path: `universalis.app`, `xivapi.com`,
---`v2.xivapi.com`, `ffxivteamcraft.com`, `www.ffxivteamcraft.com`, `husbandomax.com`
---and `www.husbandomax.com`. Allowed below a path: Teamcraft's data on
---`raw.githubusercontent.com/ffxiv-teamcraft/...` and its shared lists on
---`firestore.googleapis.com/v1/projects/ffxivteamcraft/...`. Only `https://`, exact
---lower-case host names, no port, user information or fragment, no `.`/`..` path
---segments or encoded dots and slashes; at most 1024 bytes. Redirects are not followed.
---Each addon has at most 4 requests pending, all addons together 8; answers are at
---most 2 MiB and never cached. Respect each service's rate limits and terms.
---@class Api.Http
---@type Api.Http
Http = {}

---Sends a GET. Read the answer with Http.Poll.
---@param url string
---@return integer? requestId
---@return string? reason Why nothing was sent: NeedsPremium (the account lacks `web-requests`), NotAllowed (a store addon not marked Needs Premium), InvalidUrl, HostNotAllowed or Busy.
function Http.Get(url) end

---Sends a POST. Read the answer with Http.Poll.
---@param url string
---@param body string At most 64 KiB.
---@param contentType? string Default `application/json`; printable ASCII, at most 100 characters.
---@return integer? requestId
---@return string? reason As Http.Get, plus BodyTooLarge and InvalidContentType.
function Http.Post(url, body, contentType) end

---The answer to Http.Get or Http.Post. Done and failed answers are returned once,
---and only to the addon that sent the request.
---@param requestId integer
---@return 'pending'|'done'|'failed'|'unknown' state `done` for every HTTP answer, error statuses included; `unknown` for an ID never issued, already read or sent by another addon.
---@return integer status HTTP status; 0 without an answer.
---@return string? body The answer's body when done.
---@return string? reason Why it failed: no connection, ResponseTooLarge, or a refusal as in Http.Get.
function Http.Poll(requestId) end

---One roster position in the game's display order. Properties are nil past the roster.
---@class Api.Retainer
---@field Index integer
---@field Id string? # Exact decimal retainer ID.
---@field Name string?
---@field IsAvailable boolean? # The game's own Available flag of this roster entry (Retainer.Available). False for a retainer the bell cannot summon, such as one beyond a lapsed extra-retainer subscription.
---@field ClassJobId integer? # Nil before a class is assigned.
---@field Level integer?
---@field ItemCount integer? # Filled inventory slots; not updated while the retainer is summoned.
---@field Gil integer?
---@field Town integer? # Market town.
---@field MarketItemCount integer?
---@field VentureId integer? # RetainerTask row ID; nil without a venture.
---@field VentureComplete integer? # Unix time the venture completes.

---Retainer roster. The DLL copies the roster once per update, on first use. Venture lists
---are Agent.RetainerTaskSupply data. Every retainer workflow is Lua.
---@class Api.Retainers
---@field Capacity integer # Roster slots (10).
---@type Api.Retainers
Retainers = {}

---Use directly in a for loop: for index, retainer in Retainers.Iterate() do ... end
---The hired retainers in display order; nothing until the server has sent the roster.
---@return fun(...): integer?, Api.Retainer? iterator
function Retainers.Iterate() end

---Returns the reused handle of a roster position, or nil past the roster. Raises outside 1..Capacity.
---@param index integer
---@return Api.Retainer? retainer
function Retainers.GetRetainer(index) end

---@return Api.Retainer? retainer The retainer last selected at a summoning bell.
function Retainers.GetLastSelected() end

---@return integer? maximum Retainers the account may hire.
function Retainers.GetMaxEntitlement() end

---@return integer? objectId Object ID of the summoned retainer; nil while none is summoned.
function Retainers.GetSummonedObjectId() end

---One item of a retainer's inventory record: all its stacks of one quality.
---@class Api.Retainers.InventoryItem
---@field ItemId integer
---@field IsHQ boolean
---@field Quantity integer # Units of all its stacks.

---A retainer's inventory pages (RetainerPage1 to 7) as last summoned.
---@class Api.Retainers.Inventory
---@field Id string # Exact decimal retainer ID, as Api.Retainer.Id.
---@field Time integer # Unix seconds of the read.
---@field Items Api.Retainers.InventoryItem[]

---The logged-in character's retainer inventories as last summoned. The client holds a
---retainer's pages only while it is summoned; the runtime records them about once a second
---then, once the filled slots matched the roster's ItemCount, and keeps the record across
---sessions. A retainer never summoned since has no entry. Crystals, gear worn by the
---retainer and market listings are not included.
---@return Api.Retainers.Inventory[] inventories A new list; empty without a character.
function Retainers.GetInventories() end
---Unlock condition kinds accepted by Unlock.CheckCondition. The game's switch has no
---case for 11, so it answers false for that kind.
---@class Api.UnlockConditionType
---@field QuestComplete 1
---@field UnlockLink 2
---@field InstanceContentUnlocked 3
---@field InstanceContentCompleted 4
---@field EmoteUnlocked 5
---@field CompanionUnlocked 6
---@field MountUnlocked 7
---@field OrnamentUnlocked 8
---@field FramersKitUnlocked 9
---@field AlwaysTrue 10
---@field QuestAccepted 12
---@type Api.UnlockConditionType
UnlockConditionType = {}

---Names indexed by UnlockConditionType value.
---@type table<integer, string>
UnlockConditionTypeNames = {}

---Character unlock checks and cached static rows. Checks return nil while no character
---is loaded or the native check is unavailable, and raise for a missing argument or an
---ID outside the range the game's own storage covers (ranges below are for 7.56).
---@class Api.Unlock
---@type Api.Unlock
Unlock = {}

---ContentsNote completion bit.
---@param rowId integer ContentsNote row ID, 1 to 104.
---@return boolean? complete
function Unlock.IsChallengeLogComplete(rowId) end

---Whether an achievement is earned. The server sends the list only when asked:
---nil until then, see Unlock.RequestAchievements.
---@param achievementId integer Achievement row ID, 1 to 4079.
---@return boolean? complete
function Unlock.IsAchievementComplete(achievementId) end

---Asks the server for the list of earned achievements, as opening the game's
---Achievements window does. Once per login is enough: the game keeps it up to date.
---@return boolean submitted
---@return string status Submitted, Pending (asked already), Unavailable or NativeFault.
function Unlock.RequestAchievements() end

---Progress of an achievement. The game keeps only the last answer, so this is nil
---unless that was this achievement's: ask with Unlock.RequestAchievementProgress first.
---@param achievementId integer Achievement row ID, 1 to 4079.
---@return integer? current
---@return integer? needed
function Unlock.GetAchievementProgress(achievementId) end

---Asks the server for the progress of one achievement, as selecting it in the
---Achievements window does. One request a second; read the answer with
---Unlock.GetAchievementProgress on a later update.
---@param achievementId integer Achievement row ID, 1 to 4079.
---@return boolean submitted
---@return string status Submitted, Pending (the last one is unanswered or under a second old), Unavailable or NativeFault.
function Unlock.RequestAchievementProgress(achievementId) end

---@param bookId integer SecretRecipeBook ID, 0 to 111.
---@return boolean? unlocked
function Unlock.IsSecretRecipeBookUnlocked(bookId) end

---@param rollId integer Orchestrion ID, 0 to 895.
---@return boolean? unlocked
function Unlock.IsOrchestrionRollUnlocked(rollId) end

---Checks a zero-based Adventure completion bit, 0 to 343.
---The bit index is not guaranteed to identify an Adventure sheet row.
---@param bitIndex integer Adventure completion bit index.
---@return boolean? complete
function Unlock.IsAdventureComplete(bitIndex) end

---@param glassesId integer Glasses ID, 1 to 65535.
---@return boolean? unlocked
function Unlock.IsGlassesUnlocked(glassesId) end

---@param cardId integer Triple Triad card ID, 1 to 65535.
---@return boolean? unlocked
function Unlock.IsTripleTriadCardUnlocked(cardId) end

---@param buddyEquipId integer BuddyEquip ID, 0 to 111.
---@return boolean? unlocked
function Unlock.IsBardingUnlocked(buddyEquipId) end

---Dispatches one game unlock condition. The game answers false for kinds it does not handle.
---@param conditionType integer UnlockConditionType value, 1 through 12.
---@param value integer ID in the selected condition's domain.
---@return boolean? satisfied
function Unlock.CheckCondition(conditionType, value) end

---Checks an unlock link below 0x10000, or a quest at or above it.
---For quests, minSequence also accepts an active quest at that sequence.
---@param id integer Unlock link ID or encoded quest ID.
---@param minSequence? integer Quest sequence threshold, 0 to 255; default 0.
---@param allowNewGamePlusBypass? boolean Allow the native New Game+ bypass; default false.
---@return boolean? satisfied
function Unlock.IsLinkOrQuestComplete(id, minSequence, allowNewGamePlusBypass) end

---Folklore tome bits, one bitset per gathering class. The bit index comes from the
---gathering row; the game picks the bitset by gathering type.
---@param bitIndex integer 0 to 15.
---@return boolean? unlocked
function Unlock.IsMinerFolkloreTomeUnlocked(bitIndex) end

---@param bitIndex integer 0 to 15.
---@return boolean? unlocked
function Unlock.IsBotanistFolkloreTomeUnlocked(bitIndex) end

---@param bitIndex integer 0 to 15.
---@return boolean? unlocked
function Unlock.IsFishingFolkloreTomeUnlocked(bitIndex) end

---@param rowId integer AetherCurrentCompFlgSet row ID, 1 to 32.
---@return boolean? complete
function Unlock.IsAetherCurrentZoneComplete(rowId) end

---@param rowId integer AetherCurrent row ID, 2818048 (0x2B0000) to 2818495.
---@return boolean? unlocked
function Unlock.IsAetherCurrentUnlocked(rowId) end

---Spearfishing log area. A key outside the array the current game build allocates raises.
---Fish catches and fishing spots are Fishing.IsFishCaught and Fishing.IsSpotUnlocked.
---@param notebookId integer SpearfishingNotebook row ID.
---@return boolean? unlocked
function Unlock.IsSpearfishingNotebookUnlocked(notebookId) end

---Return the place name linked by an Adventure row. API-Lib helper.
---Plain rows (ContentsNote, Orchestrion, Glasses, TripleTriadCard ...) use GameData.GetCachedRow.
---@param rowId integer Adventure row ID, separate from completion bit index.
---@return string? name Linked PlaceName, or nil.
function Unlock.GetAdventurePlaceName(rowId) end

---Return the weather name linked by an Adventure row. API-Lib helper.
---@param rowId integer Adventure row ID, separate from completion bit index.
---@return string? name Linked Weather name, or nil.
function Unlock.GetAdventureWeatherName(rowId) end

---Gathering (miner and botanist nodes). The DLL copies the active gathering handler once per
---update, on first use; the node and slot handles are reused read-only handles whose
---properties return plain values and allocate nothing. Window actions, static joins
---and every gathering decision are Lua: API-Lib adds the helpers below; addons decide.
---@class Api.Gathering
---@type Api.Gathering
Gathering = {}

---Returns the reused node view, or nil while no gathering session with item slots is
---active. Spearfishing has no item slots; use Fishing.GetSpearfishing. API-Lib helper
---over the native node handle; its slots add the Gathering window's state.
---@return Api.GatheringNode? node
function Gathering.GetNode() end

---The active gathering node. Properties are nil once the session has ended.
---@class Api.GatheringNode
---@field SlotCount integer # Number of item slots (8).
---@field GatheringPointId integer? # GatheringPoint row ID; see Gathering.GetPoint.
---@field GatheringType integer? # GatheringType row ID.
---@field EntityId integer? # Gathering point object; nil when the handler has none.
---@field RemainingAttempts integer? # Attempts (integrity) left.
---@field MaxAttempts integer?
---@field SelectedSlot integer? # One-based slot the game has selected, or nil.
---@field CollectableSlot integer? # One-based slot shown in the collectable window, or nil.
local ApiGatheringNode = {}

---Returns the reused slot handle, or nil while the slot is empty. Raises outside 1..SlotCount.
---@param index integer
---@return Api.GatheringSlot? slot
function ApiGatheringNode:GetSlot(index) end

---One item slot of the active node. The handle names the slot position, not the item.
---@class Api.GatheringSlot
---@field Index integer # One-based slot position.
---@field ItemId integer? # Item row ID.
---@field Chance integer? # Success chance in percent, as the game computed it.
---@field BoonChance integer? # Boon chance in percent; nil when the game shows none.
---@field Yield integer? # Items per successful attempt.
---@field Collectability integer? # Current collectability; nil unless this is the collectable slot.
---@field IsDiscovered boolean? # False for a hidden item not yet revealed. From the Gathering window; nil while it is not ready.
---@field IsEligible boolean? # False when you lack a quest, level or status the slot needs. From the Gathering window; nil while it is not ready.

---Return the slot handle that holds an item on the current node. API-Lib helper.
---@param itemId integer Item row ID.
---@return Api.GatheringSlot? slot
function Gathering.GetSlotByItem(itemId) end

---Gather one slot through the Gathering window, as clicking it does. API-Lib helper.
---@param index integer One-based slot position.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Gathering.GatherSlot(index) end

---Leave the node: close the Gathering window, as its close button does. The node keeps its
---remaining attempts. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable (no Gathering window) or NativeFault.
function Gathering.CloseNode() end

---Gather the slot that holds an item. API-Lib helper.
---@param itemId integer Item row ID.
---@return boolean submitted
---@return string status Submitted, NotFound, Unavailable or NativeFault.
function Gathering.GatherItem(itemId) end

---@return boolean open True while the collectable (GatheringMasterpiece) window is ready. API-Lib helper.
function Gathering.IsCollectableWindowOpen() end

---The collectable being gathered, read from the collectable window.
---@class Api.Gathering.Collectable
---@field ItemId integer # The item gathered.
---@field Collectability integer # Its collectability now; a new piece shows the last piece's value until its first action.
---@field MaxCollectability integer # The most it can reach.
---@field Integrity integer # Integrity left; Scour and Collect take one each, the node ends at 0.
---@field MaxIntegrity integer
---@field ScourGain integer # What one Scour adds.

---The collectable being gathered, as a new table; nil while the collectable window is not
---ready. Gathering.GetNode() reads nil while this window is open. API-Lib helper.
---@return Api.Gathering.Collectable? collectable
function Gathering.GetCollectable() end

---Collect the current collectable, as the Collect button does. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Gathering.Collect() end

---Leave the collectable window and return to the item list. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Gathering.ReturnToList() end

---A gathering point joined with its GatheringPointBase row.
---@class Api.Gathering.Point
---@field Id integer # GatheringPoint row ID.
---@field BaseId integer # GatheringPointBase row ID.
---@field GatheringType integer # GatheringType row ID; 4 and 5 are spearfishing.
---@field GatheringLevel integer
---@field TerritoryTypeId integer
---@field PlaceNameId integer
---@field GatheringSubCategoryId integer # Folklore or other sub-category; 0 when none.
---@field Type integer # GatheringPoint.Type.
---@field Count integer # GatheringPoint.Count.

---One item of a GatheringPointBase row.
---@class Api.Gathering.BaseItem
---@field ItemId integer # Item row ID.
---@field SourceSheet "GatheringItem"|"SpearfishingItem"
---@field SourceId integer # Row ID in SourceSheet.
---@field IsHidden boolean # A hidden item appears only after it is revealed.
---@field PerceptionReq integer # Perception the gatherer needs to gather it (GatheringItem.PerceptionReq); 0: none.
---@field RequiredQuestId integer # Quest row the item is gathered for (GatheringItem.RequiredQuest); 0: none.

---A static location candidate. It is sheet data, not proof of the live node position.
---@class Api.Gathering.Location
---@field Source "Level"|"ExportedGatheringPoint"
---@field Space "World"|"Unverified" # Level rows are world X, Y, Z. ExportedGatheringPoint ("Unverified"): X and Y are the world X and Z of the node area's center, with no height; live nodes stood within Radius of it.
---@field LevelId integer? # Level row ID for Level candidates.
---@field TerritoryTypeId integer
---@field X number
---@field Y number # Level: height. ExportedGatheringPoint: world Z.
---@field Z number? # Level candidates only.
---@field Radius number

---Return a gathering point joined with its base row. API-Lib helper.
---@param gatheringPointId integer GatheringPoint row ID, as reported by Gathering.GetNode().
---@return Api.Gathering.Point? point Immutable shared record; nil when absent or Data.bin is unavailable.
function Gathering.GetPoint(gatheringPointId) end

---Return the items of a GatheringPointBase row in slot order. API-Lib helper.
---@param baseId integer GatheringPointBase row ID.
---@return Api.Gathering.BaseItem[]? items Immutable shared list.
function Gathering.GetBaseItems(baseId) end

---Return the GatheringPointBase IDs that can yield an item. API-Lib helper.
---@param itemId integer Item row ID.
---@return integer[]? baseIds Immutable shared list; nil when no base yields the item.
function Gathering.FindBasesByItem(itemId) end

---Return the GatheringPoint IDs that use a base. API-Lib helper.
---@param baseId integer GatheringPointBase row ID.
---@return integer[]? pointIds Immutable shared list; nil when no point uses the base.
function Gathering.FindPointsByBase(baseId) end

---Return static location candidates for a gathering point: Level rows of type 14 whose
---Object is the point, then the ExportedGatheringPoint row of its base. That area can
---be wider than the game shows nodes from its centre (they load within about 100
---yalms), so a wide area has to be searched at several places. API-Lib helper.
---@param gatheringPointId integer GatheringPoint row ID.
---@return Api.Gathering.Location[] locations New list of immutable records; empty when none is known.
function Gathering.GetPointLocations(gatheringPointId) end

---The time window of a timed gathering point (unspoiled, legendary or ephemeral) that is
---open at the time, or else the next one, from GatheringPointTransient and
---GatheringRarePopTimeTable. One Eorzea minute lasts 175/60 real seconds. API-Lib helper.
---@param gatheringPointId integer GatheringPoint row ID.
---@param serverTime? integer Unix seconds; default World.GetServerTime().
---@return integer? opensAt Unix seconds; at or before serverTime while open. Nil for a point without a window or before the server clock is known.
---@return integer? closesAt Unix seconds.
function Gathering.GetPointWindow(gatheringPointId, serverTime) end

---Whether the character may gather at a point. A point of a folklore sub-category needs
---its tome read or its quest or unlock link complete. API-Lib helper.
---@param gatheringPointId integer GatheringPoint row ID.
---@return boolean? unlocked True for a point without a sub-category; nil while it cannot be read.
function Gathering.IsPointUnlocked(gatheringPointId) end

---One Diadem material of the Firmament's gatherer inspection. A new table.
---@class Api.Gathering.Inspection
---@field ClassJobId integer # 16 Miner, 17 Botanist or 18 Fisher.
---@field Tab integer # The inspection window's tab: 1 Miner, 2 Botanist, 3 Fisher (GameGUI.SelectGathererInspectionTab).
---@field ItemId integer # Item row of the material; 0 for a fish (FishParameterId names it).
---@field GatheringItemId integer # GatheringItem row; 0 for a fish.
---@field FishParameterId integer # FishParameter row of a fish; 0 otherwise.
---@field Amount integer # Pieces that go into one inspection.
---@field ReceivedItemId integer # The approved item returned (Item row).
---@field Level integer # Gathering level of the material (GatheringItemLevelConvertTable); 0 for a fish.
---@field Stars integer # Its stars (0 to 4).
---@field Scrips integer # HWDGathererInspectionReward Scrips during the restoration phase.
---@field Points integer # HWDGathererInspectionReward Points during the phase.
---@field PostPhaseScrips integer # Scrips once the phase is over.
---@field PostPhasePoints integer
---@field Phase integer # HWDGathereInspectTerm row: the restoration phase (4 is the newest).

---The Diadem materials Miners, Botanists and Fishers hand in at the Firmament's gatherer
---inspection (HWDGathererInspection with HWDGathererInspectionReward), every phase.
---Static data. API-Lib helper.
---@param classJobId? integer 16, 17 or 18; nil lists all three. Another value raises.
---@return Api.Gathering.Inspection[]? inspections # New tables; nil when Data.bin lacks the sheet.
function Gathering.GetGathererInspections(classJobId) end

---A gatherer action by name. Miner and Botanist share one set under different names:
---the Botanist's Field Mastery is SharpVision, Blessed Harvest KingsYield, Bountiful
---Harvest BountifulYield, Pioneer's Gift MountaineersGift, Ageless Words SolidReason,
---Nophica's Tidings NaldthalsTidings, and the Woodsman actions the Prospector ones.
---@alias Api.Gathering.ActionName "Prospect"|"Sneak"|"Truth"|"Luck"|"SharpVision"|"SharpVision2"|"SharpVision3"|"MountaineersGift"|"MountaineersGift2"|"TwelvesBounty"|"BountifulYield"|"BountifulYield2"|"SolidReason"|"KingsYield"|"KingsYield2"|"TheGivingLand"|"NaldthalsTidings"|"WiseToTheWorld"|"Collect"|"Scour"|"BrazenProspector"|"MeticulousProspector"|"Scrutiny"|"CollectorsFocus"|"PrimingTouch"

---A gatherer action of one job, from Data.bin.
---@class Api.Gathering.Action
---@field Name Api.Gathering.ActionName
---@field ActionType integer # ActionType.Action.
---@field ActionId integer # Action row ID of the job.
---@field Level integer # Level it is learned at.
---@field Gp integer # GP cost; 0 when it costs none.
---@field Lasting boolean # The effect stays for the whole node; false: it ends with the next attempt.
---@field StatusId integer? # Prospect, Truth and Sneak only: the lasting status it gives. Without Prospect (Botanist: Triangulate) the job's gathering points are not targetable; Truth of Mountains (Botanist: Truth of Forests) shows unspoiled and legendary nodes; Sneak keeps enemies of about the job's level from noticing the character and ends on mounting.

---What Gathering.PlanGathering decides from.
---@class Api.Gathering.PlanState
---@field ClassJobId integer # Miner 16 or Botanist 17.
---@field Level integer # The job's level.
---@field Gp integer # Current GP.
---@field MaxGp integer? # Maximum GP; the yield buffs need it.
---@field AttemptsLeft integer? # Node attempts (integrity) left; for a collectable Gathering.GetCollectable().Integrity.
---@field Chance integer? # Without Slots: the slot's success chance in percent.
---@field BoonChance integer? # Without Slots: the slot's boon chance in percent; nil when the game shows none (Mountaineer's Gift is then not planned).
---@field Yield integer? # Without Slots: items per success.
---@field ItemId integer? # For "items": the wanted item; with Slots only its slots count.
---@field Slots Api.GatheringSlot[]? # The node's slots (Gathering.GetNode():GetSlot); the planner then chooses the slot too. A slot may carry FirstGather = true (Gathering.IsItemGathered false): its experience counts half more, an estimate.
---@field Goal "experience"|"items"|"collectable" # Leveling, an item count, or a collectable target.
---@field Collectability integer? # The collectable's current collectability (Gathering.GetCollectable).
---@field Target integer? # The collectability to reach.
---@field Used table<Api.Gathering.ActionName, boolean>? # Actions used on this node and attempt; see Gathering.NextGatherAttempt.

---Return a gatherer action of a job with its level and GP cost. The row is checked
---against Data.bin (its ClassJob and level), so a moved row answers nil. API-Lib helper.
---@param name Api.Gathering.ActionName
---@param classJobId integer Miner 16 or Botanist 17. Raises for other jobs.
---@return Api.Gathering.Action? action Immutable shared record; nil for an unknown name or a Data.bin mismatch.
function Gathering.GetGatherAction(name, classJobId) end

---The experience one gathered item gives at its gathering level (GatheringExp by
---GatheringItem.GatheringItemLevel), before level-gap and bonus factors. API-Lib helper.
---@param itemId integer Item row ID.
---@return integer? experience # Nil for an item no GatheringItem row names.
---@return integer? level # The item's gathering level.
function Gathering.GetItemExperience(itemId) end

---The most experience one of a gathering base's regular items gives (GetItemExperience; not
---hidden items, which need revealing, nor collectables), and that item. Static data, cached
---per base. API-Lib helper.
---@param baseId integer GatheringPointBase row ID.
---@return integer? experience # Nil when no regular item has experience data.
---@return integer? itemId # The item that gives it.
function Gathering.GetBaseExperience(baseId) end

---Whether an item is a rare find worth an attempt before anything else: a treasure map
---(TreasureHuntRank) or an item some gathering base hides (GatheringItem.IsHidden; Luck of
---the Mountaineer / Pioneer reveals it). Gathering.PlanGathering reveals a hidden item
---(Luck) and gathers such a slot first. Static data. API-Lib helper.
---@param itemId integer Item row ID.
---@return boolean rare
function Gathering.IsRareFind(itemId) end

---Whether the character has gathered an item before (its gathering log entry,
---Quest.IsGatheringItemGathered by the item's GatheringItem row); the first gather of an item
---gives extra experience. API-Lib helper.
---@param itemId integer Item row ID.
---@return boolean? gathered # Nil for an item no GatheringItem row names, or while unreadable.
function Gathering.IsItemGathered(itemId) end

---Forget the actions used for one attempt: effects that end with the attempt are removed
---from `used`, those that last for the node stay. Pure; call it after every attempt. API-Lib helper.
---@param used table<Api.Gathering.ActionName, boolean>
function Gathering.NextGatherAttempt(used) end

---The next gatherer action before an attempt, or nil to gather now, and the slot to gather.
---Pure, from `state` and Data.bin. Collectables: Scour until the target, then nil
---(Gathering.Collect); nil too with one integrity (AttemptsLeft, Gathering.GetCollectable
---Integrity) left, which Collect takes. Rare finds first: a hidden item not revealed yet (a Slots entry
---with IsDiscovered false) is revealed with Luck, then a treasure map or hidden item
---(IsRareFind) is gathered before anything else, with the cheapest chance buff that makes
---it sure, else the strongest affordable. With Goal "items" and an ItemId that is not hidden
---itself, only a treasure map comes first: a hidden item of another kind stays on the node
---and would take every attempt. Otherwise an expected value search over the node: every slot and
---every mix of a node-long yield buff (items), a node-long boon buff, one chance tier for
---each attempt, Bountiful Yield for each attempt (items) and one Solid Reason, within the GP;
---the most expected items (yield, Bountiful Yield and the boon's item) or experience
---(GetItemExperience; a boon is assumed to add half, not measured) wins, the cheaper on a
---tie. Effects in `Used` are already in the slot's numbers. Returns the plan's first step:
---node-long buffs first, Solid Reason on the last attempt, then the attempt's chance buff
---and Bountiful Yield. API-Lib helper.
---@param state Api.Gathering.PlanState
---@return Api.Gathering.ActionName? name
---@return integer? slot One-based slot to gather; nil without Slots or a fitting slot.
function Gathering.PlanGathering(state) end

---Rod fishing and spearfishing. The DLL copies the fishing handler and the SpearFishing
---window once per update, on first use; the handles are reused and allocate nothing.
---Bait changes and window actions are API-Lib helpers built on GameGUI; addons decide
---when to cast, hook, change bait or leave.
---@class Api.Fishing
---@field State Api.Fishing.State
---@field BiteStrength Api.Fishing.BiteStrength
---@field VoyageStatus Api.Fishing.VoyageStatus
---@type Api.Fishing
Fishing = {}

---Native rod fishing states.
---@class Api.Fishing.State
---@field None 0 # Not fishing, including while the rod handler is absent.
---@field CastingOut 1
---@field PullingPoleIn 2 # Fish slipped, no bite, after reeling in, or Rest.
---@field Quitting 3
---@field PoleReady 4
---@field Bite 5
---@field Hooking 6 # Includes reeling in.
---@field ReleasingCatch 7
---@field ConfirmingCollectable 8
---@field AmbitiousLure 9 # During the action animation only.
---@field ModestLure 10 # During the action animation only.
---@field LineInWater 12

---How strongly a fish bites, the exclamation marks over the character.
---@class Api.Fishing.BiteStrength
---@field Weak 1 # "!"
---@field Strong 2 # "!!"
---@field Ferocious 3 # "!!!"

---What an ocean fishing voyage does now.
---@class Api.Fishing.VoyageStatus
---@field Waiting 0 # Aboard, before the first stop.
---@field SwitchingZone 1 # Sailing to the next stop.
---@field Fishing 2 # At a stop; casts are possible.
---@field StopEnding 3 # The stop's time is up.
---@field Finished 4 # The results are in.

---Returns the reused voyage handle, or nil outside an ocean fishing voyage.
---@return Api.OceanVoyage? voyage
function Fishing.GetVoyage() end

---The current ocean fishing voyage. Properties are nil once it is left.
---@class Api.OceanVoyage
---@field RouteId integer? # IKDRoute row ID.
---@field Status integer? # Fishing.VoyageStatus value.
---@field Stop integer? # Current stop, 1 to 3.
---@field StopDuration integer? # Seconds of one stop.
---@field TimeLeft number? # Seconds left at the stop; nil unless Status is Fishing.
---@field WeatherId integer? # Weather row ID.
---@field IsSpectralCurrent boolean?
---@field Points integer? # Your points so far, without the voyage's bonuses.
---@field ResultPoints integer? # Final points with bonuses; nil unless Status is Finished.
---@field MissionCount integer # 3.
---@field CatchCount integer # 60.
local ApiOceanVoyage = {}

---@param index integer 1 to MissionCount; raises outside it.
---@return integer? missionId IKDPlayerMissionCondition row ID; nil for an empty one.
---@return integer? progress
function ApiOceanVoyage:GetMission(index) end

---What you caught of one fish: 20 per stop, its 10 normal fish first, then the 10 of the
---spectral current, each in FishingSpot order.
---@param index integer 1 to CatchCount; raises outside it.
---@return integer? itemId Nil while none was caught.
---@return integer? amount Caught, large ones included.
---@return integer? large Large ones among them; each pays twice the points.
---@return integer? points
function ApiOceanVoyage:GetCatch(index) end

---Returns the reused rod handle, or nil while the game has no fishing handler.
---@return Api.FishingRod? rod
function Fishing.GetRod() end

---Returns the selected bait Item ID, or nil when character data is not loaded or no bait is set.
---@return integer? itemId
function Fishing.GetBait() end

---Returns the reused spearfishing handle, or nil unless the SpearFishing window is ready.
---@return Api.Spearfishing? spearfishing
function Fishing.GetSpearfishing() end

---The rod fishing handler. Properties are nil while the handler is absent.
---@class Api.FishingRod
---@field State integer? # Fishing.State value.
---@field BiteStrength integer? # Fishing.BiteStrength value of the fish on the line; nil unless State is Bite.
---@field IsAtFishingHole boolean? # The native CanFish flag: at a fishing hole, not action usability.
---@field CanMooch boolean? # For the previous catch.
---@field CanMooch2 boolean?
---@field CanRelease boolean?
---@field CanIdenticalCast boolean?
---@field CanSurfaceSlap boolean?
---@field BaitFlags integer? # Current cast: 0x1 Ambitious Lure, 0x2 Modest Lure, 0x10 Mooch, 0x20 swim bait (not verified live).
---@field SwimBaitIndex integer? # One-based selected swim bait, or nil.
---@field SwimBaitCount integer # Number of swim bait positions (3).
local ApiFishingRod = {}

---@param index integer One-based swim bait position; raises outside 1..SwimBaitCount.
---@return integer? itemId Stored swim bait Item ID, or nil when empty.
function ApiFishingRod:GetSwimBait(index) end

---The open SpearFishing window.
---@class Api.Spearfishing
---@field FishCount integer # Number of fish lanes (3).
---@field GatheringPointId integer? # GatheringPoint row ID of the spearfishing node; nil when the gathering handler does not hold it (the window and its lanes still read).
---@field EntityId integer?
---@field Wariness integer? # The window's wariness gauge value.
local ApiSpearfishing = {}

---Returns the reused lane handle, or nil while no fish swims in that lane. Raises outside 1..FishCount.
---@param index integer
---@return Api.SpearfishLane? fish
function ApiSpearfishing:GetFish(index) end

---Set the native hit width of a fish lane, which the game's Gig hit test reads. The
---window decides a Gig against this value, so a wide span catches the fish wherever
---it swims. Raises outside 1..FishCount or for a width outside 0..65535.
---@param index integer
---@param width integer
---@return boolean written False while the window or the lane is empty.
---@return string status Submitted, Unavailable or NativeFault.
function ApiSpearfishing:SetHitWidth(index, width) end

---One fish lane of the SpearFishing window. The handle names the lane, not the fish.
---A Gig in lane i (1 to 3) catches the fish when the span of HitWidth centered on
---Position + Speed * (100 * i - 50) / 1400 touches the window's band 472 to 527.
---@class Api.SpearfishLane
---@field Index integer
---@field Size integer? # Native size value.
---@field Speed integer? # Position units a second.
---@field Height integer? # The fish's height in the window.
---@field HitWidth integer? # Track units; a Gig catches while this span touches the band.
---@field FleeWidth integer? # Track units; a Gig inside only this wider span scares the fish away.
---@field Position number? # Travel progress from 0 to 1000; the fish leaves at 1000.
---@field IsInverseDirection boolean?
---@field IsGuaranteedLarge boolean?

---Change the rod bait with GameGUI command Fishing, as the bait window does. Returns
---"Unchanged" without sending when the bait is already in use and no swim bait is
---selected. Ownership is not checked. Raises for an invalid Item ID. API-Lib helper.
---@param itemId integer Bait Item row ID.
---@return boolean submitted
---@return string status Submitted, Unchanged, Rejected, Unavailable or NativeFault.
function Fishing.SetBait(itemId) end

---Select a stored swim bait with GameGUI command Fishing. The zero-based command value
---still needs live confirmation. API-Lib helper.
---@param position integer 1 to 3.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Fishing.SelectSwimBait(position) end

---Leave spearfishing through the SpearFishing window. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Fishing.ExitSpearfishing() end

---A fishing spot with its linked IDs. X and Z are the sheet's spot center; the sheet
---has no height, the coordinate space is not verified, and the center is not a cast position.
---@class Api.Fishing.Spot
---@field Id integer # FishingSpot row ID.
---@field TerritoryTypeId integer
---@field PlaceNameId integer
---@field PlaceNameMainId integer
---@field PlaceNameSubId integer
---@field Order integer # Fishing log bit of the spot; Fishing.IsSpotUnlocked takes the row ID.
---@field GatheringLevel integer
---@field Category integer # FishingSpotCategory.
---@field IsRare boolean
---@field Space "Unverified"
---@field X number
---@field Z number
---@field Radius number

---Return the FishParameter row of a rod fish. The first call indexes the sheet. API-Lib helper.
---@param itemId integer Item row ID.
---@return Api.GameData.CachedRow? row
function Fishing.GetFishParameter(itemId) end

---Return the SpearfishingItem row of a spearfish. The first call indexes the sheet. API-Lib helper.
---@param itemId integer Item row ID.
---@return Api.GameData.CachedRow? row
function Fishing.GetSpearfishingItem(itemId) end

---A spearfish as the SpearFishing window shows it, and what brings its Swimming Shadows node.
---@class Api.Fishing.SpearfishData
---@field ItemId integer
---@field Size integer # SpearfishLane.Size: 1 small, 2 average, 3 large; 0 unknown.
---@field Speed integer # SpearfishLane.Speed: 100 (super slow) to 600 (mega fast) in steps of 50; 0 unknown.
---@field Predators { ItemId: integer, Amount: integer }[] # Catches of these fish bring its Swimming Shadows node; empty for a plain fish. Immutable.

---A spearfish's window size and speed and its Swimming Shadows predators. Community data
---in API-Lib (GatherBuddy Reborn's fish data, Apache-2.0), not from the game's files. API-Lib helper.
---@param itemId integer Item row ID.
---@return Api.Fishing.SpearfishData? data # Shared immutable record; nil for an unknown fish.
function Fishing.GetSpearfishData(itemId) end

---Report whether the fish log records a catch of a rod fish or spearfish. API-Lib helper.
---@param itemId integer Item row ID.
---@return boolean? caught Nil when the item has no fish log entry or character data is unavailable.
function Fishing.IsFishCaught(itemId) end

---Report whether a fishing spot is unlocked in the fish log. API-Lib helper.
---@param fishingSpotId integer FishingSpot row ID.
---@return boolean? unlocked
function Fishing.IsSpotUnlocked(fishingSpotId) end

---@param fishingSpotId integer FishingSpot row ID.
---@return Api.Fishing.Spot? spot Immutable shared record. API-Lib helper.
function Fishing.GetSpot(fishingSpotId) end

---@param fishingSpotId integer FishingSpot row ID.
---@return integer[]? itemIds Fish Item IDs in sheet order; immutable shared list. API-Lib helper.
function Fishing.GetSpotFish(fishingSpotId) end

---Return the FishingSpot IDs that list a fish. The first call indexes every spot. API-Lib helper.
---@param itemId integer Item row ID.
---@return integer[]? fishingSpotIds Immutable shared list; nil when no spot lists the fish.
function Fishing.FindSpotsByFish(itemId) end

---How a fish bites at one spot with one bait, as players observed it. Immutable shared value.
---@class Api.Fishing.FishSource
---@field ItemId integer # The fish.
---@field SpotId integer # FishingSpot row ID.
---@field Hookset integer # 0 normal, 1 Powerful Hookset, 2 Precision Hookset.
---@field Tug integer # 0 medium, 1 heavy, 2 light, -1 unknown.
---@field BaitItemId integer # Bait or mooch fish Item ID.
---@field Snagging boolean # Snagging was needed.
---@field MinGathering integer # Lowest Gathering observed to hook it.
---@field AmbitiousLure integer # Ambitious Lure uses observed, 0 when none.
---@field ModestLure integer # Modest Lure uses observed, 0 when none.
---@field SpawnHour number? # Eorzea hour the window opens; nil without a time window.
---@field DurationHours number? # Eorzea hours the window lasts; nil without a time window.
---@field Weathers integer[] # Weather IDs it needs; empty for any. Immutable.
---@field WeathersFrom integer[] # Weather IDs that must come before; empty for any. Immutable.
---@field Predators { ItemId: integer, Amount: integer }[] # Fish to catch first (Fish Eyes or Intuition). Immutable.
---@field OceanFishingTime integer? # Ocean fishing time of day; nil outside ocean fishing.

---How a fish bites at each spot: bait, hookset, tug, weather and time windows, predators.
---Community data in Data.bin, not from the game's files. API-Lib helper.
---@param itemId integer Item row ID of the fish.
---@return Api.Fishing.FishSource[]? sources # Shared immutable list; empty when unknown; nil when Data.bin has no bite table.
function Fishing.GetFishSources(itemId) end

---Every observed bite record of a fishing spot. API-Lib helper.
---@param fishingSpotId integer FishingSpot row ID.
---@return Api.Fishing.FishSource[]? sources # Shared immutable list; nil when Data.bin has no bite table or index.
function Fishing.GetSpotFishSources(fishingSpotId) end

---Where a character stands to cast at a fishing spot.
---@class Api.Fishing.StandingPosition
---@field X number # World X.
---@field Y number # World Y.
---@field Z number # World Z.
---@field Heading number # Game rotation to face, in radians; the direction is (sin, cos) in X and Z.

---Standing positions to cast from at a fishing spot. Community data in API-Lib, not from
---the game's files. API-Lib helper.
---@param fishingSpotId integer FishingSpot row ID.
---@return Api.Fishing.StandingPosition[] positions # Shared immutable list; empty for a spot without data.
function Fishing.GetSpotPositions(fishingSpotId) end

---Fisher Action row IDs by name, for Actions.Use with ActionType.Action. API-Lib helper.
---@class Api.Fishing.Actions
---@field Cast 289
---@field Hook 296 # Also reels in a line without a bite.
---@field Mooch 297
---@field Quit 299
---@field Chum 4104
---@field Patience 4102
---@field PowerfulHookset 4103
---@field PrecisionHookset 4179
---@field ThaliaksFavor 26804
---@field Release 300 # Level 22.
---@field MoochII 268 # Level 63.
---@field Snagging 4100 # Level 36; a toggle (status 761).
---@field Collect 4101 # Level 50; a toggle (status 805): a catch that can be a collectable is landed as one, after a Yes/No (Fishing.State.ConfirmingCollectable).
---@field FishEyes 4105 # Level 57 (status 762).
---@field PatienceII 4106 # Level 60.
---@field AmbitiousLure 37594 # Level 100.
---@field ModestLure 37595 # Level 100.
---@field DoubleHook 269 # Level 65, 400 GP: two fish from one bite.
---@field TripleHook 27523 # Level 90, 700 GP: three fish from one bite.
---@field SurfaceSlap 4595 # Level 71, 200 GP: the fish just caught does not bite next (status 1803; FishingRod.CanSurfaceSlap).
---@field IdenticalCast 4596 # Level 79, 350 GP: the next bite is the fish just caught (status 1804; FishingRod.CanIdenticalCast).
---@field MakeshiftBait 26805 # Level 48, 5 Angler's Art stacks (status 2778).
---@field PrizeCatch 26806 # Level 81, 200 GP.
---@field Gig 7632 # Level 61: the spearfishing throw at the SpearFishing window's center line.
---@field Fathom 7903 # Level 61.
---@field SharkEye 7904 # Level 61.
---@field SharkEyeII 7905 # Level 65.
---@field VeteranTrade 7906 # Level 63, 200 GP.
---@field NaturesBounty 7909 # Level 69, 100 GP.
---@field Salvage 7910 # Level 67.
---@field TruthOfOceans 7911 # Level 66.
---@field VitalSight 26870 # Level 64.
---@field BaitedBreath 26871 # Level 75, 300 GP.
---@field ElectricCurrent 26872 # Level 85.

---@type Api.Fishing.Actions
Fishing.Actions = {}

---Crafting (crafting log, WKS notebook and synthesis). The DLL copies the open notebook and
---the synthesis handlers once per update, on first use; the handles are reused read-only
---handles whose properties return plain values and allocate nothing. Commands call the
---notebook's own functions. Window buttons, window values (progress, quality) and every
---crafting decision are Lua: API-Lib adds the helpers below (recipe data, readiness, a pure
---synthesis simulator and planner, and a live state reader); addons decide and act.
---@class Api.Crafting
---@field Context Api.Crafting.Context
---@field Mode Api.Crafting.Mode
---@field Condition Api.Crafting.Condition
---@type Api.Crafting
Crafting = {}

---Which notebook window owns the recipe list.
---@class Api.Crafting.Context
---@field Normal integer # 1: crafting log (RecipeNote).
---@field WKS integer # 2: cosmic exploration notebook (WKSRecipeNotebook).

---Synthesis kinds, as Crafting.CanStart takes them.
---@class Api.Crafting.Mode
---@field Normal integer # 0
---@field Quick integer # 1
---@field Trial integer # 2

---Synthesis.Condition values. Expert recipes can also show 11,
---which Teamcraft calls Robust; the API-Lib simulator models it from that source (half
---durability loss, Sturdy next), not yet confirmed live.
---@class Api.Crafting.Condition
---@field Normal integer # 1
---@field Good integer # 2
---@field Excellent integer # 3
---@field Poor integer # 4
---@field Centered integer # 5
---@field Sturdy integer # 6
---@field Pliant integer # 7
---@field Malleable integer # 8
---@field Primed integer # 9
---@field GoodOmen integer # 10

---Returns the reused notebook handle, or nil while no notebook window is ready or while
---both notebooks are open.
---@return Api.RecipeNote? note
function Crafting.GetRecipeNote() end

---The running normal or trial synthesis: the handler's state and the Synthesis window's
---live values. One reused read-only view; nil until the game has sent the first step. API-Lib.
---@return Api.Synthesis? synthesis
function Crafting.GetSynthesis() end

---The running quick synthesis: its counts and the SynthesisSimple window's results. One
---reused read-only view; nil while no quick synthesis exists. API-Lib.
---@return Api.QuickSynthesis? quick
function Crafting.GetQuickSynthesis() end

---The game's own check for the selected recipe. It may print a game error message
---when it refuses, so call it on demand, not every update.
---@param mode integer A Crafting.Mode value. Raises for other values.
---@return boolean? allowed Nil while no recipe is selected.
function Crafting.CanStart(mode) end

---The largest quick synthesis quantity the game allows for the selected recipe.
---@param useHQ? boolean Count high-quality ingredients. Default false.
---@return integer? maximum Nil while no recipe is selected.
function Crafting.GetMaxQuickSynthesisCount(useHQ) end

---Open a recipe through the notebook's own open function. The crafting log opens it in
---its class tab. Raises for an invalid recipe ID or context.
---@param recipeId integer Recipe row ID from 1 to 65535.
---@param context? integer A Crafting.Context value. Default Normal.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Crafting.OpenRecipe(recipeId, context) end

---Allocate NQ and HQ counts to one ingredient row of the selected recipe, as the count
---buttons and the special-ingredient picker do. nq + hq must equal the row's Required
---count and fit the available items; a special ingredient takes exactly one item.
---@param slot integer Ingredient row from 1 to RecipeNote.MaterialCount. Raises outside.
---@param nq integer
---@param hq integer
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Crafting.SetMaterial(slot, nq, hq) end

---The open recipe notebook. Properties are nil once it has closed.
---@class Api.RecipeNote
---@field Kind integer? # A Crafting.Context value.
---@field RecipeCount integer? # Recipes in the current list.
---@field IsBusy boolean? # The notebook is loading or changing its list.
---@field MaterialCount integer # Ingredient rows per recipe (6).
---@field SelectedIndex integer? # One-based list position of the selected recipe; nil without a selection.
---@field RecipeId integer? # Recipe row ID of the selection.
---@field ResultItemId integer? # Item row ID the selected recipe makes.
local ApiRecipeNote = {}

---Recipe row ID at a list position. Raises for a position below 1.
---@param index integer One-based list position.
---@return integer? recipeId Nil past RecipeCount or while the notebook is closed.
function ApiRecipeNote:GetRecipeId(index) end

---Returns the reused ingredient row handle, or nil while the row is empty or no
---recipe is selected. Raises outside 1..MaterialCount.
---@param slot integer
---@return Api.RecipeMaterial? material
function ApiRecipeNote:GetMaterial(slot) end

---One ingredient row of the selected recipe. The handle names the row, not the item.
---@class Api.RecipeMaterial
---@field Index integer # One-based ingredient row.
---@field ItemId integer? # Item row ID.
---@field NQ integer? # Normal-quality items allocated.
---@field HQ integer? # High-quality items allocated.
---@field Required integer? # Items the recipe needs.
---@field AvailableNQ integer? # Normal-quality items the player has.
---@field AvailableHQ integer? # High-quality items the player has.
---@field IsSpecial boolean? # The ingredient is picked as one individual item.

---A running normal or trial synthesis. Properties are nil once it has ended.
---@class Api.Synthesis
---@field RecipeId integer?
---@field Step integer? # Current step, starting at 1.
---@field Condition integer? # A Crafting.Condition value; unknown values are returned unchanged.
---@field IsTrial boolean?
---@field IsActionPending boolean? # An action or its server request has not been answered yet.
---@field Progress integer? # Synthesis window value. Window values are nil until the window shows the current step.
---@field MaxProgress integer?
---@field Quality integer?
---@field MaxQuality integer?
---@field Durability integer?
---@field MaxDurability integer?
---@field HqChance integer? # Percent; nil when the recipe cannot be high quality.
---@field Collectability integer? # Nil when the recipe is not collectable.

---A quick synthesis. Properties are nil once its handler is gone.
---@class Api.QuickSynthesis
---@field RecipeId integer?
---@field Requested integer? # Items requested.
---@field Processed integer? # Items finished (NQ, HQ or failed).
---@field IsRunning boolean? # Processed is below Requested.
---@field NQ integer? # SynthesisSimple window value. Window values are nil until the window shows the current count.
---@field HQ integer?
---@field Failed integer?

---Report whether every ingredient row has its full count allocated from available
---items. API-Lib helper.
---@return boolean? complete Nil while no recipe is selected.
function Crafting.HasAllMaterialsSelected() end

---Select a recipe of the open notebook, as clicking its row does. Raises for a position
---below 1. API-Lib helper.
---@param index integer One-based list position.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Crafting.SelectRecipe(index) end

---Start a normal synthesis of the selected recipe, as the Synthesize button does.
---Rejected when the crafting log's handler refuses; the Cosmic Exploration notebook
---closes once its start is accepted. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Rejected, Pending, Unavailable or NativeFault.
function Crafting.Start() end

---Start a trial synthesis of the selected crafting log recipe. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Pending, Unavailable or NativeFault.
function Crafting.StartTrial() end

---Start a quick synthesis of the selected crafting log recipe. Rejected above
---Crafting.GetMaxQuickSynthesisCount(useHQ). Raises for invalid arguments. API-Lib helper.
---@param quantity integer
---@param useHQ boolean
---@return boolean submitted
---@return string status Submitted, Rejected, Pending, Unavailable or NativeFault.
function Crafting.StartQuickSynthesis(quantity, useHQ) end

---Ask to end the running normal or trial synthesis, as its Quit button does. Pending
---while an action is unanswered. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Pending, Unavailable or NativeFault.
function Crafting.CancelSynthesis() end

---Stop a running quick synthesis after the current item, as its Quit button does.
---API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Crafting.CancelQuickSynthesis() end

---One ingredient of a recipe.
---@class Api.Crafting.Ingredient
---@field ItemId integer
---@field Amount integer
---@field CanBeHq boolean # Item.CanBeHq. Shards and crystals never are.
---@field ItemLevel integer # Item.LevelItem; HQ ingredients add starting quality by their share of item levels.

---A recipe joined from Data.bin: Recipe, RecipeLevelTable and the Item rows. Static data.
---@class Api.Crafting.Recipe
---@field RecipeId integer
---@field ItemId integer # Item row the recipe makes.
---@field ClassJobId integer # The crafter's ClassJob (8 Carpenter to 15 Culinarian).
---@field Level integer # The crafter level it asks for (RecipeLevelTable.ClassJobLevel).
---@field RecipeLevel integer # RecipeLevelTable row ID.
---@field Stars integer
---@field Yield integer # Items one successful synthesis makes.
---@field Ingredients Api.Crafting.Ingredient[] # Shards and crystals included.
---@field MaxProgress integer # Difficulty x DifficultyFactor percent.
---@field MaxQuality integer # Quality x QualityFactor percent.
---@field MaxDurability integer # Durability x DurabilityFactor percent.
---@field ProgressDivider integer
---@field QualityDivider integer
---@field ProgressModifier integer # Percent; applies while the crafter is not above Level.
---@field QualityModifier integer # Percent; applies while the crafter is not above Level.
---@field ConditionsFlag integer # Bit n set: Crafting.Condition n + 1 can occur.
---@field MaterialQualityFactor integer # Percent of MaxQuality that all HQ ingredients give.
---@field RequiredQuality integer # Expert recipes: the synthesis needs this quality; 0 none.
---@field RequiredCraftsmanship integer # 0 none.
---@field RequiredControl integer # 0 none.
---@field QuickSynthCraftsmanship integer # 0 none.
---@field QuickSynthControl integer # 0 none.
---@field CanHq boolean
---@field CanQuickSynth boolean
---@field IsExpert boolean
---@field IsSpecializationRequired boolean # Only a specialist of the job can craft it.
---@field IsCollectable boolean # The result is always collectable (Item.AlwaysCollectable); collectability is Quality / 10, rounded down.
---@field SecretRecipeBookId integer # Master recipe book; 0 none.
---@field QuestId integer # The recipe belongs to this quest; 0 none.
---@field StatusId integer # The character needs this status (company workshop facilities); 0 none.
---@field EquipmentItemId integer # This item must be equipped; 0 none.
---@field MaxAdjustableJobLevel integer # Level-adjusted (Cosmic Exploration) recipes: the highest crafter level they adjust to; 0 none.
---@field IsLevelAdjusted boolean # The values above follow the crafter level passed to Crafting.GetRecipe.

---The recipes that make an item, from the Recipe sheet's prepared ByResult index.
---Static data. API-Lib helper.
---@param itemId integer Item row ID.
---@return Api.Crafting.Recipe[] recipes # A new list; empty when nothing makes the item.
function Crafting.FindRecipes(itemId) end

---One reward tier of a Firmament collectable.
---@class Api.Crafting.FirmamentTier
---@field Rating integer # HWDCrafterSupply collectability rating of the tier; not yet compared with InventorySlot.Collectability in the game.
---@field Exp integer # HWDCrafterSupplyReward.ExpReward.
---@field Scrips integer # Skybuilders' scrips (ScriptRewardAmount).
---@field Points integer # Skybuilders' points.
---@field PostPhaseExp integer # The same after the restoration phase (the PostPhase reward row).
---@field PostPhaseScrips integer
---@field PostPhasePoints integer

---A collectable crafters turn in at the Firmament.
---@class Api.Crafting.FirmamentSupply
---@field ItemId integer
---@field ClassJobId integer? # The job of the item's recipe; nil when no recipe makes it.
---@field LevelMin integer # Crafter level range the entry is for.
---@field LevelMax integer
---@field Term string? # HWDCrafterSupplyTerm name.
---@field Tiers Api.Crafting.FirmamentTier[] # Base, Mid, High.

---The Firmament collectables of a crafter job or of all, from Data.bin (HWDCrafterSupply,
---HWDCrafterSupplyReward, HWDCrafterSupplyTerm). Which phase applies now and what the turn-in
---window shows are live state, not part of it. Static data; new tables each call; the sheet is
---read once. Raises outside jobs 8 to 15. API-Lib helper.
---@param classJobId? integer Crafter ClassJob 8 to 15; nil lists every job.
---@return Api.Crafting.FirmamentSupply[]? supplies # Nil when Data.bin lacks the sheet.
function Crafting.GetFirmamentSupplies(classJobId) end

---One recipe from Data.bin. A level-adjusted recipe uses the GathererCrafterLvAdjustTable
---row of crafterLevel (capped at MaxAdjustableJobLevel) and 80 base durability; without
---crafterLevel it keeps its own level row. Static data. Raises for invalid arguments. API-Lib helper.
---@param recipeId integer Recipe row ID.
---@param crafterLevel? integer The crafter's level, for level-adjusted recipes.
---@return Api.Crafting.Recipe? recipe # A new table; nil for a missing row.
function Crafting.GetRecipe(recipeId, crafterLevel) end

---A crafting action by name, the same for every crafter job. Crafting.GetCraftActionId gives
---a job's action type and ID.
---@alias Api.Crafting.ActionName "BasicSynthesis"|"BasicTouch"|"MastersMend"|"HastyTouch"|"RapidSynthesis"|"Observe"|"TricksOfTheTrade"|"WasteNot"|"Veneration"|"StandardTouch"|"GreatStrides"|"Innovation"|"FinalAppraisal"|"WasteNot2"|"ByregotsBlessing"|"PreciseTouch"|"MuscleMemory"|"CarefulObservation"|"CarefulSynthesis"|"Manipulation"|"PrudentTouch"|"AdvancedTouch"|"Reflect"|"PreparatoryTouch"|"Groundwork"|"DelicateSynthesis"|"IntensiveSynthesis"|"TrainedEye"|"HeartAndSoul"|"PrudentSynthesis"|"TrainedFinesse"|"RefinedTouch"|"DaringTouch"|"QuickInnovation"|"ImmaculateMend"|"TrainedPerfection"

---The action type and ID a crafter job uses for an action, from Data.bin: the CraftAction job
---columns, or for Great Strides, Manipulation, Waste Not (II), Innovation, Final Appraisal and
---Veneration the job's Action row, checked by ClassJob and name. Raises outside jobs 8 to 15. API-Lib helper.
---@param action Api.Crafting.ActionName
---@param classJobId integer Crafter ClassJob, 8 to 15.
---@return integer? actionType # ActionType.CraftAction or ActionType.Action; nil for an unknown name or a Data.bin mismatch.
---@return integer? actionId
function Crafting.GetCraftActionId(action, classJobId) end

---Static data of one crafting action, as the simulator uses it.
---@class Api.Crafting.ActionInfo
---@field Name Api.Crafting.ActionName
---@field Level integer # Crafter level that learns it.
---@field Cost integer # CP before combos and conditions.
---@field Durability integer # Durability cost before Waste Not and conditions.
---@field Progress integer? # Efficiency in percent before traits.
---@field Quality integer? # Efficiency in percent.
---@field SuccessRate integer # Percent; the planner only uses 100.
---@field IsSpecialist boolean # Uses a Crafter's Delineation and needs the job's soul crystal.
---@field AdvancesStep boolean # False: the step count, the condition and the effects stay.
---@field Unverified string? # A value the references disagree on, simulated with the safer one until confirmed live: "Durability" for Trained Eye (10 or 0).

---Static data of one crafting action. API-Lib helper.
---@param action Api.Crafting.ActionName
---@return Api.Crafting.ActionInfo? info # A new table; nil for an unknown name.
function Crafting.GetCraftActionInfo(action) end

---A crafter's values. Crafting.GetCrafter reads them; callers may build one for planning.
---@class Api.Crafting.Crafter
---@field ClassJobId integer
---@field Level integer? # 0 while the job is not unlocked; nil when unknown.
---@field Craftsmanship integer? # Nil when unknown.
---@field Control integer?
---@field CP integer? # Maximum CP.
---@field IsSpecialist boolean? # The job's soul crystal is equipped; nil when unknown.
---@field Delineations integer? # Crafter's Delineations in the bags.
---@field MissingActions table<Api.Crafting.ActionName, boolean> # Actions whose unlock quest or link is not complete or cannot be read.

---The values of a crafter job, read now. Craftsmanship, Control, CP and IsSpecialist are only
---known for the current job (current attributes, including food); other jobs return them as nil.
---Call it when deciding, not every update. Raises outside jobs 8 to 15. API-Lib helper.
---@param classJobId? integer Crafter ClassJob; nil is the current job.
---@return Api.Crafting.Crafter? crafter # A new table; nil without a character or while the current job is not a crafter.
function Crafting.GetCrafter(classJobId) end

---One reason a recipe cannot be crafted now.
---@class Api.Crafting.Blocker
---@field Reason "ClassJob"|"CurrentJob"|"Level"|"Craftsmanship"|"Control"|"Specialist"|"SecretRecipeBook"|"Quest"|"Status"|"Equipment"|"QuickSynthesis"|"NotCraftedBefore"|"Trial" # ClassJob: the crafter passed is another job's. CurrentJob: the character's current job is not the recipe's; a job switch resolves it.
---@field Id integer? # The needed ClassJob, level or stat, or the SecretRecipeBook, Quest, Status, Item or Recipe row.
---@field Unknown true? # The value could not be read. Unknown counts as not met.

---What keeps a character from crafting a recipe now: the current job, the crafter's job, level,
---Craftsmanship and Control, specialist, master recipe book, the recipe's quest (accepted), status
---and equipped item. Quick mode adds CanQuickSynth, a completed craft of the recipe and the quick
---synthesis stats; Trial mode needs Lv. 15. A crafter from Crafting.GetCrafter(otherJob) has
---unknown stats and a CurrentJob blocker: switch jobs, read Crafting.GetCrafter() and check again.
---Reads unlocks on demand; call it when deciding, not every update. Whether the stats can finish
---the synthesis is Crafting.PlanCraft's answer. API-Lib helper.
---@param recipe Api.Crafting.Recipe
---@param crafter Api.Crafting.Crafter For the recipe's job.
---@param mode? integer A Crafting.Mode value; default Normal. Raises for other values.
---@return Api.Crafting.Blocker[] blockers # A new list; empty when nothing blocks.
function Crafting.CheckRecipe(recipe, crafter, mode) end

---Options of Crafting.CreateCraftState.
---@class Api.Crafting.CraftStateOptions
---@field HqIngredients table<integer, integer>? # HQ items per ingredient Item ID; sets the starting quality. Raises above the recipe amount.
---@field Quality integer? # Starting quality instead of HqIngredients, 0 to MaxQuality. Raises outside.
---@field Condition integer? # Condition of the first step, 1 to 11; default Normal. Raises outside.
---@field Delineations integer? # Crafter's Delineations the plan may spend on specialist actions; default 0.

---A synthesis as the simulator sees it. A plain caller-owned table; Crafting.SimulateCraftAction
---returns a new one, Crafting.UpdateCraftState overwrites the live values. Effects count the
---steps they still last.
---@class Api.Crafting.CraftState
---@field RecipeId integer
---@field Level integer # Crafter level.
---@field RecipeLevel integer # The recipe's crafter level.
---@field IsExpert boolean
---@field IsSpecialist boolean
---@field MissingActions table<Api.Crafting.ActionName, boolean>
---@field RequiredQuality integer # The recipe's; completing below it fails the synthesis. 0 none.
---@field BaseProgress integer # Progress of 100 percent efficiency without buffs.
---@field BaseQuality integer
---@field MaxProgress integer
---@field MaxQuality integer
---@field MaxDurability integer
---@field MaxCP integer
---@field Step integer # Starts at 1; actions with AdvancesStep false keep it.
---@field Condition integer # A Crafting.Condition value for this step.
---@field ConditionKnown boolean # False when the condition is assumed Normal (the game rolls it).
---@field Result "Completed"|"Failed"|nil # Failed: durability 0, or complete progress below RequiredQuality.
---@field Progress integer
---@field Quality integer
---@field Durability integer
---@field CP integer
---@field InnerQuiet integer # Stacks, 0 to 10.
---@field WasteNot integer # Waste Not or Waste Not II.
---@field Veneration integer
---@field Innovation integer
---@field GreatStrides integer
---@field MuscleMemory integer
---@field Manipulation integer
---@field FinalAppraisal integer
---@field Expedience integer
---@field HeartAndSoul boolean
---@field TrainedPerfection boolean # The next durability cost is 0.
---@field HeartAndSoulUsed boolean
---@field TrainedPerfectionUsed boolean
---@field QuickInnovationUsed boolean
---@field CarefulObservations integer # Used this synthesis, up to 3.
---@field Delineations integer # Crafter's Delineations still allowed.
---@field Combo integer # 0 none, 1 after Basic Touch, 2 after Standard Touch (from Basic Touch) or Observe.
---@field LastAction Api.Crafting.ActionName?

---The starting state of a synthesis. Base progress and quality come from Craftsmanship and Control,
---the recipe's dividers and, while the crafter is not above the recipe's level, its modifiers.
---Pure: reads nothing from the game. Raises for non-integer stats, impossible recipe values (a
---divider or MaxProgress below 1, a negative maximum or factor) and options outside their range.
---API-Lib helper.
---@param recipe Api.Crafting.Recipe From Crafting.GetRecipe, with the crafter level for level-adjusted recipes.
---@param crafter Api.Crafting.Crafter
---@param options? Api.Crafting.CraftStateOptions
---@return Api.Crafting.CraftState? state # A new table; nil when Level, Craftsmanship, Control or CP is unknown.
---@return string? reason # UnknownStats.
function Crafting.CreateCraftState(recipe, crafter, options) end

---Why the simulator refuses an action.
---@alias Api.Crafting.Refusal "UnknownAction"|"Finished"|"UnsupportedCondition"|"Level"|"Locked"|"Specialist"|"Delineation"|"Used"|"FirstStep"|"Condition"|"WasteNot"|"InnerQuiet"|"Innovation"|"Expedience"|"Expert"|"RecipeLevel"|"CP"

---Apply one action to a state and return the next state; the given state is unchanged. Game 7.x
---rules: the action uses the state's Condition (Good x1.5 and Excellent x4 quality, Poor x0.5,
---Sturdy half durability, Pliant half CP, Malleable x1.5 progress, Primed two more effect steps;
---Centered changes nothing for a sure action; 11 (Robust, from Teamcraft, unconfirmed live) half
---durability; other values are UnsupportedCondition). The craft ends when progress is complete,
---before durability is checked; below RequiredQuality that end is Failed. The next condition is
---Poor after Excellent, Good after Good Omen, Sturdy after Robust, otherwise assumed Normal.
---Actions below 100 percent success are simulated as successful. Stellar Steady Hand, Material
---Miracle and the x1.75 Good quality of Splendorous tools are not simulated. Pure. API-Lib helper.
---@param state Api.Crafting.CraftState
---@param action Api.Crafting.ActionName
---@return Api.Crafting.CraftState? next # A new table; nil when the action cannot be used.
---@return Api.Crafting.Refusal? reason
function Crafting.SimulateCraftAction(state, action) end

---Options of Crafting.PlanCraft.
---@class Api.Crafting.PlanOptions
---@field Unavailable table<Api.Crafting.ActionName, boolean>? # Actions the game refuses for this step (Api.Action:GetUseStatus not 0); left out of this step only.
---@field Cache table? # One empty table per synthesis, passed to every plan of it, keeps finish proofs between steps. A new table after base values change.

---The planned rest of a synthesis.
---@class Api.Crafting.Plan
---@field Reason "Planned"|"Finished"|"CannotFinish"|"UnsupportedCondition"|"QualityUnreachable" # QualityUnreachable: no predicted sequence reaches RequiredQuality.
---@field Action Api.Crafting.ActionName? # The next action. Nil unless Planned or QualityUnreachable; a QualityUnreachable action never ends the craft, and is nil when only a completion (a failure) is left.
---@field Actions Api.Crafting.ActionName[] # The predicted sequence to the end, with Normal conditions assumed.
---@field Target integer # The quality target: the request raised to RequiredQuality, capped at MaxQuality.
---@field Completes boolean # The sequence completes the synthesis successfully.
---@field MeetsTarget boolean # It completes with at least the target quality.
---@field Progress integer? # Predicted end values.
---@field Quality integer?
---@field Durability integer?
---@field CP integer?
---@field Steps integer? # Actions in Actions.
---@field Evaluations integer? # Finishing simulations this plan ran; diagnostics only.

---Plan the rest of a synthesis and return the next action. Every action it plans keeps a proven
---finish: a greedy finishing sequence, simulated with Normal conditions, that the remaining CP and
---durability still pay. Conditions never make progress, durability or CP worse, so the finish stays
---possible whatever the game rolls; plan again each step to use the new condition. Finish proofs
---cover progress; a recipe's RequiredQuality is part of every target, and a completion below it is
---never planned. Quality work stops at the target; 0 or nil finishes with the least CP (or at
---RequiredQuality). For a collectable, the target is the collectability threshold x 10. Actions below 100 percent
---success are never planned; specialist actions only within the state's Delineations. When no
---sequence reaches the target (QualityUnreachable) and the condition is Normal or Poor, a
---specialist with Delineations left and fewer than 3 used re-rolls it first: Action is
---CarefulObservation (no step, the finish proof unchanged). Pure and
---deterministic; a plan takes milliseconds to a few tens of milliseconds, so call it once per step,
---not every update. API-Lib helper.
---@param state Api.Crafting.CraftState
---@param targetQuality? integer
---@param options? Api.Crafting.PlanOptions
---@return Api.Crafting.Plan plan # A new table.
function Crafting.PlanCraft(state, targetQuality, options) end

---Copy the running synthesis into a state: Step, Condition (then known), Progress, Quality, Durability
---and the maxima from the Synthesis window, CP and MaxCP from the player, and Result from those
---values (complete progress: Completed, or Failed below RequiredQuality; durability 0: Failed;
---otherwise open), replacing a predicted end. Changes the given state only when it returns Updated.
---Effects, combo and counters stay as simulated. The crafting statuses (Inner Quiet stacks and the
---running effects) are compared but not copied, since their meaning is not confirmed live. Material
---Miracle (4220) and Stellar Steady Hand (4839) are not modeled: UnsupportedStatus. API-Lib helper.
---@param state Api.Crafting.CraftState Of the running recipe.
---@return boolean updated
---@return string status # Updated, NoSynthesis, RecipeChanged, Pending (an action is unanswered), Unavailable (window values not shown yet) or UnsupportedStatus.
---@return string[]? differences # Fields whose live value differed from the state ("Result" when the end changed, "Status:<Effect>" for a status), or the unsupported status; a new list.
function Crafting.UpdateCraftState(state) end

---Options of Crafting.StartCraftSolve.
---@class Api.Crafting.SolveOptions
---@field TargetQuality integer? # Quality to reach, capped at MaxQuality; default MaxQuality.
---@field AllowLowerQuality boolean? # Default true: when the target is out of reach, solve for the most quality. False: NoSolution instead.
---@field Adversarial boolean? # Plans quality for the worst condition rolls, so the target holds whatever the game rolls; usually more steps.
---@field BackloadProgress boolean? # All quality actions come before the first progress action.
---@field StellarSteadyHandCharges integer? # Stellar Steady Hand uses available (cosmic exploration), 0 to 4; default 0.
---@field Threads integer? # Solver threads, 1 up to the logical processors; default half of them.

---A solved macro. Values are the end of the macro with Normal conditions; progress and quality
---are capped at their maxima, as in a craft state.
---@class Api.Crafting.SolveResult
---@field Actions (Api.Crafting.ActionName|"StellarSteadyHand")[] # In order, from the first step.
---@field Steps integer
---@field Duration integer # Animation time of the macro in seconds.
---@field Progress integer
---@field Quality integer # Including the state's starting quality.
---@field Durability integer
---@field CP integer
---@field Nodes integer # Search nodes processed; diagnostics only. 0 for a known solve.
---@field Cached boolean # A known solve: the same settings were solved before (kept between sessions).

---Start a macro solve for a synthesis from its first step: the shortest action sequence that
---completes it with the most quality up to the target (the DLL's port of raphael-rs). The solve
---runs on a DLL worker thread; poll Crafting.GetCraftSolve. It assumes Normal conditions and only
---always-successful actions. The solve uses the state's Level, maxima, base values and
---MissingActions; Trained Eye only ten levels above a non-expert recipe; Heart and Soul and Quick
---Innovation only for a specialist with 2 or more Delineations. Careful Observation and Final
---Appraisal are never used. Most recipes solve in under 3 seconds; the largest expert recipes can
---take a minute and several GB of memory. A solve of settings solved before (kept between sessions)
---is Solved at once. At most 4 solves are queued or running; a Lua reload cancels them. Raises for
---invalid options. Crafting.FindStoredMacro is the instant alternative. API-Lib helper.
---@param state Api.Crafting.CraftState From Crafting.CreateCraftState, before the first action.
---@param options? Api.Crafting.SolveOptions
---@return integer? id
---@return string? reason # NotAtStart (the state has advanced), busy, or a settings range the solver refuses.
function Crafting.StartCraftSolve(state, options) end

---The state of a solve. A final status is returned once; later calls return Unknown.
---@param id integer From Crafting.StartCraftSolve.
---@return "Running"|"Solved"|"NoSolution"|"Cancelled"|"Failed"|"Unknown" status # NoSolution: the synthesis cannot be completed, or AllowLowerQuality is false and the target is out of reach.
---@return Api.Crafting.SolveResult? result # A new table when Solved.
---@return string? reason # The internal error when Failed.
function Crafting.GetCraftSolve(id) end

---Cancel a queued or running solve; it ends Cancelled.
---@param id integer
---@return boolean cancelled # False for an unknown or finished solve.
function Crafting.CancelCraftSolve(id) end

---A stored macro proven for a craft state.
---@class Api.Crafting.StoredMacro
---@field Actions Api.Crafting.ActionName[] # In order, from the first step.
---@field Steps integer
---@field Progress integer # End values with Normal conditions.
---@field Quality integer
---@field Durability integer
---@field CP integer

---Find a stored macro for a synthesis from its first step: of about 5,900 macros recorded in crafts,
---those made for the recipe's shape (MaxProgress, MaxQuality, MaxDurability) are played with
---Crafting.SimulateCraftAction from the state; the one with the fewest steps (then the most CP
---left) that completes at the target wins. It never uses actions below 100 percent success. Pure;
---takes a few milliseconds. API-Lib helper.
---@param state Api.Crafting.CraftState From Crafting.CreateCraftState, before the first action.
---@param targetQuality? integer Capped at MaxQuality; default MaxQuality.
---@return Api.Crafting.StoredMacro? macro # A new table.
---@return string? reason # NotAtStart, or NoMacro (no stored macro completes at the target).
function Crafting.FindStoredMacro(state, targetQuality) end

---Travel (teleport list, home point and aetheryte attunement). The DLL copies the teleport
---list once per update, on first use; destination handles are reused read-only handles.
---Commands call the game's own teleport functions. Aethernet and world visit data are in
---Agent.TelepotTown and Agent.WorldTravel. Choosing a destination, waiting for arrival and
---retrying are Lua.
---@class Api.Travel
---@type Api.Travel
Travel = {}

---Use directly in a for loop: for index, destination in Travel.IterateDestinations() do ... end
---The list the game last built. The game rebuilds it when the teleport window opens; call
---Travel.UpdateDestinations to rebuild it without the window. Nothing while no character is loaded.
---@return fun(...): integer?, Api.TravelDestination? iterator
function Travel.IterateDestinations() end

---Returns the reused handle for a list position, or nil past the end. Raises for a position
---outside 1..512.
---@param index integer
---@return Api.TravelDestination? destination
function Travel.GetDestination(index) end

---@return boolean? pending True while the game waits for the teleport ticket prompt.
function Travel.IsTicketPromptPending() end

---Rebuild the teleport list and its gil costs, as opening the teleport window does.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Travel.UpdateDestinations() end

---Ask the game to teleport. The game may first show the ticket prompt. Submitted is not a
---cast start or arrival. Raises for invalid arguments.
---@param aetheryteId integer Aetheryte row ID.
---@param subIndex? integer Destination sub-index (housing). Default 0.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Travel.Teleport(aetheryteId, subIndex) end

---@return integer? aetheryteId Aetheryte row ID of the Return point; nil while none is set.
function Travel.GetHomeAetheryteId() end

---@param aetheryteId integer Aetheryte row ID. Raises outside the game's attunement range.
---@return boolean? attuned Nil while the character data is unavailable.
function Travel.IsAetheryteAttuned(aetheryteId) end

---Whether the character registered a chocobo porter stand by talking there.
---@param standId integer ChocoboTaxiStand row ID. Raises for any other number.
---@return boolean? registered Nil while the character data is unavailable.
function Travel.IsChocoboPorterRegistered(standId) end

---One position of the teleport list. The handle names the position, not the destination;
---properties are nil once the list is shorter.
---@class Api.TravelDestination
---@field Index integer # One-based list position.
---@field AetheryteId integer?
---@field SubIndex integer? # 0 except for housing destinations.
---@field TerritoryId integer? # TerritoryType row ID.
---@field GilCost integer?
---@field Ward integer? # Native housing ward byte; 0 outside housing.
---@field Plot integer? # Native housing plot byte; 0 outside housing.
---@field IsFavourite boolean?
---@field IsFreeAetheryte boolean?

---Return the teleport list handle for an Aetheryte and sub-index. API-Lib helper.
---@param aetheryteId integer
---@param subIndex? integer Default 0.
---@return Api.TravelDestination? destination
function Travel.FindDestination(aetheryteId, subIndex) end

---@class Api.Travel.WarpDestination
---@field Warp Api.GameData.CachedRow # Warp row, retaining WarpCondition, WarpLogic and event references.
---@field Destination? Api.GameData.CachedRow # Level row addressed by Warp.PopRange; position is X/Y/Z, territory is Territory. This is not an LGB instance reference.
---@field Resolution "Resolved"|"Unspecified"|"MissingLevel" # Static foreign-key result, never permission to travel.

---Join Warp.PopRange to Level. API-Lib helper; cached immutable result.
---Does not evaluate WarpCondition, WarpLogic, quests or live availability. Warp.TerritoryType
---is retained separately in Warp; the Level row supplies its own Territory field.
---@param warpId integer # Warp row ID from 1 through 4294967295.
---@return Api.Travel.WarpDestination? destination
---@return "Ready"|"NotFound"|"Unavailable" status # Unavailable when Warp/Level or Data.bin is absent, or PopRange has no resolved field name. Ready may contain an unresolved destination.
function Travel.GetWarpDestination(warpId) end

---@class Api.Travel.ExitLink
---@field Link Api.GameData.CachedRow # ExitRangeLinks row; ReferenceKind is Destination. ReturnInstanceId is retained raw on Exit; its relationship is not resolved.
---@field PopRange? Api.GameData.CachedRow # Candidate PopRanges row, including geometry and source/activation metadata. Nil for a broken link.
---@field Points Api.GameData.CachedRow[] # Immutable PopRangePoints rows ordered by PointIndex. Empty when absent.
---@field Resolution "Resolved"|"MissingPopRange" # Join integrity only, not live activation or travel eligibility.

---@class Api.Travel.TerritoryExit
---@field Exit Api.GameData.CachedRow # ExitRanges row with trigger geometry, destination references and match status, plus source/activation provenance.
---@field Links Api.Travel.ExitLink[] # All exported destination candidates. An unresolved exit has no matching links; ambiguous alternatives are retained.

---Return all exported exits in one TerritoryType, joined with candidate PopRanges and points.
---API-Lib helper; the immutable list and its nested records are reused for the Lua lifetime.
---Activation predicates and travel restrictions are not evaluated. A unique static match is
---not proof that the exit is active or usable. Inspect the export provenance and statuses.
---Composed matrices and point coordinates are candidates pending game verification;
---TransformStatus and ActivationPath retain transform and unparsed-override caveats.
---Sources report the attempted LGB/SGB archive files (Path, Kind, Status, Sha256, Error).
---Missing files, parse errors or a limited export plan can leave exits absent. Ready and
---an empty list do not establish complete coverage; no sources means no recorded coverage.
---Synthetic row IDs identify records only inside the selected Data.bin; do not persist them
---as world-graph identities. Raw fields are documented in ExdStudio's BLOB_FORMAT reference.
---@param territoryTypeId integer # TerritoryType row ID from 1 through 4294967295, not a Map row ID.
---@return Api.Travel.TerritoryExit[]? exits # Empty when the export contains no exits for this territory; nil when unavailable.
---@return "Ready"|"Unavailable" status # Requires ExitRanges, ExitRangeLinks, PopRanges, PopRangePoints, LayoutSources and their prepared join indexes.
---@return Api.GameData.CachedRow[]? sources # Immutable LayoutSources rows for this territory; Status is Read, Absent or Error. Nil when unavailable.
function Travel.GetTerritoryExits(territoryTypeId) end

---Teleport through the aethernet window to the node of an Aetheryte. API-Lib helper.
---@param aetheryteId integer
---@return boolean submitted
---@return string status Submitted, NotFound, Rejected, Unavailable or NativeFault. Rejected for the current or a locked node.
function Travel.TeleportAethernet(aetheryteId) end

---Select a data center category in the world visit window. API-Lib helper.
---@param position integer Position in Agent.WorldTravel.GetState().Categories.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Travel.SelectWorldTravelCategory(position) end

---Select a world in the world visit window; the game then asks for confirmation. API-Lib helper.
---@param position integer Position in Agent.WorldTravel.GetState().Worlds.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault. Rejected for special and blocked rows.
function Travel.SelectWorldTravelWorld(position) end

---Decline the pending world visit confirmation. Nothing is sent while none is pending. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Travel.CancelWorldTravel() end

---One step of a world visit while the world visit window is open. Selects the world
---when the open category lists it; otherwise opens the next category not searched
---yet and returns CategorySelected, so call it again on a later update. After
---Submitted the game asks for confirmation (answer it with GameGUI.AnswerYesNo).
---Pending while a confirmation is open; NotFound once every category was searched.
---API-Lib helper.
---@param worldId integer World row ID.
---@return boolean submitted
---@return string status Submitted, CategorySelected, Pending, NotFound, Rejected, Unavailable or NativeFault.
function Travel.VisitWorld(worldId) end

---A typed condition: a plain table (or immutable view) with a `type`.
---Bounds are one or more of equals (==), atMost (<=), atLeast (>=), below (<) and
---above (>); every bound set must hold. Every leaf may carry negate = true: true
---becomes false and false true; unknown stays unknown.
---Leaves: questComplete { quest }, questAccepted { quest }, questSequence { quest,
---bounds }, level { bounds, job? } (the current job, or ClassJob row `job`), gil { bounds }, attuned { aetheryte },
---porterRegistered { stand } (a ChocoboTaxiStand row),
---aetherCurrents { territory }, grandCompany { id }, rule { name }, job { ids }
---(current ClassJob in the list), territory { id }, status { id } (on the
---player), itemCount
---{ item, bounds, hq?, worn? } (what the character carries, Inventory.GetEquippedItemCount; hq true or false
---counts only HQ or NQ, worn only the equipped gear), fate { fate?, part?, progressAtLeast?, progressAtMost?,
---nearMyLevel? } (a FATE row, or any, runs in the zone: with or without you taking part, its progress in percent
---within the bounds; nearMyLevel compares the caller's value fateNearMyLevel, unknown without it),
---entityNear { base? (a BaseId, or a
---battle NPC's BNpcName ID as legacy quest data names them; Entity.NameId; none: any entity) or who?
---("player", "target" or "party": another party member, with position? MT, OT, H1, H2, D1 to D4; no 50 yalms
---default reach),
---and what one entity must meet: within? (at most these yalms, default 50 unless beyond is
---given), beyond? (at least these yalms), icon? (shows this nameplate icon; 0: none), marked? (shows
---any nameplate icon, or none),
---targetable?, moving?, hostile? (Entity.IsHostile), inCombat? (each true or false), targetType?,
---notTargetType? (of, or not of, the TargetType named: "Enemy", "Object", ...), targetCategory?,
---notTargetCategory? (the TargetCategory named: "Enemy", "Friendly", ...; a quest enemy beaten in its
---fight turns Friendly and stays TargetType Enemy), enemy? (saved data: TargetType Enemy or not),
---lootable? (it sparkles to be searched or picked up, an EObj with a "kirakira" ExportedSG layout,
---and can be targeted now),
---hasStatus?, lacksStatus? (Status rows), casting? (Action rows, one of them),
---healthAtLeast?, healthAtMost? (percent; an entity without health fails), targetsPlayer? (its target is the
---player), targeted? (it is the player's target), alive?, enemyType? ("notorious":
---World.IsNotoriousMonster; "boss": Combat.IsBoss; "normal": neither), inFate?, levelAtLeast?, levelAtMost?, statusTimeAtLeast?, statusTimeAtMost?,
---statusStacksAtLeast?, statusStacksAtMost? (of the hasStatus status), fateId?, eventId?, sign?,
---withoutSign? (marked or not with the sign in that Markers.Get slot, 1 to 17; 0: any sign),
---count?, countAtMost? (at least and at most this many such entities; default at least 1; a
---status that cannot be read is unknown),
---x?, y?, z? (all three: distances count from this point instead of the player) },
---entityCasting { actions (Action rows), base?, within? (default 50) } (an entity of
---base, or any including the player, casts one of them; the same as entityNear with
---these actions as casting, which the Studio saves instead), health { who ("player" or
---"target"), base?, within? (default 50), bounds } (health in percent of the maximum:
---the player's, or for "target" the nearest living entity of base within yalms, else
---the player's target; false while there is none), dutySequence { bounds } (the
---content director's Sequence, in a quest battle its own director's; the duty conditions
---below read the same director; -1 outside a duty),
---dutyText { rows?, none?, atLeast?, below? } (one of rows, rows, none, atLeast or below is needed; the director's last resolved InstanceContentTextData row is
---one of rows, or at least `atLeast`, or below `below`, ApiDutyDirector:GetLastInstanceContentText;
---none: also before the first; false outside a duty), dutyTodo { index } (the duty's objective at index, 1 first as
---ApiDutyDirector:GetTodo counts them, is complete or has reached its needed count; false outside a duty and for an
---index the duty does not have), dutyCleared {} (the server cleared the duty, Duty.IsCleared; false
---outside one), dutyCompleted { duty } (the character cleared the ContentFinderCondition row `duty`
---at least once, Unlock.CheckCondition InstanceContentCompleted; unknown for a duty that is no
---InstanceContent), dutyData { index, bit? or bounds } (the duty script's variable byte index 1-12,
---Director:GetUnionData, has bit 0-7 set, or its value is within the bounds; false outside a duty),
---questVariable { quest, index, high?, low?, exact? } (variable byte index 1-6 of an accepted
---quest's work, QuestWork:GetVariable: each given four-bit half, high and low 0-15, has all its
---bits set there, or with exact equals it; false while the quest is not accepted),
---actionUsed { actions, within? } (the player's last action,
---Actions.GetLastUsed, is one of the Action rows at most within seconds ago, default 5),
---message { gimmick?, talk?, within? } (one list at least; the Talk window shows a text of one of
---the GimmickTalk rows in gimmick, an object's text when used, or DefaultTalk rows in talk, an NPC's
---talk, or the chat got one at most within seconds ago, default 10, by World.GetServerTime;
---matched by the longest literal piece of each text in the client's language; unknown while the
---chat or the server clock cannot be read),
---action { action, usable?, ready?, cooldownAtMost?, chargesAtLeast?, chargesAtMost?, usesAtLeast?,
---usesAtMost? } (one check at least; the Action row: usable now by the game's use check, ready (off
---cooldown or a charge left), at most cooldownAtMost seconds until it is back, its charges, and for
---the action on the Duty Action bar its uses left, Actions.GetDutyActionCharges; 0 off the bar),
---value { name, equals? and/or bounds } (a value passed to EvaluateCondition; the
---bounds compare numbers), eorzeaTime { from, to } (Eorzea hours 0 to 24, a window
---past midnight wraps), serverTime { from, to, days? } (UTC hours; days 0 Sunday to
---6), never { reason? }, expression { text } (see Travel.GetExpressionNames),
---opaque { text, source? }. Time windows are unknown before
---the server clock is synchronized. Groups: all { of }, any { of }, not { of },
---atLeast { count, of }. Quest IDs accept Quest row or 16-bit IDs.
---@alias Api.Travel.Condition table

---One directed connection between territories. Immutable shared view.
---@class Api.Travel.Edge
---@field Id string # Stable within one Data.bin: exit:<from>:<instance>, npc:/eobj:<from>:<entity>:<warp>, ward:<aetheryte>:<to>, porter:<stand>:<stand>, scripted:<from>:<entity>:<to>, aethernet:<a>:<b>, teleport:<aetheryte>; drafts use user:<n>.
---@field Kind "Exit"|"Warp"|"Scripted"|"Aethernet"|"Teleport"
---@field From integer # TerritoryType row ID; 0 for teleports (usable from anywhere).
---@field To integer # TerritoryType row ID.
---@field FromName string
---@field ToName string
---@field X number? # Approach or interaction point in world yalms; for an exit the center of its box bottom, usually about the ground (a tall box can reach below it; walks then search up the box). Nil for teleports.
---@field Y number?
---@field Z number?
---@field Heading number? # Radians: exit box yaw, or the NPC/object facing.
---@field Radius number? # Interaction distance for NPC, object and aethernet connections.
---@field BoxHalfX number? # Exit trigger half extents (ExitRanges Scale).
---@field BoxCenterY number? # Exit trigger box center height; the box spans BoxCenterY - BoxHalfY to BoxCenterY + BoxHalfY.
---@field BoxHalfY number?
---@field BoxHalfZ number?
---@field ArriveX number? # Expected arrival point in To, when known.
---@field ArriveY number?
---@field ArriveZ number?
---@field EntityKind "ENpc"|"EObj"|"Aetheryte"|nil
---@field EntityId integer? # ENpcBase, EObj or Aetheryte row ID to interact with.
---@field Name string? # NPC, object or aetheryte name.
---@field SourceName string? # Aethernet: the crystal the hop starts at.
---@field AetheryteId integer? # Teleport and aethernet target; an aethernet target may be an exit without a crystal (a city gate into the field, an airship landing).
---@field WarpId integer? # Warp row of NPC/object warps; nil for a ride or a chocobo porter.
---@field PathRide boolean? # True for a ride along a fixed path within a zone (an EventPathMove row, such as Argos across Mare Lamentorum).
---@field Option string? # Menu option text (Warp.Name or the curated menu text).
---@field IsInn boolean? # True for an innkeeper: the room is the first option of the menu after Option.
---@field Question string? # Confirmation text (Warp.Question).
---@field MenuText string? # More menu texts to choose, one per line: curated ones per client language, or a chocobo porter's.
---@field Gil integer? # Gil the connection costs (WarpCondition.Gil, a chocobo porter's fare); teleport gil is read live.
---@field Cost number # Route cost estimate in seconds.
---@field ConditionTree Api.Travel.Condition? # Requirements; nil means none known.
---@field ConditionText string? # The requirements as an English sentence.
---@field Routable boolean # False for placeholder exits; kept for inspection only.
---@field Status string # Resolved, Ambiguous, UnspecifiedReference, NeedsReview, or Live for a warp placed where the game shows its NPC.
---@field Source string # Data, WarpInteractions, Curated or Draft.
---@field Evidence string? # Source rows and layout the connection comes from.
---@field Layer string? # Layout layer of the placement; QST_ layers exist only during a quest phase.
---@field Note string? # Correction or caution for the connection.
---@field CuratedGate string? # The curated gate attached to it, if any.
---@field ApproachX number? # Exit with a curated approach: the measured standing point the walk ends at, on foot, from any start. X, Y and Z keep the box.
---@field ApproachY number?
---@field ApproachZ number?
---@field ApproachRadius number? # Arrival radius at the approach point, in yalms.
---@field PushX number? # Exit with a curated approach: the measured point one Movement.MoveTo from the approach point walks to, through the box.
---@field PushY number?
---@field PushZ number?

---A territory that takes part in the travel graph. Immutable shared view.
---@class Api.Travel.Territory
---@field Id integer # TerritoryType row ID.
---@field Name string
---@field Shared boolean # ExclusiveType 0 (not an instance).
---@field MapId integer
---@field IntendedUse integer # TerritoryType.TerritoryIntendedUse.
---@field AetheryteId integer
---@field Code string # TerritoryType.Name, such as "s1t1".
---@field ExitCount integer # Connections starting here.
---@field EntryCount integer # Connections arriving here, teleports included.

---@class Api.Travel.RouteStep
---@field Kind "Move"|"Exit"|"Warp"|"Scripted"|"Aethernet"|"Teleport"
---@field Edge Api.Travel.Edge? # Nil for Move.
---@field TerritoryId integer # Where the step starts.
---@field X number? # Move target.
---@field Y number?
---@field Z number?
---@field Radius number? # Move arrival radius.
---@field Text string # English description.

---@class Api.Travel.Blocker
---@field Edge Api.Travel.Edge
---@field Reason string? # Why it cannot be used now.
---@field Value boolean? # false: requirement not met; nil: cannot be checked.

---A caller-owned route result.
---@class Api.Travel.Route
---@field Status "Reachable"|"Here"|"Blocked"|"NoRouteInKnownGraph"|"Unavailable"
---@field Reason string? # Explanation for every status but Reachable.
---@field WalkFailed boolean? # True when the destination is in the start's zone and no walk (on the query's mesh, under its modes) reaches it: a cut-off start or destination, whatever other way Blocked names.
---@field Steps Api.Travel.RouteStep[]
---@field Edges Api.Travel.Edge[] # Connections in order. For Blocked: the route that would work without requirements.
---@field Blockers Api.Travel.Blocker[] # Connections on that route that cannot be used now.
---@field Cost number # Estimated seconds.
---@field Gil integer # Known gil (connection gil and live teleport costs).

---@class Api.Travel.RouteOptions
---@field From? { TerritoryId: integer, X?: number, Y?: number, Z?: number } # Default: the player.
---@field AllowTeleport? boolean # Default true.
---@field AllowAethernet? boolean # Default true.
---@field MaxGil? integer # Skip teleports and paid passages (ferries, airships) that cost more. Teleport costs come from the game's teleport list, which a search refreshes once per zone and after an attunement (Travel.UpdateDestinations); a teleport whose cost is still unknown is skipped below 5000 gil.
---@field IncludeUnknown? boolean # Default false: requirements that cannot be checked block.
---@field IgnoreConditions? boolean # Plan access: ignore every requirement.
---@field ExtraEdges? table[] # Draft connections in Edge shape, with a plain Condition.
---@field DisabledEdges? table<string, boolean>
---@field AvoidEdges? table<string, boolean>
---@field Speed? number # Walking speed for the estimate, yalms per second. Default 7.
---@field MountSpeed? number # Riding speed, yalms per second, for walks over 40 yalms in zones that allow a mount; adds 4 s for mounting. Default nil: every walk is on foot. A journey that may ride passes 10.
---@field GilWeight? number # Seconds per gil when ranking. Default 0.02.
---@field Query? Api.Navigation.Query # From the caller's Navigation.CreateQuery(): checks walks in the player's zone on its navmesh. Without it walks are not checked. A journey passes its controller's query.

---A caller-owned journey that follows a route across zones. Call Update from the
---owning addon's update; it moves, interacts, answers menus and teleports only there.
---@class Api.Travel.Journey
local TravelJourney = {}

---Plans a route and starts following it. With AetheryteId (a main aetheryte, its
---crystal at X, Y, Z) the journey reports Arrived only after that aetheryte is
---attuned: see Travel.CreateJourney. Raises when AetheryteId is not a number.
---@param destination { TerritoryId: integer, X?: number, Y?: number, Z?: number, Radius?: number, AetheryteId?: integer }
---@param options? Api.Travel.RouteOptions # Default: the RouteOptions given at creation.
---@return boolean started
---@return string? reason
function TravelJourney:Start(destination, options) end

---@return "Idle"|"Running"|"Paused"|"Arrived"|"Failed"|"Stopped" status
---@return string? reason # What it is doing, or why it stopped.
function TravelJourney:Update() end

---Stops movement and drops an attunement in progress. A teleport or interaction
---the game already accepted cannot be withdrawn.
function TravelJourney:Stop() end
---Changes PauseInCombat (Travel.CreateJourney) while the journey runs; its
---route and walk go on without a new plan.
---@param pause boolean
function TravelJourney:SetPauseInCombat(pause) end
---The status and reason of the last Update, without advancing the journey.
---@return string status
---@return string? reason
function TravelJourney:GetState() end
---True while the journey runs or is paused; false once it arrived, failed or stopped.
---@return boolean active
function TravelJourney:IsActive() end
---Whether an attunement is in progress: walking up to a crystal, interacting or
---waiting for the game to confirm it. Not a safe point to interrupt the journey.
---@return boolean attuning
function TravelJourney:IsAttuning() end
---The route being followed and the index of its current step; nil before a route was found.
---@return Api.Travel.Route? route
---@return integer stepIndex
function TravelJourney:GetRoute() end
---@return { Time: number, Text: string }[] log # Recent notes, oldest first.
function TravelJourney:GetLog() end
---@return table<string, boolean> avoided # Connections avoided after a failure, a loop or a failed walk check on arrival.
function TravelJourney:GetAvoided() end
---Walks that failed in this journey, oldest first, at most 16: where the walk
---started and its target on the mesh, so the spot can be shown and the mesh fixed.
---@return { Time: number, TerritoryId: integer?, FromX: number?, FromY: number?, FromZ: number?, ToX: number, ToY: number, ToZ: number, Reason: string }[] problems
function TravelJourney:GetProblems() end
---Teleports of this journey that arrived, oldest first. The journey's own list: read it, do not change it.
---@return { Time: number, AetheryteId: integer, Name: string?, TerritoryId: integer }[] teleports
function TravelJourney:GetTeleports() end

-- Travel routes (API-Lib). Directed connections between territories built
-- from Data.bin (ExitRanges, Warp joins through ENpcBase/EObj/ArrayEventHandler,
-- aetherytes, WarpInteractions) and API-Lib's curated corrections, with typed
-- requirements that evaluate to true, false or unknown, a route search and
-- journeys. The graph is built once, in steps (Travel.PrepareRoutes), and shared
-- immutably; requirements are checked against the live character at search time.
-- A connection in the data is not proof that it is active in the game.

---Builds the travel graph for at most budgetMs (default 6). Call from an update until Ready.
---@param budgetMs? number
---@return "Ready"|"Building"|"Unavailable" status
---@return number progress # 0 to 1.
---@return string detail
function Travel.PrepareRoutes(budgetMs) end

---State of the travel graph build without doing any work; Travel.PrepareRoutes builds it. progress is 0 to 1.
---@return "Idle"|"Building"|"Ready"|"Unavailable" status
---@return number progress
---@return string detail
function Travel.GetRouteStatus() end

---@return { Edges: integer, Exits: integer, Warps: integer, Scripted: integer, Aethernet: integer, Teleports: integer, Gated: integer, Unroutable: integer, Territories: integer, Problems: integer, UsedIndexes: boolean, Build: string?, Region: string? }? summary
function Travel.GetRouteSummary() end

---Build diagnostics: corrections, unmatched curated gates, unchecked legacy conditions.
---@return string[]? problems
function Travel.GetRouteProblems() end

---One connection by its stable ID; nil until Ready or for an unknown ID.
---@param id string
---@return Api.Travel.Edge? edge
function Travel.GetEdge(id) end

---Connections that start in a territory (teleports excluded). Nil until Ready.
---In the player's zone the list also has the warps of loaded NPCs and objects
---that the layout data does not place (Status "Live"), at the position the game
---shows; it is looked up again at most every 2 seconds.
---@param territoryId integer
---@return Api.Travel.Edge[]? edges
function Travel.GetEdgesFrom(territoryId) end

---Connections that arrive in a territory, teleports included. Nil until Ready.
---@param territoryId integer
---@return Api.Travel.Edge[]? edges
function Travel.GetEdgesTo(territoryId) end

---Every aetheryte teleport connection (From = 0). Nil until Ready.
---@return Api.Travel.Edge[]? teleports
function Travel.GetTeleports() end

---One territory of the travel graph by TerritoryType row ID; nil until Ready or when unknown.
---@param id integer
---@return Api.Travel.Territory? territory
function Travel.GetTerritory(id) end

---@return Api.Travel.Territory[]? territories # Sorted by name.
function Travel.GetTerritories() end

---@param text string # Part of a name, or an exact ID.
---@param limit? integer # Default 20.
---@return Api.Travel.Territory[] territories # A new list.
function Travel.SearchTerritories(text, limit) end

---World X/Z to the map coordinates the game shows. Reads the territory's map from the
---travel graph: nil until Travel.PrepareRoutes reports Ready, and for a territory without a map.
---@param territoryId integer TerritoryType row ID.
---@param x number World X, in yalms.
---@param z number World Z, in yalms.
---@return number? mapX
---@return number? mapY
function Travel.ToMapCoordinates(territoryId, x, z) end

---One English line that names a connection's kind, ends and requirements, for logs and lists.
---@param edge Api.Travel.Edge|table
---@return string text
function Travel.DescribeEdge(edge) end

---Finds a route from the player (or options.From) to a destination.
---With options.Query, walks in the player's zone are checked on its navmesh: a
---connection or destination the player cannot walk to (a room joined only by a
---lift) is skipped there, so the route takes the lift. A player standing off the
---mesh (an airship's arrival point) is judged from the nearest mesh point within
---10 yalms, where a journey steps on; with none, walks count as walkable. Other
---zones, and every zone without a Query, count as walkable.
---Each target is sampled once per search within the connection radius (25
---yalms for exits, 10 for the destination). No sample is an unknown answer,
---except on a finished mesh with no navmesh within the larger of that radius
---and 10 yalms: that connection is not walked to. Otherwise the target is
---walkable when some point in the radius is reachable from the walk's start
---(SamplePosition with a from position), not only the nearest point, which
---can lie in a cut-off area such as the floor behind an exit box.
---A destination walk that ends farther than destination.Radius (default 2)
---from it, while the destination's nearest navmesh lies within that radius,
---is taken only when no route at any cost ends within it (a warp through a
---gate wins over walking to the gate's near side).
---@param destination { TerritoryId: integer, X?: number, Y?: number, Z?: number, Radius?: number }
---@param options? Api.Travel.RouteOptions
---@return Api.Travel.Route route
function Travel.FindRoute(destination, options) end

---Travel seconds from the player's zone to every zone of the graph, from one search
---without a destination (zone level; the walk in the player's zone is not checked).
---@class Api.Travel.ZoneCosts
---@field Territory integer # TerritoryType row ID the table was built from.
---@field Costs table<integer, number> # [TerritoryType row ID] = seconds; the player's zone is 0. Missing: no route.
---@field Blocked table<integer, boolean> # Zones a route reaches only past an unmet requirement (a quest, an attunement).

---The zone table for the route options, for lookups of many places at once (vendors,
---gathering areas) without a route search each. One table per AllowTeleport,
---AllowAethernet, MaxGil and GilWeight; kept until the player's zone, the accepted
---quests or their steps, the options or the graph change, checked at most every
---0.5 s, or Travel.InvalidateZoneCosts. A new table is built in slices of
---Travel.PrepareRoutes' budget (and 2 ms per read at most every 10 ms) while the old
---one answers, as long as the player is still in the zone it was built from.
---API-Lib helper.
---@param options? Api.Travel.RouteOptions
---@return Api.Travel.ZoneCosts? zones # Nil until a table from the player's zone is built.
---@return "Ready"|"Updating"|"Building"|"Unavailable" status # Updating: an older table from the same zone while a new one is built. Building: no table from the player's zone yet. Unavailable: no graph or no character.
function Travel.GetZoneCosts(options) end

---Builds the zone tables anew at their next read, for a change their fingerprint does
---not see (journeys call it after an attunement). The old tables answer meanwhile.
---API-Lib helper.
function Travel.InvalidateZoneCosts() end

---Creates a journey. options.Controller is required: a controller from the calling
---addon's Navigation.CreateController(); the journey owns it while it runs.
---Each walk resolves its endpoint once with the controller query's native
---SamplePosition within 25 yalms, restricted to surfaces reachable from the
---player (the nearest surface while the player is off the navmesh, as in
---flight), and retains it while the C++ follower moves. The native sampler
---skips collision-only geometry. A target with no ground within 2.5 yalms
---below it (World.Raycast: in the air or open water) that the query reaches
---is walked to itself: the route ends there by flight or diving. If no point
---is returned, navigation tries the original target and reports its own failure; Lua does
---not sample rings or restart an unchanged goal each update.
---The log (GetLog) lists every planned route,
---whether walks were checked, and each connection avoided with the reason.
---A walk arrives within its Radius horizontally and 2.5 yalms in height (4 at an
---exit's walk-in point), so a spot a floor above or below the target is not there.
---Each walk sets the controller query's modes: walking and swimming, plus
---flying while the player is in flight and diving while diving (their start is
---off the walkable mesh). Planning checks walks on the controller's query
---(or RouteOptions.Query), but not while the player flies or dives.
---Walks in other zones are not checked: a connection the last route meant to
---take in the zone the player just entered, which the check there leaves out,
---is avoided for the rest of the journey (GetAvoided). With MaxReplans 0 that,
---a failed connection and a route leading back over one taken end the journey
---(Failed) with the reason instead. A walk whose follow ends short of its point
---(Stuck, RepathRequired) is planned again once from where it stopped, also with
---MaxReplans 0; stopping again within 30 yalms of there fails it.
---While the controller's query has no navigation map at the player (the mesh
---is building), the journey waits without moving and reports Paused with
---"Waiting for the navigation mesh" (a mode can let its routine fight), then
---plans again.
---In combat the journey stops and reports Paused with "In combat"; with
---PauseInCombat false its walks go on and only other steps (talks, teleports)
---wait. A walk fails with "Could not reach ..." after StepTimeoutMs (90000)
---without coming 5 yalms closer to its point, horizontally; time paused in
---combat does not count against a step. A walk that another walk cancelled
---(a dodge, the player) starts again; no connection is avoided for it.
---A destination in the player's zone that the checked walkable mesh does not
---reach yet (a duty barrier that opens when the player comes near or clears the
---enemies before it) is approached: the walk goes to the reachable point
---nearest to it within 100 yalms, when that is at least 5 yalms closer than the
---player, and waits there 10 seconds (combat not counted) for the navigation
---mesh to change. A change plans again; otherwise the journey fails with the
---"No way from here" reason. GetRoute then returns the failed route whose Steps
---hold that one walk.
---Loops end the journey: a route is never planned over a connection the
---journey took already (it plans around it, or fails naming it), and entering
---one territory a third time fails with "Travel went in a loop through ...".
---Attunement: an unattuned aetheryte (a main crystal or an aethernet shard) is attuned with
---Target.Interact(crystal, false) on its loaded crystal (ObjectKind.Aetheryte
---whose BaseId is the Aetheryte row), found again for each try. Success is
---Travel.IsAetheryteAttuned turning true, never Submitted. A destination with
---AetheryteId is attuned after the last step; Arrived follows only then, and an
---attuned one needs no interaction. With AttuneOnTheWay (default true) a walk
---that passes an unattuned main crystal within 6 yalms stops, attunes it and
---goes on; crystals farther away are never sought. The first interaction is made
---where the game's range test passes (Target.IsInInteractRange), as for the NPCs,
---objects and crystals of a connection. After one that attuned nothing, from more than
---3 yalms (3D) off the crystal's hitbox edge, the journey first walks once towards the
---nearest point reachable from the player, from one native SamplePosition
---call at the crystal's height, which must lie at least 0.25
---yalms (the walk's arrival radius) inside that distance; the walk stops as soon as the player is within reach, and gates
---below apply to it too. Without a query (GetQuery is optional) it walks
---towards the crystal itself. An out-of-reach position is never an interaction
---try. No such point, a failed walk or a walk that ends outside reach fails the
---attunement. After a loading screen the crystal's position is read again. Limits per crystal: 3 interactions, 5 seconds each to
---show as attuned, 30 seconds in all (time in combat, dead or changing zones
---not counted), 8 seconds to find the crystal. The interrupted walk's own
---timeout does not count any of the time at the crystal. Nothing is
---interacted with in combat, dead, between areas, flying, diving, jumping,
---mounting, casting, occupied or while Talk, SelectString, SelectIconString or
---SelectYesno is open; no menu or prompt is answered. Unreadable attunement is
---never interacted with. A destination crystal that does not attune fails the
---journey with the reason; one passed on the way is noted once in the log and
---not tried again in that journey. IsAttuning tells when it is in progress.
---A Target.Interact that reports Turning is not counted as an interaction try.
---A mounted player dismounts before the interaction.
---A destination with AetherCurrentId and EObjId (a field current of
---World.GetAetherCurrents, at its X, Y, Z) arrives once that current is attuned, under
---the same waits and limits as an aetheryte.
---With AllowFlight (default true) walks may fly where the zone's aether currents are
---complete; flights under 30 yalms cost as much as walking, so short ways walk and
---the navigation follower mounts and takes off for longer ones. In an area that forbids
---flight (World.GetContext().FlyingDisabled) a walk stays on the ground; a target out of
---walking reach is approached over the walkable point nearest to it, and past the area's
---edge the walk plans again with flight. With no way out, or when the walk to the
---destination fails, the journey plans without that walk (usually a teleport). A flight that ends
---where the ground is needed (the destination, a talk, an attunement) lands on a spot
---near the target: on the navmesh within 22 yalms, open sky above (a collision ray),
---flat (1 yalm over 1.5), walkable to the target; nearest first, the next after 6
---seconds without landing, in place when none is left. It then dismounts and walks on.
---Mounting ends Sneak, so spots within the reach of idle aggressive enemies
---(Combat.FindAggressor, 5 yalms more) are left out; rings reach 40 yalms. Only with no
---other spot does it land near them, with a note in the log. A crowded zone split into
---instances asks at its exit to "Select a destination": the first option, "No preference.",
---is chosen. A menu already open before a step talks belongs to another NPC (an officer
---or vendor goes back to its menu after its window closes) and holds the player in its
---event, which refuses every interaction: it is left by its last option first.
---AllowMount false (default true) keeps every walk on foot: the follower summons no mount
---and nothing flies. It does not dismount a player who is already mounted. A walk planned
---while the game refuses every mount (Mount Roulette unusable while not busy, such as
---under a status like Transparent) also stays on foot.
---AllowDiving false (default true) plans no dives; a player already diving still dives.
---WalkSlowly true (default false) walks every route on foot in the game's walk mode, as
---AllowMount false does, without Sprint (Query:SetWalkSlowly).
---@param options { Controller: Api.Navigation.Controller, MaxReplans?: integer, StepTimeoutMs?: number, PauseInCombat?: boolean, AttuneOnTheWay?: boolean, AllowFlight?: boolean, AllowMount?: boolean, AllowDiving?: boolean, WalkSlowly?: boolean, RouteOptions?: Api.Travel.RouteOptions }
---@return Api.Travel.Journey journey
function Travel.CreateJourney(options) end

---An unattuned aetheryte crystal near the player.
---@class Api.Travel.UnattunedAetheryte
---@field AetheryteId integer # Aetheryte row ID.
---@field Name string?
---@field X number # The crystal's position.
---@field Y number
---@field Z number
---@field Distance number # Yalms from the player, 3D.

---Whether the game lets the character attune this aetheryte or aethernet shard now. A quest script
---keeps some crystals "temporarily disabled" although Aetheryte.RequiredQuest is 0 (Radz-at-Han,
---Tertium), so every crystal the main story attunes from Heavensward on waits for the quest step
---that attunes it (API-Lib's curated gates). A Realm Reborn's crystals are always allowed. API-Lib helper.
---@param aetheryteId integer Aetheryte row ID.
---@return boolean allowed # false while its quest is not at that step, or the journal cannot be read.
function Travel.CanAttuneAetheryte(aetheryteId) end

---Whether the main story has reached this field aether current. Some lie where the story has not
---opened the zone yet (Mare Lamentorum), so every current a main story step attunes waits for that
---step (API-Lib's curated gates); other currents are always allowed. API-Lib helper.
---@param aetherCurrentId integer AetherCurrent row ID.
---@return boolean allowed # false while its quest is not at that step, or the journal cannot be read.
function Travel.CanAttuneAetherCurrent(aetherCurrentId) end

---The nearest loaded main aetheryte crystal (one that has a teleport) that is not attuned, within
---`range` yalms. Crystals whose attunement cannot be read, and crystals a quest gate keeps closed
---(Travel.CanAttuneAetheryte), are left out. Aethernet shards are not included. API-Lib helper.
---@param range? number Yalms, 3D; default and at most 100.
---@return Api.Travel.UnattunedAetheryte? aetheryte # A new table; nil when none is near.
function Travel.FindUnattunedAetheryte(range) end

---Evaluates requirements against the current character. nil condition is true.
---@param condition? Api.Travel.Condition
---@param values? table<string, string|number|boolean> # What `value` conditions compare with; a missing value is unknown.
---@return boolean? value # nil: cannot be decided now.
---@return string? reason
function Travel.EvaluateCondition(condition, values) end

---One English sentence for a travel condition; empty text for nil.
---@param condition? Api.Travel.Condition
---@return string text
function Travel.DescribeCondition(condition) end

---Checks a condition table's shape and values; problems lists what is wrong.
---@param condition Api.Travel.Condition
---@return boolean valid
---@return string[]? problems
function Travel.ValidateCondition(condition) end

---The names an `expression { text }` condition can use. An expression reads game
---state and never runs code: `or`, `and`, `not` (looser than comparisons), == ~= !=
---< <= > >=, + - * /, parentheses, numbers, "text", true, false, these names and
---their calls, such as `GrandCompany == 2 and ExpPercent < 80 and not InFate`.
---Names that take a BaseId start with Entity (EntityDistance, EntityCount); HasTarget
---takes an optional one. RunTime,
---SpareGil and Value read the caller's `values` (EvaluateCondition); unknown without.
---Names ignore case; at most 1000 characters and 200 parts. A value that cannot be
---read now is unknown: false still decides `and`, true decides `or`, anything else
---with it is unknown, as is division by zero. ValidateCondition reports the
---position of a syntax or type problem. API-Lib helper.
---@return { Name: string, Group: string, Arguments: string, Result: "number"|"boolean"|"any", Description: string, Example: string }[] names # A new list in help order, grouped (Quest, Character, Target and nearby, Place, Duty and combat, Items, Plan, Time; MinionCore's condition menu uses the same groups); Arguments lists the argument types, comma separated ("" for none), an optional one ending in "?"; Example is a valid expression using the name.
function Travel.GetExpressionNames() end

---Converts legacy profile and travel-data text (QuestCompleted,
---HasQuest, GetQuestInfo(n,'step'), Player.level, CanUseAirship, HasAllCurrents,
---In(Player.job, ...), In(name, ...) as values, IsOnMap, HasBuff(Player.id, n),
---ItemCount(n) compared, ValidTable(EntityList('contentid=n,maxdistance=m,iconid=i')),
---== true / == false, and/or/not) into a condition. Unsupported text becomes an
---opaque (unknown) condition; nothing runs.
---@param text string
---@param source? string
---@return Api.Travel.Condition? condition # Nil for empty text.
function Travel.ParseLegacyCondition(text, source) end

---The zone the player is in. Properties are nil while no zone is ready.
---@class Api.World.Context
---@field TerritoryTypeId integer?
---@field MapId integer?
---@field EffectiveMapId integer? # MapIdOverride when set; otherwise MapId.
---@field MapIdOverride integer? # Nil without an override.
---@field ContentFinderConditionId integer? # Nil outside duties.
---@field CurrentWorldId integer?
---@field PublicInstanceId integer? # Nil outside instanced areas.
---@field AreaPlaceNameId integer?
---@field SubAreaPlaceNameId integer?
---@field InSanctuary boolean?
---@field FlyingDisabled boolean?
---@field MountsAndOrnamentsDisabled boolean?

---One position of the active FATE list. The handle names the position, not the FATE;
---compare FateId before acting on a handle kept from an earlier update.
---@class Api.World.Fate
---@field Index integer # One-based list position.
---@field FateId integer? # Fate row ID, unique among active FATEs.
---@field State integer?
---@field Progress integer? # Percent, 0 to 100.
---@field IsRunning boolean?
---@field IsCurrent boolean? # The player is in this FATE.
---@field IsLevelSynced boolean? # Current FATE only; nil for others.
---@field CanLevelSync boolean? # Current FATE only; nil for others.
local WorldFate = {}

---World position and radius; all nil while the game has no position.
---@return number? x
---@return number? y
---@return number? z
---@return number? radius
function WorldFate:GetPosition() end

---FATE timing in Unix seconds; all nil before it starts. Remaining is nil without server time.
---@return number? startTime
---@return number? duration
---@return number? endTime
---@return number? remaining
function WorldFate:GetTime() end

---Curated NPC position in world coordinates. Coordinates are not live verified.
---@class Api.World.CuratedNpcPlacement
---@field ENpcBaseId integer # ENpcBase row ID.
---@field TerritoryTypeId integer # TerritoryType row ID.
---@field X number # World X.
---@field Y number # World Y.
---@field Z number # World Z.
---@field Yaw number # World heading in radians.
---@field Shop boolean? # Present when the source marks this as a shop.
---@field Repair boolean? # Present when the source marks this as a repair NPC.
---@field Source string # "curated": hand-maintained data.
---@field CoverageRegion "global" # Region whose Level and direct scene placements were checked.
---@field CoverageBuild "2026.09.15.0000.0000" # Exact build checked for missing placements.
---@field LiveVerified boolean # False until these coordinates are checked in game.

---Zone, weather, FATEs and event ranges. The DLL copies the zone, weather and FATEs
---once per update, on first use; the context and FATE handles are reused read-only
---handles. Event ranges are new tables per call. Static sheet joins are API-Lib helpers.
---@class Api.World
---@type Api.World
World = {}

---@return Api.World.Context? context Reused handle, or nil while a zone loads (until its layout has loaded; streaming while flying does not count).
function World.GetContext() end

---Where the character is in a housing area. A new table.
---@class Api.World.Housing
---@field TerritoryId integer # TerritoryType row of the housing area, also inside a house.
---@field WorldId integer # World row ID.
---@field Ward integer # From 1.
---@field Plot integer # From 1; 0 on the ward's streets and for an apartment building.
---@field Room integer # Private chamber or apartment number; 0 elsewhere.
---@field IsApartment boolean
---@field IsInWorkshop boolean # In the company workshop.

---The ward, house, room or company workshop the character is in.
---@return Api.World.Housing? housing # Nil outside housing areas.
function World.GetHousing() end

---A bed of a housing garden patch.
---@class Api.World.GardenBed
---@field EntityId integer # For Entities.Get.
---@field Plot integer # From 1.
---@field Patch integer # From 1, as the bed's menu counts it.
---@field Bed integer # 1 to 8, as the bed's menu counts it.
---@field SeedId integer # GardeningSeed row ID, whose Item is the crop; 0 for an empty bed.
---@field Stage integer # Growth; 4 is ready to be harvested.
---@field NeedsTending boolean # The plant "has seen better days".

---The garden beds loaded around the character, of every plot. New tables per call.
---@return Api.World.GardenBed[]? beds # Nil outside a housing ward, also inside houses.
function World.GetGardenBeds() end

---A placed furnishing. The column Item of its sheet row is the item it was placed from.
---@class Api.World.Furnishing
---@field FurnitureId integer # HousingFurniture row ID when IsIndoor, else HousingYardObject row ID.
---@field IsIndoor boolean
---@field IsUsable boolean # A bell, letter box, stable and the like: also an entity, with FurnitureId as BaseId.
---@field Plot integer # From 1; 0 in an apartment.
---@field StainId integer # Stain row ID of its dye; 0 undyed.
---@field X number
---@field Y number
---@field Z number
---@field Rotation number # Radians.

---The furnishings placed in the house you are in, or outdoors on the plots of your half of the
---ward, also those out of sight; usable ones only while the game has them loaded around you. The
---one being placed right now is missing. New tables per call.
---@param plot? integer Only this plot, 1 to 60 (an error otherwise); all when omitted.
---@return Api.World.Furnishing[]? furniture # Nil outside housing areas.
function World.GetFurniture(plot) end

---A bag position, for Inventory.GetSlot.
---@class Api.World.PlantingPlace
---@field Container integer
---@field Slot integer # From 0.

---@class Api.World.PlantingItem: Api.World.PlantingPlace
---@field ItemId integer

---The open planting window of a garden bed or flowerpot.
---@class Api.World.Planting
---@field Soil Api.World.PlantingItem? # Nil while no soil is chosen.
---@field Seed Api.World.PlantingItem?
---@field IsFlowerpot boolean
---@field Choices Api.World.PlantingPlace[] # What the open soil or seed menu offers, in its order; empty without one.

---The planting window you have open (HousingGardening). It opens from an empty bed's Plant
---option (GameGUI.GetGardenBedMenu), only while the bags hold soil and seeds.
---GameGUI.OpenPlantingItems, SelectPlantingItem and ConfirmPlanting work it.
---@return Api.World.Planting? planting # New tables; nil while the window is closed.
function World.GetPlanting() end

---The ward shown in a residential district's ward list.
---@class Api.World.SelectedWard
---@field TerritoryId integer # TerritoryType row ID of the district.
---@field Ward integer # From 1.
---@field FreePlots integer[] # Plots without an owner, 1 to 60.

---The ward shown in the ward list (HousingSelectBlock); GameGUI.SelectWard shows
---another. The plots follow the server's answer, so read them about half a second after
---a ward was selected.
---@return Api.World.SelectedWard? ward # New table; nil while the ward list is closed.
function World.GetSelectedWard() end

---How the plot of a placard is sold.
---@class Api.World.PlacardSale
---@field Price integer # Gil.
---@field IsLottery boolean # False for a first-come purchase.
---@field Buyers "Anyone"|"FreeCompany"|"Private"
---@field Phase "Entries"|"Results"|"Closed" # What the lottery is doing: taking entries, showing its results, or neither.
---@field PhaseEnds integer # Unix time the phase ends; 0 without one.
---@field Entries integer # Lottery entries so far.
---@field WinningNumber integer # 0 outside the results phase.
---@field OwnEntry "None"|"Entered"|"Won"|"Forfeited"|"Lost"|"Expired" # Your own entry: Forfeited is a win not claimed in time, Expired a refund not taken within 90 days.
---@field Refund integer # Gil your entry gets back.
---@field RefundEnds integer # Unix time the refund expires; 0 without one.

---The open placard of a residential plot.
---@class Api.World.Placard
---@field TerritoryId integer # TerritoryType row ID of the district.
---@field Ward integer # From 1.
---@field Plot integer # From 1.
---@field Sale Api.World.PlacardSale? # Nil for a plot with an owner.

---The placard you have open (HousingSignBoard); interact with a plot's placard to open
---it, GameGUI.ClosePlacard closes it.
---@return Api.World.Placard? placard # New table; nil while no placard is open.
function World.GetPlacard() end

---@class Api.World.SharedFate
---@field TerritoryId integer # TerritoryType row ID.
---@field Rank integer # 0 while the zone has no Shared FATE progress.
---@field Completed integer # FATEs of the current rank.
---@field Needed integer # FATEs to the next rank.
---@field IsMaxRank boolean

---The Shared FATE ranks of every zone that has them, as the server last answered.
---The game prepares the list when its Shared FATE window opens for the first time after
---login; GameGUI.RunMainCommand(84) opens it.
---@return Api.World.SharedFate[]? fates # New tables; nil before that.
function World.GetSharedFates() end

---Asks the server for the current Shared FATE ranks; no window needed once
---World.GetSharedFates returns a list. The answer takes about a second.
---@return boolean submitted
---@return string status Submitted, Pending within one second of the last request, Unavailable or NativeFault.
function World.RequestSharedFates() end

---@return integer? unixSeconds # Server time, or nil before the server clock is synchronized.
function World.GetServerTime() end

---@return integer? weatherId # Weather row ID, or nil when unavailable.
function World.GetWeatherId() end

---Use directly in a for loop: for index, fate in World.IterateFates() do ... end
---The active FATEs; nothing while the list is unreadable.
---@return fun(...): integer?, Api.World.Fate? iterator
function World.IterateFates() end

---Returns the reused handle of a list position, or nil past the list. Raises outside 1..256.
---@param index integer
---@return Api.World.Fate? fate
function World.GetFate(index) end

---@return Api.World.Fate? fate # The FATE the player is in, or nil.
function World.GetCurrentFate() end

---Ask the game to level sync to a FATE, or to leave the sync. The game decides whether
---the FATE is eligible. Raises for an invalid FATE ID.
---@param fateId integer Fate row ID.
---@param enabled boolean
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function World.SetFateLevelSync(fateId, enabled) end

---First collision hit on the segment from the start to the end point, using the game's
---simple collision raycast. It also hits objects that spells pass through, and needs no
---navigation mesh. For ground height, cast downward from above the point. Raises for
---non-finite coordinates or a segment shorter than 0.0001 or longer than 10000 yalms.
---@return number? x # Hit point; all four values are nil when nothing is hit.
---@return number? y
---@return number? z
---@return number? distance # From the start point.
function World.Raycast(x1, y1, z1, x2, y2, z2) end

---A trigger zone of the loaded layouts that starts an event when the player enters it,
---such as a quest objective or a duty's area. Its shape is the local unit shape under
---the transform: a box from -1 to 1 on each axis, a sphere of radius 1, or a cylinder
---of radius 1 upright on Y from -1 to 1, scaled by ScaleX/Y/Z (the half sizes), turned
---by the quaternion and moved to X, Y, Z. World.IsInEventRange tests a point.
---@class Api.World.EventRange
---@field Id integer # Layout instance ID; the Level row ID that places it (Level Type 49), such as a quest listener's condition value.
---@field Active boolean # The layout has the range switched on.
---@field Shape "Box"|"Sphere"|"Cylinder"|"Board"|"BoardTwoSided"|"Mesh"|"Unknown"
---@field X number # Centre in world yalms.
---@field Y number
---@field Z number
---@field QX number # Rotation quaternion.
---@field QY number
---@field QZ number
---@field QW number
---@field ScaleX number # Half size in yalms along the local X axis.
---@field ScaleY number
---@field ScaleZ number

---The event range with a layout instance ID in the loaded layouts (the zone's and the
---global layout), as a new table.
---@param id integer # Layout instance ID; Level row ID of Type 49.
---@return Api.World.EventRange? range # Nil when it is not loaded or the layouts cannot be read.
function World.GetEventRange(id) end

---Every event range of the loaded layouts, inactive ones included, as a new list.
---@return Api.World.EventRange[]? ranges # Empty when there is none; nil when the layouts cannot be read.
function World.GetEventRanges() end

---Return the place name linked by a TerritoryType row. API-Lib helper.
---Plain rows (World, Fate, Weather, Map ...) use GameData.GetCachedRow.
---@param territoryId integer # TerritoryType row ID.
---@return string? name
function World.GetTerritoryName(territoryId) end

---Return the place name linked by a Map row. API-Lib helper.
---@param mapId integer # Map row ID.
---@return string? name
function World.GetMapName(mapId) end

---Return the data center name linked by a World row. API-Lib helper.
---@param worldId integer # World row ID.
---@return string? name # Nil when the world or data center is absent.
function World.GetWorldDataCenterName(worldId) end

---Return the region name linked by a World row. API-Lib helper.
---@param worldId integer # World row ID.
---@return string? name # Nil when the world or region is absent.
function World.GetWorldRegionName(worldId) end

---The Eorzea clock. One Eorzea hour lasts 175 real seconds. API-Lib helper.
---@param serverTime? integer # Unix seconds; default World.GetServerTime().
---@return integer? hour # 0 to 23; nil before the server clock is known.
---@return integer? minute # 0 to 59.
function World.GetEorzeaTime(serverTime) end

---The daily Eorzea time window, from startHour for durationHours, that is open at the
---time, or else the next one (timed gathering points, fish time windows). API-Lib helper.
---@param startHour number Eorzea hour it opens, 0 to 24; fractions are minutes. Raises outside.
---@param durationHours number Eorzea hours it lasts, more than 0 and below 24. Raises outside.
---@param serverTime? integer Unix seconds; default World.GetServerTime().
---@return integer? opensAt Unix seconds; at or before serverTime while open. Nil before the server clock is known.
---@return integer? closesAt Unix seconds.
function World.GetEorzeaWindow(startHour, durationHours, serverTime) end

---The weather a territory has at a time, computed like the game from its WeatherRate table.
---Weather changes every 8 Eorzea hours (1,400 real seconds), at 0:00, 8:00 and 16:00. The
---game can switch a few territories to another table at runtime (for example during
---events); then World.GetWeatherId() shows the real weather. API-Lib helper.
---@param territoryId integer # TerritoryType row ID.
---@param serverTime? integer # Unix seconds; default World.GetServerTime().
---@return integer? weatherId # Weather row ID; nil without a weather table, before the server clock is known, or in the TW region.
function World.GetWeatherAt(territoryId, serverTime) end

---One weather period of a forecast.
---@class Api.World.WeatherPeriod
---@field StartTime integer # Unix seconds the period starts.
---@field EndTime integer # Unix seconds it ends (StartTime + 1400).
---@field EorzeaHour integer # 0, 8 or 16.
---@field WeatherId integer # Weather row ID.

---The weather of consecutive periods, starting with the one that contains the time.
---Same rules as World.GetWeatherAt. API-Lib helper.
---@param territoryId integer # TerritoryType row ID.
---@param count? integer # Periods, 1 to 64; default 8 (about 3 real hours).
---@param serverTime? integer # Unix seconds; default World.GetServerTime().
---@return Api.World.WeatherPeriod[]? periods # A new list; nil without a weather table, before the server clock is known, or in the TW region.
function World.GetWeatherForecast(territoryId, count, serverTime) end

---One place where an event NPC stands, from the game's data. Immutable shared value.
---@class Api.World.NpcPlacement
---@field ENpcBaseId integer # ENpcBase row ID.
---@field TerritoryTypeId integer # TerritoryType row ID.
---@field X number # World position in yalms.
---@field Y number
---@field Z number
---@field Yaw number # Heading in radians.
---@field Layer string? # "Level <row>" or the layout layer name; quest and festival layers show only part of the time. Nil for curated rows.
---@field Source "Level"|"Layout"|"curated"
---@field FestivalId integer? # Festival row ID when the place is on a festival-only layout layer (a seasonal event; the NPC stands there only while it runs), also for a level marker at the same spot. Nil otherwise.

---One aether current of a zone. QuestId 0 is a field current, with its object and place.
---@class Api.World.AetherCurrent
---@field AetherCurrentId integer # AetherCurrent row ID, for Unlock.IsAetherCurrentUnlocked.
---@field QuestId integer # Quest row ID that gives it; 0 for a field current.
---@field EObjId integer? # EObj row ID of a field current, the entity's BaseId.
---@field X number? # World position of a field current.
---@field Y number?
---@field Z number?

---The aether currents of a zone. API-Lib helper; static data.
---@param territoryId integer # TerritoryType row ID.
---@return Api.World.AetherCurrent[] currents # Shared immutable list; empty for a zone without any.
function World.GetAetherCurrents(territoryId) end

---Where an event NPC stands: level markers first, then map layout places more than
---2 yalms from those, then a hand-checked fallback when neither has one. Some layout
---places exist only during a quest or event. API-Lib helper.
---@param enpcBaseId integer # ENpcBase row ID.
---@return Api.World.NpcPlacement[] placements # Shared immutable list; empty when unknown.
function World.GetNpcPlacements(enpcBaseId) end

---Return a curated shop or repair NPC fallback, in every region and build.
---Only positions missing from Level type 8 and direct ENpcPlacements are included.
---Returns nil for unknown IDs or mismatched usage.
---@param enpcBaseId integer # ENpcBase row ID.
---@param usage "shop"|"repair"
---@return Api.World.CuratedNpcPlacement? placement # Immutable shared value.
function World.GetCuratedNpcPlacement(enpcBaseId, usage) end

---An area where players saw an enemy: its observations on one map, in or out of one FATE,
---within 50 yalms of each other. Immutable shared value. Community data in Data.bin, not
---from the game's files: map coordinates converted to world yalms, so the center's X and Z
---are within about 5 yalms and Y within about 10; snap Y to the ground before moving there.
---@class Api.World.EnemySpawn
---@field BNpcNameId integer # BNpcName row ID.
---@field BNpcBaseId integer # BNpcBase row ID: the entity's BaseId. One name can have other bases in other places.
---@field MapId integer # Map row ID.
---@field TerritoryId integer? # TerritoryType row ID of the map.
---@field MinLevel integer # Lowest observed level in the area.
---@field MaxLevel integer # Highest observed level in the area.
---@field Hp integer? # Highest observed maximum HP; nil when unknown.
---@field FateId integer # Fate row ID when it was a FATE enemy, else 0.
---@field X number # World X of the area's center in yalms.
---@field Y number # Approximate world height in yalms.
---@field Z number # World Z of the area's center in yalms.
---@field Radius number # Yalms from the center to its farthest observation; 0 for one observation.
---@field Observations integer # How many sightings the area merges.

---Where players saw an enemy: one record per area. API-Lib helper.
---@param bnpcNameId integer # BNpcName row ID.
---@return Api.World.EnemySpawn[]? spawns # Shared immutable list; empty when never seen; nil when Data.bin has no spawn table.
function World.GetEnemySpawns(bnpcNameId) end

---Every observed enemy spawn on a map. API-Lib helper.
---@param mapId integer # Map row ID.
---@return Api.World.EnemySpawn[]? spawns # Shared immutable list; nil when Data.bin has no spawn table or index.
function World.GetMapEnemySpawns(mapId) end

---Observed enemy areas on a territory's main map (TerritoryType.Map) whose levels overlap a range;
---spawns without a BNpcName (players' companions and pets) are left out. API-Lib helper.
---@param territoryId integer # TerritoryType row ID.
---@param minLevel? integer # Lowest level wanted; default no limit.
---@param maxLevel? integer # Highest level wanted; default no limit.
---@return Api.World.EnemySpawn[]? spawns # A new list of shared records; nil when Data.bin has no spawn table.
function World.FindEnemySpawns(territoryId, minLevel, maxLevel) end

---Whether an enemy is a hunt mark (NotoriousMonster sheet): a rare elite that is almost never
---at its observed spawn. World.FindLevelZones leaves their areas out. API-Lib helper.
---@param bnpcNameId integer # BNpcName row ID.
---@return boolean notorious
function World.IsNotoriousMonster(bnpcNameId) end

---An open-world zone with enemies or FATEs of a level range that the character can travel to.
---@class Api.World.LevelZone
---@field TerritoryId integer # TerritoryType row ID.
---@field MapId integer # The zone's main Map row ID.
---@field EnemyAreas integer # Enemy areas outside FATEs with a BNpcName, seen at least twice, with all levels in the range.
---@field EnemyMaxLevel integer # Highest level of those areas; 0 without any.
---@field FateIds integer[] # Fate row IDs seen on the map whose level range overlaps, ascending. Known FATEs, not running ones.
---@field TravelSeconds number? # Estimated travel time from the player; 0 in the zone itself; nil for a blocked zone.
---@field Blocked boolean # The zone lies behind an unmet requirement, such as a quest or an attunement; Travel.FindRoute names it.

---Open-world zones (TerritoryIntendedUse 1) with enemies or FATEs of a level range, kept only
---when Travel.GetZoneCosts reaches them now, nearest first. A FATE fits
---when its ClassJobLevel to ClassJobLevelMax overlaps the range. The first call reads every
---open-world map's spawns (cached). API-Lib helper.
---@param minLevel integer # Lowest level wanted.
---@param maxLevel integer # Highest level wanted.
---@param routeOptions? Api.Travel.RouteOptions # Passed to Travel.GetZoneCosts.
---@param includeBlocked? boolean # Also list blocked zones, after the others. Default false.
---@return Api.World.LevelZone[]? zones # A new list; nil when Data.bin has no spawn table or the zone table is not ready.
---@return string? reason # Why zones is nil; "Building" while the zone table is built: ask again later.
function World.FindLevelZones(minLevel, maxLevel, routeOptions, includeBlocked) end

---The BNpcName an enemy base was observed with, such as a live entity's BaseId. API-Lib helper.
---@param bnpcBaseId integer # BNpcBase row ID.
---@return integer? bnpcNameId # nil when never observed or when Data.bin has no spawn table.
function World.GetEnemyNameId(bnpcBaseId) end

---Whether a world point lies in an event range; with `margin`, at least that many yalms
---from its side across the ground (well inside, not on the edge). API-Lib helper.
---@param range Api.World.EventRange # From World.GetEventRange or World.GetEventRanges.
---@param x number
---@param y number
---@param z number
---@param margin? number # Yalms from the side (per axis for a Box). Default 0.
---@return boolean? inside # Nil for a Board or Mesh shape, whose volume is unknown.
function World.IsInEventRange(range, x, y, z, margin) end

---The navigation mesh point inside an event range nearest to a walk start that the walk
---can reach, and the arrival radius within which a stop stays inside. Tries the range's
---centre and 8 points on a ring halfway out, each sampled within twice the range's half
---height, and keeps points at most 0.8 of the way to the range's edge. A point whose
---room to the side, less `margin`, is under 0.3 yalms loses to any point with more room;
---without one, the point with the most room. API-Lib helper.
---@param range Api.World.EventRange # From World.GetEventRange or World.GetEventRanges.
---@param query Api.Navigation.Query # A query on the player's zone.
---@param fromX? number # Walk start; without it any navigable surface counts (the centre first).
---@param fromY? number
---@param fromZ? number
---@param margin? number # Yalms a stop must stay inside the range's side: the player's size and the walk's stopping slack. Default 0.
---@return number? x # Nil when no sampled point lies inside, or for a Board or Mesh shape.
---@return number? y
---@return number? z
---@return number? arrival # Yalms from the point within which a stop stays inside by `margin` (across the ground; per axis for a Box); at least 0.1.
function World.FindEventRangeWalkPoint(range, query, fromX, fromY, fromZ, margin) end

---Named AgentModule slots exposed by the Agent API.
---@class Api.AgentModule
---@field Lobby integer
---@field Map integer
---@field Repair integer
---@field TradeMultiple integer
---@field Shop integer
---@field QuestJournal integer
---@field NpcTrade integer
---@field Dawn integer
---@field DawnStory integer
---@field SubmersibleParts integer
---@field SubmersibleExploration integer
---@field CompanyCraftMaterial integer
---@field FreeCompanyCreditShop integer
---@type Api.AgentModule
AgentModule = {}

---AgentModule names keyed by slot index.
---@type table<integer, string>
AgentModuleNames = {}

---Shared operations on one named UI agent. Reads are nil while the agent is not loaded.
---@class Api.Agent.Base
---@field IsActive fun(): boolean? # Agent is active.
---@field IsReady fun(): boolean? # Its UI addon is ready.
---@field CanActivate fun(): boolean? # Game allows activation.
---@field Show fun(): boolean, string # Ask the agent to show its UI; submitted, status.
---@field Hide fun(): boolean, string # Ask the agent to hide its UI; submitted, status.

---Lobby reads are nil while the lobby agent or its data is unavailable.
---@class Api.Agent.Lobby: Api.Agent.Base
---@field GetClientRegion fun(): integer?
---@field IsLoggedIn fun(): integer? # 1 while logged in, else 0.
---@field IsLoggedIntoZone fun(): integer? # 1 while in a zone, else 0.
---@field IsTemporaryLocked fun(): integer? # 1 while the lobby is temporarily locked, else 0.
---@field GetLobbyUIStage fun(): integer? # Lobby screen: 14 intro video, 7 loading, 9 title menu, 19 data center selection, 12 moving to character selection, 2 character selection, 1 in game.
---@field GetLobbyUpdateStage fun(): integer? # Lobby step in progress: 1 idle (in character selection a login can start), 14 and 15 a confirmed login is being sent, 31 waiting in the login queue, 16 entering the game.
---@field GetDataCenter fun(): integer? # Data center of this session, a WorldDCGroupType row ID; 0 after the game starts until a data center was connected (also in game when the login did not pass the data center selection).
---@field GetWorldId fun(): integer? # World selected in character selection; 0 in game. In game read GetCurrentWorldId.
---@field GetWorldIndex fun(): integer? # Character selection's world position; 65535 in game.
---@field GetServiceAccountIndex fun(): integer? # Character selection's service account; 255 in game.
---@field GetSelectedCharacterIndex fun(): integer? # Character chosen in character selection, counted from 0 within the characters of the selected world (GetWorldIndex), not within GetCharacter positions.
---@field GetQueueTimeSinceLastUpdate fun(): integer? # Not 0 while the login is queued; do not log in again then. The queue shows in a SelectOk window whose only button is Cancel; it stays a moment after the queue ends.
---@field GetCurrentWorldId fun(): integer?
---@field GetHomeWorldId fun(): integer?
---@field GetCharacterCount fun(): integer? # Character entry count.
---@field GetCharacter fun(position: integer): integer?, string?, integer?, integer?, boolean? # Position from 1; nativeIndex, name, currentWorldId, homeWorldId, isLocked, or nothing when absent.
---@field GetWorldCount fun(): integer? # Number of worlds in the world list of character selection.
---@field GetWorld fun(position: integer): integer? # World row ID at a position from 1 in the world list as the game shows it; nil outside the list. The game shuffles the list each time it builds it, so positions change between visits.
---@field Start fun(index?: integer): boolean, string # Press Start in the title menu to go to character selection. Needs the visible _TitleMenu window; submitted, status (Submitted, Unavailable or NativeFault). API-Lib GameGUI action.
---@field OpenDataCenterSelect fun(index?: integer): boolean, string # Press Data Center in the title menu. Needs the visible _TitleMenu window; submitted, status. API-Lib GameGUI action.
---@field SelectDataCenter fun(dataCenterId: integer, index?: integer): boolean, string # Choose a data center (WorldDCGroupType row ID) in the data center selection; the game then continues to character selection. Needs the visible TitleDCWorldMap window; submitted, status. API-Lib GameGUI action.
---@field SelectCharacter fun(position: integer, index?: integer): boolean, string # Choose the character at a position from 1 in the character list of the selected world (characters whose GetCharacter currentWorldId is GetWorldId). The game then asks whether to log in: answer with GameGUI.AnswerYesNo(true). Needs the visible _CharaSelectListMenu window; submitted, status. API-Lib GameGUI action.
---@field OpenWorldSelect fun(index?: integer): boolean, string # Open the world list in character selection. Needs the visible _CharaSelectListMenu window; submitted, status. API-Lib GameGUI action.
---@field SelectWorld fun(position: integer, index?: integer): boolean, string # Choose a world by its position from 1 in the world list as the game shows it (not a World row ID). The game shuffles that list, so find the position with GetWorld each time. Needs the visible _CharaSelectWorldServer window; submitted, status. API-Lib GameGUI action.
---@field CloseWorldSelect fun(index?: integer): boolean, string # Close the world list. Needs the visible _CharaSelectWorldServer window; submitted, status. API-Lib GameGUI action.

---@class Api.Agent.Map: Api.Agent.Base
---@field GetCurrentTerritoryId fun(): integer? # Current map territory ID.
---@field GetFlag fun(): integer?, integer?, number?, number? # The player's map flag: territory ID, map ID, world X and world Z (the game converted the map click), or nil without a flag.
---@field GetWorldAt fun(screenX: integer, screenY: integer): integer?, integer?, number?, number? # The place under a pixel of the open map window, as Event.Input gives them (client area): territory ID, map ID, world X and world Z of the map it shows; pan, zoom and UI scale included, no height. Nil off the map, or with the cursor over another game window or a runtime window. Raises for a non-number.
---@field SetFlag fun(territoryId: integer, x: number, z: number, mapId?: integer): boolean, string # Sets the player's map flag at a world position, replacing the old one; no window opens. mapId (Map row ID) defaults to the territory's own map; a territory with several maps, such as the floors of a city, needs it for the others. Returns submitted, status: Submitted, Rejected (the territory has no such map), Unavailable or NativeFault. Raises for a non-number or a position beyond 10000.
---@field ShowFlag fun(territoryId: integer, x: number, z: number, mapId?: integer): boolean, string # Like SetFlag, and opens the map window on the flag, as a click on a map link in chat does. Also Rejected when the game refuses the link, with its message in the chat log.
---@field ClearFlag fun(): boolean, string # Removes the player's map flag. Submitted also without a flag.
---@field Open fun(mapId: integer): boolean, string # Opens the map window on a map (Map row ID), or switches the open window to it. Close it with Hide. Returns submitted, status: Submitted, Rejected (unknown map), Unavailable or NativeFault. Raises for a non-number.

---DLL-owned repair snapshot. It contains no game pointer.
---@class Api.Agent.RepairState
---@field IsActive boolean
---@field IsSelfRepairOpen boolean
---@field UseSelfRepair boolean
---@field HasNpcCallback boolean
---@field HasNpcEventOwner boolean
---@field Category integer
---@field PendingPrompt integer
---@field DialogAddonId integer
---@field AutoAddonId integer
---@field Count integer # Reported displayed repair item count.
---@field TotalCost integer
---@field RefreshPending boolean
---@field BulkPending boolean
---@field BulkBusy boolean

---DLL-owned copy of one displayed repair item.
---@class Api.Agent.RepairItem
---@field Container integer # Inventory container ID.
---@field Slot integer # Slot in that container.
---@field ItemId integer # Item ID.

---@class Api.Agent.Repair: Api.Agent.Base
---@field GetState fun(): Api.Agent.RepairState? # Current repair state, or nil.
---@field GetItem fun(row: integer): Api.Agent.RepairItem? # Item at displayed row 1 to 140; nil if unavailable.

---One Duty Support or Trust content entry (DawnContentEntry).
---@class Api.Agent.DawnContentEntry
---@field Name string
---@field LevelText string
---@field ContentFinderConditionId integer
---@field AvgItemLevel integer
---@field ItemLevelSync integer
---@field SortOrder integer
---@field DawnContentId integer
---@field Level integer
---@field MemberCount integer
---@field ExVersion integer
---@field Index integer
---@field IsMemberSelectionAvailable boolean
---@field IsTrustAvailable boolean
---@field IsNotYetSupported boolean

---One expansion tab of the Duty Support or Trust window.
---@class Api.Agent.DawnExpansion
---@field ExVersion integer # ExVersion row ID.
---@field EntryCount integer # Duties listed under the tab.

---DawnContentData: the selected entry and the entries of the selected expansion.
---@class Api.Agent.DawnContents
---@field ContentEntryCount integer
---@field SelectedContentEntry integer # Native entry index.
---@field ExpansionCount integer
---@field SelectedExpansion integer # Native expansion index: position n of Expansions is index n - 1.
---@field SelectedContent Api.Agent.DawnContentEntry
---@field Entries Api.Agent.DawnContentEntry[] # In the order the window lists them.
---@field Expansions Api.Agent.DawnExpansion[] # The window's expansion tabs, in order.

---One DawnMemberEntry.
---@class Api.Agent.DawnMember
---@field MemberId integer
---@field Roles integer # Bits: 1 tank, 2 DPS, 4 healer.
---@field BlockedRoles integer
---@field ClassJob integer
---@field ClassJobVariants integer[] # Per role, for all-rounders.
---@field Level integer
---@field IsAllRounder boolean
---@field Name string
---@field ClassName string

---@class Api.Agent.DawnMembers
---@field ContentIndex integer # Native content index 0 to 79.
---@field Members Api.Agent.DawnMember[] # Position n is MemberIndex n - 1.

---@class Api.Agent.DawnPartyMember
---@field MemberIndex integer # Native index into GetMembers().Members (position MemberIndex + 1).
---@field Role integer
---@field ClassJob integer # For an all-rounder, the ClassJob of its Role.
---@field Level integer

---@class Api.Agent.DawnParty
---@field PlayerClassJobId integer
---@field MemberCount integer
---@field Members Api.Agent.DawnPartyMember[]

---Dawn (Trust) and DawnStory (Duty Support) agent data. Each call copies the agent's
---current lists into a fresh table; nil while the agent has no data.
---@class Api.Agent.Dawn: Api.Agent.Base
---@field GetContents fun(): Api.Agent.DawnContents?
---@field GetMembers fun(contentIndex?: integer): Api.Agent.DawnMembers? # Content index 0 to 79; nil reads the displayed members.
---@field GetParty fun(): Api.Agent.DawnParty?

---QuestJournal agent data. Leve commands are Quest.InitiateLeve and Quest.RetryLeve.
---@class Api.Agent.QuestJournal: Api.Agent.Base
---@field GetSelectedEntry fun(): integer?, integer? # selectedType, selectedId; type 2 is a leve.
---@field GetMaximumLeveDifficulty fun(): integer? # For the selected leve.

---The items a Request window asks for (quest turn-ins and other NPC requests).
---@class Api.Agent.NpcTrade: Api.Agent.Base
---@field GetRequestCount fun(): integer? # nil while no request is open.
---@field GetRequestItem fun(row: integer): integer?, integer?, boolean?, boolean?, integer?, boolean?, integer? # Row 1-5: itemId, quantity, isHQ, isCollectable, minimumCollectability, rejectHQ, extraMateriaCount.
---@field GetRequestItemMateria fun(row: integer, materia: integer): integer?, integer? # Row 1-5, materia 1-5: materiaId, grade.
---@field StageItem fun(slot: Api.InventorySlot, row: integer): boolean, string # Put the item on request row 1-5, as dropping it there does; the game checks eligibility. submitted, status (Submitted, Rejected, Stale, Unavailable, NativeFault).
---@field StageRequestedItems fun(options?: { preferHq: boolean? }): integer, string, integer? # Stage every requested item from the bags, crystals, key items and the armoury chest (HQ counts unless the row rejects it; with preferHq an HQ copy is staged first; a collectable row takes the lowest collectable at or above the row's own minimum collectability, never one whose collectability cannot be read). staged rows, status (Submitted, Missing: nothing fits a row, Unknown: the row's minimum or a candidate's collectability cannot be read, Rejected, Unavailable, NativeFault), the item ID of the row that stopped it for Missing and Unknown. API-Lib helper.

---The most recent rod catch as the Catch agent stores it. The agent keeps it after
---the Catch window closes, so compare values (or react to Fishing.StateChanged)
---to decide what counts as a new catch.
---@class Api.Agent.CatchData
---@field ItemId integer # Item row ID.
---@field Size integer # Tenths of an ilm.
---@field Amount integer
---@field Level integer
---@field Stars integer
---@field OceanStars integer
---@field IsLarge boolean
---@field IsMoochable boolean # Mooch or Mooch II can use this fish.
---@field IsFirstTimeCatch boolean

---@class Api.Agent.Catch: Api.Agent.Base
---@field GetCatch fun(): Api.Agent.CatchData? # New table, or nil while no catch is recorded.

---One crafting action as the CraftActionSimulator agent previews it for the current step.
---@class Api.Agent.CraftAction
---@field BaseActionId integer # First action ID of the native record; GetAction matches it or ActionId.
---@field ActionId integer # Second action ID of the native record.
---@field ProgressIncrease integer
---@field QualityIncrease integer
---@field ProgressEfficiency integer # Percent.
---@field QualityEfficiency integer # Percent.
---@field Status integer # Raw native status byte.

---Server-fed preview of each crafting action for the current synthesis step. It is
---meaningful only while Crafting.GetSynthesis() is valid and no action is pending.
---@class Api.Agent.CraftActionSimulator: Api.Agent.Base
---@field GetAction fun(actionId: integer): Api.Agent.CraftAction? # New table, or nil when the action is not previewed.

---One aethernet node. Positions are native list positions, not Aetheryte row IDs.
---@class Api.Agent.AethernetNode
---@field AetheryteId integer
---@field PlaceNameId integer
---@field TerritoryTypeId integer
---@field IsLocked boolean

---@class Api.Agent.Aethernet
---@field CurrentIndex integer? # One-based node the player stands at.
---@field SelectedIndex integer? # One-based node the player last highlighted.
---@field Nodes Api.Agent.AethernetNode[]

---Aethernet agent. The game fills the node list while the aetheryte window is shown.
---@class Api.Agent.TelepotTown: Api.Agent.Base
---@field GetAethernet fun(): Api.Agent.Aethernet? # New table, or nil while the window is not ready.
---@field Teleport fun(index: integer): boolean, string # Node position 1-64; the window's aethernet request. The game refuses the current and locked nodes. submitted, status (Submitted, Unavailable, NativeFault).

---@class Api.Agent.WorldTravelRow
---@field WorldId integer # World row ID.
---@field Flags integer # Native row flags.
---@field IsSpecial boolean # One of the leading special rows, not a world of the category.
---@field IsBlocked boolean # The game refuses to select this row.

---@class Api.Agent.WorldTravelState
---@field SelectedCategoryIndex integer? # One-based position in Categories.
---@field SelectedCategoryId integer?
---@field DestinationWorldId integer? # World the confirmation asks about.
---@field HasPendingConfirmation boolean
---@field Categories integer[] # Category keys in window order.
---@field Worlds Api.Agent.WorldTravelRow[] # Rows of the selected category in window order.

---World visit agent. Selections are API-Lib Travel helpers.
---@class Api.Agent.WorldTravel: Api.Agent.Base
---@field GetState fun(): Api.Agent.WorldTravelState? # New table, or nil while the list is not built.

---One row of the open venture window.
---@class Api.Agent.VentureRow
---@field Row integer # One-based window row.
---@field ItemId integer
---@field Quantity integer
---@field Cost integer # Venture tokens.

---@class Api.Agent.VentureList
---@field LevelIndex integer? # Native level filter index.
---@field Ventures Api.Agent.VentureRow[]

---Venture (retainer task) supply agent.
---@class Api.Agent.RetainerTaskSupply: Api.Agent.Base
---@field GetVentures fun(): Api.Agent.VentureList? # New table, or nil while the venture window is not ready.

---One enemy word of the Keybound Brawler minigame.
---@class Api.Agent.KTGWord
---@field ObjectId integer # The enemy's object ID (Entities.Get).
---@field Text string # The word to type, in the client language.
---@field Reading string # Another accepted input: the kana reading; may be empty.
---@field IsDefeated boolean # The enemy is defeated; its entry can stay in the list for a moment.
---@field CastProgress number # 0 to 1 while the enemy casts an attack to interrupt (the bar over its head), else 0.
---@field CastName string # Name of that cast, such as "Burst"; empty without one.

---Keybound Brawler HUD agent. It holds the word of every enemy of the minigame.
---@class Api.Agent.KTGHud: Api.Agent.Base
---@field GetWords fun(): Api.Agent.KTGWord[]? # New list in object ID order, or nil while the agent or its list is unavailable.

---Keybound Brawler text box agent.
---@class Api.Agent.KTGInput: Api.Agent.Base
---Submits text as the minigame's text box does with Enter, without the chat history and text
---commands. Inside the minigame a match attacks that enemy; any other text uses the miss
---action on you. Outside the minigame nothing happens and matched is false. Raises for a
---non-string or for text that is empty, has 256 bytes or more, or contains a null byte.
---Returns submitted, status (Submitted, Unavailable or NativeFault) and matched (nil unless submitted).
---@field Submit fun(text: string): boolean, string, boolean?

---Named game UI agents and generic agent access. Named sections use their AgentModule slot.
---@class Api.Agent
---@field Lobby Api.Agent.Lobby
---@field Map Api.Agent.Map
---@field Repair Api.Agent.Repair
---@field TradeMultiple Api.Agent.Base
---@field Shop Api.Agent.Base
---@field QuestJournal Api.Agent.QuestJournal
---@field NpcTrade Api.Agent.NpcTrade
---@field Catch Api.Agent.Catch # Rod fishing catch.
---@field RecipeNote Api.Agent.Base # Crafting log.
---@field WKSRecipeNotebook Api.Agent.Base # Cosmic exploration notebook.
---@field CraftActionSimulator Api.Agent.CraftActionSimulator
---@field TelepotTown Api.Agent.TelepotTown # Aethernet.
---@field WorldTravel Api.Agent.WorldTravel # World visit.
---@field RetainerTaskSupply Api.Agent.RetainerTaskSupply # Venture list.
---@field Dawn Api.Agent.Dawn # Trust.
---@field DawnStory Api.Agent.Dawn # Duty Support.
---@field KTGHud Api.Agent.KTGHud # Keybound Brawler words.
---@field KTGInput Api.Agent.KTGInput # Keybound Brawler text box.
---@type Api.Agent
Agent = {}

---Iterate 1-based displayed repair rows. Each yielded item has Container, Slot and ItemId. API-Lib helper.
---Stops when the repair list is unavailable or changes during iteration.
---@return fun(): integer?, Api.Agent.RepairItem? iterator
function Agent.Repair.IterateItems() end

---True when the agent slot currently has a native instance.
---@param agent integer|string # AgentModule slot or name.
---@return boolean exists
function Agent.Exists(agent) end

---@param agent integer|string # AgentModule slot or name.
---@return boolean monitored
function Agent.IsMonitored(agent) end

---Enables or disables console logging of this agent's events.
---@param agent integer|string # AgentModule slot or name.
---@param enabled boolean
function Agent.SetMonitor(agent, enabled) end

---Sends a raw event to an agent, as its window does when a control is clicked. Values use
---the GameWindow:FireCallback format and limits; invalid values raise. A submitted event
---does not prove the game accepted it. Record the events the game sends with Agent.SetMonitor.
---@param agent integer|string # AgentModule slot or name.
---@param eventId integer
---@param values? Api.GameWindow.CallbackValue[] # Event arguments.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
---@return boolean|integer|nil reply The agent's Bool, Int or UInt reply; nil when it sends none.
function Agent.SendEvent(agent, eventId, values) end

---A window handle resolves the game window on each read. Name and NameIndex identify
---the window while it is closed; other values are nil then, and IsReady/IsVisible are false.
---@class Api.GameWindow
---@field Name string
---@field NameIndex integer # Occurrence index, starting at 1.
---@field IsLoaded boolean # The window is loaded. IsReady adds that its setup finished.
---@field IsReady boolean
---@field IsVisible boolean
---@field Id integer?
---@field Flags integer?
---@field ValueCount integer? # Number of UI values; nil when closed or not ready.
local GameWindowHandle = {}

---Top-left corner of the window in screen pixels; nil while it is closed.
---@return integer? x
---@return integer? y
function GameWindowHandle:GetPos() end

---Window size in screen pixels; nil while it is closed.
---@return integer? width
---@return integer? height
function GameWindowHandle:GetSize() end

---Reads one UI value, or nil when absent. 64-bit integers are exact decimal strings.
---@param index integer Value position, starting at 1.
---@return boolean|number|string|nil value
function GameWindowHandle:GetValue(index) end

---One window callback value: `{ type, value }` with a game AtkValue type code.
---Supported types: 0 None, 1 Null, 2 Bool, 3 Int, 4 Int64, 5 UInt, 6 UInt64, 7 Float,
---8 String. None and Null take no value. 64-bit values accept an exact
---integer or a decimal string. Strings hold at most 1024 bytes without a null byte.
---@alias Api.GameWindow.CallbackValue { [1]: integer, [2]: boolean|number|string|nil }

---Sends values to the window's callback listener, as clicking one of its controls does.
---The window must be ready and its callback handler alive: a window left open after its
---event ended returns Unavailable. Lua chooses the values; the game interprets them, so a
---submitted callback does not prove the game accepted it. Record the values the game
---itself sends with GameGUI.Monitor.SetCallbacks. Raises for invalid values or more than 32.
---@param values Api.GameWindow.CallbackValue[]
---@param close? boolean Let the game hide or close the window when its handler asks for it. Default false.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameWindowHandle:FireCallback(values, close) end

---Sends an event to the window's own event handler, as the game does when a control
---registered for that event is used, such as a button click (AtkEventType 25). For
---buttons that send no callback, like Dialogue's OK. The window must be ready. Lua
---chooses both numbers; a handler that needs the event's target node may fault, which
---returns NativeFault. A submitted event does not prove the game reacted.
---@param eventType integer AtkEventType, 0 to 255.
---@param eventParam integer Parameter the control is registered with, 0 or more.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameWindowHandle:ReceiveEvent(eventType, eventParam) end

---One node in a ready game window.
---@class Api.GameGUI.WindowNode
---@field Id integer
---@field Kind integer
---@field NodeFlags integer
---@field Depth integer
---@field ScreenX number
---@field ScreenY number
---@field Width number
---@field Height number
---@field Text string

---Metadata published for one raw GameGUI command.
---Names, descriptions and argument notes come from community research and need live verification.
---@class Api.GameGUI.CommandInfo
---@field Id integer
---@field Description string
---@field Arguments string

---Game command metadata and raw command execution.
---@class Api.GameGUI.CommandNames
---@field [integer] string # Command name at this position.

---@class Api.GameGUI
---@field CommandId table<string, integer> # Named native command IDs.
---@field CommandInfo table<string, Api.GameGUI.CommandInfo> # Metadata keyed by command name.
---@field Monitor Api.GameGUI.Monitor # Records the commands and window callbacks the game sends.

---@type Api.GameGUI
GameGUI = {}

---Return a shared, sorted, immutable list of command names.
---@return Api.GameGUI.CommandNames names
function GameGUI.GetCommandNames() end

---Sends one raw command with up to four signed 32-bit integer parameters.
---Raises for invalid arguments. A submitted command does not prove the game server accepted the action.
---@param command integer A GameGUI.CommandId value.
---@param param1? integer
---@param param2? integer
---@param param3? integer
---@param param4? integer
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function GameGUI.ExecuteCommand(command, param1, param2, param3, param4) end

---Runs a command of the game's main menu, such as opening a window; most of them
---toggle it.
---@param mainCommandId integer MainCommand row ID, whose Name is the menu entry.
---@return boolean submitted
---@return string status Submitted, Rejected (locked, or the game refused it now), Unavailable or NativeFault.
function GameGUI.RunMainCommand(mainCommandId) end

---@param mainCommandId integer MainCommand row ID.
---@return boolean? unlocked # Nil without a character.
function GameGUI.IsMainCommandUnlocked(mainCommandId) end

---Sends a raw command with a world position and up to four signed integer parameters.
---Raises for invalid arguments.
---@param command integer A GameGUI.CommandId value.
---@param x number
---@param y number
---@param z number
---@param param1? integer
---@param param2? integer
---@param param3? integer
---@param param4? integer
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function GameGUI.ExecuteLocationCommand(command, x, y, z, param1, param2, param3, param4) end

---Development tools that record the commands and window callbacks the game
---itself sends, so an addon can send the same values. Recording never blocks or
---changes a command or callback.
---@class Api.GameGUI.Monitor
GameGUI.Monitor = {}

---Starts or stops logging the game's raw commands to the console.
---@param enabled boolean
function GameGUI.Monitor.SetCommands(enabled) end

---@return boolean enabled # Command logging is on.
function GameGUI.Monitor.IsMonitoringCommands() end

---One window callback recorded by the callback monitor. Values use the
---GameWindow:FireCallback format, so a replayable entry can be sent again with
---`GameGUI.GetWindow(entry.Window):FireCallback(entry.Values, entry.Close)`.
---@class Api.GameGUI.CallbackRecord
---@field Sequence integer # Increases by one per recorded callback.
---@field Window string # Window (addon) name.
---@field Close boolean # The close argument the caller passed.
---@field IsReplayable boolean # False when a value cannot be sent back unchanged: vectors, textures, nested arrays, other string types, null or 1024-byte strings, or more than 32 values.
---@field Values Api.GameWindow.CallbackValue[]

---Starts or stops recording the window callbacks the game fires, including
---GameWindow:FireCallback calls. Each call is also printed to the console as a
---ready-to-run replay line. Recording never blocks or changes a callback.
---@param enabled boolean
---@param windows? string|string[] Record only these windows (at most 64 names). Nil or an empty list records all windows. Replaces the previous list.
function GameGUI.Monitor.SetCallbacks(enabled, windows) end

---@return boolean monitored # Callback recording is on.
function GameGUI.Monitor.IsMonitoringCallbacks() end

---Returns the window names the callback monitor records, sorted, as a new list.
---An empty list means all windows.
---@return string[] windows
function GameGUI.Monitor.GetCallbackWindows() end

---Returns the last 100 recorded callbacks, oldest first, as a new caller-owned list.
---@return Api.GameGUI.CallbackRecord[] history
function GameGUI.Monitor.GetCallbackHistory() end

---Removes all recorded callbacks.
function GameGUI.Monitor.ClearCallbackHistory() end

---One GameGUI action: a named function that clicks a game window control by
---sending that window's callback values, such as Agent.Lobby.Start, or sends an agent
---the event its window sends, such as Crafting.Start. Every window action takes the
---window's occurrence index as an optional last argument (as GameGUI.GetWindow counts
---it, default 1), for windows the game shows more than once.
---@class Api.GameGUI.Action
---@field Name string # The function that runs it, such as "Agent.Lobby.Start".
---@field Window string # Window the values are sent to, or "Agent <name>" for an agent event or "Command" for a game command.
---@field Values string # Values for this game region as a Lua literal; argument names stand for caller values. An action sent as a window event shows ReceiveEvent(eventType, eventParam), an agent event SendEvent(eventId, values), a game command ExecuteCommand(id, parameters...).
---@field Close boolean # Whether the window may close.
---@field Description string

---Returns every GameGUI action with the values used in this game region
---(Core.GetGameRegion), sorted by name, as a shared immutable list. API-Lib helper.
---@return Api.GameGUI.Action[] actions
function GameGUI.GetActions() end

---Find a loaded window by name and occurrence index. The first occurrence is 1.
---@param name string
---@param index? integer
---@return Api.GameWindow? window
function GameGUI.GetWindow(name, index) end

---Iterate currently loaded windows. Handles remain usable when a window closes.
---@return fun(): Api.GameWindow? iterator
function GameGUI.GetWindows() end

---Read a ready window's node tree on demand. Returns nil when unavailable.
---@param name string
---@param index? integer # Occurrence index, starting at 1.
---@return Api.GameGUI.WindowNode[]? nodes
function GameGUI.GetWindowNodes(name, index) end

---The stacks an entry of GameGUI.AddItemMenuEntry or a line of GameGUI.AddItemTooltipLine
---shows on. Every field given must match; within a list one value is enough.
---@class Api.GameGUI.ItemMenuFilter
---@field ItemIds? integer[] # Base item IDs (Inventory.NormalizeItemId), 1 to 1024.
---@field ItemUICategories? integer[] # ItemUICategory row IDs (Item.ItemUICategory), 1 to 1024.
---@field IsHQ? boolean # True: only high-quality stacks. False: only the others.

---Adds an entry to the top of the game's item context menu (the end when that menu has a
---submenu): the right-click menu of a stack in the bags, armoury chest, saddlebags or
---retainer bags. The game draws it like its own entries; entries keep the order they were
---added in. The menu holds 32 lines with the game's own; entries that do not fit are left
---out, last added first.
---
---Choosing the entry closes the menu. On the next update the callback runs with the stack
---the menu was opened for, then Event.GameGUI.ItemMenuSelected fires. The callback is not
---called when the slot holds another item by then. An error in it is logged and the entry
---stays. The entry belongs to the calling addon and is removed when it unloads.
---
---Raises for text that is not 1 to 64 bytes or contains a null byte, for a callback that is
---no function, and for a filter with an unknown field, an empty list or a value that is no
---row ID.
---
---```lua
---GameGUI.AddItemMenuEntry("Show item ID", function(stack)
---    log("Item " .. Inventory.NormalizeItemId(stack.ItemId))
---end)
---GameGUI.AddItemMenuEntry("Plan this meal", planMeal, { ItemUICategories = { 46 }, IsHQ = true })
---```
---
---The label may hold placeholders, filled for the stack when the menu opens, as gil with
---thousands separators:
---- `{vendor}`: what a vendor pays for the stack (Item.PriceLow times the quantity). The
---  entry is left out when no vendor buys the item.
---- `{market}`: the stack on the home world's market after the 5% tax, from
---  Market.GetKnownPrice's UnitPrice; `~` before a price older than 14 days, `?` while no
---  price is known. Either fires Event.GameGUI.ItemPriceWanted for the item.
---  The entry is left out for stacks the market does not take: untradable items, items
---  without an ItemSearchCategory, stacks the game marks Market Prohibited, such as
---  spiritbonded gear, and every stack on a free trial account.
---@param text string The label in the menu.
---@param callback? fun(stack: Api.InventorySlot) Called when the entry is chosen.
---@param filter? Api.GameGUI.ItemMenuFilter The stacks it shows on; nil for every stack.
---@return integer? entryId Nil while this addon has ItemMenuLimits.EntriesPerAddon entries or all addons together have ItemMenuLimits.Entries.
function GameGUI.AddItemMenuEntry(text, callback, filter) end

---Removes an entry of the calling addon from the item context menu.
---@param entryId integer
---@return boolean removed False for an unknown entry or one of another addon.
function GameGUI.RemoveItemMenuEntry(entryId) end

---Opens the game's menu of a stack, as a right click on it does; the window that shows the
---stack may be closed. The entries are those the game offers at the moment: "Fertilize" only
---while a garden bed waits for a fertilizer, for example. GameGUI.GetItemMenu reads them a
---moment later. Raises for a missing argument or one that is no whole number.
---@param containerType integer InventoryType value.
---@param slot integer Native slot number.
---@return boolean submitted
---@return string status Submitted, Stale (the slot holds no item), Rejected (the game offers no menu for it), Unavailable or NativeFault.
function GameGUI.OpenItemMenu(containerType, slot) end

---The stack the open item menu belongs to.
---@return integer? containerType InventoryType value; nil while no item menu is open.
---@return integer? slot Native slot number.
function GameGUI.GetItemMenuTarget() end

---An entry of the item menu.
---@class Api.GameGUI.ItemMenuItem
---@field Text string
---@field IsEnabled boolean # False: greyed out.

---The open item menu.
---@class Api.GameGUI.ItemMenu
---@field ContainerType integer # InventoryType value of its stack.
---@field Slot integer # Native slot number of its stack.
---@field Entries Api.GameGUI.ItemMenuItem[] # In the menu's order, entries of addons included.

---The open item menu, opened by a right click or GameGUI.OpenItemMenu. API-Lib helper.
---@return Api.GameGUI.ItemMenu? menu # A new table; nil while none is open.
function GameGUI.GetItemMenu() end

---Chooses an entry of the open item menu by its text: the first of several candidate texts
---the menu shows, exact (ignoring case and punctuation) before contained. The game does what
---the entry says; Discard asks first (SelectYesno). API-Lib helper.
---@param texts string|string[]
---@return boolean submitted
---@return string status Submitted, NotFound, Disabled (the entry is greyed out), Unavailable or NativeFault.
---@return string? chosen The candidate text that matched.
---@return integer? position The entry's position from 1.
function GameGUI.ChooseItemMenuEntry(texts) end

---Closes the open item menu without choosing. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseItemMenu(index) end

---Limits of GameGUI.AddItemMenuEntry.
---@class Api.GameGUI.ItemMenuLimits
---@field Entries integer # Entries of all addons together: 16.
---@field EntriesPerAddon integer # Entries of one addon: 4.
---@field TextBytes integer # Bytes of one label: 64.
---@field FilterValues integer # Values of one filter list: 1024.
---@type Api.GameGUI.ItemMenuLimits
GameGUI.ItemMenuLimits = {}

---Adds a line to the game's item tooltip, the window that shows an item's details while
---the mouse is over it: in the bags, armoury chest, saddlebags and retainer bags, and
---also on market listings, shops, chat links and other item lists. The lines follow the
---item's description, one per line, in the order they were added; the game draws them in
---the description's font. They are added while the game builds the tooltip, and the
---tooltip grows to fit. The line belongs to the calling addon and is removed when it
---unloads; a new or removed line shows from the next tooltip on.
---
---The text may hold `{vendor}` and `{market}` as in GameGUI.AddItemMenuEntry, filled for
---the hovered stack; outside the bag windows (a market listing, a chat link) for one unit
---of the item. A line whose price or filter does not apply is left out. A price an addon
---stores with Market.SetKnownPrice shows from the item's next tooltip on.
---
---Raises for text that is not 1 to 64 bytes or contains a control character (below
---0x20, also a line break), and for a filter with an unknown field, an empty list or a
---value that is no row ID.
---
---```lua
---GameGUI.AddItemTooltipLine("Market: {market} gil")
---GameGUI.AddItemTooltipLine("Good for gearing", { ItemUICategories = { 34, 35 } })
---```
---@param text string The line.
---@param filter? Api.GameGUI.ItemMenuFilter The items it shows on; nil for every item.
---@return integer? lineId Nil while this addon has ItemTooltipLimits.LinesPerAddon lines or all addons together have ItemTooltipLimits.Lines.
function GameGUI.AddItemTooltipLine(text, filter) end

---Removes a line of the calling addon from the item tooltip.
---@param lineId integer
---@return boolean removed False for an unknown line or one of another addon.
function GameGUI.RemoveItemTooltipLine(lineId) end

---Limits of GameGUI.AddItemTooltipLine.
---@class Api.GameGUI.ItemTooltipLimits
---@field Lines integer # Lines of all addons together: 16.
---@field LinesPerAddon integer # Lines of one addon: 4.
---@field TextBytes integer # Bytes of one line: 64.
---@field FilterValues integer # Values of one filter list: 1024.
---@type Api.GameGUI.ItemTooltipLimits
GameGUI.ItemTooltipLimits = {}


---Lowercase text without punctuation, for comparing UI text with sheet text. API-Lib helper.
---@param text string
---@return string normalized
function GameGUI.NormalizeText(text) end

---True while the window is loaded, ready and visible. API-Lib helper.
---@param name string
---@param index? integer
---@return boolean visible
function GameGUI.IsWindowVisible(name, index) end

---Visible text nodes of a ready window, top to bottom, as a new list. API-Lib helper.
---@param name string
---@param index? integer
---@return { Text: string, X: number, Y: number, Width: number, Height: number }[]? texts
function GameGUI.GetWindowTexts(name, index) end

---The error message the game shows mid-screen for a refused action ("Too far away."),
---as plain text in the client's language. The message fades after a few seconds.
---API-Lib helper.
---@return string? text Nil while no error message is shown.
function GameGUI.GetErrorText() end

---A visible text in a window: exact normalized match first, then containment. API-Lib helper.
---@param name string
---@param text string
---@param index? integer
---@return { Text: string, X: number, Y: number, Width: number, Height: number }? node
function GameGUI.FindWindowText(name, text, index) end

---Clicks the middle of a visible text with Input.ClickAt, as the player would. API-Lib helper.
---@param name string
---@param text string
---@param index? integer
---@return boolean submitted
---@return string status Submitted, NotFound, Pending, Rejected or Unavailable.
function GameGUI.ClickWindowText(name, text, index) end

---Chooses a SelectString, SelectIconString or CutSceneSelectString option by its
---text: the first of several candidate texts (one per client language) that the
---menu shows, exact (ignoring case and punctuation) before contained. Sends the
---menu's callback (SelectMenuOption, SelectIconMenuOption, SelectCutsceneOption); a menu whose option texts cannot be
---read from its values is clicked instead. API-Lib helper.
---@param texts string|string[]
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, NotFound, Pending, Rejected, Unavailable or NativeFault.
---@return string? chosen The candidate text that matched.
---@return integer? position The chosen option's position from 1; nil when clicked.
function GameGUI.ChooseMenuOption(texts, index) end

---The visible menu and its option texts, read from the window's values. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return string? window "SelectString", "SelectIconString" or "CutSceneSelectString"; nil while no menu is open.
---@return string[]? options New list in the menu's order; nil when the texts cannot be read.
function GameGUI.GetMenuOptions(index) end

---Answers the visible SelectYesno prompt through its callback. Its values are in
---the GameGUI action catalog (GameGUI.GetActions). The Log Out and Exit Game
---questions (with the logout countdown) are the player's and are not answered;
---GameGUI.LogOut answers its own. API-Lib helper.
---@param yes boolean
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable (no prompt, or the Log Out or Exit Game question) or NativeFault.
function GameGUI.AnswerYesNo(yes, index) end

---Enters a text in the visible InputString window, such as the chocobo's name in
---My Little Chocobo, and presses OK. The window states its own limits (2 to 20 letters
---for a chocobo); the game then asks to confirm the text in a SelectYesno. A GameGUI
---action. API-Lib helper.
---@param text string 1 to 64 bytes.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SubmitInputString(text, index) end

---True while the "Skip cutscene?" prompt is shown: the SelectString menu the game
---opens when Escape is pressed during a cutscene, or the "Skip?" SelectYesno some
---scenes ask instead. Matched by its text in any client language. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean shown
function GameGUI.IsSkipCutscenePrompt(index) end

---Answers the visible "Skip cutscene?" prompt or "Skip?" question through its
---callback; Yes ends the cutscene. Another SelectString menu or SelectYesno question
---is not answered. Its values are in the
---GameGUI action catalog (GameGUI.GetActions). API-Lib helper.
---@param yes boolean
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable (no skip prompt shown) or NativeFault.
function GameGUI.AnswerSkipCutscene(yes, index) end


---Chooses an entry of the open System menu (Escape menu in the game) by its
---MainCommand row, in any client language. Log Out and Exit Game then ask a
---SelectYesno. Its values are in the GameGUI action catalog (GameGUI.GetActions).
---API-Lib helper.
---@param mainCommandId integer MainCommand row ID, such as 23 Log Out or 24 Exit Game.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, NotFound (no such entry), Unavailable (menu not open) or NativeFault.
function GameGUI.ChooseSystemMenuCommand(mainCommandId, index) end

---Logs out to the title screen the way the player does: opens the System menu,
---chooses Log Out and answers Yes to the game's question. Call it once per update
---until it returns true; each call does the next step. The game then logs out
---after its own countdown. Another SelectYesno is not answered. API-Lib helper.
---@return boolean submitted True once Yes was answered.
---@return string status Submitted, Opening (the System menu opens), Choosing (the question follows), NotFound, Unavailable (not in the game, or no key for the System menu) or NativeFault.
function GameGUI.LogOut() end

---Presses OK in the visible Dialogue window, which shows game errors. After 90002
---(connection to the server lost) the game returns to the title screen; after 2002
---(lobby connection error) it closes. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmDialogue(index) end

---The error the visible Dialogue window shows, independent of the client language.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer? code Error number, such as 90002 or 2002; nil while the window is closed or shows no code.
---@return string? message The error text in the client language.
function GameGUI.GetDialogueError(index) end

---Presses OK in the visible SelectOk notice, a window with only an OK button.
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmOk(index) end

---The allowed range of the visible InputNumeric window. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer? minimum Nil while the window is not open or its range cannot be read.
---@return integer? maximum
function GameGUI.GetNumberRange(index) end

---Enters an amount in the visible InputNumeric window and presses OK. An amount
---outside the window's range (GameGUI.GetNumberRange) is not sent. Raises for an
---amount that is not an integer from 0 to 2147483647. A GameGUI action. API-Lib helper.
---@param amount integer
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Rejected (outside the range), Unavailable or NativeFault.
function GameGUI.EnterNumber(amount, index) end

---Presses Cancel in the visible InputNumeric window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CancelNumber(index) end

---Accepts the quest the JournalAccept window offers. The game refuses another
---quest's ID. A GameGUI action. API-Lib helper.
---@param questId integer Quest row ID or 16-bit quest ID of the offered quest.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.AcceptQuest(questId, index) end

---Presses Decline in the JournalAccept window; the quest stays unaccepted. A GameGUI
---action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.DeclineQuest(index) end

---Completes the quest the JournalResult window shows. With a choice to make, the
---window's listed value for the item is sent (an HQ reward's HQ ID matches its row
---ID); without an item, or with one the window does not offer, the first offered
---reward is taken. A GameGUI action. API-Lib helper.
---@param rewardItemId? integer Item row ID of the chosen optional reward.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CompleteQuest(rewardItemId, index) end

---The optional reward items the visible JournalResult window offers, read from its
---values. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer[]? items # Item row IDs in the window's order; empty without a choice; nil while the window is not open.
function GameGUI.GetQuestRewardChoices(index) end

---Presses Hand Over in the Request window, after the items are on its rows
---(Agent.NpcTrade.StageRequestedItems). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.HandOverRequest(index) end

---Presses Cancel in the Request window (its close callback), leaving the items in the
---bags. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CancelRequest(index) end

---Closes a vendor's Shop window (its close callback). The open shop keeps the
---player occupied, which blocks crafting and travel. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseShop(index) end

---Travels to the ward shown in a residential district's ward list
---(HousingSelectBlock); the game then asks to confirm. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.TravelToWard(index) end

---Shows a ward in a residential district's ward list; World.GetSelectedWard reads it.
---A GameGUI action. API-Lib helper.
---@param ward integer 1 to 30.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectWard(ward, index) end

---Closes a residential district's ward list. The open list keeps the player
---occupied, which blocks teleports. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseWardList(index) end

---Closes a plot's placard (HousingSignBoard); World.GetPlacard reads it. The open
---placard keeps the player occupied. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ClosePlacard(index) end

---Closes the Shared FATE window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseSharedFates(index) end

---Closes the HowToNotice tutorial window, such as "Quest Battles" before a solo
---quest battle. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseHowToNotice(index) end

---Closes the ContentsTutorial window that a newly unlocked content opens (Duty
---Overview, Hall of the Novice) the way the player does: turns its pages to the
---last one, then presses Close. Each call does one step; call it once per update
---while the window shows, the game needs a moment per page. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted True once Close was pressed.
---@return string status Submitted, Paging, Unavailable or NativeFault.
function GameGUI.CloseContentsTutorial(index) end

---Closes the EventTutorial window a quest opens inside its event, such as Guard in
---You Have Selected Regicide, the way the player does: clicks Next to the last page
---with Input.ClickAt, then presses Close. The quest waits until it closes. Each call
---does one step; call it once per update while the window shows. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted True once Close was pressed.
---@return string status Submitted, Paging, Unavailable or NativeFault.
function GameGUI.CloseEventTutorial(index) end

---Closes the crafting log (the RecipeNote window's close callback). An open log
---keeps the player from talking to NPCs. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCraftingLog(index) end

---Closes the market board (the ItemSearch window's close callback). A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseMarketBoard(index) end

---Summons a retainer from the summoning bell's list (the RetainerList window's
---callback) by its row; the retainer greets in a Talk window, then shows its menu.
---A GameGUI action. API-Lib helper.
---@param row integer 1 to 10, as the list shows the retainers.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectRetainer(row, index) end

---Closes the summoning bell's retainer list (RetainerList, its close callback).
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseRetainerList(index) end

---Closes a retainer's market list (RetainerSellList, its close callback); the
---retainer's menu returns. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseRetainerSellList(index) end

---One row of a retainer's market list. A new table.
---@class Api.GameGUI.RetainerListing
---@field Row integer # Position in the list, from 1 (GameGUI.OpenRetainerListingMenu); the list keeps its own order, not the market slots'.
---@field MarketSlot integer # Market slot, 1 to 20 (Market.GetRetainerMarketPrice, the RetainerMarket container slot + 1).
---@field Name string # Item name, without the game's text markup.
---@field Quantity integer

---Reads the rows of a retainer's open market list (RetainerSellList). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.RetainerListing[]? listings # A new list; nil while the list is not open.
function GameGUI.GetRetainerListings(index) end

---Opens the context menu of a row of a retainer's market list; its first entry is
---Adjust Price (GameGUI.ChooseAdjustPrice). A GameGUI action. API-Lib helper.
---@param row integer 1 to 20, a Row of GameGUI.GetRetainerListings.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.OpenRetainerListingMenu(row, index) end

---Chooses Adjust Price, the first entry of a market listing's context menu
---(ContextMenu); the price window (RetainerSell) opens. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ChooseAdjustPrice(index) end

---The listing in the open price window. A new table.
---@class Api.GameGUI.RetainerSell
---@field MarketSlot integer # Market slot, 1 to 20.
---@field Name string # Item name, without the game's text markup.
---@field Price integer # Asking price per item the window shows, in gil.
---@field Quantity integer

---Reads the open price window (RetainerSell). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.RetainerSell? sell # Nil while the window is not open.
function GameGUI.GetRetainerSell(index) end

---Presses Compare Prices in the price window: ItemSearchResult opens and the item's
---market listings arrive in Market.GetItemSearch. The summoned retainer's own listings
---are left out while its market list is open; the player's other retainers' listings
---carry the player's ContentId. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CompareRetainerPrices(index) end

---Closes an item's market listings (ItemSearchResult, its close callback). A GameGUI
---action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseItemSearchResult(index) end

---Sets the asking price per item in the price window; nothing changes before
---GameGUI.ConfirmRetainerSell. A GameGUI action. API-Lib helper.
---@param price integer 1 to 999999999 gil.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SetRetainerSellPrice(price, index) end

---Presses Confirm in the price window: the listing takes the shown price and the
---window closes. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmRetainerSell(index) end

---Sets the amount in a retainer's gil window (Bank, opened by the retainer menu's
---"Entrust or withdraw gil"). The window opens in withdraw mode. Confirm with
---GameGUI.ConfirmRetainerGil. A GameGUI action. API-Lib helper.
---@param amount integer 0 to 999999999 gil; at most what the retainer (withdraw) or the player (entrust) holds.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SetRetainerGil(amount, index) end

---Switches a retainer's gil window between withdraw (as it opens) and entrust; the
---amount becomes 0. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SwitchRetainerGilMode(index) end

---Presses Proceed in a retainer's gil window: the amount moves and the window
---closes. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmRetainerGil(index) end

---Closes the saddlebag window (InventoryBuddy, its close callback).
---Inventory.OpenSaddlebags opens it. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseSaddlebags(index) end

---Whether a retainer's inventory window is open, which its menu's "Entrust or withdraw
---items" opens: InventoryRetainer, or InventoryRetainerLarge when the character's Retainer
---Inventory Interface setting is Expanded (System.Config ItemInventryRetainerWindowSizeType
---1). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean open
function GameGUI.IsRetainerInventoryOpen(index) end

---Closes a retainer's inventory window in either layout (see GameGUI.IsRetainerInventoryOpen,
---its close callback); the menu returns. While it is open, Inventory.MoveItem moves stacks
---between the bags and RetainerPage1 to 7. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseRetainerInventory(index) end

---An item of the Entrust Duplicates list.
---@class Api.GameGUI.EntrustItem
---@field ItemId integer # Item row ID.
---@field IsHq boolean

---Presses Entrust Duplicates in a retainer's inventory window. The list that opens
---(RetainerItemTransferList) offers every stackable item of the bags that the retainer
---already holds, all ticked. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.OpenEntrustDuplicates(index) end

---The items the open Entrust Duplicates list offers, in the order of its rows. The
---window does not tell which rows are ticked. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.EntrustItem[]? items # New table; nil while the list is closed.
function GameGUI.GetEntrustDuplicates(index) end

---Ticks or unticks an item of the Entrust Duplicates list; unticked items stay in the
---bags. A GameGUI action. API-Lib helper.
---@param row integer 1 to 140, as GameGUI.GetEntrustDuplicates lists them.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ToggleEntrustItem(row, index) end

---Presses Confirm in the Entrust Duplicates list: the ticked items move to the retainer
---one after the other. Wait until GameGUI.GetEntrustProgress returns 1, then close the
---window with GameGUI.CloseEntrustProgress. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmEntrustDuplicates(index) end

---Cancels the Entrust Duplicates list; nothing moves. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseEntrustDuplicates(index) end

---How far the items of GameGUI.ConfirmEntrustDuplicates have moved. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return number? progress # 0 to 1; 1 once all have moved. Nil while the window is closed.
function GameGUI.GetEntrustProgress(index) end

---Closes the entrusting window (RetainerItemTransferProgress), which stays open after
---the items have moved. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseEntrustProgress(index) end

---Presses Assign in the venture window (RetainerTaskAsk), which a venture kind of the
---retainer menu's "Assign venture." or GameGUI.ReassignVenture opens: the retainer leaves
---on the venture and its venture tokens are spent. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.AssignVenture(index) end

---Presses Return in the venture window (RetainerTaskAsk): the window closes and nothing is
---assigned. A GameGUI action (the button's event, no callback). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.DeclineVenture(index) end

---Presses Confirm in a finished venture's report (RetainerTaskResult, opened by the retainer
---menu's "View venture report. (Complete)"): the rewards go to the bags. A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CollectVenture(index) end

---Presses Reassign in a finished venture's report (RetainerTaskResult): the rewards go to
---the bags and the venture window (RetainerTaskAsk) offers the same venture again; confirm
---it with GameGUI.AssignVenture. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ReassignVenture(index) end

---A row of the workshop's vessel list (GameGUI.GetWorkshopMenu). A new table.
---@class Api.GameGUI.WorkshopVessel
---@field Position integer # The menu option's position, for GameGUI.SelectMenuOption.
---@field Name string
---@field Rank integer
---@field Status "available"|"returned"|"underway"
---@field ReturnIn integer? # Seconds left of an underway voyage, read from the row's remaining time (minute precision).

---The workshop menu on screen, recognized by the game's sheet texts in the client language.
---@class Api.GameGUI.WorkshopMenu
---@field Kind "management"|"vessels"|"vessel"|"underway"|"chambers"|"creditShop"|"project"
---@field Window string # SelectString, or SelectIconString for "creditShop".
---@field Position integer? # "management": Submersible Management; "creditShop": Company Credit Exchange.
---@field Vessels Api.GameGUI.WorkshopVessel[]? # "vessels", in list order (the registration slots).
---@field Exit integer? # The option that closes the menu; nil for "chambers" and "creditShop".
---@field Deploy integer? # "vessel": deploy on a voyage.
---@field Repair integer? # "vessel": repair the components.
---@field Workshop integer? # "chambers": move to the company workshop; nil when only its purchase is offered.
---@field Contribute integer? # "project": contribute materials.
---@field Advance integer? # "project": advance to the next phase, or complete the last one.
---@field Collect integer? # "project": collect the finished product.

---Recognizes the Free Company workshop menu on screen by its sheet texts: the voyage
---panel's management menu (CustomTalk 721343/721154), the submarine list and a
---submarine's menu (HouFixCompanySubmarine rows; "underway" while it is on a voyage, where
---the menu offers its recall), the additional chambers' menu
---(CmnDefHousingPersonalRoomEntrance rows 9 and 11), the mammet's Company Credit Exchange
---(FccShop 2752515) and the fabrication station's project (CmnDefCompanyManufactory rows).
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopMenu? menu # Nil for any other menu or none.
function GameGUI.GetWorkshopMenu(index) end

---Which workshop question the visible SelectYesno asks, by its sheet text: "enterEstate"
---(Warp 131148), "repair" (Addon 6587), "buyCredit" (Addon 3473), "contribute" (hand a
---material over to the company project, Addon 6652) or "plant" (plant the chosen seed,
---Addon 6413). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return "enterEstate"|"repair"|"buyCredit"|"contribute"|"plant"|nil kind
function GameGUI.GetWorkshopQuestion(index) end

---@class Api.GameGUI.WorkshopMap
---@field MapId integer # SubmarineMap row ID.
---@field Name string
---@field Rank integer # Rank the map needs.

---@class Api.GameGUI.WorkshopMaps
---@field Rank integer? # The vessel's rank.
---@field Maps Api.GameGUI.WorkshopMap[]

---Reads the submarine map selection (SubmarineExplorationMapSelect).
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopMaps? maps # A new table; nil while it is not open.
function GameGUI.GetWorkshopMaps(index) end

---@class Api.GameGUI.WorkshopPlannerRow
---@field Row integer # Planner row from 1 (GameGUI.SelectWorkshopSectors).
---@field Name string # The sector's name (SubmarineExploration Destination).
---@field Letter string # Its letter (Location).
---@field Rank integer
---@field Exp integer
---@field Status integer?
---@field Selectable boolean # Status 0 or 1; false for a locked sector, and for all while your company rank may not deploy (Workshop.GetSectorProgress tells the unlocked ones).
---@field Explored boolean # Status 1.

---@class Api.GameGUI.WorkshopPlanner
---@field Fuel integer? # Tanks the selection needs.
---@field FuelAvailable integer? # Tanks carried.
---@field Distance integer?
---@field Range integer?
---@field Exp integer?
---@field ReturnText string?
---@field DurationText string?
---@field Sectors Api.GameGUI.WorkshopPlannerRow[]

---Reads the submarine voyage planner (AirShipExploration). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopPlanner? planner # A new table; nil while it is not open.
function GameGUI.GetWorkshopPlanner(index) end

---@class Api.GameGUI.WorkshopPreview
---@field Fuel integer?
---@field FuelAvailable integer?
---@field Distance integer?
---@field Range integer?
---@field Exp integer?
---@field ReturnText string?
---@field DurationText string?
---@field Sectors { Name: string, Rank: integer, Exp: integer }[]

---Reads the voyage preview (AirShipExplorationDetail) before deploying. Not
---checked in the game yet. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopPreview? preview # A new table; nil while it is not open.
function GameGUI.GetWorkshopVoyagePreview(index) end

---@class Api.GameGUI.WorkshopResult
---@field Rating string?
---@field Exp integer?
---@field BonusExp integer?
---@field Rewards { ItemId: integer, Quantity: integer }[]

---Reads a returned voyage's report (AirShipExplorationResult). Not checked in the game
---yet. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopResult? result # A new table; nil while it is not open.
function GameGUI.GetWorkshopVoyageResult(index) end

---@class Api.GameGUI.WorkshopParts
---@field Rank integer?
---@field Name string
---@field Repairing boolean # The window is in repair mode.
---@field Parts { Part: integer, ItemId: integer, Condition: integer, Container: integer?, Slot: integer? }[] # Four parts; Condition in percent.

---Reads a vessel's parts window (CompanyCraftSupply). API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.WorkshopParts? parts # A new table; nil while it is not open.
function GameGUI.GetWorkshopParts(index) end

---@class Api.GameGUI.CompanyCreditShop
---@field Credits integer? # Company credits held.
---@field CanBuy boolean # Your company rank may spend credits.
---@field Reason string? # The game's text why not.
---@field Rows integer?
---@field ItemId integer? # The first row's item.
---@field Owned integer?
---@field MaxQuantity integer? # Most one purchase buys.
---@field Cost integer? # Credits per item.

---Reads the company credit shop (FreeCompanyCreditShop): the credits and its first row.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.CompanyCreditShop? shop # A new table; nil while it is not open.
function GameGUI.GetCompanyCreditShop(index) end

---@class Api.GameGUI.CompanyProjectMaterial
---@field Row integer # For GameGUI.ContributeProjectMaterial.
---@field ItemId integer
---@field Quantity integer # Items one delivery takes.
---@field Owned integer # Items in the bags.
---@field Delivered integer # Deliveries made.
---@field Needed integer # Deliveries the phase needs.
---@field Level integer # Crafter level a delivery asks for.

---@class Api.GameGUI.CompanyProject
---@field ItemId integer # The product.
---@field Name string
---@field Part string # The part in work, in the client language.
---@field Phase integer?
---@field Phases integer?
---@field Quality integer?
---@field Materials Api.GameGUI.CompanyProjectMaterial[] # Of the current phase.

---Reads the workshop project window (SubmarinePartsMenu) that Contribute opens at the
---fabrication station. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.CompanyProject? project # A new table; nil while it is not open.
function GameGUI.GetCompanyProject(index) end

---@class Api.GameGUI.GardenBedMenu
---@field Window string # SelectString.
---@field Plant integer? # Position for GameGUI.SelectMenuOption; nil while the bed does not offer it, as for the others.
---@field Fertilize integer?
---@field Tend integer?
---@field Harvest integer?
---@field Remove integer? # Destroys the plant after a question.
---@field Exit integer?

---Recognizes the menu of a housing garden bed by its sheet texts, in every client language.
---The bed first says how the plant does (Talk); one on another estate opens no menu.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.GardenBedMenu? menu # A new table; nil for any other menu.
function GameGUI.GetGardenBedMenu(index) end

---Opens the menu of the soils or seeds in the bags in the planting window (HousingGardening),
---which a garden bed's Plant option opens. World.GetPlanting then lists the offered items. A
---GameGUI action. API-Lib helper.
---@param kind "soil"|"seed" Raises otherwise.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.OpenPlantingItems(kind, index) end

---Chooses an item of the open soil or seed menu and closes the menu. A GameGUI action.
---API-Lib helper.
---@param itemId integer Item row ID of a soil or seed.
---@return boolean submitted
---@return string status Submitted, NotOffered (the open menu does not hold the item), Unavailable or NativeFault.
function GameGUI.SelectPlantingItem(itemId) end

---Presses Confirm in the planting window once soil and seed are chosen; the game asks to
---confirm (GameGUI.GetWorkshopQuestion "plant"). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmPlanting(index) end

---Closes the planting window without planting. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ClosePlanting(index) end

---@class Api.GameGUI.AetherialWheel
---@field Slot integer # From 1.
---@field ItemId integer # 0 for an empty slot.
---@field Grade integer
---@field Percent integer # 100 is a primed wheel.
---@field Name string
---@field TimeText string # Time left, in the client language.

---Reads the open aetherial wheel stand (AetherialWheel). The stand opens only with
---permission 60 (Player.HasFreeCompanyPermission). Not checked in the game yet. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.AetherialWheel[]? wheels # A new table; nil while it is not open.
function GameGUI.GetAetherialWheels(index) end

---Chooses a map in the submarine map selection; its planner opens. A GameGUI action.
---API-Lib helper.
---@param mapId integer SubmarineMap row ID, 1 to 255.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectWorkshopMap(mapId, index) end

---Selects the planner's sectors in voyage order: the game's click on the last row with the
---earlier ones selected (an event to the SubmersibleExploration agent). Click one more row
---per call. A GameGUI action. API-Lib helper.
---@param rows integer[] 1 to 5 planner rows from 1 (GameGUI.GetWorkshopPlanner).
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectWorkshopSectors(rows) end

---Opens the preview (AirShipExplorationDetail) of the selected sectors. A GameGUI action,
---not checked in the game yet. API-Lib helper.
---@param rows integer[] 1 to 5 planner rows from 1, in voyage order.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.PreviewWorkshopVoyage(rows) end

---Deploys the previewed voyage: the vessel leaves and the ceruleum tanks are used. Needs
---company permission 72. A GameGUI action, not checked in the game yet. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.DeployWorkshopVoyage(index) end

---Finalizes a returned voyage's report: the rewards go to the bags. Needs company
---permission 73. A GameGUI action, not checked in the game yet. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.FinalizeWorkshopVoyage(index) end

---Repairs a part of the parts window in repair mode (an event to the SubmersibleParts
---agent); the game asks to confirm (GameGUI.GetWorkshopQuestion "repair"). A GameGUI
---action, not checked in the game yet. API-Lib helper.
---@param part integer 1 to 4, the window's part order.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.RepairWorkshopPart(part) end

---Closes a vessel's parts window (CompanyCraftSupply). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseWorkshopParts(index) end

---Buys items of a company credit shop row (an event to the FreeCompanyCreditShop agent); the
---game asks to confirm ("buyCredit"). Needs company permission 12. A GameGUI action, not
---checked in the game yet. API-Lib helper.
---@param row integer 1 to 20.
---@param quantity integer 1 to 99.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.BuyCompanyCreditItem(row, quantity) end

---Closes the company credit shop (FreeCompanyCreditShop). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCompanyCreditShop(index) end

---Hands a material of the workshop project over: the game's item request window opens
---(GameGUI.HandOverRequest), then the game asks to confirm ("contribute"). The materials
---go to the company. A GameGUI action, not checked in the game yet. API-Lib helper.
---@param row integer 1 to 12 (GameGUI.GetCompanyProject).
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ContributeProjectMaterial(row, index) end

---Closes the workshop project window (SubmarinePartsMenu). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCompanyProject(index) end

---Selects an item compartment of the Free Company chest (FreeCompanyChest); its content loads
---within 3 s (Inventory.GetFreeCompanyChest, IsLoaded). A GameGUI action. API-Lib helper.
---@param compartment integer 1 to 5.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectFreeCompanyChestCompartment(compartment, index) end

---Selects the crystals of the Free Company chest; they load within 3 s. A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectFreeCompanyChestCrystals(index) end

---Opens the history of the open Free Company chest (FreeCompanyChestLog);
---Inventory.GetFreeCompanyChestHistory reads it. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.OpenFreeCompanyChestHistory(index) end

---Closes the history of the Free Company chest. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseFreeCompanyChestHistory(index) end

---Closes the Free Company chest (FreeCompanyChest). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseFreeCompanyChest(index) end

---Closes the armoire's window (Cabinet to store items, CabinetWithdraw to take them out). A GameGUI
---action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseArmoire(index) end

---Closes the glamour dresser (MiragePrismPrismBox). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseGlamourDresser(index) end

---Closes the mailbox (LetterList). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseMail(index) end

---Closes the Party Finder (LookingForGroup). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ClosePartyFinder(index) end

---Closes the details of a recruitment (LookingForGroupDetail), which stay open without the Party
---Finder. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ClosePartyFinderListing(index) end

---Closes the quick synthesis window (SynthesisSimple, its close callback). The window
---stays after the last item and keeps the character in crafting state; a running quick
---synthesis is stopped with Crafting.CancelQuickSynthesis instead. A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseQuickSynthesis(index) end

---One row of the Grand Company supply list. A new table.
---@class Api.GameGUI.SupplyMission
---@field Row integer # Position in the shown tab, from 1 (GameGUI.SelectSupplyMission).
---@field ItemId integer # Item row ID requested.
---@field Name string # Item name, without the game's text markup.
---@field Count integer # How many the mission asks for.
---@field Experience integer # Experience the delivery gives the row's class.
---@field Seals integer # Company seals it gives, before the seal cap.
---@field ClassJobId integer # The crafter or gatherer the row is for; 0 when its icon is unknown.

---The shown tab of the Grand Company supply list and its rows.
---@class Api.GameGUI.SupplyMissions
---@field Tab integer # 0 Supply (crafters), 1 Provisioning (gatherers), 2 Expert Delivery.
---@field Rows Api.GameGUI.SupplyMission[]

---Reads the Grand Company supply list (GrandCompanySupplyList), which the Personnel
---Officer's first menu option opens. The rows are those of the shown tab; switch tabs
---with GameGUI.SelectSupplyTab. After a delivery the window still shows the delivered
---row, while GameGUI.SelectSupplyMission counts without it: call
---GameGUI.SelectSupplyTab with the shown tab and read again before the next row.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.SupplyMissions? missions # A new table; nil while the list is not open.
function GameGUI.GetSupplyMissions(index) end

---Shows a tab of the Grand Company supply list. Tab 2 (Expert Delivery) is not checked
---live yet. A GameGUI action. API-Lib helper.
---@param tab integer 0 Supply, 1 Provisioning, 2 Expert Delivery.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectSupplyTab(tab, index) end

---Chooses a row of the shown supply tab. The game opens the Request window for the row's
---items: stage them with Agent.NpcTrade.StageRequestedItems, press GameGUI.HandOverRequest,
---then GameGUI.DeliverSupply in the reward window. A GameGUI action. API-Lib helper.
---@param row integer Row in the shown tab, 1 to 40.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectSupplyMission(row, index) end

---Presses Deliver in the Grand Company reward window (GrandCompanySupplyReward) that the
---hand-over opens. When the seals would pass the rank's cap, the game asks a SelectYesno
---first; Yes delivers and the seals above the cap are lost. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.DeliverSupply(index) end

---Closes the Grand Company supply list (its close callback). The officer goes back to its
---menu about a second later; leave it with its last option, or its event holds the player.
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseSupplyList(index) end

---One row of the Collectable Appraiser window. A new table.
---@class Api.GameGUI.CollectablesShopRow
---@field Index integer # The item index the row carries, from 1, for GameGUI.SelectCollectableItem; not the row's position.
---@field ItemId integer # Base item ID; 0 for a group header.
---@field IsHeader boolean # A group header ("Lv. 50-60"), no collectable.
---@field Name string # Item name, or the header text, without the game's text markup.
---@field Carried integer # Pieces carried at or above the lowest collectability.

---The open Collectable Appraiser window. A new table.
---@class Api.GameGUI.CollectablesShop
---@field Tab integer # The shown job tab: 1 Carpenter to 11 Fisher (Items.GetCollectableRewards Tab).
---@field Rows Api.GameGUI.CollectablesShopRow[] # In the window's order, headers included; only the rows the character's level of the tab's job reaches.

---Reads the Collectable Appraiser's turn-in window (CollectablesShop), which opens when an
---appraiser (Shop.FindShopVendors(3866626)) is spoken to. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.CollectablesShop? shop # Nil while the window is not open.
function GameGUI.GetCollectablesShop(index) end

---Shows a job tab of the Collectable Appraiser window. A GameGUI action. API-Lib helper.
---@param tab integer 1 Carpenter to 11 Fisher.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectCollectablesTab(tab, index) end

---Chooses a collectable of the shown tab; the window then lists its carried pieces. Find
---the row by ItemId, never by position (headers are rows). A GameGUI action. API-Lib helper.
---@param itemIndex integer The row's Index.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectCollectableItem(itemIndex, index) end

---Presses Trade: hands in the first carried piece of the chosen collectable. Above the
---scrip cap the game asks in a SelectYesno first; count a trade by the reward arriving.
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.TradeCollectable(index) end

---Closes the Collectable Appraiser window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCollectablesShop(index) end

---Closes the result window of an ocean fishing voyage (IKDResult). A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseOceanFishingResult(index) end

---One row of the Firmament's Collectable Appraiser window. A new table.
---@class Api.GameGUI.FirmamentSupplyRow
---@field Index integer # The item index the row carries, for GameGUI.SelectFirmamentSupplyItem; not the row's position. 0 for a header.
---@field ItemId integer # Base item ID of the skybuilders' collectable; 0 for a header.
---@field IsHeader boolean # A phase header ("Fourth Restoration Phase"), no collectable.
---@field Name string # Item name, or the header text, without the game's text markup.

---The open Firmament appraiser window. A new table.
---@class Api.GameGUI.FirmamentSupply
---@field Tab integer # The shown job tab: 1 Carpenter to 8 Culinarian.
---@field Rows Api.GameGUI.FirmamentSupplyRow[] # In the window's order: every restoration phase, newest first, headers included; only the rows the character's level of the tab's job reaches.

---Reads the Firmament's Collectable Appraiser window (HWDSupply), which opens on the
---current job's tab after the greeting (Talk) of the appraiser (Shop.FindShopVendors(721545)),
---once the Firmament's introduction is done. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.FirmamentSupply? supply # Nil while the window is not open.
function GameGUI.GetFirmamentSupply(index) end

---Shows a job tab of the Firmament appraiser window. A GameGUI action. API-Lib helper.
---@param tab integer 1 Carpenter to 8 Culinarian.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectFirmamentSupplyTab(tab, index) end

---Chooses a row's collectable to hand in. With a piece carried the game opens the Request
---window: stage it with Agent.NpcTrade.StageRequestedItems, press GameGUI.HandOverRequest
---and count the hand-in by the scrips arriving. A GameGUI action. API-Lib helper.
---@param itemIndex integer The row's Index; find the row by ItemId, never by position.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectFirmamentSupplyItem(itemIndex, index) end

---Closes the Firmament appraiser window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseFirmamentSupply(index) end

---Shows a job tab of the Firmament's gatherer inspection window (HWDGathereInspect), which
---opens after the inspector's greeting (Shop.FindShopVendors(721556)). A GameGUI action.
---API-Lib helper.
---@param tab integer 1 Miner, 2 Botanist, 3 Fisher (Gathering.GetGathererInspections Tab).
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectGathererInspectionTab(tab, index) end

---Fills the empty slots of the gatherer inspection window (five) with carried Diadem
---materials of the shown tab. Nothing carried: the game says so in the log. A GameGUI
---action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.FillGathererInspection(index) end

---Hands in the materials in the gatherer inspection window's slots for approved items,
---skybuilders' scrips and experience. Above the scrip cap the game asks first (SelectYesno).
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.RequestGathererInspection(index) end

---Closes the gatherer inspection window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseGathererInspection(index) end

---One request of the Custom Delivery window. A new table.
---@class Api.GameGUI.CustomDeliveryRow
---@field Row integer # 1 crafting, 2 gathering, 3 fishing (GameGUI.SelectCustomDelivery).
---@field ItemId integer # Item row ID of the collectable it asks for.
---@field Name string # Item name, without the game's text markup.
---@field Carried integer # Collectables of it carried at or above the lowest collectability.
---@field Collectability integer[] # The three collectability thresholds, lowest first; the higher, the better the reward.
---@field IsBonus boolean # This week's bonus request.
---@field CanDeliver boolean # The current job and level can deliver it.

---The open Custom Delivery window. A new table.
---@class Api.GameGUI.CustomDelivery
---@field ClientId integer # SatisfactionNpc row ID (Quest.GetCustomDeliveryClient).
---@field ClassJobId integer # The job the window was opened on; a crafting request depends on the crafter.
---@field Rank integer
---@field MaxRank integer
---@field Satisfaction integer
---@field NeededSatisfaction integer
---@field Rows Api.GameGUI.CustomDeliveryRow[] # Always three.

---Reads the Custom Delivery window (SatisfactionSupply), which a client's delivery option
---opens. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.CustomDelivery? delivery # Nil while the window is not open.
function GameGUI.GetCustomDelivery(index) end

---Chooses a request of the Custom Delivery window. The game opens the Request window:
---stage the collectable with Agent.NpcTrade.StageRequestedItems, then press
---GameGUI.HandOverRequest. A GameGUI action. API-Lib helper.
---@param row integer 1 crafting, 2 gathering, 3 fishing.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectCustomDelivery(row, index) end

---Closes the Custom Delivery window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCustomDelivery(index) end

---Presses Accept in the reward window of a Custom Delivery client's new rank
---(SatisfactionSupplyResult), which follows the client's scene after the delivery that
---filled the satisfaction. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.AcceptCustomDeliveryRank(index) end

---Presses Confirm in the Grand Company promotion window (GrandCompanyRankUp). The
---Personnel Officer's second menu option shows a Talk line, then this window; the officer
---says one more line after it. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ConfirmPromotion(index) end

---One row of the Grand Company seal exchange. A new table.
---@class Api.GameGUI.CompanyExchangeRow
---@field Row integer # Position in the shown list, from 1 (GameGUI.ExchangeCompanyItem).
---@field ItemId integer # Item row ID.
---@field Name string # Item name, without the game's text markup.
---@field Seals integer # Price of one.
---@field Owned integer # How many the character has.
---@field RequiredRank integer # GrandCompanyRank row the row needs.
---@field Available boolean # The game offers it now.

---The shown list of the Grand Company seal exchange and the seals carried.
---@class Api.GameGUI.CompanyExchange
---@field Seals integer # Company seals carried.
---@field Rows Api.GameGUI.CompanyExchangeRow[]

---Reads the Grand Company seal exchange (GrandCompanyExchange), which the Quartermaster
---opens. The rows are those of the shown rank tier and item category. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return Api.GameGUI.CompanyExchange? exchange # A new table; nil while the exchange is not open.
function GameGUI.GetCompanyExchange(index) end

---Shows a rank tier of the seal exchange. Tiers 2 and 3 are not checked live yet. A GameGUI
---action. API-Lib helper.
---@param tier integer 1 to 3, as Api.Shop.GrandCompanyOffer.Tier.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectExchangeTier(tier, index) end

---Shows an item category of the seal exchange: Api.Shop.GrandCompanyOffer.SubCategory
---(1 Materiel; the others are not checked live yet). A GameGUI action. API-Lib helper.
---@param category integer 1 to 4.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectExchangeCategory(category, index) end

---Exchanges seals for a row of the shown list. The game asks to confirm with a SelectYesno
---("Exchange 1,440 seals for ...?"); answer it with GameGUI.AnswerYesNo. A GameGUI action.
---API-Lib helper.
---@param row integer Row in the shown list, 1 to 50.
---@param quantity integer 1 to 999.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ExchangeCompanyItem(row, quantity, index) end

---Closes the Grand Company seal exchange (its close callback). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseCompanyExchange(index) end

---Reads the Mini Cactpot ticket (LotteryDaily) the Mini Cactpot broker sells. The game
---shows one number when the ticket opens; the player uncovers 3 more spots, then chooses
---a line and gets the payout for its sum. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer[]? numbers # A new list: the number at each spot 1 to 9, row by row, 0 while hidden; nil while no ticket is ready.
---@return "uncover"|"line"|"paid"|nil phase # uncover: uncover a spot; line: choose a line; paid: the payout is credited, close the ticket.
function GameGUI.GetMiniCactpot(index) end

---Uncovers a spot of the Mini Cactpot ticket. A GameGUI action. API-Lib helper.
---@param spot integer 1 to 9, row by row from the top left.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.RevealMiniCactpotSpot(spot, index) end

---Chooses the Mini Cactpot line to add up; the game credits its payout at once. A GameGUI
---action. API-Lib helper.
---@param line integer 1 to 8 in the order of the ticket's arrows: 1 the diagonal from the top left, 2 to 4 the columns from the left, 5 the diagonal from the top right, 6 to 8 the rows from the top.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ChooseMiniCactpotLine(line, index) end

---Closes the Mini Cactpot ticket. The broker then offers the next ticket while the
---character has one left today. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseMiniCactpot(index) end

---Enters a Jumbo Cactpot ticket number in LotteryWeeklyInput, which the Jumbo Cactpot
---broker's Purchase opens. The game asks to confirm the price with a SelectYesno
---(100 MGP, then 150 and 200 for the week's further tickets); answer it with
---GameGUI.AnswerYesNo. A GameGUI action. API-Lib helper.
---@param number integer 0 to 9999, the ticket's four digits.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.BuyJumboCactpotTicket(number, index) end

---Closes the Jumbo Cactpot ticket list with its prizes (LotteryWeeklyRewardList), which
---the broker's View the payout and the Cactpot cashier show. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseJumboCactpotResults(index) end

---Asks the server for the Fashion Report, as the Timers window's button does. The answer
---opens the Fashion Report window (or closes an open one) and fills Quest.GetFashionReport.
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Locked, InDuty, Unavailable or NativeFault.
function GameGUI.OpenFashionReport() end

---The leve a levemete's list (GuildLeve) shows in its detail pane. The list names the
---leves on offer; after GameGUI.ShowGuildLeve the pane shows that leve when it is on
---offer, else none. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer? leveId # Leve row ID; nil while the list is not open or shows none.
function GameGUI.GetShownLeve(index) end

---Shows a leve in the levemete list's detail pane (the menu's Battlecraft, Fieldcraft or
---Tradecraft Leves opens the list). A GameGUI action. API-Lib helper.
---@param leveId integer Leve row ID.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable (also for a leve the list does not offer) or NativeFault.
function GameGUI.ShowGuildLeve(leveId, index) end

---Chooses one of the levemete list's (GuildLeve) three category buttons. A GameGUI action.
---API-Lib helper.
---@param category integer From 1.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectGuildLeveCategory(category, index) end

---Shows one class tab of the levemete's list (GuildLeve). The Tradecraft list's tabs are
---the crafters in ClassJob order: tab = ClassJob - 7 (Carpenter 1 to Culinarian 8). A GameGUI
---action. API-Lib helper.
---@param tab integer 1 to 8.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectGuildLeveClass(tab, index) end

---Accepts the leve the levemete's list shows (JournalDetail's Accept); the game takes its
---leve allowances. A trial leve's list closes then, a levemete's list stays open. A GameGUI
---action. API-Lib helper.
---@param leveId integer Leve row ID of the shown leve.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.AcceptLeve(leveId, index) end

---Closes the levemete's list of leves, back to the levemete's menu. A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseGuildLeve(index) end

---Selects an accepted leve in the open journal (Agent.QuestJournal.Show opens it).
---Quest.InitiateLeve starts only the selected leve. A GameGUI action. API-Lib helper.
---@param leveId integer Leve row ID.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectJournalLeve(leveId, index) end

---Closes the JournalDetail window. The journal's detail of a leve it started stays open
---after Agent.QuestJournal.Hide and takes a levemete list's Accept for itself. A GameGUI
---action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseJournalDetail(index) end

---Closes the HowTo tutorial pages (a first leve opens them). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.CloseHowTo(index) end

---Chooses a SelectString option by its position. Prefer ChooseMenuOption, which
---goes by the option's text. A GameGUI action. API-Lib helper.
---@param position integer 1 to 64, as the menu lists the options.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectMenuOption(position, index) end

---Chooses a SelectIconString option (menus with icons, such as ferries and
---lifts) by its position. A GameGUI action. API-Lib helper.
---@param position integer 1 to 64, as the menu lists the options.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectIconMenuOption(position, index) end

---Chooses a response in a cutscene's CutSceneSelectString menu ("How will you
---respond?") by its position. A GameGUI action. API-Lib helper.
---@param position integer 1 to 64, as the menu lists the responses.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.SelectCutsceneOption(position, index) end

---Advances the visible Talk window to its next line through its callback, as
---the game's own click does. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.AdvanceTalk(index) end

---The number of points the visible PointMenu window offers: spots of a quest event's
---scene the player is asked to look at, such as "View the stone pillars." API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return integer? count # Nil while the window is not shown.
function GameGUI.GetPointCount(index) end

---Looks at a point of the PointMenu window, as the game's own click does; the event then
---talks about it and shows the menu again until every point was seen. A GameGUI action.
---API-Lib helper.
---@param point integer 1 to GameGUI.GetPointCount, in the window's button order.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function GameGUI.ChoosePoint(point, index) end

---Chat input and the most recent 128 observed chat messages.
---@class Api.Chat
---@field History Api.Chat.History

---@type Api.Chat
Chat = {}

---Submit text through the game chat box. A submitted message is not confirmed by the server.
---Raises for empty text or text longer than 1024 bytes.
---@param text string Message or slash command, 1 to 1024 bytes.
---@return boolean submitted
---@return string status # Submitted or Unavailable.
function Chat.Send(text) end

---Add a local chat line without sending it to the server.
---Raises for a sender over 128 bytes, text over 1024 bytes or an invalid channel.
---@param sender string Displayed sender, up to 128 bytes.
---@param text string Displayed text, up to 1024 bytes.
---@param channel integer LogKind channel ID, 0 to 127.
---@return boolean submitted
---@return string status # Submitted or Unavailable; Unavailable without a line while the player's streamer mode is on.
function Chat.AppendLocalMessage(sender, text, channel) end

---Submit a QuickChat row through the game PvP quick-chat command. API-Lib helper.
---The game decides whether the command is available and accepted.
---@param quickChatId integer QuickChat row ID.
---@param param1? integer First optional game parameter.
---@param param2? integer Second optional game parameter.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Chat.SendPvPQuickChat(quickChatId, param1, param2) end

---The visible text of a chat sender or message: game markup (player links, colors and
---other macros) is skipped and private-use icon glyphs (the party slot number, the world
---icon) are removed, so a party member's ChatMessage.Sender becomes the plain name. A
---cross-world name is then followed directly by its world name. Malformed markup is kept
---as text. API-Lib helper.
---@param text string Raw or displayed game text, such as ChatMessage.Sender.
---@return string plain
function Chat.GetPlainText(text) end

---A chat message retained in the current history window. Fields become nil when it expires.
---@class Api.ChatMessage
---@field IsValid boolean # False once the message left the retained history; its Cursor is nil then.
---@field Cursor integer? # Increasing DLL cursor.
---@field Channel integer? # LogKind channel ID, 0 to 127.
---@field SourceKind integer? # Native source relation kind.
---@field TargetKind integer? # Native target relation kind.
---@field Timestamp integer? # Unix time in seconds.
---@field Sender string? # Displayed sender.
---@field Text string? # Displayed text.
---@field Raw string? # Raw SeString bytes, including control data.

---Read the retained chat window. Index 1 is the oldest retained message.
---@class Api.Chat.History
---@field GetCount fun(): integer? # Count, or nil when chat history is unavailable.
---@field GetCursor fun(): integer? # Latest cursor; 0 when empty, nil when unavailable.
---@field GetAt fun(index: integer): Api.ChatMessage? # Message at index 1 to 128, or nil.
---@field GetSince fun(cursor: integer): fun(): integer?, Api.ChatMessage? # Iterate retained messages after cursor.


---Party reads copy the native roster once per Lua update. Member reads use
---reused read-only handles and return plain values; the rarely used lists
---(group info, party list, cross-realm, ready check, invitations) return fresh tables.
---Commands pass their arguments to the game and return `submitted, status`.
---The game applies a requested change in a later update.
---@class Api.Party

---@type Api.Party
Party = {}

---@alias Api.Party.CommandStatus
---| "Submitted" # The game accepted the request.
---| "Unavailable" # No player, missing native object, or the game rejected the request.
---| "NativeFault" # The native call faulted and was stopped.

---A reused, read-only handle for one party or alliance slot. It names the slot, not
---the character: a later update can show another member in the same slot. Use values
---in the current update, and compare ContentId when you keep a handle longer.
---Member properties are nil while the slot is empty.
---@class Api.PartyMember
---@field Index integer # One-based party slot (1-8) or alliance slot (1-20).
---@field IsAllianceMember boolean # True for alliance slots.
---@field ContentId string? # Exact decimal ContentId.
---@field AccountId string? # Exact decimal account ID.
---@field EntityId integer?
---@field PetEntityId integer?
---@field CompanionEntityId integer?
---@field TerritoryTypeId integer? # TerritoryType row ID.
---@field HomeWorldId integer? # World row ID.
---@field ClassJobId integer? # ClassJob row ID.
---@field Level integer?
---@field Hp integer?
---@field MaxHp integer?
---@field Mp integer?
---@field MaxMp integer?
---@field ShieldValue integer?
---@field Sex integer?
---@field Flags integer? # Native member flags.
---@field Name string?
---@field NameOverride string? # Empty when absent.
---@field IsPartyLeader boolean?
---@field StatusCount integer? # Number of active statuses.
local ApiPartyMember = {}

---Returns nil values when the game does not report this member's position.
---@return number? x
---@return number? y
---@return number? z
function ApiPartyMember:GetPosition() end

---@param index integer # 1 to StatusCount.
---@return integer? statusId # Status sheet row ID; use GameData.GetCachedRow("Status", id) for static details.
---@return integer? param
---@return number? remainingTime # Seconds.
---@return integer? sourceId # Source object ID.
function ApiPartyMember:GetStatusAt(index) end

---@class Api.Party.GroupInfo
---@field PartyId string # Exact decimal ID.
---@field MemberCount integer
---@field PartyLeaderIndex integer? # One-based; nil when absent.
---@field IsAlliance boolean
---@field IsSmallGroupAlliance boolean
---@field AllianceGroupIndices integer[] # Native group numbers, zero-based.

---@class Api.Party.CrossRealmMember
---@field ContentId string # Exact decimal ID.
---@field EntityId integer
---@field HomeWorldId integer
---@field CurrentWorldId integer
---@field ClassJobId integer
---@field Level integer
---@field GroupIndex integer # One-based.
---@field MemberIndex integer # One-based.
---@field IsPartyLeader boolean
---@field Name string
---@field NameOverride string # Empty when absent.

---@class Api.Party.CrossRealmGroup
---@field Index integer # One-based.
---@field MemberCount integer
---@field Members Api.Party.CrossRealmMember[]

---@class Api.Party.CrossRealm
---@field LocalPlayerGroupIndex integer? # One-based; nil when no group exists.
---@field GroupCount integer
---@field IsCrossRealm boolean
---@field IsInAllianceRaid boolean
---@field IsPartyLeader boolean
---@field IsInCrossRealmParty boolean
---@field Groups Api.Party.CrossRealmGroup[]

---A raid position from Party.GetPositions. API-Lib.
---@class Api.Party.Position
---@field Position string # MT, OT, H1, H2 or D1 to D4.
---@field ListIndex integer # 1-based index in the game's party list.
---@field ContentId string
---@field Name string
---@field ClassJobId integer
---@field EntityId integer? # Nil when the member is not in the local roster.

---@class Api.Party.PartyListEntry
---@field ContentId string # Exact decimal ID.
---@field AccountId string # Exact decimal ID.
---@field Name string
---@field FCTag string
---@field CurrentWorldId integer
---@field HomeWorldId integer
---@field Location integer
---@field ClassJobId integer
---@field Sex integer # Character sex, 0 or 1.
---@field RawSexFlags integer # Original sex and character flags byte.
---@field GrandCompany integer
---@field ClientLanguage integer
---@field Languages integer
---@field State string # Exact decimal bit field.
---@field ExtraFlags integer
---@field Sort integer

---@class Api.Party.ReadyCheckEntry
---@field ContentId string # Exact decimal ID.
---@field Status integer # ReadyCheckStatus value.

---@class Api.Party.ReadyCheck
---@field IsActive boolean
---@field IsAwaitingResponse boolean
---@field Entries Api.Party.ReadyCheckEntry[] # Members with a ContentId.

---@class Api.Party.InvitationEntry
---@field ContentId string # Exact decimal ID.
---@field WorldId integer
---@field IsCrossWorld boolean
---@field Name string

---@class Api.Party.Invitations
---@field InviterWorldId integer
---@field InviterName string
---@field InviterNameWithHomeworld string
---@field Entries Api.Party.InvitationEntry[]

---Use directly in a for loop: for slot, member in Party.IterateMembers() do ... end
---The occupied party slots 1 to 8; the slot is the one GetMember takes.
---@param replay? boolean Use the replay roster. Any value other than nil or a boolean raises an error.
---@return fun(...): integer?, Api.PartyMember? iterator
function Party.IterateMembers(replay) end

---Use directly in a for loop: for slot, member in Party.IterateAllianceMembers() do ... end
---The occupied alliance slots 1 to 20; the slot is the one GetAllianceMember takes.
---@param replay? boolean Use the replay roster.
---@return fun(...): integer?, Api.PartyMember? iterator
function Party.IterateAllianceMembers(replay) end

---Return the handle for one party slot, or nil when the slot is empty.
---@param index integer Slot from 1 to 8.
---@param replay? boolean Use the replay roster.
---@return Api.PartyMember? member
function Party.GetMember(index, replay) end

---Return the handle for one alliance slot, or nil when the slot is inactive. Alliance slots can have gaps.
---@param index integer Slot from 1 to 20.
---@param replay? boolean Use the replay roster.
---@return Api.PartyMember? member
function Party.GetAllianceMember(index, replay) end

---Return party IDs and alliance flags, or nil when unavailable.
---@param replay? boolean Use the replay roster.
---@return Api.Party.GroupInfo? info
function Party.GetGroupInfo(replay) end

---Return the cross-realm group and members, or nil when unavailable.
---@return Api.Party.CrossRealm? crossRealm
function Party.GetCrossRealm() end

---Return the game's party list entries, or nil when unavailable.
---@return Api.Party.PartyListEntry[]? entries
function Party.GetPartyList() end

---Raid positions: tanks become MT and OT, healers H1 and H2, DPS D1 to D4, each in the
---game's party list order (the order players set with the party list sort). A light party
---fills MT, H1, D1 and D2. A new table each call; nil when the list is unavailable. API-Lib.
---@return table<string, Api.Party.Position>? positions Keyed by position name.
function Party.GetPositions() end

---Position name of a party member's entity ID, or nil. API-Lib.
---@param entityId integer
---@return string? position
function Party.GetPositionOf(entityId) end

---Return the current ready check, or nil when unavailable.
---@return Api.Party.ReadyCheck? readyCheck
function Party.GetReadyCheck() end

---Return current invitations, or nil when unavailable.
---@return Api.Party.Invitations? invitations
function Party.GetInvitations() end

---Return whether the current party is cross-realm, or nil when unavailable.
---@return boolean? crossRealm
function Party.IsCrossRealmParty() end

---Move a party-list entry down to a later position. Indexes use Party.GetPartyList order, not GetMember slots.
---@param selectedIndex integer One-based list index.
---@param targetIndex integer One-based target index, greater than selectedIndex.
---@return boolean submitted
---@return Api.Party.CommandStatus status
function Party.ChangeOrder(selectedIndex, targetIndex) end

---Request leaving the current party.
---@return boolean submitted
---@return Api.Party.CommandStatus status
function Party.LeaveParty() end

---Request disbanding the current party.
---@return boolean submitted
---@return Api.Party.CommandStatus status
function Party.DisbandParty() end

---Start the game's ready check. After the check the game leaves its result window
---(ReadyCheck) open on your screen; close it with Party.CloseReadyCheck.
---@return boolean submitted
---@return Api.Party.CommandStatus status
function Party.RequestReadyCheck() end

---Send your ready-check response. This also closes the game's ready-check question.
---@param isReady boolean
---@return boolean submitted
---@return Api.Party.CommandStatus status
function Party.RespondReadyCheck(isReady) end

---Presses Close in the ready-check result window (ReadyCheck), which stays open on
---the screen of the player who started the check. A GameGUI action. API-Lib.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (window not shown) or NativeFault.
function Party.CloseReadyCheck(index) end

---Return the displayed name of a member handle or a cross-realm member.
---@param member Api.PartyMember|Api.Party.CrossRealmMember
---@return string? name # Nil when the handle's slot is empty.
function Party.GetDisplayName(member) end

---Find a party or alliance member handle by exact ContentId.
---@param contentId string Exact decimal ContentId.
---@param replay? boolean Use the replay roster.
---@return Api.PartyMember? member
function Party.FindMemberByContentId(contentId, replay) end

---Find a party or alliance member handle by entity ID.
---@param entityId integer Entity ID.
---@param replay? boolean Use the replay roster.
---@return Api.PartyMember? member
function Party.FindMemberByEntityId(entityId, replay) end

---Return a member's cached home world name.
---@param member Api.PartyMember
---@return string? name
function Party.GetMemberHomeWorldName(member) end

---Return a member's cached ClassJob name.
---@param member Api.PartyMember
---@return string? name
function Party.GetMemberClassJobName(member) end

---Return a member's cached territory name.
---@param member Api.PartyMember
---@return string? name
function Party.GetMemberTerritoryName(member) end

---Open the game's promote confirmation for a member of your own party, or of your
---own cross-realm group; answer it with Party.AnswerPromote. Alliance members of other
---parties are not included. API-Lib.
---@param contentId string Exact decimal ContentId.
---@return boolean submitted
---@return Api.Party.CommandStatus|"NotInParty" status
function Party.Promote(contentId) end

---Open the game's kick confirmation for a member of your own party, or of your
---own cross-realm group; answer it with Party.AnswerKick. Alliance members of other
---parties are not included. API-Lib.
---@param contentId string Exact decimal ContentId.
---@return boolean submitted
---@return Api.Party.CommandStatus|"NotInParty" status
function Party.Kick(contentId) end

---Invite a player to your party. A player near you is found by entity or content ID;
---one elsewhere by character name and home world, as the game's /invite command does.
---A content ID with a world is the game's cross-world invite: it reaches only a player
---on another world, and nothing arrives for one on yours. The game does not confirm
---an invite: a sent invite prints "You invite ... to a party." in the chat, and an
---account that may not invite (such as a free trial) sends nothing. API-Lib.
---@param player Api.Entity|integer|string Entity or game object ID of a player near you, an exact decimal ContentId, or a character name such as "First Last".
---@param worldId? integer Home world (World row ID): of a named player (default: your current world), or of a player on another world given by ContentId.
---@return boolean submitted
---@return Api.Party.CommandStatus|"NotFound" status # NotFound: no entity for that object ID.
function Party.Invite(player, worldId) end

---The party question the SelectYesno window asks: "Join <name>'s party?"
---(Invitation), "Promote <name> to party leader?" (Promote, opened by Party.Promote),
---"Kick <name> from party?" (Kick, opened by Party.Kick) or another player's
---"Accept Teleport to <aetheryte>?" (TeleportOffer). Matched in the client
---language. API-Lib.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return "Invitation"|"Promote"|"Kick"|"TeleportOffer"|nil kind # Nil while no party question is shown.
function Party.GetPrompt(index) end

---Answers the "Promote <name> to party leader?" question; another SelectYesno
---question is not answered. A GameGUI action. API-Lib.
---@param yes boolean Yes promotes the member.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (no promote question shown) or NativeFault.
function Party.AnswerPromote(yes, index) end

---Answers the "Kick <name> from party?" question; another SelectYesno question is
---not answered. A GameGUI action. API-Lib.
---@param yes boolean Yes removes the member from the party.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (no kick question shown) or NativeFault.
function Party.AnswerKick(yes, index) end

---Answers another player's "Accept Teleport to <aetheryte>?" offer; another
---SelectYesno question is not answered. Yes teleports to that player. A GameGUI
---action. API-Lib.
---@param yes boolean Yes accepts the teleport.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status # Submitted, Unavailable (no teleport offer shown) or NativeFault.
function Party.AnswerTeleportOffer(yes, index) end

---Return a member's current ready-check status.
---@param contentId string Exact decimal ContentId.
---@return integer? status # ReadyCheckStatus value, or nil when absent.
function Party.GetReadyCheckStatus(contentId) end

---Return a current invitation by ContentId.
---@param contentId string Exact decimal ContentId.
---@return Api.Party.InvitationEntry? invitation
function Party.GetInvitationByContentId(contentId) end

---Accept or decline the invitation from one ContentId. The game answers by name,
---so two current invitations with the same name (ignoring case) are rejected. API-Lib.
---@param contentId string Exact decimal ContentId.
---@param accept boolean
---@return boolean submitted
---@return Api.Party.CommandStatus|"StaleInvitation"|"AmbiguousInvitation" status
function Party.RespondToInvitation(contentId, accept) end

---@class Api.ReadyCheckStatus
---@field Unknown 0
---@field AwaitingResponse 1
---@field Ready 2
---@field NotReady 3
---@field MemberNotPresent 4

---@type Api.ReadyCheckStatus
ReadyCheckStatus = {}

---Ready-check status names by value.
---@type table<integer, string>
ReadyCheckStatusNames = {}

---Duty Finder, current content, directors and content-specific state (Deep Dungeons,
---Occult Crescent). Values are read from the game when asked, at most once per update
---for the finder, director list and deep dungeon, and are nil while no character is loaded.
---Commands pass their arguments to the game, which checks the current state and shows its
---own errors. Missing or out-of-range arguments raise.
---@class Api.Duty
---@field ContentsFinder Api.Duty.ContentsFinder
---@field DirectorTodo Api.Duty.DirectorTodo # UIState.DirectorTodo, the HUD objective block.
---@field FateDirectorTodo Api.Duty.DirectorTodo # UIState.FateDirectorTodo, the FATE objective block.
---@field DynamicEvents Api.Duty.DynamicEvents
---@field DeepDungeon Api.Duty.DeepDungeon
---@field OccultCrescent Api.Duty.OccultCrescent
---@field Eureka Api.Duty.Eureka
---@field Bozja Api.Duty.Bozja
---@field PvP Api.Duty.PvP
---@field IslandSanctuary Api.Duty.IslandSanctuary
---@field InstanceContent Api.Duty.InstanceContent

---@type Api.Duty
Duty = {}

---Duty Finder settings (ContentsFinder). Values are nil while the finder cannot be read.
---@class Api.Duty.ContentsFinder
---@field LootRules integer? # ContentsFinderLootRule value.
---@field IsUnrestrictedParty boolean?
---@field IsMinimalIL boolean?
---@field IsSilenceEcho boolean?
---@field IsExplorerMode boolean?
---@field IsLevelSync boolean?
---@field IsLimitedLevelingRoulette boolean?
---@field QueueInfo Api.Duty.QueueInfo
local ApiDutyContentsFinder = {}

---Changes the settings of the Duty Finder window; the game reads them when a queue
---starts, so a running queue keeps its own. Fields left out keep their value. The queue's
---languages are System.Config options (ContentsFinderUseLangTypeJA, EN, DE and FR).
---Raises for an unknown field or a value of the wrong type.
---@param settings { LootRules?: integer, IsUnrestrictedParty?: boolean, IsMinimalIL?: boolean, IsSilenceEcho?: boolean, IsExplorerMode?: boolean, IsLevelSync?: boolean } LootRules: a ContentsFinderLootRule value.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyContentsFinder:SetSettings(settings) end

---ContentsFinderQueueInfo. Values are the game's raw values; the PoppedContent values
---describe the popped duty only while QueueState is Ready or Accepted.
---@class Api.Duty.QueueInfo
---@field QueueState integer? # ContentsFinderQueueState value.
---@field QueuedClassJobId integer?
---@field QueuedContentRouletteId integer?
---@field EnteredQueueTimestamp integer? # Unix seconds.
---@field QueueReadyTimestamp integer? # Unix seconds.
---@field NextQueueUpdateTimestamp integer? # Unix seconds.
---@field ClampedPositionInQueue integer?
---@field PositionInQueue integer?
---@field PoppedContentLootRule integer? # ContentsFinderLootRule value.
---@field PoppedContentIsInProgress boolean?
---@field PoppedContentInProgressStartTimestamp integer? # Unix seconds.
---@field PoppedContentIsUnrestrictedParty boolean?
---@field PoppedContentIsMinimalIL boolean?
---@field PoppedContentIsLevelSync boolean?
---@field PoppedContentIsSilenceEcho boolean?
---@field PoppedContentIsExplorerMode boolean?
---@field PoppedContentIsLimitedLeveling boolean?
---@field InfoState Api.Duty.QueueInfoState # Stored queue information.
---@field DisplayInfoState Api.Duty.QueueInfoState # What the queue window shows.
local ApiDutyQueueInfo = {}

---One of the five queued entries. ContentType 0 is an empty entry.
---@param index integer 1 to 5.
---@return integer? contentType # ContentsType value.
---@return integer? id # ContentRoulette row for Roulette, ContentFinderCondition row for Regular.
function ApiDutyQueueInfo:GetQueuedEntry(index) end

---The popped entry. Meaningful while QueueState is Ready or Accepted.
---@return integer? contentType # ContentsType value.
---@return integer? id
function ApiDutyQueueInfo:GetPoppedQueueEntry() end

---Queue for one to five duties.
---@param ... integer ContentFinderCondition row IDs.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyQueueInfo:QueueDuties(...) end

---@param contentRouletteId integer ContentRoulette row ID, 0 to 255.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyQueueInfo:QueueRoulette(contentRouletteId) end

---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyQueueInfo:CancelQueue() end

---QueueInfoState. ContentType (QueueContentType) says which fields the game fills.
---@class Api.Duty.QueueInfoState
---@field ContentType integer? # QueueContentType value.
---@field IsReservingServer boolean?
---@field PositionInQueue integer?
---@field AverageWaitTime integer?
---@field TanksFound integer?
---@field TanksNeeded integer?
---@field HealersFound integer?
---@field HealersNeeded integer?
---@field DPSFound integer?
---@field DPSNeeded integer?
---@field PlayersFound integer?
---@field PlayersNeeded integer?

---Director handle. It stores the director's EventId; every read finds the director
---with that EventId in the current update, so values are nil once it is gone.
---The same EventId always returns the same handle.
---@class Api.Duty.Director
---@field EventId integer # High 16 bits are an EventHandlerContent value.
---@field IsValid boolean # The director exists in this update. EventId stays readable, but there is no lookup by EventId, so this is the check for a kept handle.
---@field IconId integer?
---@field EventType integer?
---@field EventParam integer?
---@field EventGameObjectEntityId integer?
---@field Scene integer?
---@field SceneGameObjectEntityId integer?
---@field LuaStatus integer?
---@field ContentId integer? # Row ID in the sheet of this director's content.
---@field ContentFlags integer? # 1 is Explorer Mode.
---@field Sequence integer?
---@field EventItemId integer?
---@field DirectorStartTimestamp integer? # Unix seconds; used by leves.
---@field DirectorEndTimestamp integer? # Unix seconds; used by leves.
---@field Title string?
---@field Objective string?
---@field ReliefText string?
---@field HasTimer boolean?
---@field TimeRemaining integer? # Seconds; nil without a timer.
---@field RecommendedLevel integer?
---@field TodoCount integer? # DirectorTodos entries, 0 to 10.
---@field EventObjectCount integer? # Objects in EventHandler.EventObjects.
---@field IsContentDirector boolean # The active content director or an instance/public content director.
---@field InstanceContentType integer? # InstanceContentType value; instance content directors only.
---@field IsCleared boolean? # The server cleared the duty; true until the director ends. Instance content directors only.
---@field ContentTimeLeft number? # Seconds. Content directors only, like the fields below.
---@field CurrentLevel integer?
---@field MaxLevel integer?
---@field ContentTimeMax integer? # Seconds.
---@field InstanceContentTextStartRowId integer?
---@field InstanceContentTextRowCount integer?
---@field MapEffectCount integer?
---@field ContentDirectorManagedSGRowId integer?
local ApiDutyDirector = {}

---Advanced: raw EventHandler.SceneFlags bits; their meaning depends on the content.
---@return integer? low Low 32 bits of EventHandler.SceneFlags.
---@return integer? high High 32 bits.
function ApiDutyDirector:GetSceneFlags() end

---One of the duty script's 12 variable bytes (Director.UnionData), set by the server.
---Each duty uses them in its own way, such as one bit per finished stage (Duty.HasDataBit).
---@param index integer 1 to 12.
---@return integer? value
function ApiDutyDirector:GetUnionData(index) end

---One DirectorTodo objective. The count, end time and duration values apply per
---TodoType; unused ones are 0. For JoinButton,
---currentCount is a TodoJoinButtonType; for ColorableBar, neededCount is a TodoBarColor;
---for QuestTitle, currentCount is an icon ID. All nil for a disabled entry.
---@param index integer 1 to TodoCount.
---@return integer? type # TodoType value.
---@return string? text
---@return boolean? complete
---@return boolean? checkOnCompletion
---@return integer? currentCount
---@return integer? neededCount
---@return integer? endTimestamp # Unix seconds.
---@return integer? duration # Seconds.
function ApiDutyDirector:GetTodo(index) end

---Objectives of a field operation (Eureka, Bozja, Occult Crescent) beyond GetTodo.
---@param set integer Set 0 or 1.
---@return integer? count
function ApiDutyDirector:GetFieldOperationTodoCount(set) end

---One field operation objective; same values as GetTodo.
---@param set integer 0 or 1.
---@param index integer 1 to the set's count.
---@return integer? type
---@return string? text
---@return boolean? complete
---@return boolean? checkOnCompletion
---@return integer? currentCount
---@return integer? neededCount
---@return integer? endTimestamp
---@return integer? duration
function ApiDutyDirector:GetFieldOperationTodo(set, index) end

---@param index integer 1 to EventObjectCount.
---@return integer? entityId
---@return integer? objectIndex
function ApiDutyDirector:GetEventObject(index) end

---Content directors only.
---@param index integer 1 to MapEffectCount.
---@return integer? layoutId
---@return integer? state
---@return integer? flags
function ApiDutyDirector:GetMapEffect(index) end

---The loaded InstanceContentTextData row, including runtime overrides. Rows outside
---this content's range return nil; instance content directors also answer rows 0 to 11.
---@param rowId integer
---@return string? text
function ApiDutyDirector:GetInstanceContentText(rowId) end

---The last InstanceContentTextData row the game resolved for this content director: an
---objective of its to-do list or a line it showed, so a script can tell how far the duty
---got. The DLL's own GetInstanceContentText calls do not count.
---@return integer? rowId # Nil before the first row of this director, or without the observer.
---@return integer? sequence # Grows with every resolved row, a repeat included.
function ApiDutyDirector:GetLastInstanceContentText() end

---UIState.DirectorTodo or UIState.FateDirectorTodo: an objective block the HUD shows.
---Values are nil when it cannot be read.
---@class Api.Duty.DirectorTodo
---@field IsShown boolean?
---@field IsFullUpdatePending boolean?
---@field Title string?
---@field Objective string?
---@field ReliefText string?
---@field Director Api.Duty.Director? # The director shown in the HUD.

---InstanceContentDeepDungeon. Every value is nil outside a deep dungeon.
---@class Api.Duty.DeepDungeon
---@field IsActive boolean # True while the player is in this content; every other value is nil otherwise.
---@field DeepDungeonId integer? # DeepDungeon row: 1 Palace of the Dead, 2 Heaven-on-High, 3 Eureka Orthos.
---@field Floor integer?
---@field SetIndex integer? # Current set of ten floors.
---@field ReturnProgress integer? # Cairn of Return, 0 to 11.
---@field PassageProgress integer? # Cairn of Passage, 0 to 11.
---@field WeaponLevel integer?
---@field ArmorLevel integer?
---@field SyncedGearLevel integer?
---@field HoardCount integer?
---@field GimmickEffectIdCurrent integer?
---@field GimmickEffectIdNext integer?
---@field BonusLootItemId integer?
---@field StatusId integer? # DeepDungeonStatus row.
---@field BanId integer? # DeepDungeonBan row.
---@field DangerId integer? # DeepDungeonDanger row.
---@field IsHoardSensed boolean? # The floor holds an accursed hoard, sensed with a Pomander of Intuition.
---@field LayoutInitializationType integer? # Floor layout: 1 and 2 are the two room tilesets, 5 the Hall of Fallacies; other values have no room map (boss floors).
---@field HasStones boolean? # This dungeon uses magicite or demiclones.
---@field StoneCount integer? # nil without stones.
---@field StoneState integer? # 0 while stones cannot be used; nil without stones.
local ApiDutyDeepDungeon = {}

---@param slot integer Pomander slot 0 to 15 (DeepDungeon sheet PomanderSlot).
---@return integer? itemId # DeepDungeonItem row.
---@return integer? count
---@return boolean? isUsable
---@return boolean? isActive
function ApiDutyDeepDungeon:GetItem(slot) end

---@param slot integer 0 to StoneCount - 1.
---@return integer? id
---@return integer? type # 1 or 2; selects the stone sheet.
function ApiDutyDeepDungeon:GetStone(slot) end

---@param room integer Room index 0 to 24.
---@return integer? flags # RoomFlags bits: 1 N, 2 S, 4 W, 8 E, 16 Return, 32 Passage, 64 Home, 128 Revealed.
function ApiDutyDeepDungeon:GetRoomFlags(room) end

---@param index integer 1 to 4.
---@return integer? entityId
---@return integer? roomIndex # Nil while unknown.
function ApiDutyDeepDungeon:GetPartyMember(index) end

---@param index integer 1 to 16.
---@return integer? chestType
---@return integer? roomIndex # Nil while unknown.
function ApiDutyDeepDungeon:GetChest(index) end

---The game checks the animation lock and the pomander.
---@param slot integer 0 to 15.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyDeepDungeon:UsePomander(slot) end

---@param slot integer 0 to 2.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyDeepDungeon:UseStone(slot) end

---OccultCrescentState. Values are nil outside Occult Crescent.
---@class Api.Duty.OccultCrescent
---@field IsActive boolean # True while the player is in this content; every other value is nil otherwise.
---@field CurrentSupportJob integer? # MKDSupportJob row.
---@field CurrentKnowledge integer?
---@field NeededKnowledge integer?
---@field NeededJobExperience integer? # For the current support job's next level.
---@field Silver integer?
---@field Gold integer?
---@field KnowledgeLevelSync integer?
local ApiDutyOccultCrescent = {}

---@param supportJob integer MKDSupportJob row ID; IDs outside the native storage raise.
---@return integer? level # 0 while locked.
---@return integer? experience
function ApiDutyOccultCrescent:GetSupportJob(supportJob) end

---The game checks the job lock and the player state and shows its own errors.
---@param supportJob integer MKDSupportJob row ID; IDs outside the native storage raise.
---@return boolean submitted
---@return string status Submitted (the game accepted it), Unavailable or NativeFault.
function ApiDutyOccultCrescent:ChangeSupportJob(supportJob) end

---EurekaState. Values are nil outside Eureka.
---@class Api.Duty.Eureka
---@field IsActive boolean # True while the player is in this content; every other value is nil otherwise.
---@field CurrentExperience integer? # Elemental experience.
---@field NeededExperience integer? # For the next elemental level.
---@field MagiaAetherCharge integer?
---@field MagiaAether integer?
---@field Magicite integer?
local ApiDutyEureka = {}

---The magia board's elements. Returns nothing outside Eureka.
---@return integer? fire
---@return integer? ice
---@return integer? wind
---@return integer? earth
---@return integer? lightning
---@return integer? water
function ApiDutyEureka:GetElements() end

---Two EurekaMagiaAction row IDs; 0 for none. The row's Action is the action it gives.
---@class Api.Duty.EurekaLogosPair
---@field First integer
---@field Second integer

---@class Api.Duty.EurekaLogosMneme
---@field MnemeId integer # EurekaMagiciteItem row ID; its Item is the inventory item.
---@field Count integer

---@class Api.Duty.EurekaLogosMixer
---@field State integer # 4 takes mnemes, 6 mixes, 8 mixed with nothing to store, 11 waits for the slot to replace, 13 mixed without a free slot, 14 mixed with a free slot; others pass by themselves.
---@field Arrays integer[][] # MnemeIds in each array, up to three; the second array is missing until it is unlocked.
---@field Results Api.Duty.EurekaLogosPair # The logos action of each array from the last mix.

---@class Api.Duty.EurekaLogos
---@field Mnemes Api.Duty.EurekaLogosMneme[] # The mnemes held, without those of count 0.
---@field Slots Api.Duty.EurekaLogosPair[] # The held logos actions, one entry per slot the character has; an empty slot is 0, 0.
---@field Active Api.Duty.EurekaLogosPair # The logos actions now used as duty actions.
---@field Mixer Api.Duty.EurekaLogosMixer? # Nil while the Logos Manipulator is closed.

---Mnemes, held logos actions and the open Logos Manipulator as a new table. The
---game loads them by itself in Eureka once logos actions are unlocked. Slots and
---Mnemes are empty until the server answered.
---@return Api.Duty.EurekaLogos? logos Nil outside Eureka and until loaded.
function ApiDutyEureka:GetLogos() end

---Uses held logos actions, as their list does: they become the duty actions and
---leave the slot.
---@param slot integer Position in GetLogos().Slots, from 1.
---@return boolean submitted
---@return string status Submitted, Unavailable (an empty slot, the animation lock or not loaded) or NativeFault.
function ApiDutyEureka:UseLogosActions(slot) end

---BozjaState, on the Bozjan Southern Front and in Zadnor. Values are nil elsewhere.
---@class Api.Duty.Bozja
---@field IsActive boolean # True once the content's data arrived; every other value is nil otherwise.
---@field CurrentMettle integer?
---@field ResistanceRank integer?
local ApiDutyBozja = {}

---The lost actions in the holster as a new table, one entry per carried copy.
---@return integer[]? actionIds MYCTemporaryItem row IDs; nil outside.
function ApiDutyBozja:GetHolster() end

---Uses a lost action from the holster, as its window does: an action goes into
---the duty action slot, an item is used at once.
---@param actionId integer MYCTemporaryItem row ID, 0 to 255.
---@param slot integer Duty action slot, 0 or 1; no effect for an item.
---@return boolean submitted
---@return string status Submitted, Unavailable (the holster does not hold it) or NativeFault.
function ApiDutyBozja:UseHolsterAction(actionId, slot) end

---A game position as a plain table.
---@class Api.Duty.PvPPosition
---@field x number
---@field y number
---@field z number

---@class Api.Duty.PvPCrystal
---@field EntityId integer
---@field Position Api.Duty.PvPPosition
---@field Progress number # Percent of the way: positive toward the goal of team 1, negative toward that of team 2; 50 is the checkpoint.
---@field Team integer? # Moves the crystal; nil for nobody or while contested.
---@field Contested boolean

---@class Api.Duty.PvPPlayer
---@field EntityId integer
---@field Team integer?
---@field JobId integer # ClassJob row ID.
---@field RespawnTime number # Seconds until the player returns, 0 while alive.

---@class Api.Duty.PvPObjective
---@field ObjectId integer # The entity's ObjectId; 0 without one.
---@field IconId integer # Map icon; it tells the kind and the owner.
---@field Position Api.Duty.PvPPosition

---@class Api.Duty.PvPBattleHigh
---@field Level integer # 0 to 5.
---@field Gauge integer # 0 to 100.

---@class Api.Duty.PvPEvent
---@field Type integer # 0 unbinding, 1 eruption, 2 turbulence, 3 pneumatic parade, 4 heat wave, 5 snowfall, 6 auroras.
---@field TimeLeft number # Seconds until it starts.

---@class Api.Duty.PvPStructure
---@field Health integer
---@field MaxHealth integer
---@field Position Api.Duty.PvPPosition

---@class Api.Duty.PvPAlliance
---@field Ceruleum integer
---@field Soaring integer

---@class Api.Duty.PvPGenerator
---@field Team integer? # Nil while neutral.
---@field Position Api.Duty.PvPPosition

---@class Api.Duty.PvPMercenary
---@field State "Waiting"|"Idle"|"Engaged"|"Won"
---@field Team integer? # The team it fights for once Won.
---@field Progress integer # 0 to 100, 50 while nobody has the upper hand.
---@field TimeLeft number # Seconds until it is deployed, while Waiting.
---@field EntityId integer? # Nil until it is deployed.
---@field Position Api.Duty.PvPPosition?

---@class Api.Duty.PvPStation
---@field State "Readying"|"Unclaimed"|"Claimed"
---@field Team integer? # While Claimed.
---@field TimeLeft number # Seconds until the engine departs, while Readying.
---@field Position Api.Duty.PvPPosition

---One team. Crystalline Conflict fills Progress, PlayersOnCrystal and Checkpoint,
---Frontline Score, Rival Wings the rest.
---@class Api.Duty.PvPTeam
---@field Progress number? # Best progress in percent.
---@field PlayersOnCrystal integer?
---@field Checkpoint integer? # Percent of the checkpoint broken.
---@field Score integer?
---@field Core Api.Duty.PvPStructure?
---@field Towers Api.Duty.PvPStructure[]?
---@field CruiseChasers integer? # Machina in use.
---@field Oppressors integer?
---@field BruteJustices integer?

---Teams, in the order of the Teams list: Astra and Umbra; Maelstrom, Twin Adder and
---Immortal Flames; Falcons and Ravens. A field of another kind of match is nil.
---@class Api.Duty.PvPMatch
---@field Kind "CrystallineConflict"|"Frontline"|"RivalWings"
---@field State "Waiting"|"Running"|"Ended"
---@field Team integer? # Your team, from 1; nil until the game knows it.
---@field Teams Api.Duty.PvPTeam[]
---@field Crystal Api.Duty.PvPCrystal? # Crystalline Conflict; nil until it exists.
---@field Players Api.Duty.PvPPlayer[]? # Crystalline Conflict, both teams.
---@field WinScore integer? # Frontline; 0 until loaded.
---@field BattleHigh Api.Duty.PvPBattleHigh? # Frontline, your own.
---@field Event Api.Duty.PvPEvent? # Frontline; nil without an announced event.
---@field Objectives Api.Duty.PvPObjective[]? # Frontline.
---@field Alliance integer? # Rival Wings; your alliance, 1 to 6.
---@field Alliances Api.Duty.PvPAlliance[]? # Rival Wings; the alliances of your team.
---@field Generators Api.Duty.PvPGenerator[]? # Rival Wings.
---@field BruteJusticeLimit integer? # Rival Wings; how many a team may use at once.
---@field Mercenary Api.Duty.PvPMercenary? # Rival Wings; nil without one.
---@field Station Api.Duty.PvPStation? # Rival Wings; nil without one.

---PvP matches: Crystalline Conflict, Frontline and Rival Wings.
---@class Api.Duty.PvP
local ApiDutyPvP = {}

---State, score and objectives of the current match as a new table. Read it a few
---times per second, not every frame.
---@return Api.Duty.PvPMatch? match Nil outside a match.
function ApiDutyPvP:GetMatch() end

---DynamicEventContainer of the current content: critical engagements in Bozja,
---Delubrum Reginae and Occult Crescent. Values are nil where the content has none.
---@class Api.Duty.DynamicEvents
---@field IsActive boolean # True while the player is in this content; every other value is nil otherwise.
---@field CurrentEventId integer? # DynamicEvent row of the engagement you take part in; 0 when none.
---@field EventCount integer # Number of event slots (16).
local ApiDutyDynamicEvents = {}

---One event slot; nothing for an empty slot. Names and rules are in the DynamicEvent sheet.
---@param index integer 1 to EventCount.
---@return integer? id # DynamicEvent row.
---@return integer? state # DynamicEventState value.
---@return integer? participants
---@return integer? progress # Percent.
---@return integer? startTimestamp # Unix seconds.
---@return integer? secondsLeft
---@return number? x # Map marker position.
---@return number? y
---@return number? z
function ApiDutyDynamicEvents:GetEvent(index) end

---Client::Game::UI::InstanceContent.
---@class Api.Duty.InstanceContent
---@field GetPenaltyRemainingInMinutes fun(index: integer): integer? # Penalty 0 or 1.
---@field IsRouletteIncomplete fun(contentRouletteId: integer): boolean? # Roulette bonus still available today.
---@field GetRouletteRoleInNeed fun(contentRouletteId: integer): "Tank"|"Healer"|"DPS"|"None"|nil # The role the roulette gives the "Adventurer in Need" reward for now. Nil for a roulette without one and until the server sent the roles. The Duty Finder window is not needed.
---@field IsLimitedTimeBonusActive fun(): boolean?
---@field GetRankedCrystallineConflictHostingDataCenterId fun(): integer?
---@field GetSpectatorId fun(index: integer): integer? # Spectator 1 to 8.

---@return integer? contentId # EventFramework current content ID.
function Duty.GetCurrentContentId() end

---@return integer? contentType # ContentType value.
function Duty.GetCurrentContentType() end

---@return integer? contentFinderConditionId # 0 outside duties.
function Duty.GetCurrentContentFinderConditionId() end

---Whether the game allows leaving the current duty now; nil when it cannot be read.
---@return boolean? canLeave
function Duty.CanLeaveCurrentContent() end

---The pull countdown (/countdown) from the game's AgentCountDownSettingDialog.
---Start one with Chat.Send("/countdown 10").
---@return boolean? active Nil while no character is loaded.
---@return number? remainingSeconds Nil while no countdown runs. For a moment after zero it stays active with a negative value.
---@return integer? initiatorId Entity ID of the player who started it.
function Duty.GetCountdown() end

---The game checks whether the content can be left.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.LeaveCurrentContent() end

---Answers the SelectYesno "Move immediately to sealed area?", asked in a duty when
---the others went on through a sealed passage. Any other question stays open.
---A GameGUI action. API-Lib helper.
---@param move boolean Yes moves the character to the others.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable (another question or none) or NativeFault.
function Duty.AnswerSealedArea(move, index) end

---Puts a mneme into Eureka's Logos Manipulator: into the chosen array, or the other
---one when that is full.
---A GameGUI action. API-Lib helper.
---@param mnemeId integer EurekaMagiciteItem row ID the player holds.
---@return boolean submitted
---@return string status Submitted, Busy (not taking mnemes), Full, NotFound (no copy left), Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.AddLogosMneme(mnemeId) end

---Takes every mneme out of the Logos Manipulator again.
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Busy, Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.ClearLogosMnemes() end

---Mixes the mnemes in the Logos Manipulator. The server uses them up; the outcome
---shows in Mixer.State and Mixer.Results of Duty.Eureka:GetLogos.
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Busy, Empty, Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.MixLogosMnemes() end

---Keeps the mixed logos actions: in a free slot (Mixer.State 14), or in the one
---Duty.ReplaceLogosActions chooses next (13).
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, NotReady (nothing to store), Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.StoreLogosActions() end

---Chooses the held logos actions the mixed ones replace, after
---Duty.StoreLogosActions without a free slot. The game asks to confirm
---(GameGUI.AnswerYesNo).
---A GameGUI action. API-Lib helper.
---@param slot integer Position in Duty.Eureka:GetLogos().Slots, 1 to 6.
---@return boolean submitted
---@return string status Submitted, NotReady, NotFound (an empty slot), Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.ReplaceLogosActions(slot) end

---Throws the mixed logos actions away. The game asks to confirm (GameGUI.AnswerYesNo).
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, NotReady, Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.DiscardLogosResult() end

---Empties the Logos Manipulator for the next mix after one that left nothing to store
---(Mixer.State 8).
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, NotReady, Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.ContinueLogosMixing() end

---Closes the Logos Manipulator.
---A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Busy (mixing or storing), Unavailable (the Logos Manipulator is not open) or NativeFault.
function Duty.CloseLogosManipulator() end

---The vote the VoteKickDialogue window asks the other members about.
---API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return "Dismiss"|"Abandon"|nil kind Nil while the window is closed.
function Duty.GetVote(index) end

---Answers a Vote Dismiss or Vote Abandon in the VoteKickDialogue window.
---A GameGUI action. API-Lib helper.
---@param yes boolean
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.AnswerVote(yes, index) end

---How many players the open Player Commendation window can commend, in either
---layout (VoteMvp list or BannerMIP portraits). API-Lib helper.
---@return integer? count Nil while no commendation window is open.
function Duty.GetCommendCount() end

---Commends a player in the open Player Commendation window and closes it.
---A GameGUI action. API-Lib helper.
---@param position integer Player from 1 to Duty.GetCommendCount().
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.Commend(position) end

---Presses Commence in the ContentsFinderConfirm window shown when a queued duty
---is ready. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.ConfirmCommence(index) end

---Presses Withdraw in the ContentsFinderConfirm window. The game then asks in a
---SelectYesno whether to proceed, because three withdrawals a day block duty
---registration for a while: GameGUI.AnswerYesNo(true) withdraws, false keeps
---the ready check open. Unanswered, the ready check runs out, which also counts.
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.ConfirmWithdraw(index) end

---Presses Register in the KTGEnterDialogue window that the Keybound Registrar opens
---(Keybound Brawler). The game then registers the duty and shows the ready check
---(Duty.ConfirmCommence). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.RegisterKeyboundBrawler(index) end

---Presses OK in the KTGResult window shown when a Keybound Brawler round ends.
---A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.CloseKeyboundResult(index) end

---Presses Proceed in the DifficultySelectYesNo window that a solo quest battle
---shows before it starts. The game then starts the battle at that difficulty.
---A GameGUI action. API-Lib helper.
---@param difficulty integer 0 Normal, 1 Easy, 2 Very Easy.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.ProceedQuestBattle(difficulty, index) end

---Presses Wait in the ContentsFinderConfirm window. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence as GameGUI.GetWindow counts it; default 1.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Duty.ConfirmWait(index) end

---The active content director (instance, public or other content), or nil.
---@return Api.Duty.Director? director
function Duty.GetContentDirector() end

---Use directly in a for loop: for index, director in Duty.IterateDirectors() do ... end
---Every director in DirectorModule, including quest battles, leves and FATEs.
---@return fun(...): integer?, Api.Duty.Director? iterator
function Duty.IterateDirectors() end

---@param index integer List position, starting at 1.
---@return Api.Duty.Director? director
function Duty.GetDirector(index) end

---Name of a queued or popped Duty Finder entry. The content type picks the sheet:
---ContentRoulette for Roulette, ContentFinderCondition for Regular. API-Lib helper.
---@param contentType integer ContentsType value.
---@param id integer Row ID in that sheet.
---@return string? name
function Duty.GetQueueEntryName(contentType, id) end

---Whether the server cleared the duty you are in (the content director's IsCleared); true
---until you leave. Works in every instance content duty. API-Lib helper.
---@return boolean? cleared Nil outside instance content.
function Duty.IsCleared() end

---Whether one bit of the duty script's variable byte (Director:GetUnionData) is set. Duty
---scripts keep their own state there, such as one bit per finished stage; which bit means
---what differs per duty. Raises for a bitIndex outside 0 to 7. API-Lib helper.
---@param index integer Byte 1 to 12.
---@param bitIndex integer Bit 0 (lowest) to 7.
---@return boolean? set Nil outside a duty.
function Duty.HasDataBit(index, bitIndex) end

---ContentFinderCondition name of the current duty, or nil outside duties. API-Lib helper.
---@return string? name
function Duty.GetCurrentContentName() end

---A workshop, granary or landmark of the Island Sanctuary.
---@class Api.Duty.IslandSanctuary.Building
---@field PlaceId integer # MJIBuildingPlace row ID, for a landmark MJILandmark; 0 while not built.
---@field Level integer # Always 0 for a landmark.
---@field HoursLeft integer # Of its construction.
---@field IsUnderConstruction boolean

---@class Api.Duty.IslandSanctuary.Favor
---@field CraftObjectId integer # MJICraftworksObject row ID.
---@field ItemId integer?
---@field Delivered integer
---@field Needed integer

---@class Api.Duty.IslandSanctuary.Product
---@field CraftObjectId integer # MJICraftworksObject row ID.
---@field ItemId integer
---@field Supply string? # Nonexistent, Insufficient, Sufficient, Surplus or Overflowing.
---@field DemandShift string? # Skyrocketing, Increasing, None, Decreasing or Plummeting.

---@class Api.Duty.IslandSanctuary.State
---@field Rank integer # Sanctuary rank.
---@field Experience integer
---@field NeededExperience integer # For the next rank; 0 at the highest.
---@field ProgressId integer # MJIProgress row ID.
---@field Vision string?
---@field Objective string? # Of the vision.
---@field VillageLevel integer
---@field CabinLevel integer
---@field FarmLevel integer
---@field PastureLevel integer
---@field PlotCount integer # Plots of the cropland.
---@field AnimalLimit integer # Animals the pasture may hold.
---@field CanEntrustCrops boolean # The caretaker takes plots.
---@field CanEntrustAnimals boolean # The caretaker takes animals.
---@field CycleDay integer # Day of the workshop cycle, 0 to 6; 0 until a schedule arrived (RequestSchedule).
---@field Groove integer
---@field RestCycles integer[]? # Two rest cycles of this season (0 to 6), two of the next (7 to 13), in any order; nil until the player opened the workshops' agenda (Tactful Taskmaster) once.
---@field Workshops Api.Duty.IslandSanctuary.Building[] # 4 places.
---@field Granaries Api.Duty.IslandSanctuary.Building[] # 2 places.
---@field Landmarks Api.Duty.IslandSanctuary.Building[] # 5 places.
---@field Favors Api.Duty.IslandSanctuary.Favor[]? # Three previous, three current, three next; nil until the server sent them (RequestFavors).
---@field PopularityId integer? # MJICraftworksPopularity row ID; nil like Products.
---@field NextPopularityId integer?
---@field Products Api.Duty.IslandSanctuary.Product[]? # Nil until the server sent them (RequestDemand).

---@class Api.Duty.IslandSanctuary.Plot
---@field SeedId integer # MJICropSeed row ID; 0 for an empty plot.
---@field SeedItemId integer? # Item row ID of the seeds, such as SetMode takes to sow. Nil for an empty plot.
---@field CropItemId integer? # Item row ID of what the plot yields. Nil for an empty plot.
---@field Growth integer
---@field Water integer
---@field CaretakerYield integer # Crops the caretaker gathered, for CollectCrops.
---@field IsEntrusted boolean # The caretaker works on it.
---@field IsCareHalted boolean

---@class Api.Duty.IslandSanctuary.Leavings
---@field ItemId integer?
---@field Count integer

---@class Api.Duty.IslandSanctuary.Animal
---@field EntityId integer
---@field Name string # The name the player gave it; empty for none.
---@field AnimalId integer # MJIAnimals row ID.
---@field Food integer # What is left of its last feeding.
---@field Mood integer # 0 to 4.
---@field HasLeavings boolean # Leavings to collect by hand.
---@field IsEntrusted boolean # The caretaker works on it.
---@field IsCareHalted boolean
---@field CareFoodItemId integer # The feed the caretaker gives; 0 for none.
---@field CareLeavings Api.Duty.IslandSanctuary.Leavings[] # What the caretaker gathered: the common, then the rare leavings.

---@class Api.Duty.IslandSanctuary.GranaryItem
---@field PouchItemId integer # MJIItemPouch row ID.
---@field ItemId integer?
---@field Count integer

---@class Api.Duty.IslandSanctuary.Expedition
---@field AreaId integer # MJIStockyardManagementArea row ID, from 0; also 0 without an expedition.
---@field DaysLeft integer
---@field FinishTime integer # Unix seconds; 0 without an expedition.
---@field Items Api.Duty.IslandSanctuary.GranaryItem[] # To collect (CollectGranary), the rare material first.

---@class Api.Duty.IslandSanctuary.RecipeMaterial
---@field ItemId integer? Item row ID; nil for an open material the player has nothing for.
---@field CategoryId integer? MJIItemCategory row ID of an open material, such as 4 for any produce; ItemId is then the one Craft uses.
---@field Amount integer Needed per craft.
---@field Count integer Held in the isleventory.

---@class Api.Duty.IslandSanctuary.BuildingMaterial
---@field ItemId integer Item row ID.
---@field Amount integer Needed.
---@field Count integer Held in the isleventory.

---@class Api.Duty.IslandSanctuary.BuildingOffer
---@field Name string Facility or landmark, in the client language.
---@field Button string Text of the button ConfirmBuilding presses.
---@field Materials Api.Duty.IslandSanctuary.BuildingMaterial[]
---@field HasMaterials boolean Every material is held.

---@class Api.Duty.IslandSanctuary.ExportItem
---@field Position integer For SelectExportItem.
---@field ItemId integer Item row ID.
---@field Count integer Held in the isleventory.
---@field Price integer Cowries for one.
---@field CowrieItemId integer 37549 Islander's Cowrie or 37550 Seafarer's Cowrie.

---@class Api.Duty.IslandSanctuary.Recipe
---@field RecipeId integer MJIRecipe row ID, from 0.
---@field ItemId integer Item row ID it makes.
---@field Yield integer Items per craft.
---@field IsTool boolean A tool the player keeps, made once.
---@field IsOwned boolean The tool is owned.
---@field Materials Api.Duty.IslandSanctuary.RecipeMaterial[]
---@field MaxCrafts integer Crafts possible now; 0 for an owned tool or missing materials.

---@class Api.Duty.IslandSanctuary.Craft
---@field Workshop integer # 1 to 4.
---@field Hour integer # 0 to 23; the first hour of the agenda window is 17.
---@field CraftObjectId integer # MJICraftworksObject row ID.
---@field ItemId integer?
---@field IsStarted boolean

---The Island Sanctuary (Unnamed Island, territory 1055). The readers return new
---tables and answer nil away from the island. The buttons are GameGUI actions
---that send the game's command, so no window has to be open: they answer
---Unavailable away from the island and otherwise name what the game's own button
---would refuse; a submitted one shows its result in the next reads. API-Lib helpers.
---@class Api.Duty.IslandSanctuary
local ApiDutyIslandSanctuary = {}

---@return Api.Duty.IslandSanctuary.State? island Nil away from the island.
function ApiDutyIslandSanctuary.GetState() end

---The mode of the island's action bar.
---@return integer? modeId 0 Free, 1 Gather, 2 Sow, 3 Water, 4 Cull, 5 Capture, 6 Feed, 7 Pet, 8 Beckon; nil away from the island.
---@return integer? itemId The item the mode uses, 0 for none.
---@return string? name In the client language.
function ApiDutyIslandSanctuary.GetMode() end

---Changes the mode, as the mode button does; the game follows with its next update.
---@param modeId integer 0 Free, 1 Gather, 2 Sow, 3 Water, 4 Cull, 5 Capture, 6 Feed, 7 Pet, 8 Beckon.
---@param itemId? integer The item the mode uses, such as the seeds to sow.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
---@raise string # For another mode ID.
function ApiDutyIslandSanctuary.SetMode(modeId, itemId) end

---The plots of the cropland, by plot number.
---@return Api.Duty.IslandSanctuary.Plot[]? plots Nil away from the island.
function ApiDutyIslandSanctuary.GetPlots() end

---The animals in the pasture.
---@return Api.Duty.IslandSanctuary.Animal[]? animals Nil away from the island.
function ApiDutyIslandSanctuary.GetAnimals() end

---The two granaries' expeditions, by granary number.
---@return Api.Duty.IslandSanctuary.Expedition[]? expeditions Nil away from the island.
function ApiDutyIslandSanctuary.GetExpeditions() end

---The workshops' crafts of the cycle the server sent last.
---@return Api.Duty.IslandSanctuary.Craft[]? crafts Nil away from the island and until RequestSchedule was sent once; the answer takes a moment.
function ApiDutyIslandSanctuary.GetSchedule() end

---Whether the isleventory shows an item.
---@param pouchItemId integer MJIItemPouch row ID, from 0.
---@return boolean? unlocked Nil away from the island.
---@raise string # For an unknown row ID.
function ApiDutyIslandSanctuary.IsItemUnlocked(pouchItemId) end

---Whether the island's crafting log shows a recipe.
---@param recipeId integer MJIRecipe row ID, from 0.
---@return boolean? unlocked Nil away from the island.
---@raise string # For an unknown row ID.
function ApiDutyIslandSanctuary.IsRecipeUnlocked(recipeId) end

---Recipes the island's crafting log shows, with the materials at hand.
---@return Api.Duty.IslandSanctuary.Recipe[]? recipes Nil away from the island.
function ApiDutyIslandSanctuary.GetRecipes() end

---Crafts a recipe of the island's crafting log, as its button does; no window has to be open. A
---material the recipe leaves open takes the items the player has most of. At most once per second.
---@param recipeId integer MJIRecipe row ID, from 0.
---@param count? integer 1 to 999; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Locked, Busy, Mounted (dismount first), AlreadyOwned, TooMany (more than Recipe.MaxCrafts), Pending, Unavailable or NativeFault.
---@raise string # For an unknown row ID or a count out of range.
function ApiDutyIslandSanctuary.Craft(recipeId, count) end

---Whether the visions and the rank reached a function of the island.
---@param functionId integer MJIFunction row ID.
---@return boolean? unlocked Nil away from the island.
---@raise string # For an unknown row ID.
function ApiDutyIslandSanctuary.IsFunctionUnlocked(functionId) end

---Asks the server for supply and demand (State.Products), at most once per second.
---@return boolean submitted
---@return string status Submitted, Pending, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.RequestDemand() end

---Asks the server for the favors (State.Favors), at most once per second.
---@return boolean submitted
---@return string status Submitted, Pending, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.RequestFavors() end

---Asks the server for the workshops' crafts of a cycle (GetSchedule). A GameGUI action.
---@param cycle integer 0 to 6 this season, 7 to 13 the next.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.RequestSchedule(cycle) end

---Entrusts a plot to the caretaker with the seeds to sow; it costs cowries every day. A GameGUI action.
---@param plot integer 1 to 20.
---@param seedItemId integer Item row ID of island seeds.
---@return boolean submitted
---@return string status Submitted, NotSeeds, Locked, NotFound, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.EntrustPlot(plot, seedItemId) end

---Ends the caretaker's work on a plot. A GameGUI action.
---@param plot integer 1 to 20.
---@return boolean submitted
---@return string status Submitted, NotEntrusted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.DismissPlotCare(plot) end

---Collects the crops the caretaker gathered on a plot. A GameGUI action.
---@param plot integer 1 to 20.
---@param dismissCare boolean Also end the caretaker's work on it.
---@return boolean submitted
---@return string status Submitted, NothingToCollect, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CollectCrops(plot, dismissCare) end

---Entrusts an animal to the caretaker with the feed to give it; it costs cowries every day. A GameGUI action.
---@param entityId integer Animal.EntityId.
---@param feedItemId integer 37612 Island Sweetfeed, 37613 Island Greenfeed or 37614 Premium Island Greenfeed.
---@return boolean submitted
---@return string status Submitted, Locked, NotFound, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.EntrustAnimal(entityId, feedItemId) end

---Ends the caretaker's work on an animal. A GameGUI action.
---@param entityId integer Animal.EntityId.
---@return boolean submitted
---@return string status Submitted, NotEntrusted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.DismissAnimalCare(entityId) end

---Collects the leavings the caretaker gathered from an animal. A GameGUI action.
---@param entityId integer Animal.EntityId.
---@return boolean submitted
---@return string status Submitted, NothingToCollect, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CollectLeavings(entityId) end

---Collects what a granary's expedition brought. A GameGUI action.
---@param granary integer 1 or 2.
---@return boolean submitted
---@return string status Submitted, NothingToCollect, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CollectGranary(granary) end

---Sends a granary's expedition; it costs cowries per day. A GameGUI action.
---@param granary integer 1 or 2.
---@param areaId integer MJIStockyardManagementArea row ID, from 0.
---@param days integer 1 to 7.
---@return boolean submitted
---@return string status Submitted, NotFound, NotBuilt, NotCollected, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SendExpedition(granary, areaId, days) end

---Puts a craft on a workshop's agenda. A GameGUI action.
---@param workshop integer 1 to 4.
---@param cycle integer 0 to 6 this season, 7 to 13 the next.
---@param hour integer 0 to 23, as in Craft.Hour.
---@param craftObjectId integer MJICraftworksObject row ID.
---@return boolean submitted
---@return string status Submitted, NotFound, NotBuilt, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.ScheduleCraft(workshop, cycle, hour, craftObjectId) end

---Takes a craft off a workshop's agenda. A GameGUI action.
---@param workshop integer 1 to 4.
---@param cycle integer 0 to 6 this season, 7 to 13 the next.
---@param hour integer 0 to 23, as in Craft.Hour.
---@param craftObjectId integer MJICraftworksObject row ID.
---@return boolean submitted
---@return string status Submitted, NotFound, NotBuilt, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CancelCraft(workshop, cycle, hour, craftObjectId) end

---Sets the workshops' rest cycles of this season and the next, each pair in any order. The server
---does not make a cycle a rest that is over or running, and may then ignore the call: read
---State.RestCycles after RequestSchedule. A GameGUI action.
---@param first integer 0 to 6.
---@param second integer 0 to 6.
---@param nextFirst integer 7 to 13.
---@param nextSecond integer 7 to 13.
---@return boolean submitted
---@return string status Submitted, SameCycle, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SetRestCycles(first, second, nextFirst, nextSecond) end

---Selects a facility or landmark in the construction window (MJIBuilding), which a building site
---opens. A GameGUI action.
---@param position integer Position in the list, from 1.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SelectBuilding(position, index) end

---Presses the construction window's button for the selected facility or landmark. The game may ask
---first (SelectYesno). A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.ConfirmBuilding(index) end

---Closes the construction window without building. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CloseBuilding(index) end

---What the construction window shows for the selected facility or landmark. API-Lib helper.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return Api.Duty.IslandSanctuary.BuildingOffer? offer Nil while the window is not ready.
function ApiDutyIslandSanctuary.GetBuildingOffer(index) end

---Selects a tab of the export window (MJIDisposeShop). A GameGUI action.
---@param tab integer 1 to 4.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SelectExportTab(tab, index) end

---Opens the export quantity (MJIDisposeShopShipping) of a row of the shown tab. A GameGUI action.
---@param position integer ExportItem.Position, from 1.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SelectExportItem(position, index) end

---Exports that many of the chosen item for cowries. The game asks first (SelectYesno) when the cowries
---would not fit or a set minimum is undercut. A GameGUI action.
---@param quantity integer 1 to 999.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.ConfirmExport(quantity, index) end

---Opens the bulk export of the shown tab (MJIDisposeShopShippingBulk): everything above `keep` of each
---item. A GameGUI action.
---@param keep integer 0 to 999.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.SelectBulkExport(keep, index) end

---Closes the workshops' agenda window. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CloseSchedule(index) end

---Closes the export window. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CloseExport(index) end

---Exports what the bulk export window lists for cowries. The game exports from the tab the export
---window shows, so do not change it in between. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.ConfirmBulkExport(index) end

---Closes the export quantity without exporting. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CancelExport(index) end

---Closes the bulk export without exporting. A GameGUI action.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function ApiDutyIslandSanctuary.CancelBulkExport(index) end

---The rows of the export window's shown tab. API-Lib helper.
---@param index? integer Window occurrence, from 1; 1 when nil.
---@return Api.Duty.IslandSanctuary.ExportItem[]? items Nil while the window is not ready.
function ApiDutyIslandSanctuary.GetExportItems(index) end

---What Duty.GetDutyAvailability found. Values are nil where the game cannot tell.
---@class Api.Duty.Availability
---@field ContentFinderConditionId integer
---@field Name string
---@field TerritoryTypeId integer # TerritoryType row of the duty's instance.
---@field ClassJobId integer? # The checked job.
---@field ClassJobLevel integer? # Its level, not synced.
---@field ItemLevel integer? # Average item level: the equipped gear for the current job, else its best saved gearset; nil without one.
---@field RequiredLevel integer
---@field RequiredItemLevel integer # 0 when the duty asks for none.
---@field RequiredExVersion integer # ExVersion row the duty belongs to.
---@field LevelSync integer # The level the duty syncs to.
---@field ItemLevelSync integer # The item level the duty syncs to; 0 when none.
---@field IsUnlocked boolean? # The character unlocked the duty; nil for content without an unlock check.
---@field IsDutySupport boolean # Duty Support or the Trust offers the duty.
---@field IsInDutyFinder boolean # The Duty Finder lists the duty.
---@field AllowUndersized boolean # The Duty Finder takes the duty with an unrestricted party.

---Whether the character meets a duty's requirements with a job: the expansion, the
---unlock, the job category, the level and the average item level. How the duty can be
---entered (Duty Support, the Duty Finder, an unrestricted party) is in the details and
---is not checked. Returns a new table each call. API-Lib helper.
---@param contentFinderConditionId integer ContentFinderCondition row ID, such as 4 for Sastasha.
---@param classJobId? integer ClassJob row ID; nil is the current job.
---@return boolean available
---@return string status Available, UnknownDuty, Unavailable (no character), ExpansionLocked, Locked, JobNotAccepted, LevelTooLow, ItemLevelTooLow or ItemLevelUnknown (another job without a saved gearset). The first unmet requirement.
---@return Api.Duty.Availability? details Nil for an unknown duty.
---@raise string # When an ID is not a whole number.
function Duty.GetDutyAvailability(contentFinderConditionId, classJobId) end

---Registers for a duty with Duty Support the way the player does: opens the Duty Support
---window, chooses the duty's expansion and the duty, and presses Register, which takes
---the party the window shows. Call it once per update until it returns true; each call
---does the next step. The game then checks the registration and shows its own errors.
---Its values are in the GameGUI action catalog (GameGUI.GetActions). API-Lib helper.
---@param contentFinderConditionId integer ContentFinderCondition row ID, such as 4 for Sastasha.
---@return boolean submitted True once Register was pressed.
---@return string status Submitted, Opening (the window opens), Selecting (the next step follows), NotListed (Duty Support does not offer the duty), NotSupported (offered in a later update), InParty (Duty Support runs only without a party), Unavailable (the window cannot open now) or NativeFault.
---@raise string # When the ID is not a positive whole number.
function Duty.RegisterDutySupport(contentFinderConditionId) end

---Presses Enter in a deep dungeon's menu (DeepDungeonMenu); its save slots open next.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.EnterDeepDungeon(index) end

---Closes a deep dungeon's menu (DeepDungeonMenu) and ends the NPC's event. A GameGUI action.
---API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.CloseDeepDungeonMenu(index) end

---Closes a deep dungeon's save slots (DeepDungeonSaveData) without choosing one; its menu
---shows again. Open, they keep the character in the NPC's event. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.CloseDeepDungeonSaves(index) end

---Presses Exit in a deep dungeon's results, shown when a run ended; the game
---also leaves by itself when their timer runs out. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.ExitDeepDungeonResult(index) end

---Picks the first sack in a bishop's Lockbox list (ItemInspectionList). The game asks to
---confirm in a SelectYesno, then opens every sack of that kind. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.AppraiseHoard(index) end

---Closes a bishop's Lockbox list. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.CloseHoardList(index) end

---Presses Next in an appraisal's result (ItemInspectionResult). A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.NextHoardResult(index) end

---Presses Close in an appraisal's result. A GameGUI action. API-Lib helper.
---@param index? integer Window occurrence, default 1.
---@return boolean submitted
---@return string status
function Duty.CloseHoardResult(index) end

---Chooses a deep dungeon save slot like the player. API-Lib helper.
---@param slot integer 1 or 2.
---@return boolean submitted
---@return string status Submitted, Unavailable, Rejected or NativeFault.
function Duty.SelectDeepDungeonSave(slot) end

---One save slot of the open deep dungeon save window.
---@class Api.Duty.DeepDungeonSave
---@field Slot integer # 1 or 2.
---@field IsEmpty boolean # The slot holds no run.
---@field IsFinished boolean # Its run failed or was completed: it cannot go on.
---@field Texts string[] # The slot's texts, such as its job.

---The save slots of the open deep dungeon save window. API-Lib helper.
---@return Api.Duty.DeepDungeonSave[]? saves # Nil while the window is closed.
function Duty.GetDeepDungeonSaves() end

---Pomander slot (0-15) holding a DeepDungeonItem in the current deep dungeon, for
---Duty.DeepDungeon:UsePomander. Joins DeepDungeon.PomanderSlot. API-Lib helper.
---@param deepDungeonItemId integer DeepDungeonItem row ID.
---@return integer? slot
function Duty.GetPomanderSlot(deepDungeonItemId) end

---Static row of a stone slot: DeepDungeonMagicStone for type 1, DeepDungeonDemiclone
---for type 2. API-Lib helper.
---@param slot integer Stone slot 0 to StoneCount - 1.
---@return Api.GameData.CachedRow? row
---@return string? sheet
function Duty.GetDeepDungeonStoneRow(slot) end

---LogMessage text of the current floor's status, ban and danger effects. API-Lib helper.
---@return string? status
---@return string? ban
---@return string? danger
function Duty.GetDeepDungeonFloorMessages() end

---Critical-engagement slot (1-16) listing a DynamicEvent, or nil. API-Lib helper.
---@param dynamicEventId integer DynamicEvent row ID.
---@return integer? index
function Duty.FindDynamicEvent(dynamicEventId) end

---Iterate listed critical engagements, skipping empty slots. API-Lib helper.
---Yields index, id, state, participants, progress, startTimestamp, secondsLeft, x, y, z.
---@return fun(): integer?, integer?, integer?, integer?, integer?, integer?, integer?, number?, number?, number? iterator
function Duty.IterateDynamicEvents() end

---Enemy type name of a DynamicEvent (joins DynamicEventEnemyType). API-Lib helper.
---@param dynamicEventId integer DynamicEvent row ID.
---@return string? name
function Duty.GetDynamicEventEnemyTypeName(dynamicEventId) end

---@class Api.ContentsFinderQueueState
---@field None 0
---@field Pending 1
---@field Queued 2
---@field Ready 3
---@field Accepted 4
---@field InContent 5
---@type Api.ContentsFinderQueueState
ContentsFinderQueueState = {}
---@type table<integer, string>
ContentsFinderQueueStateNames = {}

---@class Api.ContentsFinderLootRule
---@field Normal 0
---@field GreedOnly 1
---@field Lootmaster 2
---@type Api.ContentsFinderLootRule
ContentsFinderLootRule = {}
---@type table<integer, string>
ContentsFinderLootRuleNames = {}

---ContentsId.ContentType of a queued entry.
---@class Api.ContentsType
---@field None 0
---@field Roulette 1 # Id is a ContentRoulette row.
---@field Regular 2 # Id is a ContentFinderCondition row.
---@type Api.ContentsType
ContentsType = {}
---@type table<integer, string>
ContentsTypeNames = {}

---@class Api.QueueContentType
---@field PositionAndWaitTime 0
---@field THDAndWaitTime 1
---@field PlayersAndWaitTime 2
---@field WaitTime 3
---@type Api.QueueContentType
QueueContentType = {}
---@type table<integer, string>
QueueContentTypeNames = {}

---@class Api.ContentType
---@field None 0
---@field Instance 1
---@field Party 2
---@field Public 3
---@field GoldSaucer 4
---@type Api.ContentType
ContentType = {}
---@type table<integer, string>
ContentTypeNames = {}

---@class Api.TodoType
---@field Text 0
---@field FractionBar 1
---@field Number 2
---@field Bar 3
---@field TimeRemaining 4
---@field LargeBar 5
---@field Fraction 6
---@field ColorableBar 7
---@field LargeGrayText 8
---@field LargeGrayNumber 9
---@field LargeGrayFraction 10
---@field LongBar 11
---@field QuestTitle 12
---@field LargeTimeRemaining 13
---@field LargeBlueText 14
---@field JoinButton 15
---@type Api.TodoType
TodoType = {}
---@type table<integer, string>
TodoTypeNames = {}

---@class Api.TodoBarColor
---@field Blue 0
---@field Red 1
---@field Yellow 2
---@field White 3
---@field Green 4
---@type Api.TodoBarColor
TodoBarColor = {}
---@type table<integer, string>
TodoBarColorNames = {}

---@class Api.TodoJoinButtonType
---@field Joinable 0
---@field Joined 1
---@type Api.TodoJoinButtonType
TodoJoinButtonType = {}
---@type table<integer, string>
TodoJoinButtonTypeNames = {}

---@class Api.InstanceContentType
---@field Raid 1
---@field Dungeon 2
---@field GuildOrder 3
---@field Trial 4
---@field CrystallineConflict 5
---@field Frontlines 6
---@field QuestBattle 7
---@field BeginnerTraining 8
---@field DeepDungeon 9
---@field TreasureHuntDungeon 10
---@field SeasonalDungeon 11
---@field RivalWing 12
---@field MaskedCarnivale 13
---@field Mahjong 14
---@field GoldSaucer 15
---@field OceanFishing 16
---@field UnrealTrial 17
---@field TripleTriad 18
---@field VariantDungeon 19
---@field CriterionDungeon 20
---@field AdvancedVariantDungeon 21
---@type Api.InstanceContentType
InstanceContentType = {}
---@type table<integer, string>
InstanceContentTypeNames = {}

---@class Api.DynamicEventState
---@field Inactive 0
---@field Register 1
---@field Warmup 2
---@field Battle 3
---@type Api.DynamicEventState
DynamicEventState = {}
---@type table<integer, string>
DynamicEventStateNames = {}

---EventHandlerContent: the high 16 bits of an EventId (eventId >> 16).
---Values 0x8000 and up are directors.
---@type table<string, integer>
EventHandlerContent = {}
---@type table<integer, string>
EventHandlerContentNames = {}

---Cosmic Exploration (Client::Game::WKS::WKSManager). The DLL copies the mission and
---the Mech Op once per update, on first use, and the other readers per call; all are nil
---outside Cosmic Exploration.
---@class Api.CosmicExploration
---@type Api.CosmicExploration
CosmicExploration = {}

---@return Api.CosmicExploration.Mission? mission # Reused handle, or nil while no mission is loaded.
function CosmicExploration.GetMission() end

---@return Api.CosmicExploration.MechaEvent? event # Reused handle, or nil while there is no Mech Op.
function CosmicExploration.GetMechaEvent() end

---@class Api.CosmicExploration.Progress
---@field PlanetId integer # WKSPioneeringTrail row of the planet you are on; 1 Sinus Ardorum.
---@field LatestPlanetId integer # WKSPioneeringTrail row of the newest planet.
---@field DevGradeId integer # WKSDevGrade row of this planet's development.
---@field ConsecutiveGold integer # Gold ratings in a row.
---@field FishingBaitId integer # Item row of the cosmic bait in use; 0 without one.
---@field Scores table<integer, integer> # Cosmic score by ClassJob row ID, 8 to 18.

---Your progress and the planet's.
---@return Api.CosmicExploration.Progress? progress # A new table; nil outside Cosmic Exploration.
function CosmicExploration.GetProgress() end

---@class Api.CosmicExploration.MissionOffer
---@field MissionUnitRowId integer # WKSMissionUnit row.
---@field Group string # Class "D", "C", "B" or "A", "Sequential" (follows another mission), "Provisional" (bound to a weather or time), "Critical" (Red Alert) or "Master".
---@field IsCompleted boolean
---@field IsGold boolean # Completed with gold.
---@field IsLocked boolean # Shown, but not open to you now.

---The missions on offer for a crafter or gatherer, whatever your job is and without the
---mission window, lowest class first. Raises for another job.
---@param classJobId integer ClassJob row ID, 8 to 18.
---@return Api.CosmicExploration.MissionOffer[]? missions # A new list; nil outside Cosmic Exploration.
function CosmicExploration.GetMissions(classJobId) end

---Whether you completed a Stellar Mission. Raises for an ID out of range.
---@param missionUnitId integer WKSMissionUnit row.
---@return boolean? completed # Nil outside Cosmic Exploration.
---@return boolean? gold # Completed with gold.
function CosmicExploration.IsMissionCompleted(missionUnitId) end

---@class Api.CosmicExploration.Analysis
---@field Type integer # 1 to 7; its names are Types of the class's WKSCosmoToolClass row (row classJobId - 7).
---@field Current integer # Analysis data held.
---@field Needed integer # For the next stage.
---@field Maximum integer # Most the tool holds at this stage.

---@class Api.CosmicExploration.Research
---@field Stage integer # Stage of the class's cosmic tool.
---@field UnlockedStage integer # Highest stage the data is enough for; above Stage the tool can be improved.
---@field IsMaxStage boolean
---@field Types Api.CosmicExploration.Analysis[] # The types this stage uses.

---The research of a class's cosmic tool. Raises for another job.
---@param classJobId integer ClassJob row ID, 8 to 18.
---@return Api.CosmicExploration.Research? research # A new table; nil outside Cosmic Exploration.
function CosmicExploration.GetResearch(classJobId) end

---The current Stellar Mission. Properties are nil once the mission ends.
---@class Api.CosmicExploration.Mission
---@field MissionUnitRowId integer? # WKSMissionUnit row.
---@field EndTimestamp integer? # Unix seconds.
---@field Score integer?
---@field Rank integer?
---@field CollectedTotal integer?
---@field CollectedIndividual integer?

---The current Mech Op (WKSMechaEvent). Properties are nil once it ends.
---@class Api.CosmicExploration.MechaEvent
---@field WKSMechaEventDataRowId integer?
---@field Flags integer? # WKSMechaEventFlag bits: 4 IsParticipating, 256 PilotRegistrationOpen, 512 GroundSupportTeleportOpen, 1024 IsEventActive.
---@field EventStartTimestamp integer?
---@field EventEndTimestamp integer?
---@field PilotRegistrationEndTimestamp integer?
---@field TeleportStartTimestamp integer?
---@field EventProgress integer?
---@field EventProgressMax integer?
---@field Contribution integer?
---@field PersonalProgress integer?
---@field PersonalProgressMax integer?
---@field ModuleFlags integer? # WKSMechaEventModule flags; the game allows joining with bit 512 and leaving with bit 128.

---WKSMissionUnit row of the current Stellar Mission, or nil. API-Lib helper.
---@return Api.GameData.CachedRow? row
function CosmicExploration.GetMissionRow() end

---WKSMechaEventData row of the current Mech Op, or nil. API-Lib helper.
---@return Api.GameData.CachedRow? row
function CosmicExploration.GetMechaEventRow() end

---An item a Stellar Mission asks for or hands out.
---@class Api.CosmicExploration.MissionItem
---@field InfoId integer # WKSItemInfo row the mission names.
---@field ItemId integer? # WKSItemInfo.Item; nil when the row names none or Data.bin lacks it.
---@field Quantity integer
---@field RecipeId integer? # The mission recipe whose result is this item.
---@field ToDoId integer? # WKSMissionToDo row, for required items.
---@field MissionType integer? # WKSMissionToDo.MissionType, for required items. Gatherer to-dos: 1 gather N from limited nodes (without N: collectables), 3 chains, 4 Gatherer's Boons, 5 chains and boons, 8 gather N quickly, 10 gather N within the time limit.
---@field Area Api.CosmicExploration.MissionArea? # Where the to-do's nodes or fish appear; nil without a map marker.

---A to-do's map marker (WKSMissionMapMarker) as a circle in world units, converted with the
---current zone's map: right only while the player is in the mission's zone.
---@class Api.CosmicExploration.MissionArea
---@field TerritoryId integer # The current zone the circle was converted for.
---@field X number
---@field Z number
---@field Radius number

---A Stellar Mission's static requirements, from Data.bin. Score, time and where mission items
---are stored are live state and not part of it.
---@class Api.CosmicExploration.MissionRequirements
---@field MissionUnitId integer
---@field Name string
---@field SilverStarRequirement integer # Score for silver.
---@field GoldStarRequirement integer # Score for gold.
---@field LevelGroup integer # WKSMissionUnit.LevelGroup: 1 class D, 2 C, 3 B, 4 A, 5 EX, 6 EX+.
---@field TimeLimit integer # WKSMissionUnit.MissionTime in seconds; 0 untimed.
---@field Recipes integer[] # Recipe rows of its WKSMissionRecipe row.
---@field Required Api.CosmicExploration.MissionItem[] # WKSMissionToDo RequiredItem and RequiredItemQuantity of its to-dos.
---@field Supplied Api.CosmicExploration.MissionItem[] # WKSMissionSupplyItem: items the mission hands out.

---What a Stellar Mission asks for and hands out: its recipes, required items and quantities,
---and supplied items, each joined to its Item row and the mission recipe that makes it.
---Static data; a new table each call. Raises for an invalid ID. API-Lib helper.
---@param missionUnitId? integer WKSMissionUnit row; nil is the current mission.
---@return Api.CosmicExploration.MissionRequirements? requirements # Nil without a mission or row.
function CosmicExploration.GetMissionRequirements(missionUnitId) end

---The missions the open mission list (WKSMission) offers for the current job, as
---WKSMissionUnit rows in window order. The rows fill a moment after the list opens.
---API-Lib helper.
---@return integer[]? missions # A new list, empty while the window still fills; nil while the list is not open.
function CosmicExploration.GetMissionList() end

---Presses the HUD's mission button (WKSHud): the mission list without a mission, the
---current mission's window (WKSMissionInfomation) during one. The first opening asks with
---SelectYesno whether to view the Exploration Guide. A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.OpenMissions() end

---Chooses a listed mission. The game checks the current job against the mission's classes,
---then asks with SelectYesno ("Commence?"; first a low item level question when the gear is
---below average); Yes starts the mission. A GameGUI action. API-Lib helper.
---@param missionUnitId integer WKSMissionUnit row, 1 to 65535.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.ChooseMission(missionUnitId) end

---Closes the mission list. A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.CloseMissions() end

---The planets the open planet window (WKSPlanetSelect) offers, by name in the client
---language, in window order. Drivingway in Bestways Burrow opens it once the character can
---visit more than one planet; before that the ride to Sinus Ardorum starts from the menu.
---API-Lib helper.
---@return string[]? planets # A new list, empty while the window still fills; nil while it is not open.
function CosmicExploration.GetPlanetList() end

---Presses Blast Off! for a listed planet; the game asks with SelectYesno, and Yes starts the
---ride. The planet the character is on is refused. A GameGUI action. API-Lib helper.
---@param position integer Position in GetPlanetList, 1 to 5.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.ChoosePlanet(position) end

---Closes the planet window; open, it keeps the player occupied. A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.ClosePlanets() end

---Presses Report in the current mission's window. A mission whose objectives are complete
---ends only when reported. A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.ReportMission() end

---Presses Abandon in the current mission's window; the game asks with SelectYesno. A
---GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.AbandonMission() end

---Closes the current mission's window. A GameGUI action. API-Lib helper.
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function CosmicExploration.CloseMission() end

---Joins the current Mech Op. The game refuses (Rejected) while it does not accept
---pilots and may show its own message.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function CosmicExploration.JoinMechaEvent() end

---Leaves the current Mech Op. The game refuses (Rejected) while leaving is not allowed.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function CosmicExploration.LeaveMechaEvent() end

---Quest completion checks, accepted work (quests, leves, daily quests), leve commands
---and hunting logs. Quest windows (accept, complete, rewards, Request, leve board) are
---driven through GameGUI and Agent; see Agent.QuestJournal and Agent.NpcTrade.
---Quest IDs accept Quest sheet row IDs (65536 and up) or the 16-bit ID. Checks return
---nil while no character is loaded or the native function or owner is unavailable.
---Missing or out-of-range arguments raise.
---@class Api.Quest
---@field QuestSlotCount integer # Accepted quest work slots.
---@field LeveSlotCount integer # Accepted leve work slots.
---@field DailyQuestSlotCount integer # Daily quest work slots.
---@field HuntingLogCount integer # Hunting logs (class and Grand Company).

---@type Api.Quest
Quest = {}

---Whether the quest (Quest row ID) is complete; nil when quest data cannot be read.
---@param questId integer
---@return boolean? complete
function Quest.IsComplete(questId) end

---Whether the quest (Quest row ID) is in the journal now; nil when quest data cannot be read.
---@param questId integer
---@return boolean? accepted
function Quest.IsAccepted(questId) end

---Abandons an accepted quest, as the journal does, without its question. The quest
---leaves the journal when the server answers. The game refuses it during an event, and
---the server refuses quests that cannot be abandoned, both without a result here:
---confirm with Quest.IsAccepted.
---@param questId integer Quest row ID.
---@return boolean submitted
---@return string status Submitted, Rejected (not accepted), Unavailable or NativeFault.
function Quest.Abandon(questId) end

---@param questId integer
---@return integer? sequence # 0 when the quest is not accepted.
function Quest.GetSequence(questId) end

---@param questId integer
---@return boolean? completed # Completed today.
function Quest.IsDailyQuestCompleted(questId) end

---Whether a pre-2.0 legacy quest is complete; nil when it cannot be read.
---@param legacyQuestId integer
---@return boolean? complete
function Quest.IsLegacyQuestComplete(legacyQuestId) end

---@param leveId integer Leve row ID.
---@return boolean? complete
function Quest.IsLevequestComplete(leveId) end

---@param flag integer QuestRepeatFlag, 0 to the native flag count - 1.
---@return boolean? set
function Quest.IsQuestRepeatFlagSet(flag) end

---Whether the recipe (Recipe row ID) was crafted at least once; nil when it cannot be read.
---@param recipeId integer
---@return boolean? complete
function Quest.IsRecipeComplete(recipeId) end

---Whether the gathering log item (GatheringItem row ID) was gathered at least once; nil when it cannot be read.
---@param gatheringItemId integer
---@return boolean? gathered
function Quest.IsGatheringItemGathered(gatheringItemId) end

---@return integer? allowances # Allied society quest allowances left today.
function Quest.GetAlliedSocietyAllowances() end

---@return integer? timestamp # Unix seconds of the next leve allowance refill; 0 when none is pending.
function Quest.GetNextLeveAllowancesTimestamp() end

---@param alliedSocietyId integer BeastTribe row ID (the sheet keeps the old name).
---@return boolean? rankedUp # Societies 1 to 5 (A Realm Reborn) always read false.
function Quest.IsAlliedSocietyRankedUpToday(alliedSocietyId) end

---An allied society's standing. Its quests need a rank: a daily quest's Quest row
---names it (BeastReputationRank); the rank-up quest opens once the reputation
---reaches the needed amount.
---@param alliedSocietyId integer BeastTribe row ID.
---@return integer? rank # BeastReputationRank row; 0 while the society is locked.
---@return integer? reputation # Reputation within the current rank.
---@return integer? neededReputation # Reputation the current rank needs; 0 at the society's highest rank.
function Quest.GetAlliedSocietyRank(alliedSocietyId) end

---The number today's allied society daily quests are drawn from; it changes at the
---daily reset. Quest.GetAlliedSocietyDailies turns it into the offered quests.
---@return integer? seed # 0 to 255.
function Quest.GetDailyQuestSeed() end

---The daily quests an allied society's quest givers offer today, with those already
---accepted. Each giver offers up to three of the quests the society's rank allows
---(after a rank-up today, only those of the new rank). API-Lib helper.
---@param alliedSocietyId integer BeastTribe row ID.
---@return integer[]? quests # Quest row IDs, by giver; nil while the rank or the seed cannot be read.
function Quest.GetAlliedSocietyDailies(alliedSocietyId) end

---The static facts of an allied society, as a new table. API-Lib helper.
---@class Api.Quest.AlliedSociety
---@field Id integer # BeastTribe row ID.
---@field Name string
---@field Expansion integer # ExVersion row.
---@field MaxRank integer
---@field Kind string # "battle", "crafter", "gatherer" or "both" (crafter or gatherer).
---@field UnlockQuest integer # Quest row ID of the quest that opens it.
---@field RankQuests table<integer, integer> # [rank] = Quest row ID of the quest that leaves that rank.
---@field Givers integer[] # ENpcResident IDs of its daily quest givers.
---@field Currency integer # Item row ID of the society's currency.

---@param alliedSocietyId integer BeastTribe row ID.
---@return Api.Quest.AlliedSociety? society # Nil for an unknown ID.
function Quest.GetAlliedSociety(alliedSocietyId) end

---@return integer[] ids # Every allied society ID, oldest first. A new table.
function Quest.GetAlliedSocietyIds() end

---This week's Custom Deliveries over all clients. They start again at the weekly reset.
---@return integer? remaining # Deliveries left this week.
---@return integer? resetTimestamp # Unix seconds of the weekly reset.
function Quest.GetCustomDeliveryAllowances() end

---One Custom Delivery client's standing. A new table.
---@class Api.Quest.CustomDeliveryClient
---@field Rank integer # Satisfaction rank, 1 to MaxRank.
---@field MaxRank integer # The highest rank the client's story allows now.
---@field Satisfaction integer # Satisfaction within the current rank.
---@field NeededSatisfaction integer # Satisfaction the current rank needs.
---@field UsedAllowances integer # Deliveries to this client this week.
---@field MaxAllowances integer # Deliveries the client takes per week.
---@field RemainingAllowances integer # Deliveries left for this client, at most the week's remaining.
---@field Level integer # Class level its requests need.
---@field RankQuestComplete boolean # From rank 5: the client's rank quest is done; false below rank 5.

---Reads a Custom Delivery client. The client's unlock quest (SatisfactionNpc
---QuestRequired) tells whether it takes deliveries.
---@param clientId integer SatisfactionNpc row ID, 1 to 12.
---@return Api.Quest.CustomDeliveryClient? client # Nil for an unknown client or without a character.
function Quest.GetCustomDeliveryClient(clientId) end

---Whether a Crystarium delivery quest is complete; nil when it cannot be read.
---@param questId integer
---@return boolean? complete
function Quest.IsCrystariumDeliveryQuestComplete(questId) end

---@return integer? allowances # Leve allowances left.
function Quest.GetLeveAllowances() end

---Handle for an accepted quest slot. It names the slot, not the quest: values are nil
---once the slot is empty. The same slot always returns the same handle.
---@class Api.Quest.QuestWork
---@field Slot integer # Native slot 0 to Quest.QuestSlotCount - 1.
---@field QuestId integer? # Quest row ID.
---@field Sequence integer?
---@field Flags integer? # QuestWork flags: 1 IsPriority, 8 IsHidden, bits 1-2 RewardItemArrayIndex.
---@field AcceptClassJob integer?
local ApiQuestWork = {}

---@param index integer QuestWork.Variables position, 1 to the native variable count.
---@return integer? value
function ApiQuestWork:GetVariable(index) end

---@class Api.Quest.LeveWork
---@field Slot integer # Native slot 0 to Quest.LeveSlotCount - 1.
---@field LeveId integer?
---@field Sequence integer?
---@field Flags integer? # 16384 IsHidden, 32768 IsPriority.
---@field LeveSeed integer?
---@field ClearClass integer?

---@class Api.Quest.DailyQuestWork
---@field Slot integer # Native slot 0 to Quest.DailyQuestSlotCount - 1.
---@field QuestId integer? # Quest row ID.
---@field Flags integer?
---@field IsCompleted boolean?

---@param slot integer 0 to Quest.QuestSlotCount - 1. Slots can have gaps.
---@return Api.Quest.QuestWork? quest # nil for an empty slot.
function Quest.GetQuest(slot) end

---Use directly in a for loop: for slot, quest in Quest.IterateQuests() do ... end
---The accepted quest slots; the slot is the native one GetQuest takes, starting at 0.
---@return fun(...): integer?, Api.Quest.QuestWork? iterator
function Quest.IterateQuests() end

---Use directly in a for loop: for slot, leve in Quest.IterateLeves() do ... end
---@return fun(...): integer?, Api.Quest.LeveWork? iterator
function Quest.IterateLeves() end

---Use directly in a for loop: for slot, dailyQuest in Quest.IterateDailyQuests() do ... end
---@return fun(...): integer?, Api.Quest.DailyQuestWork? iterator
function Quest.IterateDailyQuests() end

---@param slot integer 0 to Quest.LeveSlotCount - 1.
---@return Api.Quest.LeveWork? leve
function Quest.GetLeve(slot) end

---@param slot integer 0 to Quest.DailyQuestSlotCount - 1.
---@return Api.Quest.DailyQuestWork? dailyQuest
function Quest.GetDailyQuest(slot) end

---The running leve; nothing while no leve director exists.
---@return integer? leveId
---@return integer? difficulty
function Quest.GetActiveLeve() end

---The running leve's map marker (a Guide leve's destination). All nil without one.
---@return number? x
---@return number? y
---@return number? z
function Quest.GetActiveLeveMarker() end

---Journal.InitiateLeve for the leve selected in the journal (Agent.QuestJournal).
---The game checks allowances and difficulty. The journal must be open
---(Agent.QuestJournal.Show; Unavailable otherwise) with the leve selected
---(GameGUI.SelectJournalLeve; code 13 otherwise), and the character at the leve's start.
---@param leveId integer
---@param difficulty integer 0 to Agent.QuestJournal.GetMaximumLeveDifficulty().
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
---@return integer? code # Native result; 0 is success.
function Quest.InitiateLeve(leveId, difficulty) end

---Journal.RetryLeve for the leve selected in the journal.
---@param leveId integer
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable or NativeFault.
function Quest.RetryLeve(leveId) end

---Abandons an accepted levequest, as the journal does, without its question. Its
---allowance is lost. The game refuses it during an event, such as an open levemete
---menu, without a result here: confirm with Quest.FindLeve.
---@param leveId integer Leve row ID.
---@return boolean submitted
---@return string status Submitted, Rejected (not accepted, or in progress), Unavailable or NativeFault.
function Quest.AbandonLeve(leveId) end

---Handle for one hunting log (MonsterNoteRankInfo): the current rank's progress.
---@class Api.Quest.HuntingLog
---@field Index integer # Native log index 0 to Quest.HuntingLogCount - 1.
---@field Rank integer? # Current rank index.
---@field Flags integer? # 5 bits per entry (entry n uses bits 5*(n-1) to 5*(n-1)+4): bits 0-3 objectives done, bit 4 entry done.
local ApiQuestHuntingLog = {}

---@param entry integer Entry of the current rank, 1 to 10 in this build.
---@param objective integer MonsterNote target, 1 to 4.
---@return integer? count # Kills counted.
function ApiQuestHuntingLog:GetCount(entry, objective) end

---@param index integer Native log index 0 to Quest.HuntingLogCount - 1; the Grand Company logs follow the class logs.
---@return Api.Quest.HuntingLog log
function Quest.GetHuntingLog(index) end

---Use directly in a for loop:
---for index, questId, sequence, objectiveCount, currentObjective in Quest.IterateTrackedQuests() do ... end
---Quests shown in the To-Do list (UIState.QuestTodoList), copied once per update on first use.
---@return fun(...): integer?, integer?, integer?, integer?, integer? iterator
function Quest.IterateTrackedQuests() end

---@param index integer Position in the To-Do list, starting at 1.
---@return integer? questId # Quest row ID.
---@return integer? sequence
---@return integer? objectiveCount
---@return integer? currentObjective # First objective of the current sequence, 1-based.
function Quest.GetTrackedQuest(index) end

---@param index integer Position in the To-Do list, starting at 1.
---@param objective integer 1 to objectiveCount.
---@return boolean? isTodoChecked
---@return integer? sequence # Quest sequence this objective belongs to.
---@return integer? territoryTypeId
---@return integer? mapId
---@return integer? levelCount # Objective locations, 0 to the native level capacity.
---@return integer? heldCount # The done part of the to-do line's "0/3"; also set while the line is not shown.
---@return integer? neededCount # The whole of it; 0 for a line without a count.
---@return integer? itemId # The item it counts, 1,000,000 higher for HQ; 0 when the quest names none.
function Quest.GetTrackedQuestObjective(index, objective) end

---The scope minigame some quest events start (Snipe sheet). The game aims from the
---origin along yaw rad(AimX) + BaseYaw (0 faces +Z) and pitch rad(AimY); a target
---counts as aimed at while that ray hits one of its hitboxes.
---@class Api.Quest.Snipe
---@field Result Api.Quest.SnipeResult
---@type Api.Quest.Snipe
Quest.Snipe = {}

---The game's SNIPE_RESULT values.
---@class Api.Quest.SnipeResult
---@field None 0 # Running, or canceled.
---@field Success 1 # Every objective met.
---@field Failed 2 # A protected target was hit.
---@field TimeLimit 3

---@class Api.Quest.SnipeTarget
---@field ObjectId integer # For Entities.Get.
---@field BaseId integer
---@field Name string
---@field X number # Object position.
---@field Y number
---@field Z number
---@field Done boolean # Hit already.
---@field Kind integer # 1 target to shoot, 2 protected (a hit fails the snipe), 3 other, 4 a marker that stands on a target while shooting it fails and moves away when the shot may go.

---@class Api.Quest.SnipeState
---@field IsAiming boolean # The player can aim and shoot.
---@field ShotReady boolean # Aiming and the shot cooldown is over.
---@field Result integer # Quest.Snipe.Result value.
---@field HasAimTarget boolean # The aim ray hits a target hitbox.
---@field AimTargetName string # Name of the object under the aim; empty without one.
---@field AimX number # Degrees right of BaseYaw.
---@field AimY number # Degrees up.
---@field AimDistance number # Yalms from the origin to the aim point.
---@field MinAimX number
---@field MinAimY number
---@field MinAimDistance number
---@field MaxAimX number
---@field MaxAimY number
---@field MaxAimDistance number
---@field OriginX number
---@field OriginY number
---@field OriginZ number
---@field BaseYaw number # Radians.
---@field Targets Api.Quest.SnipeTarget[]

---Returns a new table with the minigame's state, or nil outside it.
---@return Api.Quest.SnipeState? state
function Quest.Snipe.GetState() end

---Sets the aim, clamped to the game's limits. Takes effect on the next frame.
---@param x number Degrees right of BaseYaw.
---@param y number Degrees up.
---@param distance number Yalms.
---@return boolean submitted
---@return string status Submitted, Unavailable (not aiming) or NativeFault.
function Quest.Snipe.SetAim(x, y, distance) end

---Shoots at the current aim on the next frame, as a click does.
---@return boolean submitted
---@return string status Submitted, Pending (shot cooldown), Unavailable (not aiming) or NativeFault.
function Quest.Snipe.Shoot() end

---Aim values that point at a world position. API-Lib helper.
---@param state Api.Quest.SnipeState
---@param x number
---@param y number
---@param z number
---@return number aimX
---@return number aimY
---@return number distance # Unclamped.
function Quest.Snipe.GetAimAt(state, x, y, z) end

---Aims at a world position (Quest.Snipe.GetAimAt, then SetAim). API-Lib helper.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
---@return string status Submitted, Unavailable or NativeFault.
function Quest.Snipe.AimAt(x, y, z) end

---Quest name. Accepts a Quest row ID or the 16-bit quest ID. API-Lib helper.
---@param questId integer
---@return string? name
function Quest.GetQuestName(questId) end

---One journal line of a quest: the to-do the game shows while the quest is at `Sequence`.
---@class Api.Quest.Step
---@field Entry integer # To-do index from 0.
---@field Sequence integer # Quest sequence this line belongs to; 255 is the turn-in.
---@field Text string? # The journal line in the client language; nil when the quest's text is not available.
---@field HighQuality boolean # The line asks for an HQ item.
---@field Quantity integer # The Quest sheet's ToDoQty; a delivery's item count is not in it.
---@field Locations Api.Quest.StepLocation[]

---Where a journal line or the issuer is: a Level row.
---@class Api.Quest.StepLocation
---@field LevelId integer
---@field TerritoryId integer
---@field X number
---@field Y number
---@field Z number
---@field Radius number # Level.Radius as the sheet stores it; 1 for an NPC, larger for an area.
---@field Type integer # Level.Type: 8 an NPC, 12 an aetheryte (ObjectBaseId is then its Aetheryte row ID).
---@field ObjectBaseId integer? # The NPC or object at the Level; nil for an area.

---@class Api.Quest.Steps
---@field QuestId integer # Quest row ID.
---@field Name string
---@field IssuerBaseId integer? # The NPC that gives the quest.
---@field Issuer Api.Quest.StepLocation? # Where the issuer stands.
---@field Steps Api.Quest.Step[] # In the journal's order.

---A quest's journal lines with their sequences and locations, and its issuer, from the
---game's data (the Quest row's to-do list, its Level rows and the quest's text sheet).
---Static data, read once per quest. API-Lib helper.
---@param questId integer Quest row ID or 16-bit quest ID.
---@return Api.Quest.Steps? steps # A new table; nil for an unknown quest.
function Quest.GetSteps(questId) end

---One row of a quest's script text (the quest's own text sheet), in the game data's
---language, and the row's key, such as TEXT_LUCKTA301_03952_SAYTODO_000_220 for words
---the quest wants said. Game data holds only the journal lines and the words to say or
---type (keys with _TODO_, _SAYTODO_, _SAY_ or _SYSTEM_); dialogue rows return nil.
---API-Lib helper.
---@param questId integer Quest row ID or 16-bit quest ID.
---@param rowId integer Row of the quest's text sheet.
---@return string? text # Nil for an unknown quest, row or text sheet.
---@return string? key
function Quest.GetScriptText(questId, rowId) end

---A quest an NPC takes part in.
---@class Api.Quest.NpcQuest
---@field QuestId integer # Quest row ID.
---@field Name string
---@field Gives boolean # The NPC is the quest's issuer.
---@field Level integer # Class or job level the quest asks for.

---The quests an NPC takes part in (its ENpcBase.ENpcData), the ones it gives first.
---Static data. API-Lib helper.
---@param baseId integer ENpcBase row ID.
---@return Api.Quest.NpcQuest[] quests # A new list; empty for an unknown NPC.
function Quest.GetNpcQuests(baseId) end

---Work handle of an accepted quest, or nil. API-Lib helper.
---@param questId integer Quest row ID or 16-bit quest ID.
---@return Api.Quest.QuestWork? work
function Quest.FindQuest(questId) end

---Work handle of an accepted leve, or nil. API-Lib helper.
---@param leveId integer
---@return Api.Quest.LeveWork? work
function Quest.FindLeve(leveId) end

---Work handle of one of today's daily quests, or nil. API-Lib helper.
---@param questId integer Quest row ID or 16-bit quest ID.
---@return Api.Quest.DailyQuestWork? work
function Quest.FindDailyQuest(questId) end

---MonsterNote row ID of a hunting-log entry: key * 10000 + (rank - 1) * 10 + entry, where
---the key is the log's ClassJob or 100/200/300 for Grand Company logs. API-Lib helper.
---@param logIndex integer Native log index 0 to Quest.HuntingLogCount - 1.
---@param rank integer Starting at 1.
---@param entry integer Entry of the rank, 1 to 10 in this build.
---@return integer? rowId # nil for an unknown log index.
function Quest.GetHuntingLogRowId(logIndex, rank, entry) end

---One hunting-log target in the current rank.
---@class Api.Quest.HuntingLogTarget
---@field MonsterNoteTargetId integer
---@field BNpcNameId integer # BNpcName row ID.
---@field Needed integer
---@field Killed integer
---@field IsComplete boolean

---One hunting-log entry of the current rank, joined with MonsterNote and MonsterNoteTarget.
---@class Api.Quest.HuntingLogEntry
---@field MonsterNoteId integer
---@field Name string
---@field Rank integer # Starting at 1.
---@field IsComplete boolean
---@field Targets Api.Quest.HuntingLogTarget[]

---Entry of a hunting log's current rank with names, targets and kill counts, as a fresh
---table; nil when the log is unavailable or completed. Raises for an entry outside 1-10.
---API-Lib helper.
---@param logIndex integer Native log index 0 to Quest.HuntingLogCount - 1.
---@param entry integer Entry of the rank, 1 to 10 in this build.
---@return Api.Quest.HuntingLogEntry? entry
function Quest.GetHuntingLogEntry(logIndex, entry) end

---An enemy a hunt bill asks for.
---@class Api.Quest.HuntTarget
---@field MobHuntTargetId integer
---@field BNpcNameId integer # BNpcName row ID.
---@field Name string?
---@field Needed integer
---@field Killed integer # 0 in Quest.GetHuntOrder.
---@field TerritoryId integer? # TerritoryType row ID of the target's map.
---@field PlaceName string? # The area of that zone.
---@field FateId integer? # The FATE it appears in.

---Return the enemies of one hunt bill. API-Lib helper.
---@param orderId integer MobHuntOrder row ID, such as Api.Quest.HuntBill.TakenOrderId.
---@return Api.Quest.HuntTarget[] targets Empty for an unknown bill.
function Quest.GetHuntOrder(orderId) end

---One kind of hunt bill, a MobHuntOrderType row.
---@class Api.Quest.HuntBill
---@field TypeId integer # MobHuntOrderType row ID, from 0.
---@field IsWeekly boolean # An elite mark for the week; else a daily bill.
---@field IsUnlocked boolean # The character may take this kind.
---@field QuestId integer? # The quest that opens it; nil for none.
---@field EventItemId integer # The bill, a key item (EventItem row ID).
---@field OfferedOrderId integer? # MobHuntOrder row the hunt board offers.
---@field TakenOrderId integer? # MobHuntOrder row of the last taken bill.
---@field IsTaken boolean # The bill is carried.
---@field Targets Api.Quest.HuntTarget[] # Of the carried bill, with its kills; empty without one.

---Return every kind of hunt bill with what the board offers and the kills of
---the carried bill. Returns fresh tables; nil without a character. API-Lib helper.
---@return Api.Quest.HuntBill[]? bills
function Quest.GetHuntBills() end

---Take the hunt bill a board offers for one kind, without its window. It replaces an
---unfinished bill of the kind without the game's question. A GameGUI action. API-Lib helper.
---@param typeId integer Api.Quest.HuntBill.TypeId.
---@return boolean submitted
---@return string status Submitted, Locked, NotOffered, AlreadyCarried, NotFound for an unknown kind, Unavailable or NativeFault.
function Quest.AcceptHuntBill(typeId) end

---Discard the carried hunt bill of one kind; its kills are lost. A GameGUI action. API-Lib helper.
---@param typeId integer Api.Quest.HuntBill.TypeId.
---@return boolean submitted
---@return string status Submitted, NotCarried, NotFound for an unknown kind, Unavailable or NativeFault.
function Quest.AbandonHuntBill(typeId) end

---A duty of the Wondrous Tails journal.
---@class Api.Quest.WondrousTailsDuty
---@field OrderId integer # WeeklyBingoOrderData row ID.
---@field Name string? # The duty, or the group of duties.
---@field State string # Open, Done (its seal can be placed) or Sealed.

---The Wondrous Tails journal.
---@class Api.Quest.WondrousTails
---@field ExpiresAt integer # Unix seconds.
---@field SecondChancePoints integer
---@field SealCount integer # Placed seals, 0 to 9.
---@field Seals boolean[] # The 16 places, row by row.
---@field Duties Api.Quest.WondrousTailsDuty[] # 16.
---@field RewardIds integer[] # WeeklyBingoRewardData row IDs.

---Return the carried Wondrous Tails journal. Returns a fresh table; nil without one. API-Lib helper.
---@return Api.Quest.WondrousTails? journal
function Quest.GetWondrousTails() end

---A gear slot the week's Fashion Report asks something for.
---@class Api.Quest.FashionReportTheme
---@field Slot string # Weapon, Head, Body, Hands, Legs, Feet, Ears, Neck, Wrists, RightRing or LeftRing.
---@field ThemeId integer # FashionCheckThemeCategory row ID.
---@field Name string? # The hint, such as "Deep Freeze".

---The week's Fashion Report.
---@class Api.Quest.FashionReport
---@field ThemeId integer # FashionCheckWeeklyTheme row ID.
---@field Theme string?
---@field HighScore integer # Best score this week, 0 to 100.
---@field Remaining integer # Judgings left this week.
---@field Slots Api.Quest.FashionReportTheme[] # Only the slots with a hint.

---Return the week's Fashion Report as the server last told it; GameGUI.OpenFashionReport
---asks. Returns a fresh table; nil before that. API-Lib helper.
---@return Api.Quest.FashionReport? report
function Quest.GetFashionReport() end

---An enemy of the relic book.
---@class Api.Quest.RelicBookEnemy
---@field MonsterNoteTargetId integer
---@field BNpcNameId integer # BNpcName row ID.
---@field Name string?
---@field Needed integer
---@field Killed integer

---A dungeon, FATE or leve of the relic book.
---@class Api.Quest.RelicBookObjective
---@field Id integer # MonsterNoteTarget row ID of the dungeon's boss, Fate or Leve row ID.
---@field Name string? # The boss, FATE or leve.
---@field IsComplete boolean

---The open Trials of the Braves book of a Zodiac weapon.
---@class Api.Quest.RelicBook
---@field RelicNoteId integer # RelicNote row ID.
---@field RelicId integer # Relic row ID, the weapon.
---@field Enemies Api.Quest.RelicBookEnemy[]
---@field Dungeons Api.Quest.RelicBookObjective[]
---@field Fates Api.Quest.RelicBookObjective[]
---@field Leves Api.Quest.RelicBookObjective[]

---Return the open relic book with its progress. Returns a fresh table; nil without one. API-Lib helper.
---@return Api.Quest.RelicBook? book
function Quest.GetRelicBook() end

---The carried deciphered treasure map.
---@class Api.Quest.TreasureMap
---@field TreasureHuntRankId integer # TreasureHuntRank row ID, the kind of map.
---@field ItemId integer # The undeciphered map (Item row ID).
---@field EventItemId integer # The deciphered map, a key item (EventItem row ID).
---@field MaxPartySize integer # 1 for a solo map, 8 for a party map.
---@field SpotId integer # TreasureSpot subrow. The server tells it when the map is deciphered or opened; until then it is 0, which is also a real spot.
---@field TerritoryId integer? # TerritoryType row ID of the spot.
---@field X number? # Where the treasure is buried.
---@field Y number?
---@field Z number?

---Return the carried deciphered treasure map and where its treasure is
---buried. Open the map once after login (Decipher, general action 19) before
---trusting SpotId 0. Returns a fresh table; nil without one. API-Lib helper.
---@return Api.Quest.TreasureMap? map
function Quest.GetTreasureMap() end

---An undeciphered treasure map in the bags.
---@class Api.Quest.UndecipheredMap
---@field ItemId integer
---@field TreasureHuntRankId integer # TreasureHuntRank row ID, the kind of map.
---@field MaxPartySize integer # 1 for a solo map, 8 for a party map.
---@field ContainerType integer # InventoryType value.
---@field Slot integer # Native zero-based slot number.

---List the undeciphered treasure maps in the bags. Returns fresh tables. API-Lib helper.
---@return Api.Quest.UndecipheredMap[] maps
function Quest.GetUndecipheredMaps() end

---Decipher a treasure map from the bags without the game's windows. It takes a cast; then the
---map is a key item (Quest.GetTreasureMap) that cannot be sold. Only one can be carried.
---API-Lib helper.
---@param itemId integer The undeciphered map (Item row ID).
---@return boolean submitted
---@return string status NotFound without that map in the bags, AlreadyCarried with a deciphered one, or a status of Actions.Use.
---@raise string # When the item is no undeciphered treasure map.
function Quest.DecipherTreasureMap(itemId) end

---One objective location.
---@param index integer Tracked quest.
---@param objective integer Objective.
---@param level integer 1 to levelCount.
---@return integer? levelId # Level row ID.
---@return number? x
---@return number? y
---@return number? z
---@return number? radius
function Quest.GetTrackedQuestLevel(index, objective, level) end

---Read and change targets. Getters return the Entities handle of the object, or nil
---while the slot is empty or no character is loaded. Commands return `submitted, status`
---(Submitted, Rejected when the game refuses, Unavailable or NativeFault).
---@class Api.Target

---@type Api.Target
Target = {}

---Returns your target, or nil.
---@return Api.Entity? entity
function Target.Get() end

---Returns your soft target, or nil.
---@return Api.Entity? entity
function Target.GetSoft() end

---Returns your focus target, or nil.
---@return Api.Entity? entity
function Target.GetFocus() end

---Returns the object under the mouse, or nil.
---@return Api.Entity? entity
function Target.GetMouseOver() end

---Returns the nameplate under the mouse, or nil.
---@return Api.Entity? entity
function Target.GetMouseOverNameplate() end

---Returns the party list member under the mouse, or nil. Read from the PronounModule.
---@return Api.Entity? entity
function Target.GetPartyListMouseOver() end

---Clears your target.
---@return boolean submitted
---@return string status
function Target.Clear() end

---Sets your target. Raises for an invalid target or option.
---@param target Api.Entity|integer Entity handle or object ID.
---@param requireOnScreen? boolean Defaults to false.
---@param requireOnScreenOrLineOfSight? boolean Defaults to false.
---@return boolean submitted
---@return string status
function Target.Set(target, requireOnScreen, requireOnScreenOrLineOfSight) end

---Sets your focus target; your target stays. The game shows it in its focus target bar and
---empties it when the object leaves. Raises for an invalid target.
---@param target Api.Entity|integer Entity handle or object ID.
---@return boolean submitted
---@return string status Submitted, Rejected (not targetable now), Unavailable (no such object) or NativeFault.
function Target.SetFocus(target) end

---Clears your focus target.
---@return boolean submitted
---@return string status
function Target.ClearFocus() end

---Interacts with an object. Raises for an invalid target or option. The object becomes
---the hard target first, as with the game's own interaction input (a gathering point
---does not open otherwise). With checkLineOfSight the game interacts only with an object in view ("Cannot see
---target." otherwise). An object off screen is first brought into view: the player turns
---to it (the game's auto-face, which follows the character settings) and the standard
---camera turns toward it. That call returns false, "Turning"; call again on a later
---update. Each object gets one turn per 2 seconds; within them the interaction goes to the
---game even off screen, which then reports why. While the player jumps (also the hop off a
---mount), mounts, dismounts or changes zones the game refuses every interaction: nothing is
---sent and the call returns false, "NotReady"; call again on a later update. An event NPC,
---event object, aetheryte, gathering point or housing object is first tested with the game's
---own range check (the horizontal gap between the two hitboxes: 6 yalms, an event object 3.6
---or 2.1 plus its row's adjustment, a gathering point 3, an aetheryte 8.5; the target at most
---5 yalms above and 2 below): out of range nothing is sent and the call returns false,
---"OutOfRange"; walk closer and call again. For these objects the result also follows the
---game's own state (Player.GetInteractionState): while an event runs or starts or a list of
---events is open, the game starts nothing and the call returns false, "NotReady"; when no
---interaction is under way after the call, the game started none (it cannot see the
---target, the player flies or dives, the object offers nothing now) and the call returns
---false, "Rejected". "Submitted" then means the game started the
---interaction and Player.GetInteractionState is no longer nil. The server can still refuse
---the start ("Unable to execute action from this location"): the state returns to nil and
---no event opens. A treasure coffer and a battle NPC are tested by none of this: for them
---"Submitted" only means the request went to the game.
---@param target Api.Entity|integer Entity handle or object ID.
---@param checkLineOfSight? boolean Defaults to true.
---@return boolean submitted
---@return string status # Submitted, Rejected, Unavailable, NativeFault, Turning, NotReady or OutOfRange.
function Target.Interact(target, checkLineOfSight) end

---Whether the game's own range check lets the player interact with an object from where
---the player stands: the check Target.Interact applies first, alone. Nothing is targeted
---or sent. The check measures the horizontal gap between the two hitbox edges, not the
---distance to the object's centre (limits by kind: see Target.Interact), so use it to decide
---when a walk to an NPC or object may stop. Line of sight is not part of it.
---@param target Api.Entity|integer Entity handle or object ID.
---@return boolean? inRange # nil for an object the game does not range-test on the client (a treasure coffer, a battle NPC), and while the player or the object cannot be read.
function Target.IsInInteractRange(target) end

---Game settings.
---@class Api.System
---@field Config Api.System.Config

---@type Api.System
System = {}

---Read and change the game's SystemConfig settings. Available before login. A key is an
---option name or a 1-based position; an unknown key reads nil. Other key types raise.
---@class Api.System.Config

---@type Api.System.Config
System.Config = {}

---Reads a setting, or nil when absent or unreadable.
---@param key string|integer Setting name, or position starting at 1.
---@return number|string|nil value
function System.Config.Get(key) end

---Changes a UInt or Float setting through the game's own setter, which checks the
---setting's limits and notifies the game. true and false become 1 and 0. Raises for a
---value that is not a number or boolean.
---Not available to community addons.
---@param key string|integer Setting name, or position starting at 1.
---@param value number|boolean
---@return boolean submitted
---@return string status Submitted, Rejected (outside the limits or not a number setting), Unavailable or NativeFault.
function System.Config.Set(key, value) end

---Gets a setting entry by name or position.
---@param key string|integer Setting name, or position starting at 1.
---@return Api.ConfigEntry? entry
function System.Config.GetEntry(key) end

---Loops through settings. The index starts at 1.
---for index, entry in System.Config.Iterate() do ... end
---@return fun(): integer?, Api.ConfigEntry? iterator
function System.Config.Iterate() end

---A game setting's metadata; read and change its value with System.Config.Get and Set.
---@class Api.ConfigEntry
---@field Index integer # Position starting at 1, as used by Get, Set and Iterate.
---@field Name string? # Setting name; nil when the entry is gone.
---@field Type integer? # ConfigType value; nil when the entry is gone.
local ConfigEntry = {}

---Gets the default and range of a number setting.
---Returns nil values for other setting types.
---@return number? default
---@return number? minimum
---@return number? maximum
function ConfigEntry:GetLimits() end

---Setting types.
---@class Api.ConfigType
---@field Unused integer # 0.
---@field Category integer # 1.
---@field UInt integer # 2.
---@field Float integer # 3.
---@field String integer # 4.

---@type Api.ConfigType
ConfigType = {}

---A Windows virtual-key callback. `repeated` is true when the key was already down.
---Not called while a text field of a runtime window (an addon, MinionCore or the console) has keyboard focus.
---@alias Api.Event.Input.KeyDownCallback fun(virtualKey: integer, repeated: boolean)

---A Windows virtual-key callback. Called only after the key's KeyDown, also when a text field took focus since.
---@alias Api.Event.Input.KeyUpCallback fun(virtualKey: integer)

---A mouse-button callback for a press or double-click.
---@alias Api.Event.Input.MouseButtonDownCallback fun(button: integer, x: integer, y: integer, doubleClick: boolean)

---A mouse-button callback for a release.
---@alias Api.Event.Input.MouseButtonUpCallback fun(button: integer, x: integer, y: integer)

---A mouse-wheel callback. `delta` is the signed Windows wheel delta and `horizontal` identifies horizontal wheel messages.
---@alias Api.Event.Input.MouseWheelCallback fun(delta: integer, x: integer, y: integer, horizontal: boolean)

---An opaque selector used to subscribe to one native event.
---@class Api.Event.Selector

---@class Api.ActionEffects.HotDotTickType
---@field Heal integer # HoT tick.
---@field Damage integer # DoT tick.

---effectType values of Event.Combat and ActionEffects.IteratePending: every named
---action effect type. The game may send types that have no name here;
---they arrive as plain numbers. The Event.Combat alias that receives a type is listed
---after its value; types without an alias reach only Event.Combat.ActionEffect. The
---meaning of value is stated only where it is known.
---@class Api.ActionEffects.EffectType
---@field Miss integer # 1 (0x01). Miss.
---@field FullResist integer # 2 (0x02). Miss. Magic fully resisted, 0 damage.
---@field Damage integer # 3 (0x03). Damage. value is the amount.
---@field Heal integer # 4 (0x04). Heal. value is the amount.
---@field BlockedDamage integer # 5 (0x05). Damage. Blocked hit, value is the reduced amount.
---@field ParriedDamage integer # 6 (0x06). Damage. Parried hit, value is the reduced amount.
---@field Invulnerable integer # 7 (0x07). Miss. The target was invulnerable.
---@field NoEffectText integer # 8 (0x08). The action had no visible effect.
---@field MpLoss integer # 10 (0x0A). MP loss.
---@field MpGain integer # 11 (0x0B). HP or MP gain, for example Lucid Dreaming.
---@field ApplyStatusTarget integer # 13 (0x0D). StatusApplied. value is the Status row ID.
---@field ApplyStatusSource integer # 14 (0x0E). StatusApplied. Status on the caster; value is the Status row ID.
---@field ApplyStatusSource2 integer # 15 (0x0F). StatusApplied. Status on the caster; value is the Status row ID.
---@field LoseStatusSource integer # 16 (0x10). StatusRemoved. value is the Status row ID.
---@field LoseStatusSelf integer # 17 (0x11). StatusRemoved. value is the Status row ID.
---@field LoseStatus integer # 18 (0x12). StatusRemoved. value is the Status row ID.
---@field DoTDamage integer # 20 (0x14). StatusApplied. A DoT was applied; ticks arrive through Event.Combat.HotDot.
---@field HoTHeal integer # 21 (0x15). StatusApplied. A HoT was applied; ticks arrive through Event.Combat.HotDot.
---@field GpGain integer # 24 (0x18). GP gain.
---@field GpLoss integer # 25 (0x19). GP loss.
---@field StartActionCombo integer # 27 (0x1B). The game highlights the next combo step; value is its action ID.
---@field VfxEffect integer # 28 (0x1C). Visual effect only.
---@field Knockback integer # 31 (0x1F). The target is knocked back.
---@field PlaySound integer # 39 (0x27). Sound only.
---@field FullHeal integer # 50 (0x32). Heal.
---@field FullHeal2 integer # 51 (0x33). Heal.
---@field ThreatIncrease integer # 55 (0x37). Enmity change.
---@field Interrupt integer # 57 (0x39). Interrupt. The target's cast was interrupted.
---@field BattleLog integer # 60 (0x3C). Battle log text only.
---@field FullResistAlt integer # 65 (0x41). Miss. Same meaning as FullResist.
---@field PetHeal integer # 77 (0x4D). Heal. Heal credited to the pet's owner.

---Constant tables of Event.Combat and the effects still pending on a character.
---@class Api.ActionEffects
---@field HotDotTickType Api.ActionEffects.HotDotTickType
---@field EffectType Api.ActionEffects.EffectType
---@type Api.ActionEffects
ActionEffects = {}

---Number of effects still pending on a character: effects the game already received
---(and reported through Event.Combat) but has not applied to it yet. The game applies
---them when the action's animation hits; until then the character's HP does not show
---them. Read from the character's own incoming-effect list (up to 32 actions with 8
---effects each), once per update; it works without an Event.Combat subscription. The
---game removes an action's effects when it applies them, but keeps those it never
---applies (the caster died or despawned before its animation hit), although the
---server already changed the HP; effects first read more than 4 seconds ago are left out.
---@param target integer|Api.Entity Entity or object ID.
---@return integer? count # Nil when the object is missing or is not a player character or battle NPC.
function ActionEffects.GetPendingCount(target) end

---Use directly in a for loop to read the effects still pending on a character, for
---example to estimate HP after damage that is on its way. Values have the meaning of the
---matching Event.Combat callback arguments (value is the Status row ID for status effects).
---appliesToSource marks the part that hits the caster instead (for example a reflect).
---confirmed is true once the server confirmed the result for this character.
---for index, sourceId, actionId, value, actionType, effectType, isCritical, isDirectHit, appliesToSource, confirmed in ActionEffects.IteratePending(target) do ... end
---Finish the loop in the same update.
---@param target integer|Api.Entity Entity or object ID.
---@return fun(...): integer?, integer?, integer?, integer?, integer?, integer?, boolean?, boolean?, boolean?, boolean? iterator
function ActionEffects.IteratePending(target) end

---Input event selectors.
---Events are queued only while the matching selector has a subscriber. They are delivered later on the Lua game thread.
---The five Input event types share a queue of 256 records. New records are dropped when that queue is full.
---The coordinates are signed client-area pixels. Internally generated Input.Press and Input.ClickAt messages bypass this event capture.
---Key events stop while a text field of a runtime window has keyboard focus. Game text fields such as chat are not detected: keys typed there still arrive.
---@class Api.Event.Input
---@field KeyDown Api.Event.Selector # Callback: fun(virtualKey: integer, repeated: boolean)
---@field KeyUp Api.Event.Selector # Callback: fun(virtualKey: integer)
---@field MouseButtonDown Api.Event.Selector # Callback: fun(button: integer, x: integer, y: integer, doubleClick: boolean)
---@field MouseButtonUp Api.Event.Selector # Callback: fun(button: integer, x: integer, y: integer)
---@field MouseWheel Api.Event.Selector # Callback: fun(delta: integer, x: integer, y: integer, horizontal: boolean)

---World events are delivered after native manager refresh. Resample World for
---the complete state; FATE event IDs describe observations, not retained handles.
---Chat events report newly observed lines after history is first sampled.
---@class Api.Event.Chat
---@field NewMessage Api.Event.Selector # fun(cursor: integer, channel: integer, timestamp: integer, sourceKind: integer, targetKind: integer, sender: string, text: string, raw: string)

---@alias Api.Event.Chat.NewMessageCallback fun(cursor: integer, channel: integer, timestamp: integer, sourceKind: integer, targetKind: integer, sender: string, text: string, raw: string)
---World events. The DLL compares each update only while the matching event has a
---subscriber; the first update after subscribing sets the baseline and sends nothing.
---ContextChanged: the zone, map, duty, world or instance changes, or the zone becomes
---ready or unavailable. FATE events are keyed by Fate row ID; an unreadable list keeps
---the previous baseline.
---@class Api.Event.World
---@field ContextChanged Api.Event.Selector # fun()
---@field WeatherChanged Api.Event.Selector # fun(previousWeatherId: integer, weatherId: integer) Both are Weather row IDs; unreadable weather keeps the baseline.
---@field FateAdded Api.Event.Selector # fun(fateId: integer)
---@field FateRemoved Api.Event.Selector # fun(fateId: integer)
---@field FateStateChanged Api.Event.Selector # fun(fateId: integer, previousState: integer, state: integer)

---@alias Api.Event.World.ContextCallback fun()
---@alias Api.Event.World.WeatherCallback fun(previousWeatherId: integer, weatherId: integer)
---@alias Api.Event.World.FateCallback fun(fateId: integer)
---@alias Api.Event.World.FateStateCallback fun(fateId: integer, previousState: integer, state: integer)
---Party events. The DLL compares the roster, ready check and invitation list once per update,
---and only while the matching event has a subscriber. The first update after subscribing sets
---the baseline and sends nothing. HP, MP and position changes do not count as roster changes.
---@class Api.Event.Party
---@field RosterChanged Api.Event.Selector # fun(source: integer) source: 0 main roster, 1 replay roster, 2 cross-realm groups.
---@field ReadyCheckChanged Api.Event.Selector # fun()
---@field InvitationChanged Api.Event.Selector # fun()

---@alias Api.Event.Party.RosterCallback fun(source: integer)
---@alias Api.Event.Party.ChangeCallback fun()
---Gathering events. The DLL compares the node once per update, and only while the event
---has a subscriber; the first update after subscribing sets the baseline and sends nothing.
---A change is a session start or end, another gathering point, fewer attempts, another
---collectable slot or different slot items. Chance and yield changes do not count.
---@class Api.Event.Gathering
---@field NodeChanged Api.Event.Selector # fun()

---Fishing events, compared once per update while subscribed; the first update sets the baseline.
---@class Api.Event.Fishing
---@field StateChanged Api.Event.Selector # fun(previous: integer, state: integer) Fishing.State values; a missing rod handler is None.

---@alias Api.Event.Gathering.NodeCallback fun()
---@alias Api.Event.Fishing.StateCallback fun(previous: integer, state: integer)
---Crafting events, compared once per update while subscribed; the first update sets the baseline.
---RecipeNoteChanged: the notebook opens or closes, its list, selection or busy state changes,
---or an ingredient allocation changes. Available item counts do not count.
---SynthesisChanged: a normal, trial or quick synthesis starts or ends, or its step, condition,
---pending action or processed count changes. Window values do not count.
---@class Api.Event.Crafting
---@field RecipeNoteChanged Api.Event.Selector # fun()
---@field SynthesisChanged Api.Event.Selector # fun()

---@alias Api.Event.Crafting.ChangeCallback fun()
---Duty events. The DLL compares the previous update only while the matching event has a
---subscriber; the first update after subscribing sets the baseline and sends nothing.
---@class Api.Event.Duty
---@field QueueStateChanged Api.Event.Selector # fun(previous: integer, current: integer) ContentsFinderQueueState values.
---@field ContentChanged Api.Event.Selector # fun(previousEventId: integer, eventId: integer) Content director EventIds; 0 when none.
---@field SequenceChanged Api.Event.Selector # fun(eventId: integer, previous: integer, current: integer) Content director sequence.
---@field DeepDungeonFloorChanged Api.Event.Selector # fun(previous: integer, current: integer) 0 outside a deep dungeon.
---@field MapEffectChanged Api.Event.Selector # fun(index: integer, layoutId: integer, previousState: integer, state: integer, flags: integer, animation: integer) One call per change of a slot in the content director's MapEffect list (index as in Director:GetMapEffect). animation is the one-time animation the game played with it, 0 for none; an effect that only plays one is sent with previousState equal to state. A new content director starts a new baseline; at most 384 changes per update.
---@field CountdownStarted Api.Event.Selector # fun(seconds: number, initiatorId: integer) A pull countdown started, or restarted with more time.
---@field CountdownEnded Api.Event.Selector # fun(completed: boolean) completed is true when it ran out (less than one second was left), false when it was cancelled or restarted.

---@alias Api.Event.Duty.ChangeCallback fun(previous: integer, current: integer)
---@alias Api.Event.Duty.MapEffectCallback fun(index: integer, layoutId: integer, previousState: integer, state: integer, flags: integer, animation: integer)
---@alias Api.Event.Duty.CountdownStartedCallback fun(seconds: number, initiatorId: integer)
---@alias Api.Event.Duty.CountdownEndedCallback fun(completed: boolean)
---Entity events. Added and Removed follow the Entities list: Added fires when a new
---object record appears, Removed when its object leaves the object table. Handles for
---removed objects no longer resolve, so only the ID is passed. TargetableChanged and the
---status events compare only while subscribed, as do TransformationChanged, ModelChanged
---and TimelineChanged (characters), EventStateChanged and VisibilityChanged (every object);
---the first update after subscribing is a
---baseline, and a new object starts its own baseline. TimelineChanged fires for every
---animation change of every character near you, many per second in a town. Statuses are compared by status
---ID and source, so the same status from two sources counts twice. Each update queues at
---most 1024 entity events; the rest are dropped.
---@class Api.Event.Entities
---@field Added Api.Event.Selector # fun(objectId: integer)
---@field Removed Api.Event.Selector # fun(objectId: integer)
---@field TargetableChanged Api.Event.Selector # fun(objectId: integer, targetable: boolean)
---@field StatusGained Api.Event.Selector # fun(objectId: integer, statusId: integer, param: integer, sourceObjectId: integer) objectId has the status; sourceObjectId applied it (0 unknown).
---@field StatusLost Api.Event.Selector # fun(objectId: integer, statusId: integer)
---@field TransformationChanged Api.Event.Selector # fun(objectId: integer, previous: integer, current: integer) A character's TransformationId.
---@field ModelChanged Api.Event.Selector # fun(objectId: integer, previous: integer, current: integer) A character's ModelId.
---@field VisibilityChanged Api.Event.Selector # fun(objectId: integer, visible: boolean) An object's IsVisible.
---@field EventStateChanged Api.Event.Selector # fun(objectId: integer, previous: integer, current: integer) An object's EventState, such as an event object the duty switches.
---@field TimelineChanged Api.Event.Selector # fun(objectId: integer, slot: integer, previous: integer, current: integer) A character's timeline slot (entity:GetTimeline); 0 is "plays nothing".

---@alias Api.Event.Entities.ObjectCallback fun(objectId: integer)
---@alias Api.Event.Entities.TargetableCallback fun(objectId: integer, targetable: boolean)
---@alias Api.Event.Entities.StatusGainedCallback fun(objectId: integer, statusId: integer, param: integer, sourceObjectId: integer)
---@alias Api.Event.Entities.StatusLostCallback fun(objectId: integer, statusId: integer)
---SpellGeometry events. CastStarted and CastEnded come from the cast history the DLL keeps
---each update: a cast that disappears ends, whether it resolved or was
---interrupted. TetherChanged compares tether slots per source object; a tetherId of 0
---means the tether was removed. The first update after subscribing is a baseline. Each
---update queues at most 256 events of each group.
---VfxAdded, GroundVfxAdded and ObjectAnimationPlayed come from three optional observe-only
---hooks, copied only while one of them has a subscriber; at most 512 are kept between two
---updates. They report what the game shows, not what hits.
---MarkerAdded reports head markers (lockon VFX) the game creates on a character, such as
---stack, spread or tankbuster icons. It needs the optional CreateLockOn hook; without it the
---event never fires (logged at load). Markers are copied only while subscribed,
---so there is no baseline and markers placed before subscribing are not reported. The
---game has no removal signal; a marker lasts as long as its VFX. The hook sees the ID
---the game passes to its VFX code, so it is expected to be the plain Lockon row ID rather
---than the per-session scrambled ID in the network packet (verify live).
---@class Api.Event.SpellGeometry
---@field CastStarted Api.Event.Selector # fun(casterId: integer, actionId: integer, totalSeconds: number)
---@field CastEnded Api.Event.Selector # fun(casterId: integer, actionId: integer)
---@field TetherChanged Api.Event.Selector # fun(sourceId: integer, slot: integer, previousTetherId: integer, previousTargetId: integer, tetherId: integer, targetId: integer)
---@field MarkerAdded Api.Event.Selector # fun(objectId: integer, lockOnId: integer, mechanic: string) lockOnId is the Lockon sheet row ID; mechanic is the marker's kind as SpellGeometry.GetMechanics gives it (Kind), from its Lockon.IconName at first sight; "unknown" when nothing matches.
---@field VfxAdded Api.Event.Selector # fun(objectId: integer, otherObjectId: integer, path: string) The game created a VFX on an object; path is its .avfx resource, cut to 95 bytes. The two objects are the ones the game passed (often the same; 0 for none). Head markers come here too, as vfx/lockon/eff/.... Not reported: the hit, heal, status and combo effects of every action (vfx/common/eff/dk..., combo_...).
---@field GroundVfxAdded Api.Event.Selector # fun(path: string, x: number, y: number, z: number, sizeX: number, sizeY: number, sizeZ: number) The game created a VFX at a world position: ground effects and omens (vfx/omen/...). The size is the scale the game gave it; for an omen sizeX and sizeZ are its half width and its radius or length in yalms. Footsteps (vfx/common/eff/foot_...) are not reported.
---@field ObjectAnimationPlayed Api.Event.Selector # fun(objectId: integer, first: integer, second: integer) The server played a timeline pair on an event object.

---@alias Api.Event.SpellGeometry.CastStartedCallback fun(casterId: integer, actionId: integer, totalSeconds: number)
---@alias Api.Event.SpellGeometry.CastEndedCallback fun(casterId: integer, actionId: integer)
---@alias Api.Event.SpellGeometry.TetherCallback fun(sourceId: integer, slot: integer, previousTetherId: integer, previousTargetId: integer, tetherId: integer, targetId: integer)
---@alias Api.Event.SpellGeometry.MarkerCallback fun(objectId: integer, lockOnId: integer)
---Action events. UseRequested reports the game's own UseAction calls: hotbar and key
---presses, macros and queued actions. Actions.Use from addons is never reported. It needs
---the optional UseAction hook, only observes (it cannot block a request), copies requests
---only while subscribed and queues at most 256 per update.
---@class Api.Event.Actions
---@field UseRequested Api.Event.Selector # fun(actionType: integer, actionId: integer, targetId: integer, mode: integer, accepted: boolean) mode: 0 direct press, 1 queued action executes, 2 macro, 3 single-button combo. accepted is the game's return value.

---GameGUI events.
---@class Api.Event.GameGUI
---@field ItemMenuSelected Api.Event.Selector # fun(entryId: integer, containerType: integer, slot: integer) An entry of GameGUI.AddItemMenuEntry was chosen; it fires for the entries of every addon, after the entry's own callback. containerType is an InventoryType value and slot the native zero-based slot of the stack the menu was opened for; the stack may have moved since.
---@field ItemPriceWanted Api.Event.Selector # fun(itemId: integer) An item menu entry or tooltip line of any addon showed `{market}` for this base item ID without a fresh price (`?` or `~`). Fires on the next update, once per menu or tooltip shown. A price source fetches the price and stores it with Market.SetKnownPrice; MinionCore asks Universalis.
---@field MenuChosen Api.Event.Selector # fun(addon: string, index: integer, text: string?, value: number|string?) The player chose an entry or confirmed an input in a game window. addon is "SelectString", "SelectIconString", "CutSceneSelectString", "ContextMenu", "SelectYesno", "InputString" or "InputNumeric". index is the game's entry index from 0; SelectYesno gives 0 for Yes and 1 for No, the input windows 0. text is the chosen entry's text with the game's markup (Chat.GetPlainText cleans it), nil for SelectYesno and the input windows. value is the amount for InputNumeric, the typed text for InputString, else nil. A cancelled or closed window fires nothing, and neither do choices an addon sends itself with GameWindow:FireCallback. Fires on the next update.

---@alias Api.Event.GameGUI.ItemMenuSelectedCallback fun(entryId: integer, containerType: integer, slot: integer)
---@alias Api.Event.GameGUI.ItemPriceWantedCallback fun(itemId: integer)
---@alias Api.Event.GameGUI.MenuChosenCallback fun(addon: string, index: integer, text: string?, value: number|string?)

---@alias Api.Event.Actions.UseRequestedCallback fun(actionType: integer, actionId: integer, targetId: integer, mode: integer, accepted: boolean)
---@alias Api.Event.Duty.SequenceCallback fun(eventId: integer, previous: integer, current: integer)
---Quest events, compared once per update while subscribed.
---@class Api.Event.Quest
---@field WorkChanged Api.Event.Selector # fun(kind: integer) 0 quests, 1 leves (and leve allowances), 2 daily quests.
---@field HuntingLogChanged Api.Event.Selector # fun(index: integer) Native log index 0 to 11.

---@alias Api.Event.Quest.Callback fun(value: integer)
---Navigation events share a bounded queue of 128 notifications. Filter by your
---query's RequestId and use query properties as truth if notifications are dropped.
---@class Api.Event.Navigation
---@field PathReady Api.Event.Selector # fun(requestId: integer, status: integer, error: integer) Once per request, when the complete, smoothed result (or a failure) is published.
---@field FollowStateChanged Api.Event.Selector # fun(requestId: integer, previousState: integer, state: integer, error: integer)
---@alias Api.Event.Navigation.PathCallback fun(requestId: integer, status: integer, error: integer)
---@alias Api.Event.Navigation.FollowCallback fun(requestId: integer, previousState: integer, state: integer, error: integer)

---Combat events. They fire when the server's result for an action arrives, before the
---game applies it to the target (see ActionEffects.IteratePending). Capture runs only
---while one of these events has a subscriber; it starts on the next update after the
---first subscription, and earlier effects are not delivered. Without the game hooks of
---this build the events never fire (logged at load). Each action
---effect is delivered to ActionEffect and to the alias of its effect type: Damage
---(damage, blocked, parried), Heal (heal, full heals, pet heal), Miss (miss, resists,
---invulnerable), StatusApplied (apply status, DoT and HoT application), StatusRemoved
---or Interrupt. For status effects value is the Status row ID.
---@class Api.Event.Combat
---@field ActionEffect Api.Event.Selector # Api.Event.Combat.ActionEffectCallback
---@field Damage Api.Event.Selector
---@field Heal Api.Event.Selector
---@field Miss Api.Event.Selector
---@field StatusApplied Api.Event.Selector
---@field StatusRemoved Api.Event.Selector
---@field Interrupt Api.Event.Selector
---@field HotDot Api.Event.Selector # Api.Event.Combat.HotDotCallback

---@alias Api.Event.Combat.ActionEffectCallback fun(timestampNs: number, sourceId: integer, targetId: integer, actionId: integer, value: integer, globalSequence: integer, sourceSequence: integer, animationLock: number, actionType: integer, effectType: integer, isCritical: boolean, isDirectHit: boolean, appliesToSource: boolean) # value already includes the game's high byte for values above 65535.
---@alias Api.Event.Combat.HotDotCallback fun(timestampNs: number, sourceId: integer, targetId: integer, statusId: integer, amount: integer, tickType: integer) # tickType is an ActionEffects.HotDotTickType value.

---A native event subscription; pass it to Event.Off to disconnect it. It also becomes
---inactive when its addon unloads or its callback reports an error.
---@class Api.Event.Handle

---Native event subscription API.
---@class Api.Event
---@field Input Api.Event.Input # Input event selectors.
---@field Chat Api.Event.Chat # Chat event selectors.
---@field World Api.Event.World # World and FATE event selectors.
---@field Party Api.Event.Party # Party roster, ready-check and invitation event selectors.
---@field Gathering Api.Event.Gathering
---@field Fishing Api.Event.Fishing
---@field Crafting Api.Event.Crafting
---@field Duty Api.Event.Duty
---@field Quest Api.Event.Quest
---@field Navigation Api.Event.Navigation
---@field Combat Api.Event.Combat # Action effects and HoT/DoT ticks.
---@field Entities Api.Event.Entities # Object list, targetable and status changes.
---@field SpellGeometry Api.Event.SpellGeometry # Cast start and end, tether changes, head markers.
---@field Actions Api.Event.Actions # The game's own action requests.
---@field GameGUI Api.Event.GameGUI # Item context menu entries, missing market prices and the player's menu choices.

---@type Api.Event
Event = {}

---Subscribes a callback until it is disconnected, its addon unloads, or the callback reports an error.
---Only addon code can subscribe: called outside an addon (the developer console) or past the
---subscription limits, it returns an inactive handle and the callback never runs.
---@param selector Api.Event.Selector
---@param callback Api.Event.Input.KeyDownCallback|Api.Event.Input.KeyUpCallback|Api.Event.Input.MouseButtonDownCallback|Api.Event.Input.MouseButtonUpCallback|Api.Event.Input.MouseWheelCallback|Api.Event.World.ContextCallback|Api.Event.World.WeatherCallback|Api.Event.World.FateCallback|Api.Event.World.FateStateCallback|Api.Event.Chat.NewMessageCallback|Api.Event.Party.RosterCallback|Api.Event.Party.ChangeCallback|Api.Event.Gathering.NodeCallback|Api.Event.Fishing.StateCallback|Api.Event.Crafting.ChangeCallback|Api.Event.Duty.ChangeCallback|Api.Event.Duty.SequenceCallback|Api.Event.Quest.Callback|Api.Event.Navigation.PathCallback|Api.Event.Navigation.FollowCallback|Api.Event.Duty.MapEffectCallback|Api.Event.Duty.CountdownStartedCallback|Api.Event.Duty.CountdownEndedCallback|Api.Event.Entities.ObjectCallback|Api.Event.Entities.TargetableCallback|Api.Event.Entities.StatusGainedCallback|Api.Event.Entities.StatusLostCallback|Api.Event.SpellGeometry.CastStartedCallback|Api.Event.SpellGeometry.CastEndedCallback|Api.Event.SpellGeometry.TetherCallback|Api.Event.SpellGeometry.MarkerCallback|Api.Event.Actions.UseRequestedCallback|Api.Event.Combat.ActionEffectCallback|Api.Event.Combat.HotDotCallback|Api.Event.GameGUI.ItemMenuSelectedCallback|Api.Event.GameGUI.ItemPriceWantedCallback
---@return Api.Event.Handle handle
function Event.On(selector, callback) end

---Subscribes a callback for the next matching event only. Like Event.On, outside an addon it
---returns an inactive handle.
---@param selector Api.Event.Selector
---@param callback Api.Event.Input.KeyDownCallback|Api.Event.Input.KeyUpCallback|Api.Event.Input.MouseButtonDownCallback|Api.Event.Input.MouseButtonUpCallback|Api.Event.Input.MouseWheelCallback|Api.Event.World.ContextCallback|Api.Event.World.WeatherCallback|Api.Event.World.FateCallback|Api.Event.World.FateStateCallback|Api.Event.Chat.NewMessageCallback|Api.Event.Party.RosterCallback|Api.Event.Party.ChangeCallback|Api.Event.Gathering.NodeCallback|Api.Event.Fishing.StateCallback|Api.Event.Crafting.ChangeCallback|Api.Event.Duty.ChangeCallback|Api.Event.Duty.SequenceCallback|Api.Event.Quest.Callback|Api.Event.Navigation.PathCallback|Api.Event.Navigation.FollowCallback|Api.Event.Duty.MapEffectCallback|Api.Event.Duty.CountdownStartedCallback|Api.Event.Duty.CountdownEndedCallback|Api.Event.Entities.ObjectCallback|Api.Event.Entities.TargetableCallback|Api.Event.Entities.StatusGainedCallback|Api.Event.Entities.StatusLostCallback|Api.Event.SpellGeometry.CastStartedCallback|Api.Event.SpellGeometry.CastEndedCallback|Api.Event.SpellGeometry.TetherCallback|Api.Event.SpellGeometry.MarkerCallback|Api.Event.Actions.UseRequestedCallback|Api.Event.Combat.ActionEffectCallback|Api.Event.Combat.HotDotCallback|Api.Event.GameGUI.ItemMenuSelectedCallback|Api.Event.GameGUI.ItemPriceWantedCallback
---@return Api.Event.Handle handle
function Event.Once(selector, callback) end

---Disconnects a subscription. Calling it again has no effect.
---@param handle Api.Event.Handle
function Event.Off(handle) end

---Returns the sorted names of native events that currently have at least one subscription.
---@return string[] names
function Event.List() end

---Glyph strings for addon interface labels, taken from Font Awesome 6.
---The table is read-only at runtime. Panel buttons and toolbar icons draw these
---values directly and measure them with GUI.CalcTextSize.
---@class Api.Icons
---@field Anchor string # Anchor.
---@field ArrowsRotate string # Arrows in a circle.
---@field ArrowsSpin string # Circular arrows.
---@field ArrowsToDot string # Arrows pointing at a dot.
---@field ArrowTrendDown string # Trend going down.
---@field ArrowTrendUp string # Trend going up.
---@field Atom string # Atom.
---@field Ban string # Circle with a slash.
---@field Bandage string # Bandage.
---@field Bars string # Stacked horizontal bars.
---@field Bell string # Bell.
---@field Biohazard string # Biohazard sign.
---@field Bolt string # Lightning bolt.
---@field BoltLightning string # Lightning bolt, outlined.
---@field Bomb string # Round bomb.
---@field Book string # Closed book.
---@field BookOpen string # Open book.
---@field Brain string # Head with a brain.
---@field Bug string # Single insect.
---@field Bugs string # Several insects.
---@field Bullseye string # Target rings.
---@field Burst string # Starburst.
---@field ChartBar string # Bar chart.
---@field ChartLine string # Line chart.
---@field Check string # Check mark.
---@field Clock string # Clock face.
---@field ChevronDown string # Chevron pointing down.
---@field ChevronLeft string # Chevron pointing left.
---@field ChevronRight string # Chevron pointing right.
---@field ChevronUp string # Chevron pointing up.
---@field Circle string # Filled circle.
---@field CircleInfo string # Filled circle with an i. Same glyph as Info.
---@field CirclePause string # Filled circle with a pause mark.
---@field CirclePlay string # Filled circle with a play triangle.
---@field CircleQuestion string # Filled circle with a question mark. Same glyph as Question.
---@field CircleStop string # Filled circle with a stop square.
---@field CloudBolt string # Cloud with lightning.
---@field Code string # Angle brackets.
---@field Copy string # Two stacked pages.
---@field Compass string # Drafting compass.
---@field Crosshairs string # Crosshair reticle.
---@field Crown string # Crown.
---@field Cube string # Solid cube.
---@field Cubes string # Several cubes.
---@field Database string # Stacked database discs.
---@field Dice string # Dice.
---@field Download string # Downward arrow into a tray.
---@field Dragon string # Dragon.
---@field Droplet string # Water drop.
---@field Edit string # Pen above a square.
---@field Explosion string # Explosion.
---@field Eye string # Eye.
---@field EyeSlash string # Crossed-out eye.
---@field Feather string # Feather.
---@field FeatherPointed string # Pointed feather.
---@field FileCode string # Document with angle brackets.
---@field Fire string # Flame.
---@field FireFlameCurved string # Curved flame.
---@field Flag string # Flag.
---@field Flask string # Laboratory flask.
---@field Folder string # Closed folder.
---@field FolderOpen string # Open folder.
---@field FolderTree string # Folder tree.
---@field Gamepad string # Game controller.
---@field Gauge string # Gauge.
---@field GaugeHigh string # Gauge at high.
---@field Gavel string # Gavel.
---@field Gear string # Single cog.
---@field Gears string # Several cogs.
---@field Gem string # Gem.
---@field Hammer string # Hammer.
---@field Hand string # Open hand.
---@field HandBackFist string # Back of a fist.
---@field HandFist string # Raised fist.
---@field HandHoldingHeart string # Hand holding a heart.
---@field HandHoldingMedical string # Hand holding a medical cross.
---@field HandSparkles string # Hand with sparkles.
---@field HandsPraying string # Praying hands.
---@field Heart string # Heart.
---@field HeartCrack string # Broken heart.
---@field HeartPulse string # Heart with a pulse line.
---@field Home string # House outline. Same glyph as House.
---@field Hourglass string # Hourglass.
---@field House string # House outline.
---@field Info string # Filled circle with an i.
---@field Khanda string # Khanda (crossed blades).
---@field KitMedical string # Medical kit.
---@field Leaf string # Leaf.
---@field List string # Bulleted list.
---@field ListCheck string # List with check marks.
---@field LocationCrosshairs string # Crosshairs in a circle.
---@field Lock string # Closed padlock.
---@field Magnet string # Magnet.
---@field MagnifyingGlass string # Magnifier. Same glyph as Search.
---@field MagnifyingGlassMinus string # Magnifier with a minus.
---@field MagnifyingGlassPlus string # Magnifier with a plus.
---@field Map string # Folded map.
---@field Maximize string # Four arrows pointing out: show in a window of its own.
---@field Meteor string # Meteor.
---@field Minimize string # Four arrows pointing in: back into its place.
---@field Moon string # Crescent moon.
---@field Mountain string # Mountain.
---@field Paste string # Clipboard with a page.
---@field Pause string # Two vertical bars.
---@field Paw string # Paw print.
---@field Pen string # Nib pen.
---@field PersonRays string # Person with rays.
---@field PersonRunning string # Running person.
---@field Pills string # Pills.
---@field Play string # Play triangle.
---@field Plus string # Plus sign: add something.
---@field PowerOff string # Power symbol.
---@field PuzzlePiece string # Puzzle piece.
---@field Question string # Filled circle with a question mark.
---@field Robot string # Robot head.
---@field Rocket string # Rocket.
---@field Route string # Route with waypoints.
---@field Scroll string # Rolled scroll.
---@field Search string # Magnifier.
---@field Seedling string # Seedling.
---@field Server string # Stacked server units.
---@field Shield string # Shield.
---@field ShieldHalved string # Shield with one half filled.
---@field ShieldHeart string # Shield with a heart.
---@field Skull string # Skull.
---@field SkullCrossbones string # Skull and crossbones.
---@field Sliders string # Horizontal sliders.
---@field Snowflake string # Snowflake.
---@field Star string # Five-pointed star.
---@field StarOfLife string # Star of life.
---@field Stop string # Solid square.
---@field Stopwatch string # Stopwatch.
---@field Sun string # Sun.
---@field Syringe string # Syringe.
---@field Table string # Plain table grid.
---@field TableList string # Table grid with a list.
---@field Terminal string # Terminal prompt.
---@field Tornado string # Tornado.
---@field Trash string # Waste bin.
---@field TriangleExclamation string # Triangle with an exclamation mark. Same glyph as Warning.
---@field Upload string # Upward arrow out of a tray.
---@field User string # Single person.
---@field Users string # Several people.
---@field UserShield string # Person with a shield.
---@field WandMagic string # Wand.
---@field WandMagicSparkles string # Wand with sparkles.
---@field Warning string # Triangle with an exclamation mark.
---@field Water string # Water waves.
---@field Wind string # Wind.
---@field Wrench string # Open-ended wrench.
---@field XMark string # Cross mark.
---@type Api.Icons
Icons = {}

---Named glyph colors as 0xAARRGGBB, the format of GUI.Draw*. Chosen to read
---well on the dark UI as a glyph and as a tint; routine toggles name one as
---`color`. Read-only.
---@class Api.IconColors
---@field red integer # 0xFFE5534B
---@field orange integer # 0xFFF0883E
---@field yellow integer # 0xFFE3B341
---@field green integer # 0xFF57AB5A
---@field teal integer # 0xFF39C5BB
---@field blue integer # 0xFF539BF5
---@field purple integer # 0xFF986EE2
---@field pink integer # 0xFFE275AD
---@field gray integer # 0xFFA0A8B0
---@type Api.IconColors
IconColors = {}

---Addon-facing services available inside an addon's own environment: diagnostic
---reporting to the native views, value sharing between a protected provider
---addon and its consumers, and the account's enabled features.
---@class Api.Addon
---@type Api.Addon
Addon = {}

---Writes a diagnostic snapshot for this addon to the native diagnostics view.
---Data is a flat table of string key and string value pairs; keys are sorted
---before publication. At most 16 pairs are copied and the call returns false
---once that limit is reached.
---The snapshot is diagnostic reporting only: it never changes activation and
---never asserts success. It returns false when the data is oversized or is not
---a string pair, and when the calling closure belongs to an earlier load.
---@param stateId string Diagnostic state name.
---@param status string Diagnostic status.
---@param reason string Short reason for the status.
---@param data table<string, string> At most 16 string pairs.
---@return boolean published
function Addon.SetState(stateId, status, reason, data) end

---Records one named assertion result for this addon. A report is addon-authored
---evidence, not an independent test result.
---@param check string Name of the check.
---@param status string Result status.
---@param actual string Observed value.
---@param expected string Expected value.
---@return boolean recorded False when the addon is protected, its services are disabled, or the calling closure belongs to an earlier load.
function Addon.Report(check, status, actual, expected) end

---Publishes a bounded diagnostic message for a local addon. The message is
---addon-authored evidence, not independent verification of game behavior.
---Accepted messages are repaired to valid UTF-8, capped at 256 bytes and limited
---to 32 per 60 seconds for each addon load. Protected addon environments do not
---expose this method.
---@param level 'info'|'warn'|'error' Severity label.
---@param message string Message text.
---@return boolean recorded False for invalid input, a stale or foreign addon context, disabled services, or the rate limit.
function Addon.Log(level, message) end

---Publishes one value for another addon/product that this addon provides.
---The product id is matched case-insensitively. A second call for the same
---product returns false and keeps the first value.
---@param productId string Product UUID.
---@param value any Value to publish.
---@return boolean stored
function Addon.ShareWith(productId, value) end

---Reads the value a provider addon published for the calling addon.
---@param productId string Provider product UUID.
---@return any value Nil when the caller, the provider, or the directed value is absent.
function Addon.GetShared(productId) end

---Whether the account may use a named feature now. The server decides which
---features an account has, and the answer can change while the game runs (a
---trial or an event ends), so check when a run starts, not once at load.
---Developer accounts have every well-formed name on.
---Read-only; no addon or agent can change it.
---```lua
---if Addon.HasFeature("duties") then
---    -- register the duty runner
---end
---```
---@param featureId string Feature name, one per MinionCore panel module, such as `quests`, `duties` or `level-up`: 1 to 32 bytes of a-z, 0-9 and `-`.
---@return boolean enabled False for an unknown, locked, ended or non-string name.
function Addon.HasFeature(featureId) end

---How a named feature stands for this account, as the server decided it; it can change while the game runs.
---@param featureId string Feature name, as for `Addon.HasFeature`.
---@return 'on'|'premium'|'off' state `on` exactly when `Addon.HasFeature` is true; `premium` for a Premium feature the account does not own or whose end has passed, and for a trial feature while its game account is not the one logged in; `off` for a feature that is off for everyone, an unknown or a non-string name.
function Addon.FeatureState(featureId) end

---Seconds until the Premium trial ends, rounded up: the shortest end of the
---features that are on only for the game account the trial was started with,
---while that account is logged in. A trial binds to one game account; on
---another account, in the lobby or on the title screen its features read
---`premium`.
---```lua
---local seconds = Addon.TrialEndsIn()
---if seconds then
---    GUI.Text(string.format("Trial: %d days left", math.ceil(seconds / 86400)))
---end
---```
---@return integer? seconds Nil when no trial feature is on now.
function Addon.TrialEndsIn() end

---Seconds until an enabled feature switches off, rounded up.
---@param featureId string Feature name, as for `Addon.HasFeature`.
---@return integer? seconds Nil when the feature is off or has no known end (also a developer account's unlisted feature).
function Addon.FeatureEndsIn(featureId) end

---Basic logging helpers. Each one formats its arguments, writes one line to the
---addon log at the matching level, and returns the formatted text.
---Arguments are dumped by value; table depth is bounded.
---@param ... any Values to format and write.
---@return string text The line that was written.
function log(...) end

---Writes one line at warning level.
---@param ... any Values to format and write.
---@return string text The line that was written.
function warn(...) end

---Writes one line at error level.
---@param ... any Values to format and write.
---@return string text The line that was written.
function err(...) end

---Writes one line at debug level.
---@param ... any Values to format and write.
---@return string text The line that was written.
function dbg(...) end

---A three-component float vector used by game-facing APIs.
---Construct empty for (0, 0, 0) or with x, y, z.
---@class Api.Vector3f
---@field x number
---@field y number
---@field z number
---@type Api.Vector3f
Vector3f = {}

---This launch, clocks, interface size and the Lua host lifecycle.
---@class Api.Core
---@field FontSizes Api.FontSizes # Accepted font sizes for SetFontSize.
Core = {}

---Returns the launcher locale, such as `en-US`.
---This keeps distinctions the in-game profile language combines, such as
---`zh-CN` and `zh-TW`. Returns nil when the launcher identity is unavailable.
---@return string? locale
function Core.GetLauncherLocale() end

---Returns the name of the addon whose code runs, as the host loaded it (assigning _ADDON does
---not change it), or nil outside an addon (the developer console).
---@return string? name
function Core.GetAddonName() end

---Returns the identifier of this running game process, or nil when absent.
---Each game launch gets a new one, so do not use it as a saved key; use
---Core.GetGameAccountId for data that belongs to an account.
---@return string? instanceId
function Core.GetInstanceId() end

---Returns the identifier of the launcher account card this game was started
---from. It stays the same across launches, so it suits saved data per account.
---Nil when the game was not started from an account card.
---@return string? gameAccountId
function Core.GetGameAccountId() end

---Returns why the launcher started this runtime: `manual` (the player or an
---agent launched the game or attached Minion), `reconnect` (the launcher
---attached Minion again by itself after a lost server connection) or
---`game_restart` (the launcher started the game again by itself after it
---closed unexpectedly). `unknown` when the launcher does not say. It stays the
---same across Lua reloads until the next start. For information only, such as
---continuing interrupted work; no permission depends on it.
---@return "manual"|"reconnect"|"game_restart"|"unknown" reason
function Core.GetStartReason() end

---Returns the game client region: `euna` (Global), `cn`, `kr` or `tw`.
---Regions can run different game versions, so values that change between
---game updates, such as window callback numbers, may differ by region.
---@return string region
function Core.GetGameRegion() end

---Wall-clock milliseconds since the Unix epoch. Use Core.MonotonicNow for
---durations and deadlines; this value follows system clock changes.
---@return integer milliseconds
function Core.Now() end

---The PC's local calendar date and time, as Core.GetLocalTime returns it.
---@class Api.LocalTime
---@field year integer
---@field month integer # 1 to 12.
---@field day integer # 1 to 31.
---@field hour integer # 0 to 23.
---@field minute integer # 0 to 59.
---@field second integer # 0 to 60; 60 only for a leap second.
---@field weekday integer # 1 Monday to 7 Sunday.

---Returns the PC's local date and time for a Unix time, such as a file's
---`modified` time in Routines.List. Lua has no os table; use this for dates
---shown to the player. Returns a new table on every call.
---@param unixSeconds? integer Seconds since the Unix epoch, 0 to 32535215999. Default: now.
---@return Api.LocalTime? time Nil when Windows cannot convert the time.
function Core.GetLocalTime(unixSeconds) end

---Host uptime in milliseconds, unaffected by system clock changes. This is not
---game time. Use it for timeouts, refresh cadence and per-frame time budgets;
---it advances every millisecond. Also available as the global MonotonicNow.
---@return integer milliseconds
function Core.MonotonicNow() end

---Same function as Core.MonotonicNow, kept global because most addon loops use it.
---@return integer milliseconds
function MonotonicNow() end

---Returns the active profile's UI font size in pixels.
---@return number pixels
function Core.GetFontSize() end

---The Profile Manager's cutscene choice (General > Cutscenes): "Never", "WhileRunning"
---(while a bot mode runs; MinionCore leaves out Assist and Combat only) or "Always".
---MinionCore skips cutscenes by it with Cutscene.Skip.
---@return "Never"|"WhileRunning"|"Always" choice
function Core.GetCutsceneSkip() end

---Sets the active profile's UI font size. The change applies to the running
---client and is stored in the profile.
---Returns false when there is no active profile or the size is outside the
---range listed in Core.FontSizes.
---Not available to community addons.
---@param fontSize number Requested size in pixels.
---@return boolean accepted
function Core.SetFontSize(fontSize) end

---Returns the interface scale factor currently applied to addon windows.
---Returns 1.0 when the render client is unavailable.
---@return number scale
function Core.GetUiScale() end

---Requests a full Lua reload. The request affects every loaded addon, and the
---call returns before the reload happens.
---Not available to community addons.
---@return nil
function Core.ReloadLua() end

---Requests a client unload. The call returns before the unload happens.
---Not available to community addons.
---@return nil
function Core.UnloadClient() end

---Tells the launcher which game error dialog is open. When the game closes,
---the launcher shows the last code on its account (1015: server maintenance).
---MinionCore's login reports every code it reads.
---@param code integer Error number shown in the dialog; 0 when none is open. 0 to 999999; raises otherwise.
---@return nil
function Core.SetGameError(code) end

---Opens a page of the FFXIVMinion website in the player's browser, such as
---the store from a "Get Premium" button. The runtime builds the address; at
---most one page opens per 5 seconds across all addons.
---@param page 'store'|'account' Website page; raises for any other value.
---@return boolean opened False within 5 seconds of the last open or when the browser cannot start.
function Core.OpenWebsite(page) end

-- Addon lifecycle callbacks. An addon defines these as globals in its own
-- environment; the runtime calls them on the Lua game thread. A callback that
-- raises disables the addon and reports the error on the Addons page.

---Called once after all of the addon's files ran.
function OnLoad() end

---Called every update after the API caches, native events and the active combat
---routine, also while the game is minimized or the GUI is hidden; read game state
---and run logic here.
function OnUpdate() end

---Called right after OnUpdate, inside the ImGui frame, in updates that are drawn;
---draw windows here. Skipped while the game is minimized or the GUI is hidden, so
---keep logic and timers in OnUpdate.
function OnRender() end

---Called once before the addon stops, on unload, reload or failure. Native
---resources the addon owns (events, scripted areas, overlay shapes, alerts,
---routines, sidebar panels, databases, navigation) are released after it returns.
---A mode the addon runs is stopped when the addon unregisters it here.
---@param reason "runtime_unload"|"lua_reload"|"addon_unload"|"addon_reload"|"disabled"|"load_failed" # `runtime_unload`: Minion leaves the game (any unload of the runtime, also after a lost connection; Core.GetStartReason of the next runtime tells an automatic re-attach). `lua_reload`: every addon reloads. `addon_unload`, `addon_reload`, `disabled`: this addon alone.
function OnUnload(reason) end

---This addon's name from its module.def. Set before the first file runs. A convenience for
---the addon's own code: assigning it changes only this global, never whom the host treats as
---the owner of events, sidebar panels or registrations.
---@type string
_ADDON = ""

---Runs one more Lua file of this addon, at most once per load: a later call for
---the same file returns true without running it again. The path is relative to
---the addon folder; ".lua" is added when missing. The file defines its globals
---in this addon's environment, so require returns a boolean, never a module
---value. It never loads another addon's files. Raises for an unsafe path (absolute or "..").
---@param path string Such as "helpers/format".
---@return boolean loaded False when the file is missing or failed to run.
function require(path) end

-- ============================================================================
-- Writing an addon: worked examples
-- ============================================================================
--
-- An addon is a folder in LuaMods/ with a module.def and the Lua files it
-- lists. The files run in the listed order in the addon's own environment, then
-- OnLoad runs. Every group of this file and of FFXIVMinion.GUI.d.lua is global
-- there. Load and reload a local addon from the Addons page; its log() lines
-- show in the console and Addon.Log reaches the launcher's agent tools.
-- API-Explorer (LuaMods/API-Explorer) is readable source with a runnable
-- example for most functions; its README.md shows how to find one. Whole
-- example addons to copy are in examples/ beside this file (MinimalAddon,
-- SidePanelExample, BotModeExample).
--
-- A MINIMAL ADDON (LuaMods/HelloMinion/module.def)
--   [Module]
--   Name=HelloMinion
--   Version=1.0.0
--   Files=main.lua
--
-- LuaMods/HelloMinion/main.lua:
--   -- Globals of these files live in this addon's own environment; other addons
--   -- never see them, and they see no other addon's globals.
--   local lastReport = 0
--
--   function OnLoad()
--       -- Once, after every file of Files= ran: register panels, events and modes here.
--       log("Loaded " .. _ADDON)
--   end
--
--   function OnUpdate()
--       -- Every update, also while the game is minimized: read state, decide, act.
--       -- Keep it cheap and allocation-free; throttle work with MonotonicNow.
--       local now = MonotonicNow()
--       if now - lastReport < 5000 then
--           return
--       end
--       lastReport = now
--       local player = Entities.GetPlayer()
--       local x, y, z
--       if player then
--           x, y, z = player:GetPosition()
--       end
--       if x then
--           log(string.format("Player at %.1f, %.1f, %.1f", x, y, z))
--       end
--   end
--
--   function OnRender()
--       -- Only in drawn updates, inside the ImGui frame: draw windows, decide nothing.
--   end
--
--   function OnUnload(reason)
--       -- Once before the addon stops ("addon_reload", "lua_reload", "disabled" ...).
--       -- Events, panels, databases and navigation it owns are released after this returns.
--       log("Unloading " .. _ADDON .. ": " .. reason)
--   end
--
-- SETTINGS THAT SURVIVE RELOADS (settings.lua, listed before main.lua in Files=)
--   -- settings.lua: a small key/value store in this addon's own database. Read it
--   -- once in OnLoad and write only when a value changes, never every update.
--   Settings = {}
--
--   local database
--
--   function Settings.Open()
--       database = LocalDB.Open("settings")
--       database:Execute("CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
--   end
--
--   -- Values are stored as text; booleans as "true" or "false".
--   function Settings.Get(key, default)
--       local statement = database:Prepare("SELECT value FROM settings WHERE key = ?")
--       statement:Bind(1, key)
--       local value = default
--       if statement:Step() then
--           value = statement:GetValue(1)
--       end
--       statement:Close()
--       return value
--   end
--
--   function Settings.Set(key, value)
--       database:Execute("INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)", key, tostring(value))
--   end
--
--   Settings.Open() in OnLoad; Settings.Get("showPosition", "true") == "true"
--   reads a boolean, Settings.Set("showPosition", value) writes it. The
--   database belongs to this addon; LocalDB.Open(name, true) encrypts it for
--   the Windows user.
--
-- EVENTS
--   local chatHandle
--
--   function OnLoad()
--       -- Event.On returns a handle; the subscription ends with Event.Off, when the
--       -- addon unloads, or when the callback raises an error.
--       Event.On(Event.World.ContextChanged, function()
--           local context = World.GetContext()
--           log("Now in territory " .. tostring(context and context.TerritoryTypeId))
--       end)
--       chatHandle = Event.On(Event.Chat.NewMessage, function(cursor, channel, timestamp, sourceKind, targetKind, sender, text)
--           if text:find("stop listening", 1, true) then
--               Event.Off(chatHandle)
--           end
--       end)
--       -- Event.Once runs for the next matching event only.
--       Event.Once(Event.Input.KeyDown, function(virtualKey, repeated)
--           log("First key pressed: " .. virtualKey)
--       end)
--   end
--
-- MOVING: A POINT IN THIS ZONE, OR ANOTHER ZONE
--   -- Walk to a point in the current zone, or travel to another zone, from OnUpdate.
--   local walk            -- Api.Navigation.Controller while walking
--   local journey         -- Api.Travel.Journey while travelling
--
--   -- A point in this zone: a navigation controller plans, walks, waits and re-plans.
--   function WalkTo(x, y, z)
--       walk = walk or Navigation.CreateController({ TimeoutMs = 120000 })
--       if not walk then
--           return false            -- 16 queries per addon are in use; try later
--       end
--       walk:NavigateTo(x, y, z)
--       return true
--   end
--
--   -- Another zone (or a far point): a journey takes teleports, aethernet, exits and NPCs.
--   function TravelTo(territoryId, x, y, z)
--       if not journey then
--           local controller = Navigation.CreateController()
--           if not controller then
--               return false
--           end
--           journey = Travel.CreateJourney({ Controller = controller, PauseInCombat = true })
--       end
--       local started, reason = journey:Start({ TerritoryId = territoryId, X = x, Y = y, Z = z, Radius = 3 })
--       if not started then
--           log("Travel not started: " .. tostring(reason))
--       end
--       return started
--   end
--
--   function StopMoving()
--       if walk then walk:Stop() end
--       if journey then journey:Stop() end
--   end
--
--   function OnUpdate()
--       if walk and walk:IsActive() then
--           local state, reason = walk:Update()
--           if state == "Arrived" then
--               log("Arrived")
--           elseif state == "Failed" then
--               log("Walk failed: " .. tostring(reason))   -- Timeout, Stuck, Unavailable ...
--           end
--       end
--       -- The travel graph builds in slices of a few milliseconds; a journey
--       -- needs it Ready, so build it while one waits.
--       if journey and journey:IsActive() and Travel.PrepareRoutes(4) == "Ready" then
--           local status, reason = journey:Update()
--           if status == "Arrived" then
--               log("Journey arrived")
--           elseif status == "Failed" then
--               log("Journey failed: " .. tostring(reason))
--           end
--       end
--   end
--
--   function OnUnload()
--       StopMoving()              -- dropping the objects does not stop native movement
--   end
--
--   Positions are world coordinates in yalms (Entities.GetPlayer():GetPosition()).
--   Travel.FindRoute finds a route without moving; Travel.CreateJourney explains
--   attunement, mounts, flight and the failure reasons.
--
-- A WINDOW IN THE SIDEBAR: "A SIDEBAR PANEL" in FFXIVMinion.GUI.d.lua.
-- A BOT MODE OR COMBAT ROUTINE: "MinionCore: building bot modes and combat
-- routines" below.
-- ============================================================================

---Font size limits and the default applied when no profile is available.
---@class Api.FontSizes
---@field Minimum number Smallest accepted size in pixels. Always 10.
---@field Maximum number Largest accepted size in pixels. Always 32.
---@field Default number Size used when there is no active profile. Always 16.

---Profile language access.
---@class Api.Lang
---@field Get fun(): string # Returns the active profile's language code, or `en` when there is no profile.
---@field Set fun(language: string): boolean # Sets the active profile's language (letters, digits, dashes or underscores); false when invalid or when there is no profile. Not available to community addons.
---@field GetText fun(key: string): string? # Native UI translation of `key` in the active language (Data/Locale/<code>.txt), or nil. English is never in a table: keep it at the call site as the fallback.
---@type Api.Lang
Lang = {}

---The auto login choice of this game account. Row IDs are 0 when not chosen.
---@class Api.Profile.LoginChoice
---@field Enabled boolean # Log in automatically.
---@field DataCenterId integer # WorldDCGroupType row ID.
---@field WorldId integer # World row ID.
---@field CharacterName string # Empty when not chosen.
---@field HomeWorldId integer # World row ID of the character's home world.

---Auto login choice, saved in the active profile for each game account, so
---accounts that share a profile keep their own choice.
---@class Api.Profile.Login
---@field Get fun(): Api.Profile.LoginChoice # A new table with the saved choice.
---@field Set fun(choice: Api.Profile.LoginChoice): boolean # Replace the choice; missing fields become 0, "" or false. False when it cannot be saved; raises for invalid values (row IDs 0 to 65535, a name up to 32 bytes). Not available to community addons.

---One sell filter: a carried stack matches when every condition holds.
---@class Api.Profile.InventoryFilter
---@field Enabled boolean # Default true.
---@field Category integer # ItemUICategory row ID; 0 any item, -1 any gear (an item with an EquipSlotCategory), -2 any furniture (furnishings, tables, tabletop, wall-mounted, rugs, paintings, outdoor furnishings and the house's exterior and interior parts), -3 gil treasure (ItemSortCategory 54: items exchangeable for gil, such as Allagan Pieces and salvaged jewelry), -4 obtained unlocks (Inventory.IsItemObtained is true: a duplicate the character cannot learn again). Default 0.
---@field Level "any"|"below"|"upto"|"superseded" # Item level: any; below my job levels (gear below the level of every job that can wear it, counting the current job and jobs at level 10 or above, and every copy of a gear piece past one, past two for a ring, the armoury chest's kept first; other items below my highest crafter or gatherer level); up to MaxItemLevel; superseded (gear only: gear no played job needs, the current job and jobs at level 10 or above; per job and slot, compared with the worn and carried pieces, only its best piece it can wear now and its best piece within 5 levels above its own stay, two for rings, ranked by item level then HQ; a combat job counts only pieces with its main attribute or none and no crafting or gathering stats; KeepHQ does not protect what it catches). Default "below".
---@field MaxItemLevel integer # Highest Item.LevelItem with Level "upto", 1 to 9999.
---@field MaxRarity integer # Highest Item.Rarity (included): 1 common, 2 uncommon, 3 rare, 4 relic; 0 any. Default 2.
---@field Source "any"|"gathered"|"crafted"|"other" # From a gathering point or fishing hole, from a recipe, or neither. Default "any".
---@field Outcome "best"|"keep"|"vendor"|"market" # What happens to the stacks it catches: keep; sell where it earns more (MarketMinGil decides); always a vendor; always the market. Default "best".
---@field Unique boolean # Also catches unique items (Item.IsUnique), which other filters leave alone; treasure maps are unique too. Default false.
---@field Name string # The player's name for it, up to 48 bytes; line breaks are dropped. Default "" (the Profile Manager shows the conditions).

---The Profile Manager's Inventory page: what bot modes sell when the bags or an armoury
---chest compartment fill. Always kept, whatever the filters say: items in a gear set,
---items with materia, collectables and hand-ins of quests not completed yet (a Quest
---row's RITEM script arguments). Unique items (treasure maps among them) sell only by
---the item's VendorItems or MarketItems entry or a filter with Unique. A hidden
---gathering item (GatheringItem.IsHidden, nearly all seeds and soil) sells only by a
---filter naming its ItemUICategory. Untradable items sell to vendors. Selling needs a
---vendor price.
---@class Api.Profile.InventorySettings
---@field ActBelow integer # Sell when fewer free bag slots than this are left (or an armoury chest compartment is full), 0 to 140; a gil shop open for a purchase takes the sold stacks whatever is free. Default 3.
---@field KeepHQ boolean # The filters leave HQ stacks alone, except gear a "superseded" filter catches; an item's Vendor or Market choice still sells them. Default true.
---@field KeepSpiritbond boolean # The filters leave fully spiritbonded gear alone; an item's Vendor or Market choice still sells it. Default true.
---@field KeepMaterials boolean # Crafting materials (a recipe's ingredient) move to the saddlebags while they have room when the bags need it (a disposal's Store), whether a filter takes them or not, and are listed once their pile beats the vendor by MarketMinGil. Default true.
---@field EatFood boolean # Bot modes eat carried food while not Well Fed (Inventory.FindFood; Keep items are not eaten). Default true.
---@field UseItems boolean # Bot modes learn unlock items, unpack gear sets, open random-prize, job quest armor and quest gear coffers and use AlwaysUse items (Inventory.FindItemToUse, leaving ActBelow bag slots free; Keep items are not used unless on AlwaysUse). Default true.
---@field WearBestGear boolean # Bot modes put on the game's recommended gear (Player.EquipRecommendedGear) after a level up and every 30 minutes. Default true.
---@field MarketMinGil integer # An item a filter with Outcome "best" sells is kept for the market board (the saddlebags, then the retainers' market) when its sold bag stacks together fetch at least this much more there, after 5% tax, than the vendor pays, 0 to 99999999; 0 always vendors. Default 1000.
---@field KeepGil integer # Bot modes buy from vendors and the market board only while at least this much gil stays, 0 to 999999999; repairs and a class's missing main-hand tool still happen below it. Default 50000.
---@field MarketItems integer[] # With AlwaysSell: the items whose choice is Market; at most 1000.
---@field VendorItems integer[] # With AlwaysSell: the items whose choice is Vendor; at most 1000.
---@field Filters Api.Profile.InventoryFilter[] # At most 32; the first enabled one that matches decides by its Outcome. Missing: the defaults, all enabled: any gear superseded up to rare, gil treasure and obtained unlocks of any rarity, then any furniture, Dye and Gardening at any level up to uncommon.
---@field Keep integer[] # Item row IDs never sold, at most 1000. Missing: Dark Matter grades 1 to 8, Gysahl Greens and Phoenix Down.
---@field AlwaysSell integer[] # Item row IDs always sold (protected items excepted), at most 1000: the Vendor and Market choices.
---@field AlwaysUse integer[] # Item row IDs bot modes use while carried with UseItems on, and never sell; at most 1000. Default empty.

---Bag room settings of the active profile, shared by every character that uses it. The item lists (Keep, AlwaysSell,
---AlwaysUse, MarketItems, VendorItems) hold one choice per item (Inventory.GetItemChoice); Set normalizes an item named
---twice (Keep over Use over a sale; AlwaysSell alone sells at a vendor). They are shared by every profile and game account;
---a change shows in other running games within a few seconds.
---@class Api.Profile.Inventory
---@field Get fun(): Api.Profile.InventorySettings # A new table with the saved settings.
---@field Set fun(settings: Api.Profile.InventorySettings): boolean # Replace the settings; missing fields take their defaults, a given Filters or Keep list replaces the defaults. False when they cannot be saved; raises for invalid values. Not available to community addons.

---The Profile Manager's General > Reactions settings, shared by every character on the profile. MinionCore's automated reactions and fight guide read them in every mode.
---@class Api.Profile.ReactionSettings
---@field HealBelow integer # Ask the combat routine for a self heal below this HP, percent of max HP, 1 to 95. Default 75.
---@field MitigateBelow integer # Ask the combat routine for mitigation below this HP, percent of max HP, 1 to 95; known enemy casts such as tank busters are answered at any HP. Default 65.
---@field GoSound boolean # Play a sound when the fight guide says "Go now". Default false.
---@field DutySupportNoKnockback boolean # MinionCore turns Modifications.SetNoKnockback on while a mode runs in a duty with NPC companions and no other players (Duty Support, Trust). Default true.

---Reaction settings of the active profile.
---@class Api.Profile.Reactions
---@field Get fun(): Api.Profile.ReactionSettings # A new table with the saved settings.
---@field Set fun(settings: Api.Profile.ReactionSettings): boolean # Replace the settings; missing fields take their defaults. False when they cannot be saved; raises for invalid values. Not available to community addons.

---Settings stored in the active profile.
---@class Api.Profile
---@field Login Api.Profile.Login
---@field Inventory Api.Profile.Inventory
---@field Reactions Api.Profile.Reactions
---@type Api.Profile
Profile = {}


---@class Api.NavigationStatus
---@field Invalid 0
---@field Complete 1
---@field Partial 2
---@field Failed 3
---@type Api.NavigationStatus
NavigationStatus = {}

---@class Api.NavigationError
---@field None 0
---@field NoMap 1
---@field MapBusy 2 # The map cannot be used now: it loads, is built or rebuilds its connections (Navigation.GetState's building and rebuilding), is still the previous zone's after a zone change, or the start lies in or is walled in by a duty obstacle that is switched on (an opening barrier), or lies off the mesh while the game moves the player (GimmickJump, BeingMoved, ClientPath). Ask again once it is ready; no route was searched, or none started there.
---@field StartNotOnNavMesh 3 # No walkable surface and no air or underwater waypoint near the start on a usable map.
---@field EndNotOnNavMesh 4
---@field NoPathFound 5
---@field PathTooLong 6
---@field Unreachable 7
---@field OutOfBounds 8
---@field InvalidFilter 9
---@field Cancelled 10
---@field MapChanged 11
---@field Stuck 12 # FollowError of a Failed follow: the player stayed stuck at one spot after the jumps, escape moves, dismount and side jumps. The spot is avoided for the query's next routes and an alert says where; do not retry the same route at once.
---@type Api.NavigationError
NavigationError = {}

---@class Api.NavigationFollowState
---@field Idle 0
---@field Following 1
---@field WaitingForMode 2
---@field RepathRequired 3
---@field Arrived 4
---@field Stuck 5
---@field Failed 6
---@field PartialEnd 7
---@type Api.NavigationFollowState
NavigationFollowState = {}

---@class Api.NavigationMode
---@field Walk 1
---@field Fly 2
---@field Swim 4
---@field Dive 8
---@field OffMesh 16
---@type Api.NavigationMode
NavigationMode = {}

---Actions stored on off-mesh link directions.
---@class Api.NavigationTraversalType
---@field Walk 0
---@field Jump 1
---@field Drop 2
---@field Interact 3
---@field Teleport 4
---@field Fly 5
---@field Swim 6
---@field Dive 7
---@type Api.NavigationTraversalType
NavigationTraversalType = {}

---@class Api.NavigationTraversalResult
---@field InProgress 0
---@field Complete 1
---@field Failed 2
---@type Api.NavigationTraversalResult
NavigationTraversalResult = {}

---@class Api.NavigationLinkDirection
---@field AToB 0
---@field BToA 1
---@type Api.NavigationLinkDirection
NavigationLinkDirection = {}

---Called on the game thread while traversing the configured action. Coordinates
---are source/target for this direction, in yalms. Return a NavigationTraversalResult.
---starting is true only on the first call. targetDataId/tag are the editor-authored
---action target and label (0/empty when unspecified). Keep each call short; do not yield.
---@alias Api.Navigation.TraversalHandler fun(linkId: integer, direction: integer, starting: boolean, sourceX: number, sourceY: number, sourceZ: number, targetX: number, targetY: number, targetZ: number, targetDataId: integer, tag: string): integer

---@alias Api.Navigation.ControllerState "Idle"|"Waiting"|"Planning"|"Following"|"WaitingForMode"|"Arrived"|"Failed"|"Cancelled"

---@class Api.Navigation.ControllerOptions
---@field TimeoutMs? number # Whole journey deadline including waits/retries. Default 60000; range 1..3600000.
---@field RetryDelayMs? number # Minimum delay between attempts. Default 500; range 1..60000.
---@field MaxRepaths? integer # Extra plans after Stuck, RepathRequired, MapChanged or follow contention. Default 2; range 0..10.

---An addon-owned Lua policy object. Native C++ still drives each movement tick.
---Call Update from OnUpdate, even while Waiting. Dropping the object or ceasing
---Update calls does not stop native movement; call Stop. Addon unload cancels it.
---No callbacks or event subscriptions are created. Controllers do not share state.
---@class Api.Navigation.Controller
local NavigationController = {}

---Navigate to coordinates in the current territory. Starts immediately when possible.
---A new destination while this controller's route is Following keeps the player
---walking: the query retargets (see Query:NavigateTo) and the state stays Following.
---While that retarget is still planned, newer destinations wait for it and only the
---newest is sent next (by NavigateTo or Update); the earlier one's arrival does not end the walk.
---Otherwise replacing a destination cancels this controller's preceding request.
---Repeating an active destination updates its state without restarting its search or
---deadline. A new destination restarts the deadline and the re-plan count (a waiting one when it is sent).
---Unavailable player/movement ownership and missing/busy meshes wait until timeout.
---A missing territory rejects the destination; later territory loss/change fails it.
---@param x number World coordinate, in yalms.
---@param y number Vertical world coordinate, in yalms.
---@param z number World coordinate, in yalms.
---@return boolean active # Whether this controller still has work; not proof of arrival.
---@return Api.Navigation.ControllerState state
function NavigationController:NavigateTo(x, y, z) end

---Advance waits/retries and inspect native progress. Uses MonotonicNow internally.
---Lua recovery replans a bounded number of times after native recovery fails.
---Native movement handles supported links, bounded local recovery and mounting
---a usable company chocobo for flight. Addon-specific interactions remain the
---addon's responsibility.
---WaitingForMode exposes a required mode through GetQuery():GetFollowProgress().
---Native cancellation/replacement is terminal; the controller does not reclaim it.
---@return Api.Navigation.ControllerState state
---@return string? reason # Native error name, Unavailable, Timeout, Stuck, RepathRequired, PartialEnd, FollowFailed, or Replaced; nil while progressing/arrived.
function NavigationController:Update() end

---Cancel this controller's query. Navigation.Stop only stops the separate default request.
---@return Api.Navigation.ControllerState state
---@return string reason
function NavigationController:Stop() end

---Read the last observed state without advancing the policy.
---@return Api.Navigation.ControllerState state
---@return string? reason
function NavigationController:GetState() end

---True while the controller has work (waiting, planning or following); false once it is idle, arrived, failed or cancelled.
---@return boolean active
function NavigationController:IsActive() end

---Advanced access to the owned native query. Configure filters/arrival radius before
---NavigateTo or after Stop. Do not mutate filters during movement. Starting another
---request on this query relinquishes automatic policy at the next Update.
---@return Api.Navigation.Query query
function NavigationController:GetQuery() end

---SQLite column types returned by DatabaseStatement:GetColumnType.
---@class Api.DatabaseColumnType
---@field Integer integer
---@field Float integer
---@field Text integer
---@field Blob integer
---@field Null integer
---@type Api.DatabaseColumnType
DatabaseColumnType = {}

---Addon-owned SQLite storage. Each addon sees its own databases under the launcher
---directory; names are 1 to 64 letters, digits, underscores or hyphens. An addon can
---open at most 8 databases. Every call raises on an SQLite error or invalid argument.
---@class Api.LocalDB
---@type Api.LocalDB
LocalDB = {}

---Opens or creates one database of this addon. An encrypted database keeps its key
---protected for the current Windows user and must always be opened as encrypted.
---@param name string Database name, 1 to 64 letters, digits, underscores or hyphens; no Windows device name such as CON, NUL or COM1.
---@param encrypted? boolean Default false.
---@return Api.AddonDatabase database
function LocalDB.Open(name, encrypted) end

---One open addon database. Calls on a closed database raise.
---@class Api.AddonDatabase
---@field IsOpen boolean
local AddonDatabase = {}

---Prepares one SQL statement (at most 64 open statements per database).
---@param sql string Exactly one statement, up to 65536 bytes.
---@return Api.DatabaseStatement statement
function AddonDatabase:Prepare(sql) end

---Runs one statement that returns no rows. Arguments bind to its parameters in order.
---@param sql string
---@param ... nil|boolean|number|string Exactly one value per parameter.
---@return integer changes Rows changed.
function AddonDatabase:Execute(sql, ...) end

---Starts an immediate transaction.
function AddonDatabase:Begin() end
---Commits the transaction Begin started. Raises on an SQL error or without one.
function AddonDatabase:Commit() end
---Discards the transaction Begin started. Raises on an SQL error or without one.
function AddonDatabase:Rollback() end

---@return string rowId Last inserted row ID as exact decimal text.
function AddonDatabase:LastInsertId() end

---@return integer changes Rows changed by the last statement.
function AddonDatabase:GetChanges() end

---Closes the database and every statement prepared on it.
function AddonDatabase:Close() end

---One prepared statement. Bind before the first Step or after Reset.
---@class Api.DatabaseStatement
local DatabaseStatement = {}

---Binds one parameter. Whole numbers above 2^53 need BindInt64; text and blobs are
---limited to 1 MiB.
---@param index integer One-based parameter index.
---@param value nil|boolean|number|string
function DatabaseStatement:Bind(index, value) end

---@param index integer One-based parameter index.
---@param text string Exact decimal int64 text.
function DatabaseStatement:BindInt64(index, text) end

---@param index integer One-based parameter index.
---@param bytes string Up to 1 MiB.
function DatabaseStatement:BindBlob(index, bytes) end

---Advances to the next row.
---@return boolean hasRow False when the statement is finished.
function DatabaseStatement:Step() end

---Iterates the remaining rows: `for index, row in statement:Iterate() do ... end`,
---where row is the statement itself positioned on the current row.
---@return fun(): integer?, Api.DatabaseStatement iterator
function DatabaseStatement:Iterate() end

---Reads one column of the current row. Integers above 2^53 return exact decimal
---text; NULL returns nil. Raises without a current row.
---@param column integer One-based column index.
---@return nil|number|string value
function DatabaseStatement:GetValue(column) end

---Returns every column of the current row as separate values.
---@return nil|number|string ...
function DatabaseStatement:GetValues() end

---Number of result columns of the statement (0 for one that returns no rows).
---@return integer count
function DatabaseStatement:GetColumnCount() end

---@param column integer One-based column index.
---@return string name
function DatabaseStatement:GetColumnName(column) end

---@param column integer One-based column index.
---@return integer type DatabaseColumnType value of the current row's column.
function DatabaseStatement:GetColumnType(column) end

---Clears the row state so the statement can be bound and stepped again.
function DatabaseStatement:Reset() end
---Frees the statement; later calls on it raise. Closing twice does nothing.
function DatabaseStatement:Close() end

---Spell geometry: casts, omen VFX, tethers and the danger areas inferred from them.
---The DLL samples every character once per frame (a fault skips that frame). Areas
---built from an omen or a cast are inferences from visuals and sheet data, not
---server damage shapes. The lists are iterators over reused handles: the DLL copies the
---frame once per update, and each handle names a position in that copy, so reading the
---lists allocates no Lua tables. A handle kept past its update reads the newer frame.
---The World visuals page owns how areas are drawn; addons can only hide drawings for
---their own session.
---@class Api.SpellGeometry
---@field Shape Api.SpellGeometry.Shape
---@type Api.SpellGeometry
SpellGeometry = {}

---@class Api.SpellGeometry.Shape
---@field Unknown 0
---@field Circle 1
---@field Donut 2
---@field Cone 3
---@field Rectangle 4

---Common fields of an omen, cast or danger area handle.
---@class Api.SpellGeometry.Omen
---@field Index integer # Position in this update's list.
---@field CasterId integer? Caster object ID.
---@field CasterEntityId integer?
---@field OmenId integer? Omen row ID.
---@field ActionId integer?
---@field ActionType integer?
---@field IsHostile boolean?
---@field IsCasting boolean?
---@field CastTargetId integer?
---@field CastRemainingSeconds number?
---@field Slot integer? VFX slot of the omen; omen handles only.
local ApiSpellGeometryOmen = {}

---World position of the omen in yalms; nil when it is gone.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryOmen:GetPosition() end

---Omen handles only.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryOmen:GetCastTargetPosition() end

---One axis vector of the omen VFX. Omen handles only.
---@param axis integer 1, 2 or 3 for the X, Y or Z axis.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryOmen:GetAxis(axis) end

---@class Api.SpellGeometry.Cast: Api.SpellGeometry.Omen
---@field Heading number? Radians.
---@field HitboxRadius number?
---@field ElapsedSeconds number?
---@field HasTarget boolean?
local ApiSpellGeometryCast = {}

---World position the cast aims at in yalms; nil when the cast has none or is gone.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryCast:GetTargetPosition() end

---A danger area handle. Its shape fields have the same names as an AreaInput, so a
---handle works wherever an AreaInput is read.
---@class Api.SpellGeometry.DangerArea: Api.SpellGeometry.Omen
---@field Shape integer? SpellGeometry.Shape value.
---@field X number?
---@field Y number?
---@field Z number?
---@field Heading number? Radians.
---@field Radius number?
---@field InnerRadius number?
---@field HalfAngle number? Radians.
---@field HalfWidth number?
---@field Length number?
---@field Validated boolean? True for a validated or scripted area.
---@field Counts boolean? # Whether the DLL's own dodge avoids it: an addon's area, or an enemy's on the player's floor that is no raid-wide and not ignored.
---@field NotCountedBecause string? # Why not: "ally" (the caster is no enemy), "raidwide" (learned, or at first sight a circle of 40 yalms or more), "stack" (a place to stand in, not to leave), "soak" (a tower that still needs you: a Tracked grid stands in it; one that others hold, or that is not your role's, counts), "otherFloor" (a ground hazard more than 4 yalms above or below the player), "ignored" (SpellGeometry.SetIgnoredActions), "telegraph" (learned: predicted at least 3 times with someone inside and never hit anyone), "replaced" (an addon's area of the same cast stands in for it), "role" (its row's Roles leave out the player's role), "knockback" (it only pushes: the dodge plans where it lands), "gaze" (it is looked away from, GetGazes) or "onPlayer" (a marker or bait on the player that walking does not leave: it lies on the player and its cast targets the player or the player carries a head marker, or it stayed on the player through three of the player's moves; never an area that lies on someone else); nil when it counts.
---@field Learned string? # "raidwide" or "proximity" when a rule learned by the self-check shaped this area (a learned raid-wide does not count; a learned proximity blast is a circle of its safe distance that weighs what a hit at its rim does, with up to three smaller circles inside it, Id "<id>:band1" to "<id>:band3", each adding the weight a hit nearer the origin adds); nil otherwise.
---@field Weight number? # How bad one hit is for the dodge: 1 for an unknown action or a hit of a quarter of max HP, from the hardest hit the self-check saw; 20 and more is lethal.
---@field ReplaceCast boolean?
---@field Source string? castMetadata (placed by the cast's ground omen when the game shows one), groundObject (a puddle or an untargetable moving hazard such as a whirlwind; CasterId is the object, ActionId 0), castSequence (a coming cast of a repeating run, predicted from the casts before it; a real cast takes its place), mechanicRow (an area a mechanic row started on a trigger other than a cast) or encounterScript (exact times).
---@field Id string? For scripted areas, the ID the owning addon chose.
---@field Owner string? Addon that created a scripted area; nil for observed and predicted areas.
---@field Label string?
---@field Mechanic string? # The kind of mechanic, by one classification for every source: "unknown", "avoid", "spread", "stack", "tankbuster", "raidwide", "proximity", "knockback", "gaze", "bait", "lasting", "telegraph", "sequence" or "soak". From the action or head marker it belongs to (learned by the self-check, a known row, or a first guess from the marker's VFX name) or, for an addon's area, what SetScriptedArea gave.
---@field ActivatesIn number? Seconds until the area is active.
---@field ExpiresIn number? Seconds until it expires. A groundObject area has no known end: it stays until the object goes, and this value does not count down.
local ApiSpellGeometryDangerArea = {}

---Whether an XZ point lies in the area (checked natively); false once the position is empty.
---@param x number
---@param z number
---@param padding? number Default 0.
---@return boolean inside
function ApiSpellGeometryDangerArea:ContainsXZ(x, z, padding) end

---@class Api.SpellGeometry.Tether
---@field Index integer # Position in this update's list.
---@field SourceId integer?
---@field TargetId integer?
---@field TetherId integer?
---@field Slot integer?
---@field HasTarget boolean?
local ApiSpellGeometryTether = {}

---World position of the tether's source in yalms; nil when it is gone.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryTether:GetSourcePosition() end

---World position of the tether's target in yalms; nil when it is gone.
---@return number? x
---@return number? y
---@return number? z
function ApiSpellGeometryTether:GetTargetPosition() end

---Area description accepted by ContainsXZ, SetScriptedArea, Navigation.SetAvoidedAreas and the API-Lib Combat and
---Overlay area helpers: the same flat fields as a DangerArea handle.
---@class Api.SpellGeometry.AreaInput
---@field Shape integer SpellGeometry.Shape value, Circle to Rectangle.
---@field X number
---@field Y? number
---@field Z number
---@field Heading? number
---@field Radius? number
---@field InnerRadius? number
---@field HalfAngle? number
---@field HalfWidth? number
---@field Length? number
---@field ActivatesIn? number Read by the API-Lib Combat helpers' horizon.
---@field Label? string SetScriptedArea only.
---@field Mechanic? string SetScriptedArea only; default "unknown". One of the names of a danger area's Mechanic; any other name refuses the area. A "stack" area marks where to stand and does not count as danger; a "soak" area is a tower for one person.
---@field Validated? boolean SetScriptedArea only.
---@field ReplaceCast? boolean SetScriptedArea only.
---@field CasterId? integer SetScriptedArea only.
---@field ActionId? integer SetScriptedArea only.

---@class Api.SpellGeometry.Options
---@field enabled boolean
---@field predictCasts boolean
---@field observeOmens boolean
---@field scriptedAreas boolean
---@field includeUnclassifiedCasters boolean
---@field drawEnabled boolean
---@field drawObserved boolean
---@field drawPredicted boolean
---@field drawScripted boolean
---@field drawLargeAreas boolean
---@field drawLabels boolean # Mechanic names: one plate per drawn area with its name, the seconds until the hit and its category.
---@field drawFill boolean
---@field drawThroughGeometry boolean
---@field trackTethers boolean
---@field drawTethers boolean
---@field drawGrid boolean # The danger grid (SpellGeometry.SetDangerGrid).
---@field learn boolean # Rules learned from the hazard self-check apply (an action that never hit anyone stops counting). Default true; the self-check measures either way.
---@field record boolean # Every fight's hazards are recorded to a local file for SpellGeometry.StartReplay. Default true.
---@field drawDistance number
---@field drawHorizon number

---@param actionId integer
---@return { actionId: integer, castType: integer, effectRange: number, width: number, omenId: integer, alternateOmenId: integer, isTargetArea: boolean }? action
function SpellGeometry.GetActionGeometry(actionId) end

---@param omenId integer
---@return { omenId: integer, castType: integer, path: string, flags: integer }? omen
function SpellGeometry.GetOmenGeometry(omenId) end

---Use directly in a for loop: for index, omen in SpellGeometry.IterateOmens() do ... end
---@return fun(...): integer?, Api.SpellGeometry.Omen? iterator
function SpellGeometry.IterateOmens() end

---Use directly in a for loop: for index, cast in SpellGeometry.IterateCasts() do ... end
---@return fun(...): integer?, Api.SpellGeometry.Cast? iterator
function SpellGeometry.IterateCasts() end

---Use directly in a for loop: for index, area in SpellGeometry.IterateDangerAreas() do ... end
---Scripted areas set in this update are included at once.
---@return fun(...): integer?, Api.SpellGeometry.DangerArea? iterator
function SpellGeometry.IterateDangerAreas() end

---Use directly in a for loop: for index, tether in SpellGeometry.IterateTethers() do ... end
---@return fun(...): integer?, Api.SpellGeometry.Tether? iterator
function SpellGeometry.IterateTethers() end

---Whether an XZ point lies in an area; false for an invalid area.
---@param area Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea
---@param x number
---@param z number
---@param padding? number Default 0.
---@return boolean inside
function SpellGeometry.ContainsXZ(area, x, z, padding) end

---Seconds until the soonest danger area hurts a point, or the straight line from it to a
---second one, with the padding of the dodge round every area. Reads the areas of the
---calling addon's own danger grid while it has one, without those that cover its whole
---floor; else every area whose Counts is true (padding 1 yalm). Circles that move with
---other players do not count.
---@param x number
---@param z number
---@param toX? number The line's end; without it only the point.
---@param toZ? number
---@param ignoredActions? integer[] Action IDs whose areas do not count.
---@return number? seconds 0 while one hurts now; nil without any.
function SpellGeometry.GetDangerIn(x, z, toX, toZ, ignoredActions) end

---The next push for the player, by a cast's row (MechanicFields.Push) or a Knockbacks entry
---of the calling addon's own danger grid, and where it leaves the player from the present
---place: the same place when the player stands outside every pushing area. Walls and the
---arena are known only with such a grid.
---@return number? activatesIn Seconds until the push; nil without one that moves the player.
---@return number? x
---@return number? y
---@return number? z
---@return boolean? thrownOut True: past the grid's arena.
function SpellGeometry.GetNextPush() end

---A gaze about to go off: it hits who faces its source then, or who does not when Toward is set.
---@class Api.SpellGeometry.Gaze
---@field ActionId integer
---@field X number # The source.
---@field Y number
---@field Z number
---@field ActivatesIn number # Seconds until it goes off.
---@field ExpiresIn number # Seconds until the facing no longer matters.
---@field Toward boolean # Look at the source instead of away from it.

---The gazes whose area holds the player: circle casts whose effect on the caster is the game's
---eye, and actions with a row of kind gaze. An ignored action's does not count.
---@return Api.SpellGeometry.Gaze[]? gazes nil without any.
function SpellGeometry.GetGazes() end

---Whether the dodge has something to do besides leaving areas: someone, you included, carries a
---spread, stack or tankbuster head marker, or a tower stands. A danger grid with Tracked then
---keeps away, gathers or stands in the tower, also while no danger area shows yet.
---@return boolean reacts
function SpellGeometry.HasReactions() end

---The areas whose Counts is true that hurt now and stay: ground objects and areas that
---last 1 s or more. For Navigation.SetAvoidedAreas, so a route goes round them.
---@param margin? number Yalms every area is grown by on each side, 0 to 5; default 0. Another value raises.
---@return Api.SpellGeometry.AreaInput[] areas A new list.
function SpellGeometry.GetLastingAreas(margin) end

---The options in effect: the user's World visuals settings combined with every
---running addon's drawing layer. Tracking options are always on and belong to the runtime.
---@return Api.SpellGeometry.Options options
function SpellGeometry.GetOptions() end

---Changes the calling addon's drawing layer; omitted fields keep their layer value.
---Only drawing fields are accepted: drawEnabled, drawObserved, drawPredicted,
---drawScripted, drawLargeAreas, drawLabels, drawFill, drawThroughGeometry,
---drawTethers, drawGrid, drawDistance and drawHorizon. A false flag hides that drawing while
---the addon runs; true never shows what the user hid. Distances only shrink the
---user's value. The layer never changes the saved profile and ends when the addon
---unloads. Other keys and wrong types raise.
---@param options Api.SpellGeometry.Options
---@return boolean applied False for an out-of-range distance; the layer is unchanged.
function SpellGeometry.SetOptions(options) end

---Hides (false) or stops hiding (true) all native telegraph drawing for the calling addon's layer.
---@param enabled boolean
---@return boolean applied
function SpellGeometry.SetDrawingEnabled(enabled) end

---Hides (false) or stops hiding (true) predicted areas in the drawing. The data is unchanged.
---@param enabled boolean
---@return boolean applied
function SpellGeometry.SetPredictionEnabled(enabled) end

---Removes the calling addon's drawing layer.
function SpellGeometry.ResetOptions() end

---Adds or replaces one of the calling addon's scripted areas by ID. IDs are scoped
---to the addon: two addons can use the same ID without replacing each other. At
---most 128 areas per addon and 256 in total. Areas end at their expiry, on a zone
---change, when the addon unloads and when Lua resets.
---@param id string Up to 128 bytes.
---@param area Api.SpellGeometry.AreaInput
---@param delay number Seconds until the area becomes active, 0 to 300.
---@param duration number Seconds it stays active, above 0 and up to 300.
---@return boolean added False for an invalid area, a full budget or no player.
function SpellGeometry.SetScriptedArea(id, area, delay, duration) end

---Removes one of the calling addon's scripted areas.
---@param id string
---@return boolean removed
function SpellGeometry.RemoveScriptedArea(id) end

---Removes every scripted area of the calling addon.
function SpellGeometry.ClearScriptedAreas() end

---An area of the danger grid: a DangerArea handle (its own activation and expiry count),
---or an AreaInput table with when it counts.
---@class Api.SpellGeometry.GridArea : Api.SpellGeometry.AreaInput
---@field ActivatesIn? number # Seconds until it hurts (a safe zone: until it counts). Default 0.
---@field ExpiresIn? number # Seconds until it ends. Default 60.
---@field Weight? number # How bad one hit is, 0.1 to 40; 1 is a hit of a quarter of max HP, 20 and more is lethal. Default 1. On a safe zone: how bad missing it is (1 weighs like half a hit, 20 like a lethal one).
---@field Group? integer # Safe zones only: zones of one group are alternatives (stand in any one); groups that count at the same time are separate duties. Default 0.

---A push the game gives every player at a known time: away from (X, Z), or along Heading
---for every position. A Tracked grid knows the pushes of casts itself (MechanicFields.Push);
---one for which the player's Surecast or Arm's Length lasts, or any with NoKnockback on, is
---left out. The way stands beforehand where the landing place is safe; a wall or the edge of
---the floor stops the push, and being thrown past the grid's arena over open floor weighs
---like a lethal hit. Pushes within 0.5 s of each other count as one. No step is planned from 0.2 s before it to
---0.8 s after it.
---@class Api.SpellGeometry.GridKnockback
---@field X? number # Origin of a push away from a point; not needed with Heading.
---@field Z? number
---@field Distance number # Yalms, 0.5 to 60.
---@field ActivatesIn number # Seconds until the push, 0 to 60.
---@field Heading? number # Radians (0 = +Z, pi/2 = +X): the push goes this way wherever the player stands.

---A time in which the walker must not step (an Acceleration Bomb), or with Moving must not
---stand still (a Deep Freeze).
---@class Api.SpellGeometry.GridHold
---@field From number # Seconds from now, 0 to 60.
---@field To number # Seconds from now, From to 60.
---@field Moving? boolean # True: standing still in the window costs like a hit per second. Default false: no step in the window.

---@class Api.SpellGeometry.DangerGrid
---@field X number # Centre of the grid; X and Z are snapped to whole cells.
---@field Y? number # Height the cells are drawn at without a navigation floor; default 0.
---@field Z number
---@field FromX? number # Where a walk starts, usually the player; default the centre.
---@field FromY? number
---@field FromZ? number
---@field Radius? number # Cells farther from the centre are not used; default and most 40 yalms. Only those within 25 yalms of From are drawn.
---@field ArenaX? number # Centre of an arena that limits the shown cells.
---@field ArenaZ? number
---@field ArenaRadius? number # A round arena, when above 0.
---@field ArenaHalfWidth? number # Else a box along the X and Z axes, when above 0.
---@field ArenaHalfLength? number
---@field Plan? boolean # Search the way out from From; read it with SpellGeometry.GetDangerGridPlan.
---@field Speed? number # Run speed for the search in yalms per second, 1 to 30; default 6.
---@field SprintSpeed? number # A faster speed tried only when no way at Speed stays unhit; default 0, never.
---@field Padding? number # Yalms the walker's centre keeps from every danger area, 0 to 5; default 1.
---@field KeepX? number # A place to stay near, such as the target.
---@field KeepZ? number
---@field KeepRadius? number # Cells farther from it cost a little per second; default 0, none.
---@field Tracked? boolean # The DLL takes the danger areas from its own tracker (those whose Counts is true) again every 0.1 s while the grid is kept fresh; Areas is then ignored, and the way is planned at the character's real speed when that is lower than Speed or was just measured higher. Default false.
---@field Move? boolean # With Plan: the DLL walks the way's first walk itself; read it with SpellGeometry.GetDangerDodge. Default false.
---@field CastSeconds? number # With Move: the cast time in seconds of the action the fight wants next, 0 to 10; 0 or nil: instant actions only. The walk stands for that cast while it fits (GetDangerDodge castBudget).
---@field FinishCasts? boolean # With Move: a cast under way always ends before the walk goes on, even if a hit lands meanwhile. Default false: a cast that no longer fits is cut.
---@field Areas? (Api.SpellGeometry.DangerArea|Api.SpellGeometry.GridArea)[] # The 64 that hit soonest count.
---@field SafeZones? (Api.SpellGeometry.DangerArea|Api.SpellGeometry.GridArea)[] # Places to stand; the first 32 count. With Tracked the DLL adds the open towers itself; a zone given here that counts at a tower's moment stands in for it.
---@field Knockbacks? Api.SpellGeometry.GridKnockback[] # At most 8.
---@field Holds? Api.SpellGeometry.GridHold[] # At most 4.

---Sets the danger grid: 160 x 160 cells of 0.5 yalms around a centre, each knowing which of
---the given areas touch it and when. The DLL draws the shown cells on the floor, from green
---(no hit within 6 s) through yellow and orange to red (hit now), and a safe zone's cells
---blue, while the user's telegraph drawing and its "Danger grid" option are on. There is one
---grid; the last addon to set it owns it. Send it again at least once a second while it
---should show: a grid nobody refreshed for 1 s is dropped, as when the addon unloads.
---A danger area marks every cell it touches, a safe zone the cells whose centre is inside it.
---With a ready navigation map the floor is followed from From over the voxels (one 0.5
---yalm leaf per cell, at most one leaf up or down per step, a body's height free above):
---only cells a walk reaches are shown, each at its floor height, so none behind a wall,
---over a drop or on another level. Without a map every cell shows at Y.
---Of more than 64 areas only the 64 that hit soonest count, of safe zones the first 32, and the console says so.
---@param grid Api.SpellGeometry.DangerGrid
---@return boolean set False without a centre or for an invalid area.
function SpellGeometry.SetDangerGrid(grid) end

---Removes the danger grid when the calling addon set it.
function SpellGeometry.ClearDangerGrid() end

---Actions whose areas the DLL's dodge leaves out (their danger areas get Counts false,
---NotCountedBecause "ignored"). Replaces the calling addon's list; nil or an empty list
---clears it, as does the addon's unload. An addon's own scripted areas are never ignored.
---@param actionIds integer[]? At most 1024.
---@return boolean set
function SpellGeometry.SetIgnoredActions(actionIds) end

---The way out the grid searched (SetDangerGrid with Plan), of the calling addon's grid: a
---walk over the shown cells at Speed that is in no danger area while it hurts, stands in a
---safe zone while one counts, stays near Keep, and walks as little and as late as that
---allows. A hit costs far more than any walk, so a way always comes back and the least hit
---one wins. Drawn on the grid as a line with a ring at each stop (red while it is hit).
---The search runs on a worker thread from the grid as it was sent, at most every 0.1 s (1.5
---ms for one area, up to 30 ms for 32 areas over 12 s): the way is there a moment after the
---first SetDangerGrid, and each later one is searched from the newest From. A way older
---than 1 s is dropped. A found way stays until the areas it was searched against change
---(added, removed, moved or retimed), the player is more than 2 yalms off it, its first
---walk is done, or a newer way takes clearly less hit; a way about as good never replaces
---it, so the place does not jump between equal places.
---@return boolean valid False without a grid of this addon, a way, or anything to avoid; nothing else follows then.
---@return boolean? safe No moment of the way lies in a danger area.
---@return number? moveIn Seconds until the walk has to be ordered: the first step less the start delay the DLL measured for this character (the time from a walk's order to its first movement) when the DLL walks the way itself, else until the first step; nil when the way never moves.
---@return number? x The first place the way stands at after the start; nil when it never moves.
---@return number? y
---@return number? z
---@return number? arriveIn Seconds until it is reached.
---@return number? holdFor Seconds it is held, the time free for a cast there.
---@return boolean? sprint The way needs SprintSpeed.
---@return number? hitSeconds Seconds of the way spent in danger areas.
---@return number? elapsedMs What the search cost.
---@return number? hitWeight The summed weight of what still hits the way; 0 for a safe way. A way that cannot stay unhit takes the lightest hits.
---@return number? landX Where the first push of the way lands the walker; nil without a push.
---@return number? landY
---@return number? landZ
---@return number? landIn Seconds until that push.
function SpellGeometry.GetDangerGridPlan() end

---The walk the DLL makes on the calling addon's grid (SetDangerGrid with Plan and Move).
---It walks the way's first walk every frame, straight where the grid allows and round
---what the way went round, and stops on the place itself (the game's own move-to stops up
---to a yalm short). While the game takes no walk input or moves the player (a knockback)
---it waits. It ends its walk when the grid is cleared, no longer asks for Move, goes stale
---or nothing is left to avoid. The walk goes early: at once, unless walking now takes more
---hit than at the way's own time (an area to wait out). It stops only for the player's cast
---under way and, once the global cooldown is up, up to 0.5 s for the next cast (CastSeconds)
---to start, each while it fits (castBudget), and walks on while the cooldown runs. A cast that
---no longer fits sends it to the place without a stop (urgent). On the place it holds, and the
---fight casts there. An area that covers every shown cell cannot be avoided and
---is left out of the way. While the state is "walking" only this walk moves the player:
---the navigation follower holds its route (and goes on after it without a Stuck), and
---Movement.MoveTo, Stop, Land, SetAutoRun, SetWalking and Mount return false, "Dodging".
---@return "idle"|"waiting"|"walking"|"holding" state idle: no grid that asks, or nothing to avoid. waiting: standing before or during the walk (an area to wait out, a cast). holding: arrived, or the way stays where the player stands.
---@return number? castBudget The longest cast time in seconds that may start now, at most 8.3: such a cast ends before the walk must go on. It counts the last 0.4 s of a cast, in which the character may already walk; add no margin of your own. 0 while urgent; nil while idle. Start a cast only while the state is not "walking" and its cast time is not above this.
---@return number? x The place the walk ends at; nil without one.
---@return number? y
---@return number? z
---@return boolean safe No moment of the way lies in a danger area.
---@return number hitSeconds Seconds of the way spent in danger areas.
---@return number hitWeight The summed weight of what still hits the way; 0 for a safe way.
---@return boolean blocked The walk is ordered but the character does not move (rooted, stunned, held): the way is then planned at a crawl.
---@return "noGrid"|"noSearch"|"noWalk"|"searching"|"offGrid"|"offFloor"|"nothingToAvoid"|nil why Only while idle: noGrid (this addon has no fresh grid: none set, cleared, or not sent for a while), noSearch (the grid asks for no Plan), noWalk (it asks for no Move), searching (no way was searched for this grid yet), offGrid or offFloor (the player stands outside the grid, or more than 2 yalms from any floor it shows), nothingToAvoid.
---@return boolean urgent Only instant actions now: the walk has no slack left, or a wanted cast did not fit and the walk runs to the place.
function SpellGeometry.GetDangerDodge() end

---Where a mechanic's knowledge comes from, weakest first: name (a guess from the game's
---name for it), sheet (the game data's shape alone), known (a shipped row), learned (the
---self-check's evidence), user (your correction). plan: an addon's own area's Mechanic
---(SetScriptedArea); no mechanic record has it.
---@alias Api.SpellGeometry.MechanicOrigin "name"|"sheet"|"known"|"learned"|"user"|"plan"

---What names a mechanic: an enemy action, a head marker (Lockon row), an effect, a status,
---an arena change (map effect), an animation, or a ground object (BNpcBase or EObj row that
---hurts while it stands), a tether (its ID) or a status ending (statuslost, a Status row).
---@alias Api.SpellGeometry.MechanicKey "action"|"lockon"|"vfx"|"status"|"mapeffect"|"animation"|"object"|"tether"|"statuslost"

---A point of a pattern: where one of its circles lands from the lead's caster, and when.
---@class Api.SpellGeometry.PatternPoint
---@field Distance number # Yalms from the lead's caster.
---@field Angle number # Radians from the caster's facing (0 = ahead at a facing of 0, positive toward +X); the pattern turns against the lead's rotation.
---@field HitsAfterEnd number # Seconds after the lead's cast ends (negative: before).

---@class Api.SpellGeometry.PatternLayout
---@field FirstGroup integer # Bit k: a lead of the first group at k x 45 degrees.
---@field FirstWave integer # Bit k: the arm whose first ring point lies k x 45 degrees from Points[2] goes off with the first wave.

---A lead cast that announces a fixed figure of short casts by helpers.
---@class Api.SpellGeometry.Pattern
---@field PointActionId integer # The action of the points.
---@field Radius number # Each point's circle, yalms.
---@field WaveGapSeconds number # Seconds between the two groups of leads; 0 for one lead.
---@field Points Api.SpellGeometry.PatternPoint[] # 1 to 64.
---@field Layouts Api.SpellGeometry.PatternLayout[] # At most 16; they need 2 or more points and a WaveGapSeconds.

---The hit that follows an action. Alone: a cast its caster follows at once with another too
---short to dodge. With Kind "stack", "spread" or "tankbuster" the action only names a person
---(its target) and the follow-up goes from the caster toward them, wherever they stand then:
---the dodge stands in a stack's line and out of any other.
---@class Api.SpellGeometry.FollowUp
---@field ActionId integer # The follow-up action.
---@field HoldSeconds number # Above 0, at most 30. Its area stands this long after the lead ends; on a person, the hit comes this long after it (give or take 1 s).

---A cast that moves who stands in its area as it hits.
---@class Api.SpellGeometry.Push
---@field Distance number # Yalms, 0.5 to 60.
---@field Direction? string # "away" from the area's origin (default), "toward" it, "forward" along the area's heading or "back" against it.

---A correction of one mechanic: every field optional, only the given ones apply, each over
---the same field of the evidence and the shipped row. The area fields (Shape and its sizes,
---OriginDistance, OriginAngle, Rotation, Heading, HitAfter, EarliestHitAfter, Duration, Roles,
---Parts) mean the same on every key with a trigger; the key decides when the area starts and
---what it follows: an action's cast or instant effect (at the caster), a head marker (the
---marked person), a status gained or lost (its holder), an object appearing (the object), a
---tether appearing (its target, source or midpoint). On a key other than action a Shape makes
---the row an area; without one an object's Radius is a ground circle and a marker's its
---carrier's circle. vfx, mapeffect and animation rows start no area and take only Kind, Ignore,
---Radius, Weight and Note. FollowUp, Pattern, Push, SafeDistance, Hits, Takers and Look are for
---actions, Anchor for actions and tethers, SourceBaseId for tethers. A Shape needs its size in the same table:
---Radius (a rectangle Radius or Length) and a donut's InnerRadius, a cone's HalfAngle, a
---rectangle's HalfWidth.
---@class Api.SpellGeometry.MechanicFields
---@field Kind? string # A danger area Mechanic name, or "unknown": no mechanic.
---@field Ignore? boolean # True: it does not count. An action's areas are left out of the dodge, a marker gets no reaction, a follow-up or pattern is not predicted, a ground object is no hazard, a row starts no area.
---@field Shape? integer # SpellGeometry.Shape: 1 circle, 2 donut, 3 cone, 4 rectangle.
---@field Radius? number # Yalms, above 0 and at most 100. An action's outer radius; a marker's circle round the carrier; an object's circle.
---@field InnerRadius? number # Yalms, 0 to 100, below Radius.
---@field HalfAngle? number # Radians, above 0 and at most pi: a cone's half angle.
---@field HalfWidth? number # Yalms, above 0 and at most 100.
---@field Length? number # Yalms, above 0 and at most 100: a rectangle's length.
---@field OriginDistance? number # Yalms, 0 to 100: the shape's centre from its anchor.
---@field OriginAngle? number # Radians within -2 pi to 2 pi, from the anchor's facing (positive toward +X at a facing of 0).
---@field Rotation? number # Radians within -2 pi to 2 pi the shape is turned from the anchor's facing (a rear cleave pi); OriginAngle turns with it. Excludes Heading.
---@field Heading? number # A fixed world direction, radians within -2 pi to 2 pi (0 = +Z, pi/2 = +X); the anchor's facing is not used. Excludes Rotation.
---@field HitAfter? number # Seconds from the trigger to the damage, 0 to 60: from a cast's end, an instant action's effect, the marker, the status gained or lost, the object or the tether appearing (the latest).
---@field EarliestHitAfter? number # Seconds from the trigger to the hit, the earliest; 0 to 60, not above HitAfter. The area counts from then.
---@field Duration? number # Seconds the area stays dangerous after its hit, 0 to 60. Without one, an area of a status, an object or a tether at its source or target lasts while that holds; any other is one hit.
---@field Roles? string # Who has to leave it, a comma list of "tank", "healer", "dps"; nil: everyone. For another role it does not count (NotCountedBecause "role").
---@field Parts? Api.SpellGeometry.MechanicPart[] # The hit's further parts (1 to 7); the row's own fields are the first part. A cross: two rectangles, the second with Rotation = pi/2. Parts are set as a whole; leave Parts out to have none.
---@field Weight? number # The hit weight of standing in it, 0 to 100 (1: a typical hit).
---@field Anchor? string # Actions: "caster" (default) or "target", the first person an instant use hits. Tethers: "target" (default), "source", or "midpoint" (fixed between the two ends, facing 0).
---@field SourceBaseId? integer # Tethers: only a tether leaving an entity with this base ID counts.
---@field Hits? integer # Actions, 1 to 99: the area stays for that many further effects of the action by the same caster, the last one ending it; at most Duration, else 30 s.
---@field Takers? integer # Actions of kind soak (a tower), 0 to 99: the people it needs, 0 for everyone; default 1. Its Roles keep out of it.
---@field Look? string # Actions of kind gaze: "away" from the source (default) or "toward" it.
---@field SafeDistance? number # Actions of kind proximity: yalms to keep from the blast's origin; the dodge treats it as a circle of that radius. Replaces the learned distance.
---@field FollowUp? Api.SpellGeometry.FollowUp
---@field Pattern? Api.SpellGeometry.Pattern
---@field Push? Api.SpellGeometry.Push # Without a Kind the mechanic is "knockback": its area is not avoided.
---@field Note? string # One line, at most 200 bytes.

---One further part of a hit: its shape, place and time.
---@class Api.SpellGeometry.MechanicPart
---@field Shape integer # Required.
---@field Radius? number
---@field Length? number # A rectangle's size.
---@field InnerRadius? number
---@field HalfAngle? number
---@field HalfWidth? number
---@field OriginDistance? number
---@field OriginAngle? number
---@field Rotation? number
---@field Heading? number
---@field HitAfter? number
---@field EarliestHitAfter? number
---@field Duration? number
---@field Roles? string
---@field Anchor? string
---@field SourceBaseId? integer
---@field Hits? integer

---Your correction's fields, as GetMechanics shows them.
---@class Api.SpellGeometry.MechanicOverride: Api.SpellGeometry.MechanicFields

---One action that resolves a head marker, with what was seen of that pair. The dodge uses
---the pair of the action being cast when the marker appears, else the one last used in this
---territory, else the marker's merged values.
---@class Api.SpellGeometry.MarkerAction
---@field ActionId integer
---@field Samples integer # Closed observations of this pair.
---@field Radius number # Yalms: the circle round the carrier.
---@field EarliestHitAfter number # Seconds from the marker to the hit, the earliest seen.
---@field HitAfter number # The latest, plus the hit's own 0.3 s.
---@field Weight number # The hit weight of standing in it.

---One mechanic as the DLL's dodge takes it, with the evidence. Distances in yalms, angles in
---radians, times in seconds; a field is nil while nothing tells it.
---@class Api.SpellGeometry.Mechanic
---@field Key Api.SpellGeometry.MechanicKey
---@field Id integer # The row ID of its key (Action, Lockon, Status, ... row; an object's base row).
---@field Kind string # A danger area Mechanic name; "unknown" when nothing tells.
---@field Origin Api.SpellGeometry.MechanicOrigin? # Where Kind comes from; nil for "unknown".
---@field Samples integer # The evidence: an action's uses, a marker's closed observations; 0 for a guess or a row.
---@field Ignore boolean # A correction says it does not count.
---@field Verdict string? # Actions: the self-check's verdict (Api.SpellGeometry.Audit).
---@field CastType integer? # Action rows: the Action sheet's CastType (1 single target, 2 circle, ...).
---@field ActionCategory integer? # Action rows: the Action sheet's ActionCategory; 1 is an auto-attack.
---@field Shape integer? # SpellGeometry.Shape. An action's row, else what the dodge last drew for it; a marker's or an object's circle; another key's area row.
---@field Radius number?
---@field InnerRadius number?
---@field HalfAngle number?
---@field HalfWidth number?
---@field Length number?
---@field OriginDistance number? # Actions with a row: the shape's centre from the caster.
---@field OriginAngle number?
---@field HitAfter number? # Actions: seconds from the cast's end to the damage (a row's, else learned); markers: seconds from the marker, the latest, plus the hit's own 0.3 s (12 for a guess).
---@field EarliestHitAfter number? # Markers: the earliest seen; else a row's.
---@field Rotation number?
---@field Heading number?
---@field Duration number?
---@field Roles string?
---@field Anchor string?
---@field SourceBaseId integer?
---@field Hits integer?
---@field Parts Api.SpellGeometry.MechanicPart[]? # Only when the hit has more than one part.
---@field Weight number # The hit weight of standing in it (actions: the hardest hit's; a guess: 0).
---@field SafeDistance number? # Proximity actions: yalms to keep from the origin, learned or from a row or correction.
---@field Actions Api.SpellGeometry.MarkerAction[]? # Lock-ons: each resolving action with its own circle and timing (up to 4); without pairs of its own (an older audit), the merged values as one entry.
---@field Name string? # Actions and statuses (gained or lost): the game's name (Action or Status sheet); an animation's ActionTimeline.Key.
---@field VfxName string? # Markers: the lock-on's VFX name (Lockon.IconName; without Data.bin, the name seen this session).
---@field OmenPath string? # The ground omen the game showed with the action; before it was seen, the Action sheet's omen.
---@field Territory integer? # Where the action (a marker's: its action) was last seen.
---@field LastSeenUnix integer? # Actions: when last used, Unix seconds.
---@field FollowUp Api.SpellGeometry.FollowUp?
---@field Pattern Api.SpellGeometry.Pattern?
---@field Push Api.SpellGeometry.Push?
---@field Note string?
---@field Override Api.SpellGeometry.MechanicOverride? # nil without a correction.

---@class Api.SpellGeometry.MechanicFilter
---@field Key? Api.SpellGeometry.MechanicKey
---@field AllLockOns? boolean # True lists every Lockon row with a name, not only the head markers met, corrected or matched by a name row.
---@field Kind? string # A danger area Mechanic name, "unknown" included.
---@field Territory? integer # Rows whose action was last seen there.

---Every mechanic anything knows (the self-check's actions and markers, this session's marker
---names, the shipped rows and the corrections), as the dodge classifies it now, with the
---evidence. Builds one table per row: call it when a list is shown, not every frame.
---@param filter? Api.SpellGeometry.MechanicFilter Raises for any other field or a bad value.
---@return Api.SpellGeometry.Mechanic[] mechanics Sorted by key, then ID.
function SpellGeometry.GetMechanics(filter) end

---Sets or removes your correction of one mechanic. It applies at once and is kept in
---Knowledge/mechanics.txt, written at once; not available to community addons. A marker
---row's size, timing and weight apply to each of its resolving actions; an action row's
---Radius and Weight apply to its own pair.
---@param key Api.SpellGeometry.MechanicKey
---@param id integer
---@param fields Api.SpellGeometry.MechanicFields|nil nil removes the correction.
---@return boolean set
---@return string? reason Why nothing changed: an unknown key or field, a wrong type, a value out of range, a shape without its size, a field the key does not take, a full table (4096 rows) or a file that could not be written.
function SpellGeometry.SetMechanicOverride(key, id, fields) end

---One mechanic as Mechanics.txt lines, ready to paste: the shipped row with your correction
---over it, one line per part, angles in degrees, the Note last.
---@param key Api.SpellGeometry.MechanicKey Raises for an unknown key.
---@param id integer
---@return string? rows Lines joined by "\n"; nil without a shipped row or a correction.
function SpellGeometry.GetMechanicRows(key, id) end

---Removes every correction you made; not available to community addons.
---@return integer removed How many mechanics changed.
function SpellGeometry.ClearMechanicOverrides() end

---What the hazard self-check knows about one enemy action: how the areas predicted for it
---compared with who it really hit. Counted over the player, other players and allied NPCs
---within 60 yalms whenever an enemy action resolves, kept across sessions in a local file.
---@class Api.SpellGeometry.Audit
---@field Mechanic Api.SpellGeometry.Mechanic # The action's GetMechanics row.
---@field ActionId integer
---@field Verdict "unseen"|"telegraph"|"larger"|"smaller"|"unpredicted"|"ok" # unseen: fewer than 2 uses. telegraph: nobody was ever hit and someone stayed inside. larger: someone was hit outside every predicted area. smaller: from 3 uses, some inside were hit and some were not. unpredicted: a hit without any area, for an action that is not single target.
---@field Uses integer
---@field UsesWithTrackerArea integer # Uses the DLL had an area for.
---@field UsesWithAddonAreaOnly integer # Uses only an addon's scripted area covered.
---@field UsesWithoutArea integer
---@field SelfOnlyUses integer # Uses whose only target was the caster: a telegraph marker.
---@field HitInside integer # People hit inside a predicted area.
---@field HitOutside integer # People hit outside every predicted area of a use that had one.
---@field HitWithoutArea integer # People hit in a use without any area.
---@field MissInside integer # People inside a predicted area who were not hit; one walking out as a cast ends is not counted.
---@field FarthestHit number? # Yalms from the area's origin (the caster without an area) to the farthest person hit.
---@field NearestMiss number? # Yalms to the nearest person present who was not hit.
---@field DamageHits integer # Hits with a damage value and a known max HP.
---@field MaxDamageShare number # The hardest hit as a share of the target's max HP, 0 to 1 and above.
---@field DamageShareSum number
---@field CastType integer # Action sheet CastType; 0 without a row.
---@field Shape integer # SpellGeometry.Shape of the last predicted area; 0 with none.
---@field Radius number
---@field InnerRadius number
---@field HalfAngle number # Radians.
---@field HalfWidth number
---@field Length number
---@field Source string? # Where the last predicted area came from, as a danger area's Source.
---@field Territory integer # Where it was last used.
---@field LastUsedUnix integer
---@field LastUsedAt number? # Seconds on the geometry clock; nil when not used in this session.
---@field OmenSamples integer # Casts of this action that were paired with a ground omen (vfx/omen/...) the game created when the cast began.
---@field OmenPath string? # That omen's VFX path, last seen.
---@field OmenSizeX number? # Its size as the game gave it, last seen.
---@field OmenSizeZ number?
---@field OmenDistance number? # Yalms from the caster to the omen when the cast began.
---@field OmenAngle number? # Radians from the caster's cast heading to the omen, -pi to pi.
---@field OmenConsistent boolean? # Every sample agreed with the first (0.75 yalm, 0.15 rad, 10 % size) and none was ambiguous.
---@field OmenFarthestHit number? # Yalms from the omen to the farthest person hit.
---@field OmenNearestMiss number? # Yalms from the omen to the nearest person present who was not hit.
---@field Kind "raidwide"|"proximity"|nil # Learned from at least 3 uses with at least 3 people present, all hit: raidwide when the damage does not fall with distance, proximity when it does.
---@field SafeDistance number? # Proximity only: yalms from the origin from which every hit seen was at most 30 % of max HP; nil while nobody stood far enough.
---@field HitAfter number? # Seconds from the predicted hit time to the effect, the median of the last uses (0 to 1); nil before 3 were seen. An area of this action counts as hurting that long after its end when it is more than 0.3.
---@field DistancePresent integer[]? # Only with GetAudit(actionId, true): people per 2.5 yalm step of distance from the effect's origin, 16 steps, the last open-ended.
---@field DistanceHit integer[]? # People hit per step.
---@field DistanceShareSum number[]? # Summed damage as a share of max HP per step.
---@field DistanceShareMax number[]? # Hardest hit per step.

---The self-check's totals for one enemy action.
---@param actionId integer
---@param withDistances? boolean True adds the four Distance arrays.
---@return Api.SpellGeometry.Audit? audit nil when the action was never seen.
function SpellGeometry.GetAudit(actionId, withDistances) end

---Every action the self-check has totals for, the most recently used first.
---@return integer[] actionIds
function SpellGeometry.GetAuditActions() end

---Forgets every total of the self-check, head markers included, and deletes its file.
function SpellGeometry.ClearAudit() end

---What the self-check knows about one head marker (lock-on): what hit the marked person
---within 12 s after it appeared, and the kind of mechanic the dodge takes it for: a spread
---marker keeps the player away from its other carriers (and from everyone while the player
---carries one), a stack marker is a place to stand at its carrier, a tankbuster with a
---circle keeps other roles away from its carrier.
---@class Api.SpellGeometry.MarkerAudit
---@field LockOnId integer
---@field Mechanic Api.SpellGeometry.Mechanic # What the dodge reacts to: the marker's GetMechanics row (Mechanic.Kind is its kind).
---@field Kind "spread"|"stack"|"shared"|"tankbuster"|nil # From at least 3 observations. tankbuster: only the marked person is hit, for 30 % of max HP or more. stack: the hit is shared and hurts less the more share it. shared: several are hit, not yet seen alone. spread: each marked person gets a hit of their own that reaches others only when near.
---@field Markers integer # Markers seen.
---@field Closed integer # Of them, those a hit followed.
---@field TimedOut integer
---@field DelayMin number? # Seconds from the marker to the hit.
---@field DelayMax number?
---@field DelayMean number?
---@field ActionId integer? # The action that most often hit.
---@field ActionUses integer?
---@field Radius number? # Largest distance from the marked person at which another person was hit by the same use.
---@field ClearDistance number? # Smallest distance at which a present person was not.
---@field ShareMax number? # Hardest hit on the marked person as a share of max HP.
---@field ShareMean number?
---@field OthersShareMean number?
---@field OthersHitMax integer? # Most other people one such use hit.
---@field OwnUseGroups integer # Groups of markers shown together whose members each got a use of their own.
---@field SharedUseGroups integer # Groups where one use hit two marked members.

---@param lockOnId integer
---@return Api.SpellGeometry.MarkerAudit? audit nil when the marker was never seen on a party member.
function SpellGeometry.GetMarkerAudit(lockOnId) end

---Every head marker the self-check has totals for, the most recently seen first.
---@return integer[] lockOnIds
function SpellGeometry.GetMarkerAuditIds() end

---One recorded fight: from entering combat until 2 s after it ended (at most 20 minutes).
---Recorded are the danger areas the DLL saw (shape, place, times, whether they counted, how
---they moved), every resolved enemy action with who it hit for how much, the party's
---positions and the ground omens. No names; the local player is person 0. Kept in local
---files, at most the newest 300 and 64 MiB; fights under 8 s or without anything are not kept.
---@class Api.SpellGeometry.Recording
---@field Id string
---@field Territory integer
---@field StartedUnix integer
---@field Seconds number
---@field Areas integer
---@field Uses integer # Resolved enemy actions.
---@field HitsOnPlayer integer # Of them, those that damaged the local player.
---@field TargetBaseId integer # The first enemy targeted, 0 without one; its place anchors a replay.

---The recorded fights, newest first; with a filter only those that hold that mechanic (their
---areas' and uses' actions, ground objects and head markers). The folder is read on a worker
---thread: the first call may return an empty list and a later one the fights.
---@param filter? { Key: Api.SpellGeometry.MechanicKey, Id: integer } Raises for anything else.
---@return Api.SpellGeometry.Recording[] recordings
function SpellGeometry.GetRecordings(filter) end

---@class Api.SpellGeometry.ReplayOptions
---@field At? "player"|"origin" # player (default): the fight is moved and turned so the player as recorded at From stands where the player stands now and the first target lies in front of the player the way it faces, at its recorded distance. origin: where it was recorded.
---@field From? number # Seconds into the fight to start at; default 0. Not used with Only.
---@field Walk? boolean # The DLL's dodge walks the character; default true. False only draws and counts.
---@field Speed? number # 0.25 to 4; default 1.
---@field Only? { Key: Api.SpellGeometry.MechanicKey, Id: integer } # Plays one occurrence of that mechanic alone: an action's areas (a pattern lead's points too), an object's areas, a circle round each person a head marker marked; from 3 s before its first area to 1 s after its last. With At "player" the player as recorded stands on the player and the caster lies in front of it, so areas aimed at the player land on it.
---@field Occurrence? integer # Which occurrence of Only, from 1; default 1. Areas whose hits lie at most 3 s apart are one occurrence.
---@field Loop? boolean # Only: plays the occurrence again once it ends, at the place and facing taken when the replay started; walking does not move it.

---Plays a recorded fight's danger areas on the danger grid, on their recorded times, as if
---the fight ran: the DLL's dodge plans and (with Walk) walks against them, and each time
---the character stands inside a counting area at its recorded hit moment a hit is counted.
---Nothing can hurt the character. It plays in any zone; the grid uses the navigation floor
---around the player. A walking replay waits up to 5 s for that floor and ends "no floor"
---without it. The replay keeps its own grid; it stops when it ends, when the player enters
---combat or changes zone, or when an addon sets a danger grid.
---The id "mechanic:<key>:<id>" plays one mechanic without a recording: three rounds of its
---shape on the player (a cone or rectangle the way the player faces), each shown 3 s (a
---marker: its Seconds) before its hit, 1 s apart; it never walks and ends by itself.
---@param id string A Recording's Id, or "mechanic:<key>:<id>".
---@param options? Api.SpellGeometry.ReplayOptions
---@return boolean started
---@return string status "loading" when started; else "invalid id", "invalid options", "no player", "in combat", "another grid" (another danger grid runs), "no shape" (a mechanic without one) or "no recordings folder".
function SpellGeometry.StartReplay(id, options) end

---Paused, the areas, the grid and its way stay; the dodge does not walk.
---@param paused boolean
---@return boolean set False without a replay.
function SpellGeometry.PauseReplay(paused) end

---Paused only: plays the replay on by `seconds` and counts the hits passed with the character where it stands.
---@param seconds? number # Fight seconds, above 0 and at most 10; default 0.1.
---@return boolean stepped False when not paused.
function SpellGeometry.StepReplay(seconds) end

---Jumps to a time of the replay; areas that hit before it are not counted.
---@param seconds number
---@return boolean set
function SpellGeometry.SeekReplay(seconds) end

---Ends the replay and removes its areas and grid.
function SpellGeometry.StopReplay() end

---The next counting area of a replay to hit.
---@class Api.SpellGeometry.ReplayNextHit
---@field In number # Seconds until it hits.
---@field Action integer
---@field Id string # The replay area's Id in SpellGeometry's area lists.
---@field PlayerInside boolean # The character stands in it now.
---@field WayInside boolean? # The place the dodge's way stands at when it hits lies in it; nil without a way.

---The replay's own dodge, like GetDangerDodge and GetDangerGridPlan for an addon's grid.
---@class Api.SpellGeometry.ReplayDodge
---@field State "idle"|"waiting"|"walking"|"holding"
---@field Why string? # Why it is idle: "noGrid", "noSearch", "noWalk", "searching", "offGrid", "offFloor" or "nothingToAvoid".
---@field CastBudget number? # Seconds a cast started now may take before the walk must go on; 0 while urgent, nil while idle.
---@field Urgent boolean # Only instant actions now.
---@field ArriveIn number? # Seconds until the way reaches its first place.
---@field X number? # The place the walk goes to.
---@field Y number?
---@field Z number?
---@field Safe boolean # No moment of the way lies in a danger area.
---@field HitSeconds number # Seconds of the way inside danger areas.
---@field HitWeight number # Summed weight of the hits the way takes.
---@field Blocked boolean # The walk does not move the character.

---@class Api.SpellGeometry.Replay
---@field Id string
---@field State "loading"|"playing"|"paused"|"ended"
---@field Reason string? # Why it ended: "finished", "combat", "territory", "grid" (another danger grid was set), "unreadable", "not recorded" (Only found nothing in the fight, or fewer occurrences) or "no floor" (no navigation floor around the player).
---@field Time number # Seconds into the fight.
---@field Seconds number # Its length.
---@field At "player"|"origin"
---@field Walk boolean
---@field Speed number
---@field Occurrence integer? # With Only: the occurrence played.
---@field Occurrences number[]? # With Only: when each occurrence's first area hits, in seconds into the fight; its length is the occurrence count.
---@field Loop boolean
---@field Rounds integer # Rounds played to their end.
---@field Hits integer # Times the character stood inside a counting area when it hit, over every round.
---@field HitWeight number # Their summed weight.
---@field LastHitAction integer? # Action of the last such hit.
---@field LastHitTime number?
---@field ActiveAreas integer
---@field SecondsInside number # Fight seconds the character stood inside a shown counting area.
---@field Walks integer # Dodge walks started.
---@field PlaceChanges integer # Times a walk under way changed its place.
---@field NextHit Api.SpellGeometry.ReplayNextHit? # While it plays or is paused.
---@field Dodge Api.SpellGeometry.ReplayDodge? # While it plays or is paused.

---The running or last replay, or nil.
---@return Api.SpellGeometry.Replay? replay
function SpellGeometry.GetReplay() end

---Deletes one recorded fight's file.
---@param id string
---@return boolean deleted
function SpellGeometry.DeleteRecording(id) end

---Addon-owned navigation API. Only one native follower can move the player at once.
---Which to use:
--- * Navigation.CreateController(): an addon that walks somewhere; it waits, retries and recovers.
--- * Navigation.NavigateTo(x, y, z): a one-off walk on this addon's default query, no recovery.
--- * Navigation.CreateQuery(): path searches and distances without moving.
--- * Movement.MoveTo(x, y, z): steering in a straight line, without pathfinding.
---While it follows a path, the native follower also keeps the gameplay camera behind the
---player (standard controls only): it eases toward the player's heading and tilts at most
---8 degrees with the slope around the user's level-ground pitch (20 to 60 degrees down;
---38 when the user picks a pitch outside that range). User camera input pauses it until
---1.5 seconds after the last movement; a changed pitch becomes the new level-ground pitch.
---While following on foot, it may jump over a narrow obstacle up to 1.5 yalms above
---the current feet. Physical collision probes check player width, headroom and
---level landing ground. Requires at least 6.75 yalms ahead on one straight walking
---stretch for a running jump; aligned short waypoints can provide it together.
---After 0.5 seconds blocked at near-zero speed, on foot or mounted, it can try a
---short hop instead: check a local 1.75-yalm area and jump toward the route; the
---held movement carries it about 4.4 yalms, a landing that must stay on the route
---and not pass the route's end. Mounted running jumps, transitions, water and uncertain clearance
---skip these jumps. When that check refuses on foot (a slope steeper than the game
---walks, a step above 1.5 yalms), it jumps toward the route anyway, once a second,
---at most 3 times until the route progresses.
---Walking routes also drop off ledges 1 to 6 yalms high and, on foot, jump up
---ledges up to 1.5 yalms high. At open corners the follower turns early toward
---the next leg where the floor allows it. A player who leaves the route's floor
---(a fall or a climb) stops while a new route is planned from there; the follow
---continues on it, or ends with RepathRequired when none is found.
---Takeoff and landing legs are planned at the width of the company chocobo, so a descent keeps
---off walls. A landing that stops coming down for 2.5 seconds marks its point as avoided and
---asks for a new route.
---If a mounted hop triggers the game's automatic takeoff, the follower lands
---before resuming the walking route.
---A flight route while on foot summons a usable company chocobo (Mount ID 1),
---stands while it mounts, then takes off. Mount/flight-disabled
---areas refuse mounting; the player then stands until the bounded mode timeout ends it.
---On foot, a walking route with at least 10 yalms left uses Sprint whenever it is
---usable, also in combat.
---Native query submissions return booleans, unlike the general command status convention.
---@class Api.Navigation
---@type Api.Navigation
Navigation = {}

---Create a Lua controller with its own query. Defaults allow walking/swimming and
---supported off-mesh links; flying/diving require explicit SetModes on GetQuery().
---Unknown options and invalid values raise. All handles become disabled on addon unload.
---Raises if the installed API-Lib lacks the controller helper. Nil while the
---query limit is reached (see Navigation.CreateQuery); ask again later.
---@param options? Api.Navigation.ControllerOptions
---@return Api.Navigation.Controller? controller
---@return string? why "QueryLimit" when there is no controller.
function Navigation.CreateController(options) end

---Advanced reusable search/filter/result. At most 16 retained queries per addon and
---64 total, including each addon's default request and controllers' queries.
---At the limit it returns nil; ask again later.
---@return Api.Navigation.Query? query
---@return string? why "QueryLimit" when there is no query.
function Navigation.CreateQuery() end

---Submit the default query from the player position. Planning runs in frame slices;
---following starts only after the route is complete and fully smoothed.
---False may leave the preceding result unchanged (no player or another owner).
---Use CreateController for automatic waiting and recovery. Cancel pending work first.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
function Navigation.NavigateTo(x, y, z) end

---The query Navigation.NavigateTo uses, to read its progress or route.
---@return Api.Navigation.Query query # This addon's default query, not a controller's query.
function Navigation.GetDefaultQuery() end

---@class Api.Navigation.FollowerTraceEvent
---@field Time number # Milliseconds, the follower's monotonic clock.
---@field Kind "start"|"localize"|"aim"|"repair"|"jump"|"mount"|"mode"|"stall"|"hold"|"end"
---@field X number
---@field Y number
---@field Z number
---@field Text string # What was decided, for example the repair reason, the jump probe's verdict or, for "end", the end state and why ("repath required: no repaired route").

---The native follower's last 64 decisions, oldest first, kept across follows:
---route starts, where the player was found on or off the route, steering target
---changes, repairs, jump presses with their reasons, mounts, mode waits, stalls,
---holds while the game takes no movement (a cutscene) and how each follow ended. For diagnosing a stuck or wandering walk; a fresh copy each call.
---@return Api.Navigation.FollowerTraceEvent[] events
function Navigation.GetFollowerTrace() end

---Adds a place the addon found cut off on the mesh (for example a failed IsReachable)
---to the zone's navigation failure log, shown as a "Check" row on the navigation window's
---Failures page. A repeat within 1 m and 60 s raises the row's count. Raises for an empty
---reason or positions that are not finite.
---@param reason string What was not reached; cut to 200 bytes.
---@param x number Start, usually the player.
---@param y number
---@param z number
---@param tx number The place not reached.
---@param ty number
---@param tz number
---@return boolean recorded # False while no zone mesh is loaded.
function Navigation.ReportFailure(reason, x, y, z, tx, ty, tz) end

---Cancel this addon's default request. Other queries/controllers are unaffected.
function Navigation.Stop() end

---@return boolean ready # A voxel map exists and its navigation graph is ready.
function Navigation.IsReady() end

---The navigation mesh's state, as plain values (no table), cheap enough for every
---update. Plan and walk only while ready and neither building nor rebuilding:
---a target "not on the mesh" may just not be built or connected yet. Plan again
---when the revision changes (an edit or a rebuild changed what is reachable).
---@return boolean ready # A map of the player's territory exists and its navigation graph is ready. False from a zone change until the zone's mesh is loaded or built, also while the previous zone's map is still loaded.
---@return boolean building # The mesh is being created: a scan, or from the zone change until the new mesh is built, in a zone without a saved mesh and in every duty that forbids mounts (each entry builds its mesh).
---@return boolean rebuilding # Reachability is being rebuilt: changed sectors, an edit that settles, a run that replaces connections, or the connectivity restore right after a map load. A background run that keeps the graph usable does not count.
---@return boolean failed # The last connectivity run failed; it runs again after the next edit or Refresh in the navigation editor.
---@return number revision # Changes with every change of the navigation graph.
function Navigation.GetState() end

---Builds the zone's mesh again from the game's geometry, for a zone whose rooms change
---such as a deep dungeon floor. The build waits until the game's layouts are ready, as the
---automatic mesh does, and replaces an automatic mesh that has not started. The new mesh is
---not saved. Navigation.GetState counts as building from this call until the mesh is done.
---@return boolean started # False while another build runs or no mesh can be edited.
function Navigation.RebuildMesh() end

---Replaces the areas every new route keeps out of, for what the mesh does not know such as
---deep dungeon traps or an enemy's lasting attack area. Each is a circle, donut, cone or
---rectangle on the ground, counted from 5 yalms below to 5 yalms above its Y. An area
---costs, it does not block: a route still crosses one when there is no other way. A route
---already walked is not planned again. Stuck marks of the walk come first; a change of
---mesh ends the areas. While the navigation path is shown, the areas are drawn crossed
---out on the ground in the path's color. Raises for more than 8 areas or an invalid area.
---@param areas? (Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea)[] An AreaInput table, which needs Y, or a danger area handle of this update. Each reaches at most 50 yalms from its origin. nil or empty clears.
function Navigation.SetAvoidedAreas(areas) end

---Native reusable query handle. Configure or submit path queries only when not pending;
---Cancel first to reuse it. Synchronous spatial reads, including IsReachable,
---remain available while a path is pending. Configure filters before following. Distances/positions
---use yalms. Path, distance and entity-route requests run asynchronously in frame
---slices until completion; a frame allowance never discards a route. IsReachable
---and its bounded endpoint lookup remain synchronous.
---Event.Navigation.PathReady and query.IsPending describe result availability. Every request, including
---NavigateTo, stays pending until its route is complete and fully smoothed; nothing
---moves before that. Points, segments and Distance stay stable for the RequestId,
---and NavigateTo follows exactly those points.
---Planning avoids only what the navigation mesh knows and the areas set with
---Navigation.SetAvoidedAreas. Other hazards such as enemy attack areas are not
---avoided along the route; check the destination yourself, and sample other
---positions if needed. Never wait for a request inside one call:
---submit it, return, and read IsPending on a later update.
---Path data can be retained after a mesh edit; check IsCurrent before consuming it.
---Spatial methods return valid, x, y, z, distance, voxelType, isEdge, elapsedMs.
---Radius is 0..100; inspect valid before using hit values.
---@class Api.Navigation.Query
---@field IsCurrent boolean # Result is valid and matches the current mesh revision.
---@field IsActive boolean # Native follower is Following or WaitingForMode.
---@field IsPending boolean # Waiting for the complete, smoothed result. Clears once per request.
---@field RequestId integer # Compare to reject events from older requests.
---@field Status integer # NavigationStatus.
---@field Error integer # NavigationError for the path query.
---@field ErrorDetail string? # English text naming the search stage that failed, such as "no ground route between two route stops the region graph joins"; nil while pending, after success and for errors before the search (NoMap, StartNotOnNavMesh, Cancelled). Text may change between versions; compare Error, not this.
---@field FollowState integer # NavigationFollowState.
---@field FollowError integer # NavigationError for the follower; may be None on failure.
---@field PointCount integer? # Nil while pending.
---@field SegmentCount integer? # Nil while pending.
---@field Distance number? # Smoothed route length in yalms; nil without a complete result.
---@field ElapsedMs number
---@field NodesExplored integer
---@field SetModes fun(self: Api.Navigation.Query, walk: boolean, swim: boolean, fly: boolean, dive: boolean, offMesh?: boolean) # offMesh defaults true; clears path.
---@field SetCosts fun(self: Api.Navigation.Query, edge: number, fly: number, dive: number, preferFlightDistance: number) # Each 0..10000; clears path.
---@field SetTypeCost fun(self: Api.Navigation.Query, voxelType: integer, cost: number) # Voxel type 0..7, cost 0..10000; clears path. Defaults: 1 for every type, 1.15 for NoLanding (3), so walks keep to landable floor where both ways are open.
---@field SetSnapRadii fun(self: Api.Navigation.Query, surface: number, waypoint: number) # Each 0..100 yalms; clears path.
---@field SetArrivalRadius fun(self: Api.Navigation.Query, radius: number) # 0.1..10 yalms, default 0.5.
---@field SetMaxExpansions fun(self: Api.Navigation.Query, count: integer) # Explicit expansion limit, 1..100000; clears path. No default expansion limit.
---@field SetVariation fun(self: Api.Navigation.Query, seed: integer) # 0..4294967295; clears path. Without a call, routes use a seed of the player's character, so each character walks its own line. Zero plans the exact route; other seeds move ground points up to about 1 yalm sideways, never near route ends, links, ledges, water or walls. Configure before planning.
---@field SetMount fun(self: Api.Navigation.Query, ride: boolean, mountId?: integer) # ride: mount for walking stretches with at least 40 yalms left where the zone allows it (the player stands for the cast; a refused mount walks on). mountId: Mount sheet row to use for riding and flight; 0 or nil picks a random unlocked mount no larger than the company chocobo. Configure while idle.
---@field SetWalkSlowly fun(self: Api.Navigation.Query, walkSlowly: boolean) # true: routes of this query are followed in the game's walk mode, without Sprint or running jumps (narrow stairs, ledges). Walk mode ends with the route. Default false. Configure while idle.
---@field FindPathAsync fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean # Async submission; publishes the optimized path. Inspect Status after IsPending clears. A target the start cannot reach exactly (inside a crystal, on a cut-off patch) ends at the nearest reachable position within 4 yalms; the last point shows where. NavigateTo and IsReachable do the same.
---@field FindPath fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean # Deprecated async submission alias of FindPathAsync; true means accepted, not completed.
---@field FindDistanceAsync fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean # Distance-only async query; waits for optimization before publishing Distance.
---@field PathDistance fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean # Deprecated async submission alias of FindDistanceAsync; inspect Distance/Error after completion.
---@field FindEntityAsync fun(self: Api.Navigation.Query, entities: Api.EntityQuery, limit?: integer): boolean # Shortest complete route among up to 1..16 nearby candidates; default 8. Does not follow.
---@field GetEntity fun(self: Api.Navigation.Query): Api.Entity? # Selected candidate, if query is current and entity still available.
---@field SamplePosition fun(self: Api.Navigation.Query, x: number, y: number, z: number, radius: number, fromX: number?, fromY: number?, fromZ: number?): boolean, number, number, number, number, integer, boolean, number # Nearest connected (reached) navigable surface within radius; collision-only geometry is skipped. With fromX, fromY, fromZ (all three or none), only surfaces a route from that position can reach under the query filter count, so floor behind an exit box or a wall is skipped; false when none is in range or the from position is not on the navmesh. Surfaces beyond 1.5 yalms must be in sight of the point, from 1.8 yalms (player height) above both; the sight ray first leaves geometry the point lies in (a crystal) and passes map bounds (exits are wrapped in them). Among surfaces within 8 yalms of the nearest one, the nearest in sight wins; when none of up to 64 spread-out surfaces is in sight, the nearest surface does. Radius 0..100 yalms; no time limit. Returns found, x, y, z, distance, voxel type, edge, elapsed ms.
---@field FindClosestEdge fun(self: Api.Navigation.Query, x: number, y: number, z: number, radius: number): boolean, number, number, number, number, integer, boolean, number # Nearest walkable edge within radius (0..100 yalms), as SamplePosition returns; false when none or after 100 ms.
---@field GetRandomPoint fun(self: Api.Navigation.Query, x: number, y: number, z: number, radius: number): boolean, number, number, number, number, integer, boolean, number # Random navigable point within radius (0..100 yalms), as SamplePosition returns; false when none or after 100 ms.
---@field GetRandomReachablePoint fun(self: Api.Navigation.Query, x: number, y: number, z: number, radius: number): boolean, number, number, number, number, integer, boolean, number # As GetRandomPoint, reachable from (x, y, z); false when none or after 100 ms.
---@field GetDistanceToEdge fun(self: Api.Navigation.Query, x: number, y: number, z: number, radius: number): boolean, number # valid, distance. Radius 0..100.
---@field GetLocalRegionVoxelCount fun(self: Api.Navigation.Query, x: number, y: number, z: number): integer? # Nil while no navigation map is ready (as Navigation.GetState); 0 when the point is on no reached surface.
---@field IsReachable fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean # Synchronous endpoint lookup and region reachability check; no time limit.
---@field FindRouteBreak fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): string?, number?, number?, number? # Where a route ends under this query's modes. Returns kind, then the reachable position nearest to the target, to within a few yalms. Kind: Connected (the mesh joins both ends; the position is the target's), Gap, OneWay (the end leads to the start but not back) or SearchLimit (time ran out; the best position so far). Nil when an end is not on the mesh or no map is ready. Synchronous, about 100 ms at most.
---@field Raycast fun(self: Api.Navigation.Query, x: number, y: number, z: number, tx: number, ty: number, tz: number): boolean, number, number, number, number, integer, boolean, number, boolean # Spatial hit tuple followed by reachedTarget. Follows the surface to the first leaf it cannot traverse; no time limit.
local NavigationQueryHandle = {}

---Cancel the search and following owned by this query. Does not stop another owner.
function NavigationQueryHandle:Cancel() end

---Async route from current player position, followed automatically once it is complete and smoothed.
---May return false without changing RequestId/Status/Error on contention/no player.
---Planning excludes action link types without a native default or this query's override.
---Retarget: while this query moves the player (FollowState Following), a new destination
---does not stop the player. The route is planned from a point about 4 yalms ahead on the
---current path and joined on there once ready; the player keeps walking meanwhile and
---the query is pending with a new RequestId. Another NavigateTo replaces a retarget still
---pending. When the join fails (the player passed that point or arrived, the path changed,
---or no route was found), the player stops and the route is planned from where it stands,
---under the same RequestId.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
function NavigationQueryHandle:NavigateTo(x, y, z) end

---Start following a complete current result. Refuses other active/pending owners.
---Uses the same bounded low-obstacle jump check as NavigateTo.
---@return boolean started
function NavigationQueryHandle:Follow() end

---@return number progress # Fraction by waypoint index, 0..1.
---@return number remainingDistance
---@return integer requiredMode # NavigationMode bits.
---@return number targetX
---@return number targetY
---@return number targetZ
function NavigationQueryHandle:GetFollowProgress() end

---Override one action for this query. Pass nil to restore native behavior.
---Configure while idle, before planning; pending/following queries reject changes.
---Interact/Teleport require a handler to enter a route.
---Overrides survive Cancel/retries; explicit nil or addon unload releases them.
---An active traversal calls the handler each tick until Complete/Failed or timeout.
---Complete still requires reaching the actual target and its configured facing.
---Errors or invalid results fail the traversal. Cancellation detaches it immediately.
---@param traversalType integer # NavigationTraversalType.
---@param handler? Api.Navigation.TraversalHandler
function NavigationQueryHandle:SetTraversalHandler(traversalType, handler) end

---@param index integer # 1-based path point index.
---@return number x
---@return number y
---@return number z
---@return integer voxelType
---@return boolean isEdge
---@return integer waypointType # 0 surface, 1 air, 2 underwater.
---@return integer offMeshLinkId # 0 for no link.
---@return integer offMeshDirection # 0 A to B, 1 B to A.
function NavigationQueryHandle:GetPoint(index) end

---@param index integer # 1-based segment index.
---@return integer mode
---@return integer startIndex # 1-based point index.
---@return integer endIndex # 1-based point index.
---@return number distance
---@return integer offMeshLinkId
---@return integer offMeshDirection
function NavigationQueryHandle:GetSegment(index) end

---Use in a generic for loop: `for index, x, y, z in query:IteratePoints() do`.
---Yields the 1-based point index, then the values of GetPoint. Raises when the
---query starts another request before the loop ends.
---@return fun(...): integer?, number, number, number, integer, boolean, integer, integer, integer iterator
---@return nil state
---@return integer start
function NavigationQueryHandle:IteratePoints() end

---Use in a generic for loop: `for index, mode, startIndex, endIndex in query:IterateSegments() do`.
---Yields the 1-based segment index, then the values of GetSegment. Raises when the
---query starts another request before the loop ends.
---@return fun(...): integer?, integer, integer, integer, number, integer, integer iterator
---@return nil state
---@return integer start
function NavigationQueryHandle:IterateSegments() end

---World shapes an addon draws with the native renderer, and screen and world
---projection. Shapes are copied when submitted and belong to the calling addon;
---they are removed when it unloads and when Lua resets, and timed shapes also on
---a zone change. Positions are world coordinates in yalms, headings radians with
---forward = (sin heading, 0, cos heading), colors 0xAARRGGBB integers
---(Overlay.Color builds one). Frame shapes (Line to Text, Draw) are drawn for one
---update: call them every update while the shape should stay. They are published
---at the start of the next update, so they appear one update late. Timed shapes
---(SetShape) stay until they expire or are removed. Only timed shapes follow uneven
---ground; frame shapes draw flat at their height. A full budget returns false.
---@class Api.Overlay
---@field Kind Api.Overlay.Kind
---@field LabelLevel Api.Overlay.LabelLevel
---@field Flag Api.Overlay.Flag
---@field Limits { FrameShapesPerAddon: integer, TimedShapesPerAddon: integer, TextBytes: integer }
---@type Api.Overlay
Overlay = {}

---@class Api.Overlay.Kind
---@field Line 1
---@field Arrow 2
---@field Circle 3
---@field Donut 4
---@field Cone 5
---@field Rect 6
---@field Text 7

---How urgent a label is. Each level draws a stronger plate behind the text.
---@class Api.Overlay.LabelLevel
---@field Note 1 # Normal size on a translucent plate. Not drawn while off screen.
---@field Alert 2 # Larger on a solid plate. Stays at the screen edge with an arrow while off screen.
---@field Now 3 # Largest on a plate filled with the label's color, with a pulse. Stays at the screen edge like Alert.

---Flags for the frame calls; combine with bit.bor.
---@class Api.Overlay.Flag
---@field ThroughGeometry 1 # Draw on top of walls and terrain.
---@field Terrain 2 # Follow uneven ground; timed shapes only.
---@field FollowHeading 4 # Rotate an anchored shape with its anchor.

---A shape table for Overlay.Draw and Overlay.SetShape. Unknown fields raise.
---With anchor, position (default 0,0,0) is an offset from the anchored object; with
---followHeading the offset and heading turn with it. A line or arrow end without
---endAnchor is an offset from the anchor too. A shape whose anchor disappears is not drawn.
---@class Api.Overlay.Shape
---@field kind integer # Overlay.Kind value.
---@field position? { x: number, y?: number, z: number }
---@field anchor? Api.Entity|integer # Entity or game object ID.
---@field endPosition? { x: number, y?: number, z: number } # Line and Arrow.
---@field endAnchor? Api.Entity|integer # Line and Arrow.
---@field followHeading? boolean
---@field heading? number # Cone and Rect.
---@field radius? number # Circle, Donut and Cone, up to 300.
---@field innerRadius? number # Donut, below radius.
---@field halfAngle? number # Cone, radians up to pi.
---@field length? number # Rect, up to 300.
---@field halfWidth? number # Rect, up to 150.
---@field thickness? number # Outline half-width in yalms, 0.005 to 1; default 0.03.
---@field color? integer # Outline or text color; default white.
---@field fillColor? integer # Area fill; default none.
---@field throughGeometry? boolean
---@field terrain? boolean
---@field text? string # Text, up to 128 bytes.
---@field level? integer # Text only: Overlay.LabelLevel value for a label; default plain text.

---A line between two world points for this update. Returns false when the frame budget is full.
---@param x1 number
---@param y1 number
---@param z1 number
---@param x2 number
---@param y2 number
---@param z2 number
---@param color? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Line(x1, y1, z1, x2, y2, z2, color, thickness, flags) end

---A line with an arrow head at the second point, for this update. Returns false when the frame budget is full.
---@param x1 number
---@param y1 number
---@param z1 number
---@param x2 number
---@param y2 number
---@param z2 number
---@param color? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Arrow(x1, y1, z1, x2, y2, z2, color, thickness, flags) end

---A circle of radius yalms around a world point, for this update. Returns false when the frame budget is full.
---@param x number
---@param y number
---@param z number
---@param radius number
---@param color? integer
---@param fillColor? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Circle(x, y, z, radius, color, fillColor, thickness, flags) end

---A ring between innerRadius and radius yalms around a world point, for this update.
---@param x number
---@param y number
---@param z number
---@param innerRadius number
---@param radius number
---@param color? integer
---@param fillColor? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Donut(x, y, z, innerRadius, radius, color, fillColor, thickness, flags) end

---A cone from a world point along heading (radians), halfAngle radians wide on each side, radius yalms long, for this update.
---@param x number
---@param y number
---@param z number
---@param heading number
---@param halfAngle number
---@param radius number
---@param color? integer
---@param fillColor? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Cone(x, y, z, heading, halfAngle, radius, color, fillColor, thickness, flags) end

---A rectangle that starts at the point and extends length yalms along heading.
---@param x number
---@param y number
---@param z number
---@param heading number
---@param length number
---@param halfWidth number
---@param color? integer
---@param fillColor? integer
---@param thickness? number
---@param flags? integer
---@return boolean added
function Overlay.Rect(x, y, z, heading, length, halfWidth, color, fillColor, thickness, flags) end

---Text centered on a world position.
---@param x number
---@param y number
---@param z number
---@param text string
---@param color? integer
---@return boolean added
function Overlay.Text(x, y, z, text, color) end

---A label for messages the player must see in a busy scene: near-white text on a
---dark plate, with color as its accent. Labels do not cover each other; the more
---urgent one keeps its place and the other moves up.
---@param x number
---@param y number
---@param z number
---@param text string
---@param color? integer Accent color; its alpha fades the whole label. Default white.
---@param level? integer Overlay.LabelLevel value; default Note.
---@return boolean added
function Overlay.Label(x, y, z, text, color, level) end

---Draws one shape table for this update; use it for anchored frame shapes.
---@param shape Api.Overlay.Shape
---@return boolean added
function Overlay.Draw(shape) end

---Adds or replaces one of the calling addon's timed shapes by ID. The shape appears
---after delay seconds and stays for duration seconds. At most 256 per addon.
---@param id string Up to 128 bytes, scoped to the calling addon.
---@param shape Api.Overlay.Shape
---@param duration number Seconds, up to 600.
---@param delay? number Seconds, 0 to 300; default 0.
---@return boolean added
function Overlay.SetShape(id, shape, duration, delay) end

---Removes one of the calling addon's timed shapes; false when no shape has that ID.
---@param id string
---@return boolean removed
function Overlay.RemoveShape(id) end

---Removes every timed shape of the calling addon.
function Overlay.ClearShapes() end

---@return integer frameShapes Shapes submitted this update.
---@return integer timedShapes
function Overlay.GetShapeCounts() end

---Projects a world position with the active game camera.
---@param x number
---@param y number
---@param z number
---@return number? screenX Client-area pixels; nil without a camera.
---@return number? screenY
---@return boolean? visible False when the point is off screen or behind the camera.
function Overlay.WorldToScreen(x, y, z) end

---Casts a ray from a client-area pixel through the scene and returns the first collision hit.
---@param screenX number
---@param screenY number
---@return number? x
---@return number? y
---@return number? z
function Overlay.ScreenToWorld(screenX, screenY) end

---@return number? screenX Cursor position in client-area pixels.
---@return number? screenY
function Overlay.GetMouseScreenPosition() end

---The world position under the mouse cursor, or nil when the ray hits nothing.
---@return number? x
---@return number? y
---@return number? z
function Overlay.GetMouseWorldPosition() end

---Packs red, green, blue and alpha (0 to 255) into a 0xAARRGGBB color. API-Lib.
---@param red number
---@param green number
---@param blue number
---@param alpha? number Default 255.
---@return integer color
function Overlay.Color(red, green, blue, alpha) end

---Returns the color with another alpha (0 to 255). API-Lib.
---@param color integer
---@param alpha number
---@return integer color
function Overlay.WithAlpha(color, alpha) end

---Draws a SpellGeometry area table for this update. API-Lib.
---@param area Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea
---@param color integer
---@param fillColor? integer
---@param thickness? number
---@param flags? integer
---@return boolean drawn
function Overlay.DrawArea(area, color, fillColor, thickness, flags) end

---Draws a circle under an entity for this update; addHitbox adds its hitbox radius. API-Lib.
---@param entity Api.Entity|integer Entity or game object ID.
---@param radius number
---@param color integer
---@param fillColor? integer
---@param addHitbox? boolean
---@return boolean drawn
function Overlay.DrawCircleOn(entity, radius, color, fillColor, addHitbox) end

---Draws a line between two entities for this update. API-Lib.
---@param first Api.Entity|integer Entity or game object ID.
---@param second Api.Entity|integer Entity or game object ID.
---@param color integer
---@param thickness? number
---@param flags? integer
---@return boolean drawn
function Overlay.DrawLineBetween(first, second, color, thickness, flags) end

---Draws text above an entity for this update. API-Lib.
---@param entity Api.Entity|integer Entity or game object ID.
---@param text string
---@param color? integer
---@param height? number Yalms above its position; default its height plus 0.5.
---@return boolean drawn
function Overlay.DrawTextOn(entity, text, color, height) end

---Draws a label (see Overlay.Label) above an entity for this update. API-Lib.
---@param entity Api.Entity|integer Entity or game object ID.
---@param text string
---@param color? integer
---@param level? integer Overlay.LabelLevel value; default Note.
---@param height? number Yalms above its position; default its height plus 0.5.
---@return boolean drawn
function Overlay.DrawLabelOn(entity, text, color, level, height) end

---Settings rows (API-Lib): the label-and-control rows of MinionCore's mode
---sections, for any addon's settings: a gray bar one frame high, the label at
---the left, the control from one shared label column. Sizes follow the frame
---height (font size and UI scale). Draw calls only: call them in a mode
---section's OnDraw, a window or a routine's OnSettings. No call makes a table.
---`id` is unique among the rows of one window; rows do not nest. In a narrow
---window the label column shrinks and labels are cut with "...", so the
---control keeps four frame heights.
---```lua
---local LABELS = { "Pause at each point", "Distance (yalms)" }
---local pause, distance = true, 5
---function OnRender()
---    -- inside a window:
---    local column = SettingRows.Column(LABELS)
---    local changed
---    changed, pause = SettingRows.Switch("pause", LABELS[1], pause, column)
---    changed, distance = SettingRows.Number("distance", LABELS[2], distance, column, 3, 20)
---end
---```
---@class Api.SettingRows
---@type Api.SettingRows
SettingRows = {}

---The label column for a set of rows: the widest label. Measure every row's
---label once per draw and pass the result to each row. Build `labels` once.
---@param labels string[]
---@return number width Pixels.
function SettingRows.Column(labels) end

---Starts a row for a custom control: draws the bar and the label and leaves the
---cursor where the control starts. Draw one control one frame high, then End.
---Raises while a row is still open (that row is then forgotten).
---@param id string
---@param label string
---@param column number From Column.
---@return number right The control's right edge, in screen pixels.
function SettingRows.Begin(id, label, column) end

---Ends the row Begin started; the cursor goes to the next line. Raises without Begin.
function SettingRows.End() end

---A switch row; a click on the switch flips it.
---@param id string
---@param label string
---@param value boolean
---@param column number From Column.
---@param enabled? boolean False: dimmed, clicks ignored. Default true.
---@return boolean changed
---@return boolean value
function SettingRows.Switch(id, label, value, column, enabled) end

---A whole-number row, four frame heights wide. Typed values are clamped to
---minimum..maximum and snapped to step from minimum.
---@param id string
---@param label string
---@param value integer
---@param column number From Column.
---@param minimum integer
---@param maximum integer
---@param step? integer Default 1; below 1 counts as 1.
---@param enabled? boolean False: edits ignored. Default true.
---@return boolean changed
---@return integer value
function SettingRows.Number(id, label, value, column, minimum, maximum, step, enabled) end

---A dropdown row that fills the row.
---@param id string
---@param label string
---@param items string[] The choices' texts, at least one.
---@param selected integer Index into items.
---@param column number From Column.
---@param enabled? boolean False: picks ignored. Default true.
---@return boolean changed
---@return integer selected
function SettingRows.Choice(id, label, items, selected, column, enabled) end

---A read-only row: the value on the field color, cut to fit with "..."; on
---hover the whole value and `tooltip`.
---@param id string
---@param label string
---@param text string
---@param column number From Column.
---@param tooltip? string
---@param color? integer 0xAARRGGBB for the value. Default: the text color.
function SettingRows.Status(id, label, text, column, tooltip, color) end

---One icon button in the free slot at the right end of the row drawn just
---before, such as "edit this" or "reset". Drawn like the MinionCore panel's
---icon buttons. Raises unless a row ended right before it in this window and
---frame; one button per row.
---```lua
---SettingRows.Status("route", "Route", routeName, column)
---if SettingRows.IconButton(Icons.Pen, "Edit the route", editorOpen) then
---    editorOpen = not editorOpen
---end
---```
---@param icon string One glyph from Icons.
---@param tooltip? string
---@param lit? boolean Filled while the view it opens shows.
---@param enabled? boolean False: dimmed, clicks ignored. Default true.
---@return boolean pressed
function SettingRows.IconButton(icon, tooltip, lit, enabled) end

---Short on-screen messages. The user can turn alerts off or move them on the General
---page; Show then still returns an ID but nothing is drawn. Alerts belong to the
---calling addon and disappear when it unloads.
---@class Api.Alerts
---@field Severity { Info: 0, Success: 1, Warning: 2, Error: 3 }
---@field Limits { TextBytes: integer, StickyTextBytes: integer, AlertsPerAddon: integer, MinSeconds: number, MaxSeconds: number }
---@type Api.Alerts
Alerts = {}

---Shows an alert. seconds is clamped to 0.5 to 30; default 4.
---A sticky alert stays until the player clicks its X, shows the local time it came
---(HH:MM) and has a button that copies its text; use it for warnings and errors the
---player must not miss, such as "your bot stopped". Sticky alerts queue across all
---addons: the newest two are drawn with a "+N more" count of the others, closing one
---shows the next, and at most 20 are kept (a new one replaces the oldest). The same
---addon, severity and text again counts up ("x3") on the existing alert and moves it
---to the newest place, returning its ID. A sticky alert shows up to 5 rows; the mouse
---wheel over it scrolls to the rest.
---@param text string Up to 256 bytes, 1024 for a sticky alert. "\n" starts a new row.
---@param severity? integer Alerts.Severity value; default Info.
---@param seconds? number Ignored for sticky alerts.
---@param sticky? boolean Default false. Raises unless severity is Alerts.Severity.Warning or Alerts.Severity.Error.
---@return integer? id Nil while the user turned alerts off (General page), when the text is invalid or the addon already shows 8 timed alerts.
function Alerts.Show(text, severity, seconds, sticky) end

---Closes one alert by the ID Alerts.Show returned; false when it is already gone.
---@param id integer
---@return boolean dismissed
function Alerts.Dismiss(id) end

---Removes every alert of the calling addon.
function Alerts.Clear() end

---Plays a game UI sound through the game's own sound function, at the user's game volume.
---Sound effect IDs below 13012 and zingle IDs 1000000 to 1000178 play; the game ignores
---other IDs. The <se.1> to <se.16> chat sounds are IDs 37 to 52 (the game's chat sound
---path adds 36). Unlike Show, this does not follow the user's alert switch.
---@param effectId integer
---@return boolean submitted
---@return string status Submitted or Unavailable.
function Alerts.PlaySound(effectId) end

---The eight field markers (waymarks). Numbers are 1 to 8 for A, B, C, D, 1, 2, 3, 4.
---Place and Clear call the game's own marker functions, so the game's rules apply:
---markers work only where the game allows them and change at most every 500 ms.
---@class Api.Waymarks
---@field Count integer # 8.
---@field Names string[] # { "A", "B", "C", "D", "1", "2", "3", "4" }
---@field SavedPresetCount integer # 30, the slots of the game's Waymark window.
---@type Api.Waymarks
Waymarks = {}

---A position table for Waymarks.PlacePreset and saved presets.
---@class Api.Waymarks.Position
---@field x number
---@field y number
---@field z number

---One preset saved in the game's Waymark window.
---@class Api.Waymarks.SavedPreset
---@field slot integer # 1 to 30.
---@field contentFinderConditionId integer # The duty the preset belongs to.
---@field markers table<integer, Api.Waymarks.Position> # Keyed 1 to 8; missing numbers are not saved.

---Returns whether the marker is placed and its position. All nil while no character is loaded.
---@param marker integer 1 to 8: A, B, C, D, 1, 2, 3, 4.
---@return boolean? active
---@return number? x Nil when the marker is not placed.
---@return number? y
---@return number? z
function Waymarks.Get(marker) end

---Places or moves a marker. Raises for a bad number or a non-finite position.
---@param marker integer 1 to 8: A, B, C, D, 1, 2, 3, 4.
---@param x number
---@param y number
---@param z number
---@return boolean submitted
---@return string status Submitted, Rejected or Unavailable.
---@return integer? result The game's code: 0 done, 1 bad index, 2 changed less than 500 ms ago, 3 limit reached, 4 not allowed here, 5 busy.
function Waymarks.Place(marker, x, y, z) end

---Removes a marker. Returns the same values as Place.
---@param marker integer 1 to 8: A, B, C, D, 1, 2, 3, 4.
---@return boolean submitted
---@return string status
---@return integer? result
function Waymarks.Clear(marker) end

---Removes every waymark with one game command. Returns the same values as Place.
---@return boolean submitted
---@return string status
---@return integer? result
function Waymarks.ClearAll() end

---Places all eight waymarks with one game command, like the game's Waymark window.
---Numbers missing from the table (or false) are removed. The game allows presets only
---in some content: result 6 means not here. Raises for a bad table or position.
---@param markers table<integer, Api.Waymarks.Position|false> Keyed 1 to 8.
---@return boolean submitted
---@return string status Submitted, Rejected or Unavailable.
---@return integer? result As Place, plus 6 presets not allowed in this content.
function Waymarks.PlacePreset(markers) end

---The game's saved presets that hold at least one marker. A new table each call; nil
---while no character is loaded.
---@return Api.Waymarks.SavedPreset[]? presets
function Waymarks.GetSavedPresets() end

---Places a saved preset. Like the game's Waymark window, only in the duty it was saved
---for: another duty returns false and Rejected without a game result.
---@param slot integer 1 to 30.
---@return boolean submitted
---@return string status
---@return integer? result
function Waymarks.PlaceSavedPreset(slot) end

---Sign markers (target markers) in the game's slot order: 1 to 5 Attack1 to Attack5,
---6 to 8 Bind1 to Bind3, 9 and 10 Ignore1 and Ignore2, 11 Square, 12 Circle, 13 Cross,
---14 Triangle, 15 to 17 Attack6 to Attack8. Your party sees them too.
---@class Api.Markers
---@field Count integer # 17.
---@field Names string[] # Attack1 ... Attack8 in slot order.
---@type Api.Markers
Markers = {}

---Object ID that carries a sign; nil when the sign is unused or no character is loaded.
---@param slot integer 1 to 17.
---@return integer? objectId
function Markers.Get(slot) end

---Sign slot on an object; nil when it has none.
---@param objectId integer
---@return integer? slot
function Markers.FindSlot(objectId) end

---Puts a sign on an object, as /mk does. A sign moves from its last object. Raises for a
---bad slot or an invalid target.
---@param slot integer 1 to 17.
---@param target Api.Entity|integer Entity handle or object ID.
---@return boolean submitted
---@return string status Submitted, Rejected, Unavailable (no such object) or NativeFault.
---@return integer? result The game's code: 0 done, 2 this sign changed less than 500 ms ago, 3 limit reached, 4 not allowed now, 5 busy.
function Markers.Set(slot, target) end

---Takes a sign away. Returns the same values as Set.
---@param slot integer 1 to 17.
---@return boolean submitted
---@return string status
---@return integer? result
function Markers.Clear(slot) end

-- ============================================================================
-- MinionCore: building bot modes and combat routines
-- ============================================================================
--
-- MinionCore decides what the bot does. It has two parts:
--
-- * The native host in the DLL (the Modes and Routines groups below). It owns
--   every registration, which mode and routine are active, Start/Stop, the
--   toggles, the MinionCore panel, its bar and its sidebar entry, and the
--   rules about who may change what. Every addon talks to this
--   host the same way, local or protected; there is no privileged path.
-- * The MinionCore addon (LuaMods/MinionCore). It is an ordinary addon that
--   registers MinionCore's own mode (Plan, whose plans are its picker
--   choices: Assist, Party Follow, Level up...) and the combat engine.
--   Your addon never needs its Lua code: addons run in separate environments,
--   so never read another addon's globals. Use the native groups.
--
-- Exactly one mode is active. The combat routine of the current job runs
-- beside the mode while the mode allows combat. The player chooses both; your
-- addon only offers them. The host shows them in one of two views, never both:
--   * The bar, while the panel is closed: Start/Stop, the routine's toggles
--     as equal tiles (glyph and letters, see toggles below) and small buttons
--     for the panel, the DPS/HPS meter, the mode's section and the party. A
--     drawer below the bar (above it near the screen's bottom edge) shows one
--     view at a time: the meter, the mode's compact section or the party.
--   * The panel: Start/Stop and the mode (or its chosen choice) on one card
--     with the bar's small buttons beside it (the mode's button, the bar, the
--     party and the meter), the mode's section right under the card, then the
--     routine per job with one button (the Combat Studio for data routines, or
--     the routine's OnSettings), the toggles, the meter and the party.
--   The sidebar entry shows the mode's glyph, a ring while running, and opens
--   the panel.
--
-- ORDER IN EACH UPDATE (game thread)
--   1. Native events are dispatched (Event.On handlers).
--   2. MinionCore: queued choices take effect (stop the old mode, start the new
--      one), the running mode's OnUpdate, then the routine's OnUpdate unless the
--      mode holds combat.
--   3. Every addon's OnUpdate, then its OnRender in a drawn update.
--   4. In a drawn update the MinionCore panel, bar and section window are drawn;
--      a routine's OnSettings runs only while its popup is open, section.OnDraw
--      only where the section shows. While the game is minimized or the GUI is hidden, steps 1 to
--      3 still run every update without OnRender, and nothing is drawn.
--   Callbacks run as the addon that registered them, inside the same error
--   boundary as event handlers. A Lua error in OnStart, OnUpdate or OnStop stops
--   MinionCore and shows a sticky error the player must close; the failing
--   entry gets no OnStop. An error in a routine's OnSettings only hides that
--   popup; an error in section.OnDraw only switches the section off.
--   Published settings use private GetSetting/SetSetting callbacks separately.
--   Ordinary accessor errors return failure and keep a healthy mode running.
--   Native/frame faults quarantine their exact owner after references end.
--   GetSettings returns copies; SetSetting needs the fresh settingsRevision,
--   reports actual invocation and readback, and never rolls back side effects.
--   MinionCore's own modes share the automated reaction settings: one value
--   for every mode, such as reactionHealBelow.
--   Discover the keys with GetSettings;
--   MinionCore.md beside this file describes them.
--
-- A MODE ADDON (LuaMods/MyFates/module.def)
--   [Module]
--   Name=MyFates
--   Version=1.0.0
--   Files=main.lua
--
-- LuaMods/MyFates/main.lua:
--   local function Update()
--       -- Decide, then act with small native calls. Keep it cheap: this runs
--       -- every update. Reuse handles; do not build tables per update.
--       if Player.HasCondition("Mounted") then
--           Modes.HoldCombat(true)      -- the routine pauses, it is not stopped
--           return
--       end
--       Modes.HoldCombat(false)
--       -- Movement, targeting and FATE logic go here.
--   end
--
--   local function DrawSection(view)
--       -- The mode's own GUI (see "THE MODE'S SECTION" below).
--       if view == "bar" then
--           GUI.Text("Next FATE: 120 yalms")   -- compact: one or two lines
--           return
--       end
--       -- Options go here too, as widgets only, never GUI.Begin/GUI.End.
--       GUI.TextWrapped("FATEs nearby, filters, history...")
--   end
--
--   function OnLoad()
--       Modes.Register({
--           id = "fates",                     -- the host calls it "MyFates:fates"
--           name = "FATEs",
--           description = "Moves to FATEs nearby and fights in them.",
--           icon = Icons.Star,
--           allowsCombat = true,
--           OnUpdate = Update,
--           OnStop = function() Movement.Stop() end,
--           section = { title = "FATE list", bar = true, OnDraw = DrawSection },
--       })
--   end
--
--   The mode appears on the mode card and in its picker.
--   Do not call Modes.Select or Modes.Start in OnLoad: the player decides. The
--   host removes your entries when your addon unloads, without OnStop.
--
-- A COMBAT ROUTINE ADDON
--   function OnLoad()
--       Routines.Register({
--           id = "myaddon.warrior",
--           name = "Warrior (MyAddon)",
--           description = "Single target and AoE rotation, levels 1 to 100.",
--           jobs = { 3, 21 },                 -- Marauder and Warrior
--           toggles = {
--               { id = "aoe", label = "AoE", default = true, icon = "Explosion", color = "orange" },
--               { id = "burst", label = "Burst", tooltip = "Use raid buffs", default = true,
--                 icon = "Fire", short = "BST", color = "red" },
--           },
--           OnUpdate = function()
--               if Routines.GetToggle("myaddon.warrior", "aoe") then
--                   -- choose the next action and call Actions.Use(...)
--               end
--           end,
--       })
--   end
--
--   With several routines for a job and no saved choice, the host uses
--   MinionCore's own routine, else the first registered one, and tells the
--   player once with an alert. Toggles are chips in the panel and on the bar;
--   their values are saved per profile. Respect Modes.GetTargetHint(entity):
--   never attack an "avoid" target, prefer a "prefer" target.
--
-- HINTS FROM A MODE
--   Only the owner of the running mode may write hints; they are cleared when
--   the mode stops.
--     Modes.HoldCombat(true|false)            pause the routine (talking, mounted)
--     Modes.SetTargetHint(entity, "avoid")    for example a quest NPC to protect
--     Modes.SetTargetHint(entity, "prefer")   the FATE boss
--     Modes.SetTargetHint(entity, nil)        remove the mark
--
-- SETTINGS AND THE GUI
--   * A mode's options belong in its section (section.OnDraw); a routine's
--     OnSettings draws into a popup beside the routine's heading. Use GUI
--     widgets and GUI.Draw* for custom ones (switches, chips, dots). Measure sizes from
--     GUI.GetFrameHeight and GUI.CalcTextSize, take colors from
--     GUI.GetStyleColorVec4 (ImGuiCol.CheckMark is the profile accent), and let
--     text wrap. Then your settings match the panel at every scale and language.
--   * Keep your own settings in your addon's LocalDB. The profile holds only
--     what the host owns (mode, routine per job, toggles, and where each
--     mode's section shows).
--   * A bigger tool (an editor, a map) may have its own window with
--     RegisterSidebarPanel, opened from the mode's section.tools; Start/Stop
--     and the choice of mode stay in MinionCore. One area of the game is one
--     addon with one mode and its choices (MinionCore.md "One addon, one
--     place"). Store addons never replace MinionCore's shared base and need
--     Premium when they run unattended or do what a Premium module does
--     (MinionCore.md "Store packs").
--   * Texts: keep English at the call site and add tables per Lang.Get() code
--     (en, de, fr, es, ru, jp, cn, kr); Lang.GetText(key) returns the native
--     UI's own translation. Names given to Register are fixed until you
--     register again, so re-register after a language change while
--     Modes.IsRunning() is false (re-registering a running mode restarts it).
--   * Alerts.Show(text, Alerts.Severity.Error, nil, true) is a sticky error for
--     problems the player must not miss; use it rarely.
--
-- THE MODE'S SECTION (Modes.Register section)
--   A mode's own GUI that belongs with the mode, such as a destination list or
--   a FATE list. While the mode is chosen the host draws it:
--     * in the panel right under the mode card. The free slot beside the card
--       holds section.button (such as "open the editor") or, without one, a
--       button that moves the section into a window of its own; closing the
--       window brings it back;
--     * section.tools: up to 4 icon buttons above the section, wherever it
--       shows. Each opens one of the addon's sidebar panels (panel = id; lit
--       while it shows) or runs OnClick. A mode's bigger windows open here,
--       never by themselves;
--     * in the bar: a small button with section.icon. With section.bar it shows
--       OnDraw("bar") in the drawer under the bar, where the DPS/HPS meter is
--       the other view (one at a time); without it the button opens or closes
--       the window.
--   The player's window and bar choices are saved in the profile.
--   OnDraw(view) draws content only, never GUI.Begin/GUI.End, and is called
--   once per frame for each place it shows ("panel", "window", "bar"; the
--   window and the drawer can show at once). Keep it cheap, as OnUpdate.
--   Sizes: the panel is 16 frame heights wide and the host scrolls the section
--   at the screen's bottom edge or 28 frame heights; the window fills its size
--   (put long lists in a child); the bar view is at least 15 frame heights
--   wide and scrolls beyond 14, so show only what helps during play.
--   A bar view that draws nothing shows no drawer and dims its button.
--   Modes.IsSectionShown(modeId) tells whether it shows anywhere now. No
--   other addon draws into the panel, the bar or another mode's section.
--
-- CHOICES (Modes.SetChoices)
--   A mode that runs one of several things, such as MinionCore's plans, lists
--   them as choices: the picker shows their tiles instead of the mode's own,
--   in one section per group and sorted by name (it scrolls past 14 frame
--   heights; a filter field shows above 16 tiles), the card shows the
--   chosen one, and the host saves the choice
--   per profile.
--   The mode reads it with Modes.GetChoice when it starts; choosing another
--   while it runs starts the mode again.
--
-- LOOK AND OWN SECTION IN THE PICKER (Api.Modes.Look)
--   A mode, each of its choices and each plan an addon registers
--   (QuestProfiles.Register) may carry a glyph (icon) or a game icon (iconId),
--   the glyph's color, the tile's background and the heading it stands under
--   (group). Every mode, choice and plan with the same group text shares one
--   section, also across addons, so a developer's addons get a section of their
--   own by naming it alike. A choice takes what it leaves out from its mode.
--   Colors are IconColors names or values. The chosen tile always shows the
--   accent fill.
--     Modes.Register({ id = "maps", name = "Treasure maps", OnUpdate = update,
--         icon = Icons.Map, color = "yellow", group = "My pack" })
--     QuestProfiles.Register({ id = "MyAddon.daily", data = json,
--         iconId = 60561, background = 0xFF24364A, group = "My pack" })
--
-- DATA ROUTINES AND THE PLAYER'S OWN ROUTINES
--   A routine can be data instead of code: Routines.Register{ id, name, jobs,
--   ..., data = jsonText }. MinionCore's engine runs it. The player's own
--   routines are JSON files in the CombatRoutines folder next to the client
--   (CombatRoutines/<job abbreviation>/<name>.json, IDs "user:<folder>:<name>").
--   The host reads them; the engine describes and runs them.
--     Routines.GetData(id)        JSON of user files and local data routines
--     Routines.Duplicate(id)      copy into the player's files (protected data
--                                 only with allowCopy, and never shown to you)
--     Routines.SetData(id, json)  change a user file; Routines.Delete(id)
--   The JSON format (schema 1: lanes, entries, targets and conditions with
--   their fields, defaults and limits) is described in MinionCore.md beside
--   this file; MinionCore.Conditions.Catalog() lists the condition
--   types and fields. For example { "type": "enemiesInArea", "shape": "circle",
--   "around": "actionTarget", "radius": 5, "atLeast": 3 } counts enemies within
--   5 yalms of the entity the entry's action goes to.
--   Who may do what follows from where a routine comes from, never from the
--   caller: user files and local addons are open, protected addons are closed.
--
-- RULES
--   * IDs are stable: profiles save them. Mode IDs are 1 to 32 letters, digits,
--     '_', '-' or '.'; routine IDs are unique across addons, so prefix them with
--     your addon name.
--   * Limits: 8 modes and 64 routines per addon; 16 toggles per routine.
--   * Control calls (Modes.Select, Modes.Start, Modes.Stop, Routines.Select,
--     Routines.SetToggle) act like the player's clicks and take effect in the
--     next update. Modes.Start and Modes.Stop from an addon show an alert that
--     names the addon. Use them only on a clear request by the player.
--   * Getters (Modes.List, Routines.List) return metadata only, never another
--     addon's callbacks or data.
--
-- DISTRIBUTION
--   * During development the addon is a folder in LuaMods/ (origin "local"):
--     the player may edit and copy it, and Addon.Log reaches the launcher agent.
--   * Published, it is a protected PAF2 package (origin "protected"). The code
--     cannot be read or copied by other addons; Routines.List reports
--     editable = false and copyable = false unless the routine sets
--     allowCopy = true. The native API is identical, so the same code works in
--     both forms. A mode or routine addon does not depend on the MinionCore
--     addon; it needs only the DLL.
--
-- FOR AI AGENTS
--   Read state with Modes.List, Modes.GetActive, Modes.IsRunning,
--   Routines.List and Routines.GetActive. MinionCore's plans are the choices
--   of its mode "MinionCore:quest": Modes.Select("MinionCore:quest", "<plan>").
--   Inspect and change MinionCore's systems with Routines.CallEngine (the
--   surfaces automatedReactions, plans, taskCatalog, routines, party, travel
--   and fights), also when MinionCore is a protected package; the launcher's
--   MCP tools minion_plans, minion_plan_control and the others are typed calls
--   of them. Build a new mode or routine as a
--   local addon in LuaMods/<Name>/ following the examples above, load it from
--   the Addons page, and check it with API-Explorer's Modes and Routines groups
--   before asking the player to start it.
-- ============================================================================

---A combat routine registration for MinionCore: Lua callbacks, or JSON data
---that the engine runs (then without callbacks).
---@class Api.Routines.Definition
---@field id string # 1 to 64 letters, digits, '_', '-', '.' or ':'; unique across addons. "user:" is reserved for the user's files.
---@field name string # Shown in the panel, up to 64 bytes.
---@field description? string # Tooltip, up to 256 bytes.
---@field icon? string # A name from Icons, such as "Fire": the routine's glyph in the routine lists. Without it the lists show where the routine comes from. Bad values raise.
---@field color? string # A name from IconColors, such as "teal", for the icon; default the profile accent. Bad values raise.
---@field jobs? integer[] # ClassJob row IDs; omit for every job. Include the base class (Marauder 3 and Warrior 21) to cover levels 1 to 100.
---@field mode? "pve"|"pvp" # Default "pve". PvP routines run only in PvP areas; the player chooses one per job for each.
---@field role? "tank"|"healer"|"melee"|"ranged"|"caster" # Only for Blue Mage routines (jobs = { 36 }); other jobs have a fixed role.
---@field tags? ("general"|"leveling"|"dungeon"|"raid"|"healFocus"|"damageFocus")[] # Purpose, at most 6.
---@field toggles? { id: string, label: string, tooltip?: string, default?: boolean, icon?: string, short?: string, color?: string }[] # Up to 16 tiles on the bar (in the panel while the bar is hidden); the user's choices are saved in the profile. A tile shows `icon` (a name from Icons, such as "Fire") above `short` (1 to 3 capital letters or digits, such as "TMH"); without `short` the host takes the initials of the label's words, or its first three letters. `color` (a name from IconColors, such as "red"; default: the profile accent) tints the tile while on and colors the glyph, so two toggles with one glyph stay apart. The tooltip shows the label, the state and `tooltip`. Bad values raise.
---@field allowCopy? boolean # A protected addon allows users to duplicate this routine's data into their own routines. Default false. Local addons are always copyable.
---@field data? string # JSON of a data routine, up to 256 KiB. The engine runs it; no callbacks are allowed then.
---@field OnUpdate? fun() # Required for a Lua routine. Called every update while it runs and the active mode does not hold combat.
---@field OnStart? fun() # Called when the routine starts.
---@field OnStop? fun() # Called when it stops: Stop, a job or mode change, or its own Unregister.
---@field OnSettings? fun() # Draws ImGui settings in the routine settings popup of the panel.

---The runner of data routines and user routine files. Only the addon named
---MinionCore may register it, and outside development builds only as a
---published package, because it sees the JSON of every routine it runs.
---@class Api.Routines.Engine
---@field Describe fun(text: string): table?, string? # Metadata of a user file (name, description, icon, color, jobs, mode, role, tags, toggles), or nil and the reason the file is invalid.
---@field OnStart? fun(routineId: string, data: string) # A data routine starts; the only time the engine receives its JSON.
---@field OnUpdate fun(routineId: string) # Every update while it runs.
---@field OnStop? fun(routineId: string)
---@field OnSettings? fun(routineId: string) # Settings popup of a data routine; not offered when OnOpen exists.
---@field OnOpen? fun(routineId: string) # The panel's Combat Studio button of a data routine: show the engine's editor (MinionCore's Combat Studio) on it, or hide it when it already shows that routine. An error only switches the button off.
---@field OnRecent? fun(routineId: string) # Draws a line under the routine's name in the panel, for a data routine: the engine's latest actions and what it does now, `GUI.CalcItemWidth()` wide, as the panel's cards, so the buttons beside it stay free. It may draw a second row one frame high and one item spacing below; the Fight Planner button then stands beside that row. An error switches it off.
---@field OnLobby? fun() # Draws MinionCore's login controls while the game is in the lobby (no character in the game) and HasLobby returns true: at the bottom of the panel and in the drawer under the bar. An error switches it off.
---@field HasLobby? fun(): boolean # Asked once per update in the lobby: true while OnLobby has something to show (such as on the title screen), false on screens like the intro video or loading. Without it OnLobby shows on every lobby screen. An error switches both off.
---@field MeterState? fun(available: boolean): boolean, boolean # Asked once per update. `available` is true in the game while a combat routine is loaded; only then the panel and bar show the meter button. Returns whether the meter is open (the button is lit) and whether the host draws it with OnMeter (false: the engine shows it in a window of its own). Without it there is no meter button. An error switches all three meter callbacks off.
---@field OnMeterToggle? fun() # The meter button in the panel or the bar was pressed. In the bar the host may only bring an open meter back into the drawer instead. An error switches the button off.
---@field OnMeter? fun() # Draws the DPS/HPS meter while MeterState reports it available, open and attached: at the bottom of the panel, and in the drawer under the bar while the meter is the drawer's view. An error switches it off.
---@field PartyState? fun(): boolean, boolean # Asked once per update in the game (not in the lobby). Returns whether the panel and the bar show the party button, and whether the party is open (the button is lit and OnParty draws). Without it there is no party button. An error switches all three party callbacks off.
---@field OnPartyToggle? fun() # The party button in the panel or the bar was pressed. In the bar the host may only bring an open party back into the drawer instead. An error switches the button off.
---@field OnParty? fun(view: "panel"|"bar") # Draws the party while PartyState reports it shown and open: at the bottom of the panel ("panel"), and in the drawer under the bar while the party is the drawer's view ("bar", compact). An error switches it off.
---@field PlanState? fun(): boolean, string?, boolean? # Asked once per update in the game (not in the lobby). Returns whether a fight plan runs (the Fight Planner button is lit), the plan's name, shown in the button's tooltip, and whether boss fights are recorded (a red border). An error leaves the button unlit until the engine registers again.
---@field OnPlanner? fun(action?: "record") # The Fight Planner button under the panel's Combat Studio button, for a data routine: nil on a click (show or hide the engine's fight plan editor), "record" on a right click (switch recording). Without it there is no button. An error switches the button off.
---@field OnPublicRequest? fun(surface: string, request: table): table # Answers Routines.CallEngine. The host passes a new plain table (with the string field hostRegistration, this registration's identity) and copies the returned table; return a plain table: string keys or a 1..n list, no metatables, functions or shared tables, valid UTF-8 text, at most 6 levels, and small enough that `return Routines.CallEngine(...)` converts for minion_lua_execute (254 values and 12 KiB of JSON in which '"' and '\' count twice); a larger reply is refused as invalid_reply. An error is reported to the caller as engine_failed, with its text only for a local engine.

---Routine metadata. Never contains callbacks or a protected owner's data.
---@class Api.Routines.Info
---@field id string
---@field name string
---@field description string
---@field icon string # Icons name of the routine's glyph; "" when not set.
---@field color string # IconColors name of the icon; "" for the profile accent.
---@field owner string # Addon name, or "CombatRoutines" for the user's files.
---@field origin "local"|"protected"|"user"|"unknown" # local: source in LuaMods/; user: a file in CombatRoutines.
---@field source "addon"|"file"
---@field file string # User files: path in CombatRoutines without ".json", such as "WAR/my-route".
---@field modified integer # User files: last write time in Unix seconds (Core.GetLocalTime shows it as a date); 0 for addon routines or when the file system cannot tell.
---@field data boolean # A data routine run by the engine.
---@field mode "pve"|"pvp"
---@field role string # Blue Mage routines only; "" otherwise.
---@field tags string[]
---@field valid boolean # False for a user file the engine could not read; it is listed but never runs.
---@field error string # Why the file is invalid.
---@field readable boolean # Routines.GetData returns its JSON: user files and local data routines.
---@field jobs integer[]
---@field toggles { id: string, label: string, tooltip: string, default: boolean, value: boolean, icon: string, short: string, color: string }[] # `icon` and `color` are "" when not set; `short` is the letters shown, derived when the routine gave none.
---@field supportsCurrentJob boolean # Runnable for the current job in the current PvE or PvP area.
---@field active boolean # The routine for the current job.
---@field running boolean # Started and not stopped.
---@field editable boolean # The user may edit it: a user file, or the owner's source is in LuaMods/.
---@field copyable boolean # Routines.Duplicate may copy it: user files, local data, or protected data with allowCopy.

---Combat routines, hosted by MinionCore. Addons register routines; the user
---picks one per job in the MinionCore panel. A routine runs while MinionCore
---runs and the active mode allows combat (see Modes). Callbacks run as the
---registering addon after events and before addon OnUpdate; a callback error
---stops MinionCore and shows an alert. Routines are removed when their addon
---unloads, without OnStop.
---@class Api.Routines
---@type Api.Routines
Routines = {}

---Registers or refreshes one of the calling addon's routines. Bad fields raise.
---@param definition Api.Routines.Definition
---@return boolean registered False when another addon uses the ID or the limit (64 per addon, 128 in total) is reached.
function Routines.Register(definition) end

---@param id string
---@return boolean removed False for an unknown ID or another addon's routine.
function Routines.Unregister(id) end

---The routine for the current job in the current PvE or PvP area: the user's
---choice, else MinionCore's own routine, else the first registered one.
---@return string? id
---@return string? owner Addon name.
function Routines.GetActive() end

---True while MinionCore runs and this routine is started.
---@param id string
---@return boolean active
function Routines.IsActive(id) end

---Chooses the routine for a job and saves it, as the panel's routine picker does.
---Any addon may call it. Takes effect on the next update.
---Community addons may call it only for their own routines; for anything else it raises.
---@param classJobId integer ClassJob row ID, 0 to 255.
---@param routineId? string Nil or "" forgets the choice for that job.
---@param pvp? boolean The choice for PvP areas. Default false.
---@return boolean saved False for an unknown routine or one that does not support the job and mode.
function Routines.Select(classJobId, routineId, pvp) end

---@param routineId string
---@param toggleId string
---@return boolean? value Nil for an unknown routine or toggle.
function Routines.GetToggle(routineId, toggleId) end

---Sets and saves a toggle, as clicking its chip in the panel does.
---Community addons may call it only for their own routines; for anything else it raises.
---@param routineId string
---@param toggleId string
---@param value boolean
---@return boolean saved
function Routines.SetToggle(routineId, toggleId, value) end

---How MinionCore's danger avoidance moves the player while the calling addon's routine runs:
---"on" (the default) cuts a cast that would end too late, "finishCasts" lets every cast under
---way end first, "off" moves the player for no danger at all (no dodge, no fight plan place,
---no turn away from a gaze, no stop for Pyretic). Lasts until the routine sets it again or
---stops; every start begins with "on". Raises for another value.
---@param avoidance "on"|"finishCasts"|"off"
---@return boolean set False unless the calling addon's routine is the running one.
function Routines.SetAvoidance(avoidance) end

---The avoidance in force and what MinionCore's dodge does now. Start a cast only while it is
---not "walking" and the cast time is not above castBudget.
---@return "on"|"finishCasts"|"off" avoidance "on" while no routine runs.
---@return "idle"|"waiting"|"walking"|"holding" state idle: nothing to avoid. waiting: standing before or during the walk (an area to wait out, a cast). holding: arrived, or no walk needed.
---@return number? castBudget The longest cast time in seconds that ends before the walk must go on; nil while idle: any.
function Routines.GetAvoidance() end

---Metadata of every registered routine (never callbacks or another addon's data).
---@return Api.Routines.Info[] routines
function Routines.List() end

---Registers the engine for data routines and user files. See Api.Routines.Engine.
---Not available to community addons.
---@param engine Api.Routines.Engine
---@return boolean registered False for any addon other than MinionCore, or a local MinionCore in a public build.
function Routines.RegisterEngine(engine) end

---Asks the combat engine (MinionCore) one question of a public surface. The
---request is copied before the engine runs and the reply is a new table, so
---neither side can reach the other's tables or code. Works while no routine
---runs; never starts one. The surfaces are automatedReactions (below), and
---plans, taskCatalog, routines, party, travel and fights, whose operations and
---replies MinionCore.md beside this file lists; the plans surface
---also selects, starts and tries plans and sets their settings. An unknown
---surface name is refused as unknown_surface. Surface "automatedReactions", request.op:
---  "get": selfHealBelow, mitigationBelow, goSound, dutySupportNoKnockback, the active
---    profile, the number of actions with the player's own reactions
---    (overrides), state, the 8 most frequent reasons, the 8 latest decisions,
---    catalog counts, and the tokens `registration` and `revision` (a string;
---    it changes with the profile, shared settings included).
---  "listRules" { page? }: pages of 8 actions that have reactions (actionId,
---    name, number of reactions, personal), with page, pages and total.
---  "listRules" { actionId }: that action's reactions as they run (up to 8:
---    intent, enabled, targetsMe?, npcBaseId?, delay?, cooldown?) and
---    personal (the player's own list, else the catalog's).
---  "configure" { expectedRegistration, expectedRevision, set = { profile?,
---    goSound?, dutySupportNoKnockback?, selfHealBelow? (1 to 95), mitigationBelow? (1 to 95) } }:
---    absolute values for the active profile, applied together or not at all.
---    The reactions are always on; there is no switch.
---  "reaction" { expectedRegistration, expectedRevision, actionId, change,
---    intent?, enabled?, targetsMe?, npcBaseId? (0 = any enemy), delay? (0 to
---    10 s), cooldown? (0 to 120 s) }: one change of an action's reactions.
---    change "set" adds `intent` or changes only the fields given; "remove"
---    removes it; "reset" goes back to the catalog; "clear" leaves the action
---    without reactions (the general interrupt rule does not apply to it
---    either). The first change makes the
---    shown list the player's own. The reply's changed is false when nothing
---    changed.
---"configure" and "reaction" need both tokens from a fresh
---read; their replies carry the new tokens. Every reply has ok; ok = false comes with a
---reason (unknown_operation, unknown_field, invalid_value, invalid_action,
---invalid_page, nothing_to_set, unknown_profile, stale_registration,
---stale_revision, refused) and, for a field, its name. MinionCore's automated
---reactions answer PvE enemies only.
---@param surface "automatedReactions"|"plans"|"taskCatalog"|"routines"|"party"|"travel"|"fights"
---@param request table A plain table: string keys or a 1..n list, no metatables or functions, at most 4 levels, 64 values and 2 KiB of text.
---@return table? reply A new table with the engine's answer; returned directly, it always fits a minion_lua_execute result.
---@return "busy"|"unknown_surface"|"invalid_request"|"unavailable"|"engine_failed"|"stale_registration"|"invalid_reply"|nil reason Why there is no reply.
---@return boolean invoked The engine's callback ran (also when it then failed).
function Routines.CallEngine(surface, request) end

---The JSON of a data routine the caller may read.
---@param id string
---@return string? data
---@return "unknown"|"code"|"protected"|nil reason code: a Lua routine has no data; protected: copy it first.
function Routines.GetData(id) end

---Replaces the JSON of a user file. The engine reads it in the next update; an
---invalid text keeps the file but marks the routine invalid.
---Not available to community addons.
---@param id string A "user:" routine.
---@param data string 1 byte to 256 KiB.
---@return boolean? saved
---@return "unknown"|"readOnly"|"tooLarge"|"invalidName"|"writeFailed"|nil reason readOnly: not a user file (copy it with Duplicate).
function Routines.SetData(id, data) end

---Copies a data routine into the user's CombatRoutines folder, in the folder of
---its first job's abbreviation. The copy is editable; protected data is copied
---without being handed to the caller. It appears in the next update.
---@param id string
---@param fileName? string Wanted file name; made unique. Default: the routine's name.
---@return string? copyId The new "user:" routine ID.
---@return "unknown"|"code"|"protected"|"writeFailed"|nil reason
function Routines.Duplicate(id, fileName) end

---Deletes a user file. Ask the player first; it cannot be undone.
---Not available to community addons.
---@param id string A "user:" routine.
---@return boolean? deleted
---@return "unknown"|"readOnly"|"writeFailed"|nil reason
function Routines.Delete(id) end

---Reads the CombatRoutines folder again in the next update, after the player
---changed files outside the game.
---@return boolean
function Routines.ReloadFiles() end

---One fight plan in Plans.List: metadata and the caller's rights.
---@class Api.Plans.Info
---@field id string # Addon plans keep their ID; the user's files are "user:<name with ':' for '/'>".
---@field owner string # The registering addon, or "FightPlans" for the user's files.
---@field origin "local"|"protected"|"user"|"unknown"
---@field source "addon"|"file"
---@field file string # User files: the name inside the FightPlans folder, without ".json"; empty otherwise.
---@field editable boolean # SetData and Delete work (the user's files).
---@field copyable boolean # Duplicate works.
---@field readable boolean # GetData returns the text for this caller.

---Fight plans (MinionCore's encounter plans): JSON documents per duty, shared
---like data routines. Addons register plans; the player's own plans are files
---in the FightPlans folder next to the client, which the host reads and
---writes. Plans are data only and never run code; MinionCore reads and checks
---them. Rights follow the routines: the player's files and local addons'
---plans are open, published plans are read-only and copied only when the
---author allows it, and their text goes only to MinionCore's plan runner.
---Limits: 1024 plans per addon, 2048 in all, 512 files in FightPlans, 256 KiB of text each.
---@class Api.Plans
---@type Api.Plans
Plans = {}

---Registers or replaces one of the caller's plans.
---@param definition { id: string, data: string, allowCopy?: boolean } # id: letters, digits, '_', '-', '.', ':' (1 to 64, not "user:..."); data: the plan's JSON.
---@return boolean registered False when another addon owns the ID or a limit is reached. Raises for an invalid ID or text.
function Plans.Register(definition) end

---@param id string One of the caller's plans.
---@return boolean removed
function Plans.Unregister(id) end

---Every plan, as metadata. A new table each call.
---@return Api.Plans.Info[]
function Plans.List() end

---The JSON of a plan the caller may read.
---@param id string
---@return string? data
---@return "unknown"|"protected"|nil reason protected: copy it first with Duplicate.
function Plans.GetData(id) end

---Replaces the JSON of one of the player's plan files. It is read again in the next update.
---Not available to community addons.
---@param id string A "user:" plan.
---@param data string 1 byte to 256 KiB.
---@return boolean? saved
---@return "unknown"|"readOnly"|"tooLarge"|"writeFailed"|nil reason readOnly: not a file (copy it with Duplicate).
function Plans.SetData(id, data) end

---Saves text as a new plan file: a new plan, or one pasted from someone else.
---It appears in the next update.
---@param data string 1 byte to 256 KiB.
---@param name? string Wanted file name; made unique. Default "plan".
---@return string? id The new "user:" plan ID.
---@return "tooLarge"|"tooMany"|"invalidName"|"writeFailed"|nil reason tooMany: the FightPlans folder holds 512 plans.
function Plans.Create(data, name) end

---Copies a copyable plan into the player's FightPlans folder; protected text is
---copied without being handed to the caller. It appears in the next update.
---@param id string
---@param name? string Wanted file name; made unique. Default: the plan's ID.
---@return string? copyId The new "user:" plan ID.
---@return "unknown"|"protected"|"tooMany"|"writeFailed"|nil reason
function Plans.Duplicate(id, name) end

---Deletes one of the player's plan files. Ask the player first; it cannot be undone.
---Not available to community addons.
---@param id string A "user:" plan.
---@return boolean? deleted
---@return "unknown"|"readOnly"|"writeFailed"|nil reason
function Plans.Delete(id) end

---Reads the FightPlans folder again in the next update, after the player
---changed files outside the game.
---@return boolean
function Plans.ReloadFiles() end

---Whether the engine's shipped plan files can be written here. False in an
---installed client: the shipped plans are read-only.
---@return boolean
function Plans.IsSourceWritable() end

---The engine's shipped plan files (top-level ".lua" names, at most 256).
---@return string[]? names
---@return "readOnly"|nil reason
function Plans.ListSource() end

---The text of one shipped plan file, at most 8 MiB.
---@param name string # As ListSource names it.
---@return string? text
---@return "readOnly"|"invalidName"|"unknown"|"tooLarge"|"readFailed"|nil reason
function Plans.ReadSource(name) end

---Replaces one existing shipped plan file (through a temporary file); no new files.
---@param name string # As ListSource names it.
---@param text string # 1 byte to 8 MiB.
---@return boolean? written
---@return "readOnly"|"invalidName"|"unknown"|"tooLarge"|"writeFailed"|nil reason
function Plans.WriteSource(name, text) end

---Bumped by every registration and file change, and when MinionCore's engine registers or leaves
---(it changes who reads protected text), so readers decode plans again only then.
---@return integer revision
function Plans.GetRevision() end

---One quest profile in QuestProfiles.List: metadata and the caller's rights.
---@class Api.QuestProfiles.Info
---@field id string # Addon profiles keep their ID; the player's files are "user:<name with ':' for '/'>".
---@field owner string # The registering addon, or "QuestProfiles" for the player's files.
---@field origin "local"|"protected"|"user"|"unknown"
---@field source "addon"|"file"
---@field file string # Player files: the name inside the QuestProfiles folder, without ".json"; empty otherwise.
---@field editable boolean # SetData and Delete work (the player's files).
---@field copyable boolean # Duplicate works.
---@field readable boolean # GetData returns the text for this caller.
---@field icon string # The look given in Register; "" when not set, as `group`.
---@field group string
---@field iconId? integer # nil when not set, as the colors.
---@field image? string # The PNG path given in Register; nil when not set.
---@field color? integer # 0xFFRRGGBB.
---@field background? integer # 0xFFRRGGBB.

---A plan registration. The look fields say how its tile looks in the mode
---picker and under which heading it stands; without `group` it stands under
---"Other plans". They are not part of `data`, so a player's copy has none.
---@class Api.QuestProfiles.Definition: Api.Modes.Look
---@field id string # Letters, digits, '_', '-', '.', ':' (1 to 64, not "user:...").
---@field data string # The profile's JSON. Its `globalOverwatchOff` names what MinionCore does not do by itself while the plan runs, such as "retainers" (MinionCore.md, "Turning Global overwatch off").
---@field allowCopy? boolean # Lets players copy a published profile with Duplicate.

---Quest profiles (MinionCore's Quest Studio profiles): JSON documents, shared
---like fight plans. Addons register profiles; the player's own are files in
---the QuestProfiles folder next to the client, which the host reads and
---writes. Profiles are data only and never run code; MinionCore reads and
---checks them. Rights, functions and results are those of Plans: the player's
---files and local addons' profiles are open, published profiles are read-only
---and copied only when the author allows it, and their text goes only to
---MinionCore. Limits: 1024 profiles per addon, 2048 in all, 512 files in
---QuestProfiles, 256 KiB of text each.
---@class Api.QuestProfiles
---@type Api.QuestProfiles
QuestProfiles = {}

---Registers or replaces one of the caller's profiles.
---@param definition Api.QuestProfiles.Definition
---@return boolean registered False when another addon owns the ID or a limit is reached. Raises for an invalid ID, text or look.
function QuestProfiles.Register(definition) end

---@param id string One of the caller's profiles.
---@return boolean removed
function QuestProfiles.Unregister(id) end

---Every profile, as metadata. A new table each call.
---@return Api.QuestProfiles.Info[]
function QuestProfiles.List() end

---The JSON of a profile the caller may read.
---@param id string
---@return string? data
---@return "unknown"|"protected"|nil reason protected: copy it first with Duplicate.
function QuestProfiles.GetData(id) end

---Replaces the JSON of one of the player's profile files. It is read again in the next update.
---Not available to community addons.
---@param id string A "user:" profile.
---@param data string 1 byte to 256 KiB.
---@return boolean? saved
---@return "unknown"|"readOnly"|"tooLarge"|"writeFailed"|nil reason readOnly: not a file (copy it with Duplicate).
function QuestProfiles.SetData(id, data) end

---Saves text as a new profile file: a new profile, or one pasted from someone
---else. It appears in the next update.
---@param data string 1 byte to 256 KiB.
---@param name? string Wanted file name; made unique. Default "profile".
---@return string? id The new "user:" profile ID.
---@return "tooLarge"|"tooMany"|"invalidName"|"writeFailed"|nil reason tooMany: the QuestProfiles folder holds 512 profiles.
function QuestProfiles.Create(data, name) end

---Copies a copyable profile into the player's QuestProfiles folder; protected
---text is copied without being handed to the caller. It appears in the next update.
---@param id string
---@param name? string Wanted file name; made unique. Default: the profile's ID.
---@return string? copyId The new "user:" profile ID.
---@return "unknown"|"protected"|"tooMany"|"writeFailed"|nil reason
function QuestProfiles.Duplicate(id, name) end

---Deletes one of the player's profile files. Ask the player first; it cannot be undone.
---Not available to community addons.
---@param id string A "user:" profile.
---@return boolean? deleted
---@return "unknown"|"readOnly"|"writeFailed"|nil reason
function QuestProfiles.Delete(id) end

---Reads the QuestProfiles folder again in the next update, after the player
---changed files outside the game.
---@return boolean
function QuestProfiles.ReloadFiles() end

---Bumped by every registration and file change, and when MinionCore's engine registers or leaves
---(it changes who reads protected text), so readers decode profiles again only then.
---@return integer revision
function QuestProfiles.GetRevision() end

---One file of a quest module folder in QuestModules.List.
---@class Api.QuestModules.File
---@field name string # Path inside the folder with its extension, such as "msq-009/quest-66005.json", "packs/msq-009.jsonl" or "index.tsv".
---@field size integer # Bytes.
---@field modified integer # Last write time in Unix seconds; 0 when unknown.

---Quest module files: single quests or other things to do that plans pick from
---the catalog (MinionCore reads and writes them; the host parses only the header
---fields ReadHeaders returns).
---Folders: "official", the modules shipped with the client (Data/QuestModules,
---read-only); "mine", the player's own modules and copies (QuestModules next to the
---client, at most 4096 modules); "community", the launcher's read-only mirror of
---modules other players share (CommunityModules next to the client: index.tsv,
---files/<row ID>.json, status.json); and "outbox", actions queued for the
---launcher's next sync (CommunityModules/outbox: .json files of at most 16 KiB,
---at most 64, names without a folder). Files are listed without their text and
---read one at a time. Names are relative paths of at most two levels whose
---segments use letters, digits, '_', '-' and '.', do not end in '.' and are no
---Windows device name (CON, NUL, COM1 and the like); links and junctions are never
---listed, read, written or removed.
---@class Api.QuestModules
---@type Api.QuestModules
QuestModules = {}

---Every module, pack and index file of a folder, sorted by name, at most 20000.
---@param source "official"|"mine"|"community"|"outbox"
---@return Api.QuestModules.File[]? files # A new list; nil for an unknown source.
---@return "unknownSource"|nil reason
function QuestModules.List(source) end

---The whole text of one file, at most 8 MiB. A protected pack (modules that need Premium)
---is read only by MinionCore's engine and returns its content, or nil and "locked",
---"pending" or "readFailed"; every other addon gets "locked".
---@param source "official"|"mine"|"community"|"outbox"
---@param name string # As QuestModules.List names it.
---@return string? text
---@return "unknownSource"|"invalidName"|"unknown"|"tooLarge"|"readFailed"|"locked"|"pending"|nil reason # locked: no access to this content (also any caller other than MinionCore's engine). pending: access is being checked; read again shortly. readFailed also for a damaged pack.
function QuestModules.Read(source, name) end

---Whether protected packs can be read now.
---@return "open"|"pending"|"locked" access # pending: access is being checked; ask again shortly. locked: no access.
function QuestModules.ContentAccess() end

---The header fields of one module file in QuestModules.TakeHeaders. Fields of a
---JSON type other than the one named are left out.
---@class Api.QuestModules.Header
---@field name string # As QuestModules.List names it.
---@field size integer # Bytes.
---@field modified integer # Last write time in Unix seconds; 0 when unknown.
---@field parsed boolean # False when the file could not be read or is no JSON object; then only name, size and modified are set.
---@field hasPart boolean? # "part" is an object.
---@field schema number?
---@field id string?
---@field kind string?
---@field title string?
---@field minLevel number?
---@field maxLevel number?
---@field revision number?
---@field author string?
---@field quest number? # part.quest.
---@field baseId string? # base.id.
---@field baseRevision number? # base.revision.
---@field territories number[]? # The numbers of "territories", in order; empty without them.
---@field tags string[]? # The strings of "tags", in order; empty without them.

---Starts reading the header fields of every module file (.json) of a folder on a
---worker thread, for a folder of single files (such as the player's folder). One read per folder: asking again while it runs returns the
---same ID. Collect it with TakeHeaders.
---@param source "official"|"mine"|"community"|"outbox"
---@return integer? id
---@return "unknownSource"|nil reason
function QuestModules.ReadHeaders(source) end

---The headers of a finished read, sorted by name, as a new list; the read is
---forgotten then. Nil and "pending" while it runs.
---@param id integer # From QuestModules.ReadHeaders.
---@return Api.QuestModules.Header[]? headers
---@return "pending"|"unknown"|"readFailed"|nil reason # unknown: no such read, or it was collected already.
function QuestModules.TakeHeaders(id) end

---Writes one module file (.json, at most 256 KiB; an outbox action at most 16 KiB)
---through a temporary file, so a reader never sees half of it. "official" and
---"community" are read-only in an installed client (readOnly).
---Not available to community addons for the "outbox" source.
---@param source "official"|"mine"|"outbox"
---@param name string # Such as "msq-009/quest-66005.json".
---@param text string
---@return boolean? written
---@return "unknownSource"|"readOnly"|"tooLarge"|"invalidName"|"tooMany"|"writeFailed"|nil reason # tooMany: 4096 modules in the player's folder, or 64 queued actions.
function QuestModules.Write(source, name, text) end

---Removes one module file (.json). "official" and "community" are read-only in an installed client.
---Not available to community addons for the "outbox" source.
---@param source "official"|"mine"|"outbox"
---@param name string
---@return boolean? removed
---@return "unknownSource"|"readOnly"|"writeFailed"|nil reason
function QuestModules.Delete(source, name) end

---Whether "official" may be written here; false in an installed client.
---@return boolean
function QuestModules.IsOfficialWritable() end

---Bumps the revision after files changed outside the game, so readers list them again.
---@return boolean
function QuestModules.ReloadFiles() end

---Asks the launcher to send the queued actions and to look for new community
---modules. The launcher checks the server at most once a minute and writes the
---community folder; the revision changes when it is done.
---Not available to community addons.
---@return boolean requested # False without a launcher connection.
function QuestModules.RequestCommunitySync() end

---Changes with every module write or removal, reload, Lua reload and launcher
---notice that the community folder changed.
---@return integer revision
function QuestModules.GetRevision() end

---How a mode, a choice or an addon's plan looks in the mode picker, and the
---section it stands in. Every field is optional; bad values raise. A choice
---takes each field it leaves out from its mode; one with its own `icon`,
---`iconId` or `image` replaces the mode's picture (the mode's glyph stays for a
---choice without one). The mode card, the bar's section button and the
---sidebar's MinionCore entry show the chosen entry's look.
---@class Api.Modes.Look
---@field icon? string # One glyph from Icons. Default: a robot for a mode, the mode's for a choice, MinionCore's plan glyph for a plan.
---@field iconId? integer # Game icon drawn instead of the glyph, 1 to 1999999, such as Items.GetItemIconId(itemId). The glyph stays where only text fits, and while the icon loads or when the game has none with this ID.
---@field image? string # A PNG file of the addon drawn instead of `iconId` and the glyph, as a square: its path in the addon folder, such as "images/farm.png", up to 128 bytes. At most 512 KiB and 128 x 128 pixels, any smaller size works; 64 x 64 stays sharp at every UI scale. A published addon carries it in its package. Read once per addon load, so reload the addon after editing it. A missing, bad or too large file raises.
---@field color? string|integer # The glyph's color: an IconColors name ("red") or 0xAARRGGBB; the alpha is ignored. Does not change a game icon or an image.
---@field background? string|integer # The tile's fill, as `color`. The text turns dark on a light fill. The chosen tile keeps the accent fill with a plain glyph.
---@field group? string # Section heading in the picker, up to 32 bytes. Entries with the same text share a section, also from other modes and addons. MinionCore's sections come first, then the others in the order their group first appears; tiles in a section are sorted by name. Without a group: the section without a heading at the top. "MinionCore" is MinionCore's own and raises for other addons. A community addon's tiles always stand under "Community".

---A bot mode registration for MinionCore.
---@class Api.Modes.Definition: Api.Modes.Look
---@field id string # 1 to 32 letters, digits, '_', '-' or '.'. The host qualifies it as "<addon>:<id>", so no addon can take another addon's mode.
---@field name string # Shown on the mode card and in the picker, up to 48 bytes.
---@field description? string # One line under the name, up to 160 bytes.
---@field allowsCombat? boolean # False for modes that must never fight. Default true.
---@field runsInLobby? boolean # True for modes that also start on the title screen and in data center or character selection, such as a login or character creation mode. Others start only with a character in the game; Start is disabled in the lobby. Default false.
---@field OnUpdate fun() # Called every update while MinionCore runs this mode, before the combat routine.
---@field OnStart? fun() # Called when the mode starts.
---@field OnStop? fun() # Called when it stops: Stop, another mode, or its own Unregister. Hints are cleared afterwards.
---@field OnPause? fun() # Called once when the player pauses the running bot (a right-click on the panel's Start/Stop square, for debugging). Until OnResume no OnUpdate runs and the combat routine gets no updates; Modes.IsRunning stays true and Modes.IsCombatAllowed is false. Stop anything that would go on by itself, such as movement. A stop ends the pause without OnResume. A mode that becomes the started one during a pause (another mode or choice selected) gets OnStart, then OnPause, in one update.
---@field OnResume? fun() # Called once when the player continues after OnPause, before the next OnUpdate.
---@field OnChoicePicked? fun(choiceId: string) # Called when the player clicks one of the mode's choice tiles in the picker, after the choice was selected. Never for Modes.Select or agent selects. An error turns this callback off until the mode registers again.
---@field section? Api.Modes.Section # The mode's own GUI, drawn by the host while this mode is chosen. Bad fields raise.
---@field settings? Api.Modes.SettingDefinition[] # Up to 16 public settings. Requires both private accessors; callbacks are never returned to readers.
---@field GetSetting? fun(key: string): boolean|number # Reads one published setting in this owner's environment.
---@field SetSetting? fun(key: string, value: boolean|number): boolean # Returns true when accepted; the host reads values again afterwards.

---A mode's own GUI. While the mode is chosen, the host draws it right under
---the panel's mode card; the free slot beside the card holds `button`, or
---without one a button that moves the section into a window of its own;
---closing that window brings it back. The bar has a
---button for it: with `bar` it shows the compact view in the drawer under the
---bar (one view at a time, shared with the DPS/HPS meter), otherwise it opens
---or closes the window. The player's choices are saved in the profile. It
---shows in the lobby only for modes with runsInLobby.
---@class Api.Modes.Section
---@field title? string # Window title and bar tooltip, up to 48 bytes. Default: the mode's name.
---@field icon? string # One glyph from Icons for the window and bar button. Default: the window shows the mode's glyph and the bar button the chosen entry's look (its image, game icon or colored glyph).
---@field button? Api.Modes.SectionButton # One icon button beside the mode card, such as opening the mode's editor. Bad fields raise.
---@field tools? Api.Modes.SectionTool[] # Up to 4 icon buttons in a row above OnDraw, at the right edge, wherever the section shows: the mode's bigger windows (an editor, a map, a list) or one action each. Bad fields raise.
---@field bar? boolean # True when OnDraw has a compact "bar" view. Default false: the bar's button opens the window.
---@field OnDraw fun(view: "panel"|"window"|"bar") # Draws the content with GUI widgets, never GUI.Begin or GUI.End. "panel": the panel's width (16 frame heights); the host scrolls it at the screen's bottom edge or 28 frame heights. "window": fills the window; scroll your own lists in a child. "bar": compact, at least 15 frame heights wide, scrolled beyond 14 frame heights. An error switches the section off until the mode registers again.

---The section's button beside the mode card.
---@class Api.Modes.SectionButton
---@field icon string # One glyph from Icons.
---@field tooltip? string # Up to 96 bytes.
---@field OnClick fun() # Runs in the panel's draw, as OnDraw does.

---One button of the section's tool row. Exactly one of `panel` and `OnClick`.
---```lua
---RegisterSidebarPanel({ id = "MyAddon.map", title = "Farm map", icon = Icons.Map })
----- in Modes.Register's section:
---tools = { { icon = Icons.Map, tooltip = "Farm map", panel = "MyAddon.map" } },
---```
---@class Api.Modes.SectionTool
---@field icon string # One glyph from Icons.
---@field tooltip? string # Up to 96 bytes.
---@field panel? string # ID of a sidebar panel this addon registered. A click shows or hides it; the icon is lit while it shows and disabled while this addon owns no such panel. The panel stays off the sidebar strip unless the player pins it.
---@field OnClick? fun() # Runs in the panel's draw, as OnDraw does. An error disables the tool until the mode registers again.

---One entry a mode offers in the picker (Modes.SetChoices).
---@class Api.Modes.Choice: Api.Modes.Look
---@field id string # 1 to 128 letters, digits, '_', '-', '.' or ':'. Unique within the list.
---@field name string # Tile and card text, up to 48 bytes.
---@field description? string # The tile's tooltip, up to 160 bytes.
---@field badge? string # One glyph from Icons drawn small in gold in the tile's top-right corner, such as Icons.Lock for a locked module; the tile keeps its icon. Default: none.

---A setting explicitly published by its mode. Number bounds and steps must be finite.
---@class Api.Modes.SettingDefinition
---@field id string # 1 to 32 letters, digits, '_', '-' or '.'. Unique within the mode.
---@field label string # Display label, 1 to 96 bytes.
---@field type "boolean"|"number"
---@field min? number # Required for numbers.
---@field max? number # Required for numbers; greater than min.
---@field step? number # Optional positive step from min, no larger than max - min.

---@class Api.Modes.SettingValue: Api.Modes.SettingDefinition
---@field value boolean|number

---A copied settings snapshot. No callbacks or private owner data.
---@class Api.Modes.SettingsSnapshot
---@field modeId string # Qualified mode ID.
---@field modeLoadId integer # Registration identity, replaced on re-registration.
---@field owner string
---@field origin "local"|"protected"|"unknown"
---@field ownerLoadId? string # Exact decimal addon load identity, local owners only.
---@field ownerLuaGeneration? string # Exact decimal generation, local or explicit console owners only.
---@field settingsRevision string # Opaque state token over identity, definitions and observed values. It is not a counter or history; returning to the same state may reproduce it.
---@field settings Api.Modes.SettingValue[]

---Mode metadata. Never contains callbacks or a protected owner's data.
---@class Api.Modes.Info
---@field id string # Qualified ID, or "combat" for the built-in mode.
---@field name string
---@field description string
---@field icon string # "" when not set, as `group`.
---@field group string
---@field iconId? integer # nil when not set, as the colors.
---@field image? string # The PNG path given in Register; nil when not set.
---@field color? integer # 0xFFRRGGBB.
---@field background? integer # 0xFFRRGGBB.
---@field owner? string # Addon name; nil for the built-in mode.
---@field origin? "local"|"protected"|"unknown"
---@field builtIn boolean
---@field allowsCombat boolean
---@field runsInLobby boolean
---@field active boolean # The mode Start would run.
---@field running boolean # Started and not stopped.
---@field editable boolean
---@field choices? Api.Modes.Choice[] # Copies of the mode's picker choices with the fields they set themselves (look fields as above); nil for modes without.
---@field choice? string # Modes.GetChoice of a mode with choices.

---Bot modes, hosted by MinionCore. Exactly one mode is active; the user picks it
---on the panel's mode card and starts or stops
---MinionCore there or on the bar. The combat routine
---for the current job runs alongside the mode while the mode allows combat.
---
---The built-in mode "combat" (Combat only: you play, the routine fights) is used
---while no other mode is chosen or available. Without a saved choice the mode
---"MinionCore:quest" (Plan) is preferred when the MinionCore addon is loaded.
---
---Control functions (Select, Start, Stop) are open to every addon and act like
---the native UI; they only record the request, and callbacks run in the host's
---next update, never inside the caller. Hints (HoldCombat, SetTargetHint) can be
---written only by the owner of the running mode and end when it stops.
---Limits: 8 modes per addon, 32 in total; 32 target hints.
---@class Api.Modes
---@type Api.Modes
Modes = {}

---Registers or refreshes one of the calling addon's modes. Bad fields raise.
---Refreshing a running mode restarts it.
---@param definition Api.Modes.Definition
---@return boolean registered False when the limit is reached.
function Modes.Register(definition) end

---@param id string The local ID used in Register.
---@return boolean removed False for an unknown ID.
function Modes.Unregister(id) end

---@return Api.Modes.Info[] modes Including the built-in mode.
function Modes.List() end

---Reads the mode's published settings through private owner callbacks. A mode
---without settings returns nil. Owner lifecycle must still be current. Calls
---cannot reload Lua or unload the runtime while callback references are active.
---Protected callback errors return a reason with no private detail.
---@param modeId string Qualified ID from Modes.List.
---@return Api.Modes.SettingsSnapshot? snapshot
---@return string? reason Unknown mode, no settings, unavailable owner, busy callback, or failed/invalid getter.
---@return string? detail Bounded callback error for local owners only.
function Modes.GetSettings(modeId) end

---Checks the current state token and validates type, finite bounds and step
---before calling the owner's setter. Reads the actual state afterwards.
---Failure after invocation may have side effects; nothing is rolled back.
---Do not replay an uncertain write automatically. Protected errors are redacted.
---Community addons may call it only for their own modes; for anything else it raises.
---@param modeId string Qualified ID.
---@param key string Published setting ID.
---@param value boolean|number
---@param expectedSettingsRevision string Token from a fresh GetSettings snapshot.
---@return boolean applied True only when the setter accepted and readback matches the requested value.
---@return string reason Includes applied, stale_settings, unknown_setting, wrong_type, out_of_range, off_step, setter_failed, rejected_by_owner or value_differs.
---@return Api.Modes.SettingsSnapshot? observed Actual readback, when available.
---@return boolean actualSetterInvoked True once the setter was called, including failures after side effects.
---@return string? detail Bounded callback error for local owners only.
function Modes.SetSetting(modeId, key, value, expectedSettingsRevision) end

---The mode Start would run.
---@return string id
---@return string? owner Addon name; nil for the built-in mode.
function Modes.GetActive() end

---Chooses the active mode and saves it, as the mode picker does; with
---`choice` also one of the mode's choices (a MinionCore plan, such as
---Modes.Select("MinionCore:quest", "partyFollow")). A running mode starts
---again with a new choice.
---Community addons may call it only for their own modes; for anything else it raises.
---@param id? string A qualified ID from Modes.List; nil or "" returns to the default.
---@param choice? string One of the mode's listed choices (Modes.List choices).
---@return boolean saved False for an unknown mode or a choice it does not list.
function Modes.Select(id, choice) end

---Replaces the picker choices of the caller's own mode; the picker shows
---them instead of the mode's tile. Changing the list never restarts the mode.
---@param id string The local ID used in Register.
---@param choices Api.Modes.Choice[] Up to 64 entries; an empty list shows the mode's own tile again.
---@return boolean set False when the caller does not own the mode. Raises for invalid entries; the old list stays.
function Modes.SetChoices(id, choices) end

---The chosen entry of a mode with choices: the saved one while it is listed
---(or while nothing is listed yet), else the first listed one.
---@param id? string Qualified mode ID; nil: the active mode.
---@return string? choice Nil for modes without choices or an unknown mode.
function Modes.GetChoice(id) end

---Starts MinionCore, as the Start button does.
---Community addons may call it only for their own modes; for anything else it raises.
---@return boolean started False when nothing can start: the built-in mode has no routine for this job, or no character is loaded.
function Modes.Start() end

---Stops the running mode in the next update, like the player's Stop button.
---Community addons may call it only for their own modes; for anything else it raises.
---@return boolean
function Modes.Stop() end

---@return boolean running True while the user has MinionCore running, also while it is paused.
function Modes.IsRunning() end

---Whether the running bot is paused (the panel's debug pause, or an agent's).
---Code that acts outside a mode's OnUpdate checks it too.
---@return boolean paused False while MinionCore is stopped.
function Modes.IsPaused() end

---Pauses or continues the running bot, as the panel's pause does (the mode's OnPause /
---OnResume follow). No effect while MinionCore is stopped.
---Community addons may call it only for their own modes; for anything else it raises.
---@param paused boolean True pauses, false continues.
---@return boolean paused Whether it is paused now.
function Modes.SetPaused(paused) end

---True while MinionCore runs, the running mode allows combat and does not hold it.
---@return boolean allowed
function Modes.IsCombatAllowed() end

---Whether a mode's section shows now: the mode is chosen and its section is
---open in the panel, in its own window, or the compact view in the bar's
---drawer. Use it for work that only matters while the section is seen, such as
---drawing in the world.
---@param modeId string Qualified ID from Modes.List.
---@return boolean shown False for other modes and modes without a section.
function Modes.IsSectionShown(modeId) end

---Pauses or resumes the combat routine's updates without stopping it, for
---example while the mode talks to an NPC. Only the running mode's owner may call it.
---@param held boolean
---@return boolean accepted False when the caller does not own the running mode.
function Modes.HoldCombat(held) end

---Whether the running mode holds the combat routine (Modes.HoldCombat).
---@return boolean held
function Modes.IsCombatHeld() end

---Marks a target for combat: "avoid" (do not attack) or "prefer" (attack
---first); nil removes the mark. Only the running mode's owner may call it.
---@param target Api.Entity|integer Entity handle or object ID.
---@param hint? "avoid"|"prefer"
---@return boolean accepted False for another addon, or when 32 targets are marked.
function Modes.SetTargetHint(target, hint) end

---@param target Api.Entity|integer Entity handle or object ID.
---@return "avoid"|"prefer"|nil hint
function Modes.GetTargetHint(target) end

---Combat helpers (API-Lib): roles, positionals, ranges, area tests, safe positions,
---enemy counts and time-to-kill. Stateful helpers are factories owned by the caller.
---Entity arguments take an Entity or its game object ID. Positions and areas are
---horizontal: X and Z only, height (Y) is not checked.
---@class Api.Combat
---@field Role { None: 0, Tank: 1, Melee: 2, Ranged: 3, Healer: 4 } # ClassJob.Role values.
---@type Api.Combat
Combat = {}

---@param classJobId integer
---@return integer role Combat.Role value; None for an unknown job.
function Combat.GetRole(classJobId) end

---True for a tank job or class (ClassJob row ID).
---@param classJobId integer
---@return boolean
function Combat.IsTank(classJobId) end

---True for a healer job or class (ClassJob row ID).
---@param classJobId integer
---@return boolean
function Combat.IsHealer(classJobId) end

---True for a melee or ranged DPS job or class (ClassJob row ID).
---@param classJobId integer
---@return boolean
function Combat.IsDps(classJobId) end

---True for a melee DPS job or class (ClassJob row ID); tanks are not melee here.
---@param classJobId integer
---@return boolean
function Combat.IsMelee(classJobId) end

---Bard, machinist and dancer.
---@param classJobId integer
---@return boolean
function Combat.IsPhysicalRanged(classJobId) end

---Magical ranged DPS.
---@param classJobId integer
---@return boolean
function Combat.IsCaster(classJobId) end

---Combat.Role of the entity's current job.
---@param entity Api.Entity|integer Entity or game object ID.
---@return integer role Combat.Role value; None for an unknown entity or job.
function Combat.GetEntityRole(entity) end

---Horizontal distance between two entities' centers. The order does not matter.
---@param first Api.Entity|integer Entity or game object ID.
---@param second Api.Entity|integer Entity or game object ID.
---@return number? distance Yalms; nil when an entity is missing.
function Combat.GetDistance2D(first, second) end

---Horizontal distance between two entities' hitbox edges: the center distance minus
---both hitbox radii, at least 0. This is the distance action ranges use. The order
---does not matter.
---@param first Api.Entity|integer Entity or game object ID.
---@param second Api.Entity|integer Entity or game object ID.
---@return number? distance Yalms; nil when an entity is missing.
function Combat.GetHitboxDistance(first, second) end

---3 yalms past the target's hitbox, measured to the source's center (default: the player).
---@param target Api.Entity|integer Entity or game object ID.
---@param source? Api.Entity|integer Entity or game object ID; nil is you.
---@return boolean? inRange Nil when an entity is missing.
function Combat.IsInMeleeRange(target, source) end

---Angle between the target's facing and the direction to the point (default: the player).
---@param target Api.Entity|integer Entity or game object ID.
---@param x? number World X; nil uses your position.
---@param z? number World Z.
---@return number? radians 0 in front, pi behind.
function Combat.GetFacingAngle(target, x, z) end

---Which 90 degree quarter of the target the point (default: the player) is in.
---@param target Api.Entity|integer Entity or game object ID.
---@param x? number World X; nil uses your position.
---@param z? number World Z.
---@return "Front"|"Flank"|"Rear"|nil side
function Combat.GetPositional(target, x, z) end

---Straight-line prediction from the entity's current velocity.
---@param entity Api.Entity|integer Entity or game object ID.
---@param seconds number Seconds ahead.
---@return number? x
---@return number? y
---@return number? z
function Combat.PredictPosition(entity, seconds) end

---Whether a point lies inside an area; same test as SpellGeometry.ContainsXZ, in Lua.
---@param area Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea An area table ({ Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 5 }; see AreaInput for the other shapes) or a danger area from SpellGeometry.IterateDangerAreas.
---@param x number World X of the point.
---@param z number World Z of the point.
---@param padding? number Yalms added around the area; default 0.
---@return boolean inside
function Combat.IsInArea(area, x, z, padding) end

---First danger area containing the point (default: the player). Areas that activate
---later than horizon seconds are skipped. areas defaults to the current SpellGeometry.IterateDangerAreas list.
---@param options? { x?: number, z?: number, padding?: number, horizon?: number, areas?: Api.SpellGeometry.DangerArea[] }
---@return Api.SpellGeometry.DangerArea? area
function Combat.GetDangerAt(options) end

---Nearest point outside every danger area, searched on rings around the start
---(default: the player). Geometry only: walls, the navmesh and arena edges are not
---checked. Defaults: padding 0.5, horizon 5 s, maxDistance 15, step 1.5, directions 16.
---@param options? { x?: number, z?: number, padding?: number, horizon?: number, maxDistance?: number, step?: number, directions?: integer, areas?: Api.SpellGeometry.DangerArea[] }
---@return number? x
---@return number? z
---@return number? distance
function Combat.FindSafePosition(options) end

---Like FindSafePosition, but walkable in time: safe ring points are snapped to the
---navmesh (SamplePosition), the walk is measured (straight Raycast, else
---FindDistanceAsync) and must end before the soonest area over the start goes off
---(distance / speed). Points within keepNear.range of keepNear are tried first.
---The caller owns the query; it must not follow or be used elsewhere. Call again
---while the reason is "planning"; completed distances use current areas and timing.
---At most maxChecks candidates with navmesh near them are checked per search, among
---at most four times as many ring points (a point over a drop uses no check). The walk
---is not checked against other areas. Defaults: padding 0.5, horizon 5 s, maxDistance 15, step 1.5,
---directions 16, speed 6 yalms/s, maxChecks 8. Returns the start when it is safe.
---@param query Api.Navigation.Query
---@param options? { padding?: number, horizon?: number, maxDistance?: number, step?: number, directions?: integer, areas?: Api.SpellGeometry.DangerArea[], speed?: number, keepNear?: { x: number, z: number, range: number }, maxChecks?: integer }
---@return number? x # Nil when no point is reachable in time.
---@return number|string y # Or the reason: "noPlayer", "busy", "planning", "noSafeSpot" (no safe ring point within maxDistance) or "tooFar" (none walkable in time).
---@return number? z
---@return number? distance # Walk distance in yalms.
---@return number? seconds # Time left after arriving before the soonest area goes off.
function Combat.FindReachableSafePosition(query, options) end

---Counts entities inside an area of any shape; an entity counts when its hitbox
---touches the area.
---@param area Api.SpellGeometry.AreaInput|Api.SpellGeometry.DangerArea An area table ({ Shape = SpellGeometry.Shape.Circle, X = x, Z = z, Radius = 5 }; see AreaInput for the other shapes) or a danger area.
---@param query? Api.EntityQuery Which entities count: an Entities.CreateQuery() with conditions. Nil counts targetable living enemies.
---@return integer count
function Combat.CountInArea(area, query) end

---Counts entities whose hitbox touches a circle on the ground.
---@param x number World X of the center.
---@param z number World Z of the center.
---@param radius number Yalms.
---@param query? Api.EntityQuery Which entities count; nil counts targetable living enemies.
---@return integer count
function Combat.CountInCircle(x, z, radius, query) end

---Counts entities whose hitbox touches a cone, such as a frontal cleave.
---@param x number World X of the tip.
---@param z number World Z of the tip.
---@param heading number Direction the cone points, in radians (an entity's Rotation).
---@param halfAngle number Half the opening angle in radians; math.pi / 4 is a 90 degree cone.
---@param radius number Length in yalms.
---@param query? Api.EntityQuery Which entities count; nil counts targetable living enemies.
---@return integer count
function Combat.CountInCone(x, z, heading, halfAngle, radius, query) end

---Counts entities whose hitbox touches a rectangle that starts at the point, such as a line AoE.
---@param x number World X of the start.
---@param z number World Z of the start.
---@param heading number Direction the rectangle extends, in radians (an entity's Rotation).
---@param length number Yalms.
---@param halfWidth number Half the width in yalms.
---@param query? Api.EntityQuery Which entities count; nil counts targetable living enemies.
---@return integer count
function Combat.CountInRect(x, z, heading, length, halfWidth, query) end

---A time-to-kill estimator owned by the caller.
---@class Api.Combat.TimeToKill
local CombatTimeToKill = {}

---Samples HP of the query's entities (default: targetable living enemies). Call once per update.
function CombatTimeToKill:Update() end

---Seconds until HP reaches 0 at the loss rate over the window; nil without enough samples or while healing.
---@param entity Api.Entity|integer Entity or game object ID.
---@return number? seconds
function CombatTimeToKill:Get(entity) end

---Forgets every sample, as after creation.
function CombatTimeToKill:Reset() end

---@param options? { window?: number, minimumSeconds?: number, query?: Api.EntityQuery } Defaults: window 15 s, minimumSeconds 2.
---@return Api.Combat.TimeToKill tracker
function Combat.CreateTimeToKill(options) end

---Remaining seconds and stack parameter of a status the player applied to the
---entity, or nil without one (entity:GetStatus returns any source's first copy).
---@param entity Api.Entity|integer Entity or game object ID.
---@param statusId integer Status row ID.
---@return number? remainingSeconds
---@return integer? parameter
function Combat.GetOwnStatus(entity, statusId) end

---Statuses whose name contains `text` in any case, or the status whose ID is
---`text` when it is a number; at most `limit`, in row order. Several statuses
---can share a name. For editors and pickers: the first call reads the Status
---sheet's names once and keeps them. Raises when Data.bin is unavailable.
---@param text string|integer A part of the name, or an ID.
---@param limit? integer Default 20.
---@return { id: integer, name: string, icon: integer }[] statuses A new table each call; empty for empty text.
function Combat.FindStatuses(text, limit) end

---The nearest idle aggressive enemy (IsHostile, not in combat, alive) that could notice a
---character of `level` standing at (x, z): within 12 yalms plus its hitbox and `margin`, and
---fewer than 10 levels below `level`. Both numbers are estimates; the game's rule is not
---documented. The level is the current job's, so a low gatherer is noticed by enemies its
---combat jobs would not wake. API-Lib helper.
---@param x number World X.
---@param z number World Z.
---@param level integer The character's current job level.
---@param margin? number Extra yalms; default 0.
---@return Api.Entity? enemy
---@return number? distance # 2D yalms from (x, z) to its center.
function Combat.FindAggressor(x, z, level, margin) end

---Enemies the action would hit if used now on the target, from its Action sheet
---shape (SpellGeometry.GetActionGeometry): circles on the target for targeted
---actions (range above 0) and on you otherwise; cones and lines from you toward the
---target (or ahead without one). Single-target actions count 1 with a target.
---Cones without an omen angle use halfAngle (default 45 degrees) and lines without
---a width halfWidth (default 2); donuts count as circles. Check against the game's
---own hits. Allocates nothing.
---@param action Api.JobKitAction|{ actionId: integer, range: integer }
---@param target? Api.Entity|integer Entity or game object ID.
---@param options? { halfAngle?: number, halfWidth?: number, query?: Api.EntityQuery }
---@return integer count
function Combat.CountActionTargets(action, target, options) end

---Action sheet recast group of the global cooldown: 58.
---@type integer
Combat.GlobalCooldownGroup = 58

---The Action sheet CooldownGroup of Actions.GetJobKit (1-based, GCD 58) as the
---0-based index Actions.GetCooldownGroupDetail takes (GCD 57).
---@param sheetGroup integer
---@return integer recastIndex
function Combat.ToRecastIndex(sheetGroup) end

---True for global-cooldown actions: recast group 58 as cooldownGroup or
---additionalCooldownGroup (NIN mudras, DNC steps). The kit's gcd tag follows the same rule.
---@param action Api.JobKitAction
---@return boolean
function Combat.IsGcdAction(action) end

---Seconds until the GCD is ready (0 when ready) and the running GCD's length.
---@return number? remaining Nil when the cooldown is unavailable.
---@return number? total
function Combat.GetGcdRemaining() end

---Animation lock plus the rest of the current cast: the time before any action can be used.
---@return number seconds
function Combat.GetEffectiveAnimationLock() end

---oGCDs that fit before the next GCD without delaying it.
---@param abilityLock? number Seconds per oGCD; default 0.6.
---@return integer slots
function Combat.GetWeaveSlots(abilityLock) end

---True when the GCD ends within window seconds (default 0.5, the game's queue
---window), so a GCD request now is queued.
---@param window? number
---@return boolean
function Combat.IsInQueueWindow(window) end

---@class Api.Combat.PullClock
local ApiCombatPullClock = {}
---Call once per update.
function ApiCombatPullClock:Update() end
---True from the first combat (or a countdown's zero) until combat has ended for the clock's end delay.
---@return boolean
function ApiCombatPullClock:IsInPull() end
---Seconds since the pull started; negative while a countdown runs; nil otherwise.
---@return number? seconds
function ApiCombatPullClock:GetElapsed() end
---The last finished pull.
---@return number? seconds
---@return boolean wiped
function ApiCombatPullClock:GetLastPull() end

---A pull clock owned by the caller. A pull starts when the player enters combat,
---or at zero of a countdown that ended at most 3 s earlier (one cancelled with more
---than 1 s left is forgotten), and ends after
---endDelay seconds out of combat (default 1.5). It is a wipe when the whole party
---was dead as combat dropped. A heuristic: the game has no pull flag.
---@param options? { endDelay?: number }
---@return Api.Combat.PullClock clock
function Combat.CreatePullClock(options) end

---@class Api.Combat.InFlightTracker
local ApiCombatInFlightTracker = {}
---After Actions.Use submitted the action.
---@param actionId integer
---@param targetId? integer
function ApiCombatInFlightTracker:Sent(actionId, targetId) end
---From Event.Combat.ActionEffect when the source is the player.
---@param actionId integer
---@param targetId? integer
function ApiCombatInFlightTracker:Confirm(actionId, targetId) end
---Call once per update; drops entries older than the timeout.
function ApiCombatInFlightTracker:Update() end
---@param actionId integer
---@param targetId? integer Nil matches any target.
---@return boolean
function ApiCombatInFlightTracker:IsInFlight(actionId, targetId) end
---Number of actions still in flight.
---@return integer
function ApiCombatInFlightTracker:Count() end
---Forgets every action in flight.
function ApiCombatInFlightTracker:Reset() end

---A tracker owned by the caller for actions sent but not seen landing yet, so a
---routine does not send a buff or DoT twice. At most 16 entries; no allocation.
---@param options? { timeout?: number } Seconds; default 1.5.
---@return Api.Combat.InFlightTracker tracker
function Combat.CreateInFlightTracker(options) end

---Heuristic boss test, because the game has no flag: an enemy (TargetType.Enemy)
---with at least ratio (default 15) times the player's max HP.
---@param entity Api.Entity|integer Entity or game object ID.
---@param ratio? number
---@return boolean? boss Nil while HP values are unavailable.
function Combat.IsBoss(entity, ratio) end

---The player's own pet (Carbuncle, a summoned primal, the fairy), or nil. The chocobo
---companion, minions and party members' pets are not counted.
---@return Api.Entity? pet
function Combat.GetOwnPet() end

-- The party helpers below count Duty Support and Trust allies
-- (ObjectType.NpcPartyMember) as party members while the game's party roster
-- is empty; the game lists only players there. Without those, inside a duty
-- a solo duty's companions count too: targetable battle NPCs of
-- TargetType.Object.

---The living party member (or yourself alone) with the lowest HP percent.
---With afterPending, HP counts the damage and heals already on their way
---(Combat.GetHpAfterPending), so a heal about to land is not repeated.
---`accept` leaves out members it refuses, such as one a heal cannot reach; the
---next lowest is chosen.
---@param options? { maxDistance?: number, belowPercent?: number, afterPending?: boolean, accept?: fun(member: Api.Entity): boolean }
---@return Api.Entity? member
---@return number? percent
function Combat.GetLowestHpMember(options) end

---Living party members (or yourself alone) below an HP percent.
---@param percent number
---@param maxDistance? number
---@param afterPending? boolean # Count HP after the damage and heals already on their way.
---@return integer count
function Combat.CountMembersBelow(percent, maxDistance, afterPending) end

---Living party members (or yourself alone) within reach that `accept` passes,
---such as members that carry one of your barriers.
---@param accept fun(member: Api.Entity): boolean
---@param maxDistance? number # Yalms in 2D from you; nil for any distance.
---@return integer count
function Combat.CountMembers(accept, maxDistance) end

---The entity at a raid position (MT, OT, H1, H2, D1 to D4). Builds the position
---table, so not for every update. With Duty Support or Trust allies, positions
---follow job roles: you first, then the NPCs in entity order.
---@param position string
---@return Api.Entity? member
function Combat.GetMemberAtPosition(position) end

---The current target of the main tank (MT).
---@return Api.Entity? target
function Combat.GetTankTarget() end

---The nearest dead party member nobody raises yet: no pending Raise status (148)
---and no member casting Raise (125), Resurrection (173), Ascend (3603), Verraise
---(7523) or Egeiro (24287) on them.
---@param maxDistance? number
---@param accept? fun(member: Api.Entity): boolean # Leaves out members it refuses, such as one the raise cannot reach; the next nearest is chosen.
---@return Api.Entity? member
function Combat.FindRaiseTarget(maxDistance, accept) end

---The nearest living party member other than yourself whose job has a role.
---@param role integer # A Combat.Role value: Tank 1, Melee 2, Ranged 3 (physical ranged and casters), Healer 4.
---@param maxDistance? number # Yalms in 2D; nil for any distance.
---@return Api.Entity? member # Nil without such a member in reach.
function Combat.FindMemberWithRole(role, maxDistance) end

---The nearest living party member (or yourself) with a status Esuna can remove:
---one the Status sheet marks dispellable (CanDispel) and detrimental
---(StatusCategory 2). The sheet does not say how urgent a status is or whether
---a fight wants it kept.
---@param maxDistance? number # Yalms in 2D; nil for any distance.
---@return Api.Entity? member # Nil when nobody in reach has such a status.
function Combat.FindCleanseTarget(maxDistance) end

---HP once the damage (also blocked and parried) and heals already on their way
---land, from ActionEffects.IteratePending, clamped to 0 and max HP.
---@param target Api.Entity|integer Entity or game object ID.
---@return integer? hp
---@return number? percent
function Combat.GetHpAfterPending(target) end

---An entry of the glamour dresser. An outfit is one entry that holds several pieces.
---@class Api.Glamour.DresserItem
---@field Index integer # Position in the dresser, 1 to 800, for Glamour.RestoreItem.
---@field ItemId integer # The item, or the outfit (MirageStoreSetItem row ID).
---@field IsHQ boolean
---@field Stains integer[]? # The two dyes (Stain row IDs, 0 none); nil for an outfit.
---@field Pieces integer[]? # Item IDs of the stored pieces; nil unless it is an outfit.
---@field MissingPieces integer[]? # Item IDs of the pieces not stored; nil unless it is an outfit.

---@class Api.Glamour.Dresser
---@field Items Api.Glamour.DresserItem[]
---@field FreeSlots integer # Of 800.
---@field IsBusy boolean # An item is on its way into the dresser; nothing else is taken until then.

---@class Api.Glamour.PlateItem
---@field Slot "MainHand"|"OffHand"|"Head"|"Body"|"Hands"|"Legs"|"Feet"|"Earrings"|"Necklace"|"Bracelets"|"RingRight"|"RingLeft"
---@field ItemId integer
---@field IsHQ boolean
---@field Stains integer[] # The two dyes (Stain row IDs, 0 none).

---Why an item was not stored or taken out:
---`not_allowed` it cannot be stored there, or is no matching piece of the outfit;
---`has_materia` storing would destroy its materia; `damaged` not repaired in full;
---`already_stored`; `equipped`; `unique_owned` unique and already carried;
---`no_room` in the bags; `missing` not where it should be taken from.
---@alias Api.Glamour.Reason "not_allowed"|"has_materia"|"damaged"|"already_stored"|"equipped"|"unique_owned"|"no_room"|"missing"

---The glamour dresser, the glamour plates and the armoire.
---@class Api.Glamour
Glamour = {}

---The glamour dresser's content. The game loads it when the dresser's window opens and drops it
---when you leave the zone.
---@return Api.Glamour.Dresser? dresser # A new table; nil until the game loaded it.
function Glamour.GetDresser() end

---Store one item in the dresser for one Glamour Prism (item 21800). The dresser's window must be
---open. The item's dyes stay, its spiritbond and signature are lost.
---@param containerType integer # InventoryType: a bag or an armoury chest container.
---@param slot integer # Native zero-based slot number.
---@return boolean submitted
---@return string status # Submitted, Rejected (see reason), Unavailable (window closed, dresser not loaded, busy or full, or no prism) or NativeFault.
---@return Api.Glamour.Reason? reason
function Glamour.StoreItem(containerType, slot) end

---Store pieces of one outfit for one Glamour Prism each. They become one entry, or join the entry
---that holds the outfit already. All pieces must have the same quality.
---@param outfitId integer # MirageStoreSetItem row ID, an Item row ID.
---@param pieces (Api.InventorySlot|{ ContainerType: integer, Slot: integer })[] # 1 to 9 pieces, in any order.
---@return boolean submitted
---@return string status # As Glamour.StoreItem.
---@return Api.Glamour.Reason? reason
---@raise string # When the outfit does not exist or a piece is no slot.
function Glamour.StoreOutfit(outfitId, pieces) end

---Put an entry of the dresser back into the bags. The dresser's window must be open.
---@param index integer # Api.Glamour.DresserItem.Index.
---@param pieces? integer[] # Item IDs of the pieces to take out of an outfit. Default: all stored pieces.
---@return boolean submitted
---@return string status # Submitted, Rejected (see reason), Unavailable (window closed, empty entry, no room, or a unique item you carry) or NativeFault.
---@return Api.Glamour.Reason? reason # `missing` when a named item is no piece of the entry.
function Glamour.RestoreItem(index, pieces) end

---Ask the server for the glamour plates, from anywhere. Nothing is sent when they are loaded in this
---zone already; the game drops them when you leave it.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
function Glamour.RequestPlates() end

---The 20 glamour plates, see Glamour.RequestPlates.
---@return Api.Glamour.PlateItem[][]? plates # A new list of 20 plates with their filled slots; nil until the game loaded them.
function Glamour.GetPlates() end

---Change slots of a glamour plate and save it. The dresser's window must be open and the plates
---loaded. The items must be in the dresser, also as a piece of an outfit, or in the armoire; they keep
---the dyes they are stored with.
---@param plate integer # 1 to 20.
---@param items table<string, integer|false> # [Api.Glamour.PlateItem.Slot] = Item row ID, or false to empty the slot. Slots not named stay.
---@return boolean submitted
---@return string status # Submitted, Rejected (see reason), Unavailable (window closed, dresser busy, or plates not loaded) or NativeFault.
---@return Api.Glamour.Reason? reason # `not_allowed` when the item does not fit the slot, `missing` when it is not stored.
---@raise string # For an unknown slot name.
function Glamour.SavePlate(plate, items) end

---Apply a glamour plate to the worn gear. The game allows it in towns and other sanctuaries. To
---change gear and plate together use Gearsets.Equip with a gearset linked to a plate.
---@param plate integer # 1 to 20.
---@return boolean submitted
---@return string status # Submitted, Unavailable (not here, or a plate is being applied) or NativeFault.
function Glamour.ApplyPlate(plate) end

---Ask the server for the armoire's content, from anywhere. Nothing is sent when it is loaded or on
---its way; it stays loaded until you log out.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
function Glamour.RequestArmoire() end

---The items in the armoire.
---@return integer[]? itemIds # A new sorted list; nil until the game loaded it, see Glamour.RequestArmoire.
function Glamour.GetArmoire() end

---Store an item from the bags or the armoury chest in the armoire. The armoire's window must be open.
---@param itemId integer # Item row ID.
---@return boolean submitted
---@return string status # Submitted, Rejected (see reason), Unavailable (window closed or not loaded) or NativeFault.
---@return Api.Glamour.Reason? reason
function Glamour.StoreInArmoire(itemId) end

---Take an item out of the armoire into the bags or the armoury chest. The armoire's window must be open.
---@param itemId integer # Item row ID.
---@return boolean submitted
---@return string status # As Glamour.StoreInArmoire.
---@return Api.Glamour.Reason? reason
function Glamour.TakeFromArmoire(itemId) end

---What a hotbar slot shows. The comment names the slot's ID.
---@class Api.HotbarSlotType
---@field Empty integer # 0.
---@field Action integer # 1: Action row.
---@field Item integer # 2: Item row; HQ adds 1000000.
---@field EventItem integer # 4: EventItem row.
---@field Emote integer # 6: Emote row.
---@field Macro integer # 7: macro number; a shared macro adds 256.
---@field Marker integer # 8: Marker row.
---@field CraftAction integer # 9: CraftAction row.
---@field GeneralAction integer # 10: GeneralAction row.
---@field BuddyAction integer # 11: BuddyAction row.
---@field MainCommand integer # 12: MainCommand row.
---@field Companion integer # 13: Companion (minion) row.
---@field GearSet integer # 15: gearset number less 1.
---@field PetAction integer # 16: PetAction row.
---@field Mount integer # 17: Mount row.
---@field FieldMarker integer # 18: FieldMarker row.
---@field Recipe integer # 20: Recipe row.
---@field ChocoboRaceAbility integer # 21: ChocoboRaceAbility row.
---@field ChocoboRaceItem integer # 22: ChocoboRaceItem row.
---@field ExtraCommand integer # 24: ExtraCommand row.
---@field PvPQuickChat integer # 25: QuickChat row.
---@field PvPCombo integer # 26: ActionComboRoute row.
---@field SquadronOrder integer # 27: BgcArmyAction row.
---@field PerformanceInstrument integer # 29: Perform row.
---@field Collection integer # 30: McGuffin row.
---@field Ornament integer # 31: Ornament row.
---@field LostFindsItem integer # 32: MYCTemporaryItem row.
---@field Glasses integer # 33: Glasses row.
---@field PhantomAction integer # 34.
---@field QuickPanel integer # 35.
---@type Api.HotbarSlotType
HotbarSlotType = {}

---HotbarSlotType names by value.
---@type table<integer, string>
HotbarSlotTypeNames = {}

---@class Api.HotbarSlot
---@field Type integer # HotbarSlotType.
---@field Id integer # Row ID or index of that type, see HotbarSlotType.

---The hotbars of the current job, or in a PvP area the PvP hotbars. A change is saved by the game as
---if the player made it; on a hotbar the player shares between jobs it holds for all of them.
---@class Api.Hotbars
---@field Count integer # 18: the hotbars 1 to 10, then the cross hotbars 1 to 8.
---@field SlotCount integer # 16; a normal hotbar shows 12.
Hotbars = {}

---The filled slots of a hotbar.
---@param hotbar integer # 1 to Hotbars.Count.
---@return table<integer, Api.HotbarSlot>? slots # A new table by slot number; nil until the game loaded the hotbars.
function Hotbars.Get(hotbar) end

---What one slot holds, without creating a table.
---@param hotbar integer # 1 to Hotbars.Count.
---@param slot integer # 1 to Hotbars.SlotCount.
---@return integer? type # HotbarSlotType; nil until the game loaded the hotbars.
---@return integer? id
function Hotbars.GetSlot(hotbar, slot) end

---Fill a slot. The game does not check whether the character owns what the slot shows.
---@param hotbar integer # 1 to Hotbars.Count.
---@param slot integer # 1 to Hotbars.SlotCount.
---@param type integer # HotbarSlotType other than Empty.
---@param id integer # Row ID or index of that type.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
function Hotbars.Set(hotbar, slot, type, id) end

---Empty a slot.
---@param hotbar integer # 1 to Hotbars.Count.
---@param slot integer # 1 to Hotbars.SlotCount.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
function Hotbars.Clear(hotbar, slot) end

---Use a slot as its key would. To use an action, prefer Actions.Use, which tells whether it worked.
---@param hotbar integer # 1 to Hotbars.Count.
---@param slot integer # 1 to Hotbars.SlotCount.
---@return boolean submitted # The game took the key press; it can still refuse the action.
---@return string status # Submitted, Unavailable (empty slot) or NativeFault.
function Hotbars.Use(hotbar, slot) end

---@class Api.Macro
---@field Name string # 1 to 20 characters.
---@field Lines string[] # Chat commands, up to Macros.LineCount lines of 180 characters. Get leaves out the empty ones at the end.
---@field IconId integer? # Icon ID; Set uses 66001, the first macro icon, without one.

---The macros of the character and the shared ones, numbered 0 to 99 as in the macro window. A change
---is saved by the game and shows on the hotbars at once. Every function raises for a missing number or one outside 0
---to 99.
---@class Api.Macros
---@field LineCount integer # Lines a macro holds.
Macros = {}

---@param number integer # 0 to 99.
---@param shared? boolean # A macro of the Shared tab. Default: false.
---@return Api.Macro? macro # A new table; nil for an empty place.
function Macros.Get(number, shared) end

---Replace the macro at a number, also a used one. Look with Macros.Get first.
---@param number integer # 0 to 99.
---@param macro Api.Macro
---@param shared? boolean # A macro of the Shared tab. Default: false.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
---@raise string # When the name or a line is too long or holds control characters (such as the game's auto-translate codes).
function Macros.Set(number, macro, shared) end

---Delete a macro.
---@param number integer # 0 to 99.
---@param shared? boolean # A macro of the Shared tab. Default: false.
---@return boolean submitted
---@return string status # Submitted, Unavailable or NativeFault.
function Macros.Clear(number, shared) end

---Run a macro. It replaces a running one, unless that one uses /macrolock.
---@param number integer # 0 to 99.
---@param shared? boolean # A macro of the Shared tab. Default: false.
---@return boolean submitted
---@return string status # Submitted, Unavailable (empty macro, or a locked one runs) or NativeFault.
function Macros.Run(number, shared) end

---Stop the running macro.
---@return boolean submitted
---@return string status # Submitted, Unavailable without a running macro, or NativeFault.
function Macros.Stop() end

---@return boolean running
function Macros.IsRunning() end

---A character of the friend list or the Free Company. A new table.
---@class Api.Social.Character
---@field ContentId string # Exact decimal ID.
---@field Name string
---@field IsOnline boolean
---@field OnlineStatusIds integer[] # OnlineStatus row IDs.
---@field HomeWorldId integer
---@field CurrentWorldId integer
---@field TerritoryId integer # TerritoryType row ID; 0 while offline or hidden.
---@field ClassJobId integer # 0 while offline or hidden.
---@field GrandCompany integer # GrandCompany row ID, 0 for none.
---@field FreeCompanyTag string # Without brackets.
---@field IsPending boolean # A friend request nobody answered yet.

---@class Api.Social.Linkshell
---@field Number integer # 1 to 8, the number in chat commands such as /linkshell1 and /cwlinkshell1.
---@field Name string

---The friend list, the Free Company's members and the linkshells, as the server last sent them.
---@class Api.Social
Social = {}

---@return Api.Social.Character[]? friends # A new list; nil while it cannot be read. Ask with Social.RequestFriends for the current state.
function Social.GetFriends() end

---Ask the server for the friend list, as its window does. The answer takes a moment.
---@return boolean submitted
---@return string status # Submitted, Pending within one second of the last request, Unavailable or NativeFault.
function Social.RequestFriends() end

---The members of the character's Free Company. Before Social.RequestCompanyMembers was answered the
---list can hold only a part of them.
---@return Api.Social.Character[]? members # A new list, empty without a company; nil while it cannot be read.
function Social.GetCompanyMembers() end

---Ask the server for the Free Company's members, as its window does. The answer takes a moment.
---@return boolean submitted
---@return string status # Submitted, Pending within one second of the last request, Unavailable or NativeFault.
function Social.RequestCompanyMembers() end

---@return Api.Social.Linkshell[]? linkshells # A new list; nil while it cannot be read.
function Social.GetLinkshells() end

---@return Api.Social.Linkshell[]? linkshells # A new list; nil while it cannot be read.
function Social.GetCrossWorldLinkshells() end

---The last player you examined.
---@class Api.Social.Examined
---@field EntityId integer
---@field Name string
---@field HomeWorldId integer # World row ID.
---@field ClassJobId integer
---@field Level integer
---@field SyncedLevel integer # 0 while not synced.
---@field ItemLevel integer # Average.
---@field TitleId integer # Title row ID, 0 for none.
---@field GrandCompany integer # GrandCompany row ID, 0 for none.
---@field GrandCompanyRank integer
---@field Attributes table<integer, integer> # By BaseParam row ID, such as 7 HP and 27 Critical Hit; only those above 0.

---Asks the server for a player's gear and attributes, without the game's window. Read
---them with Social.GetExamined, and the gear with
---Inventory.GetSlot(InventoryType.Examine, slot), in the slots of InventoryType.EquippedItems.
---As with the game's own Examine, the player is told. Raises for an invalid target.
---@param target Api.Entity|integer Entity handle or object ID of a player, also your own.
---@return boolean submitted
---@return string status # Submitted, Pending (an answer is awaited, or the last request is less than a second old), Rejected (not a player), Unavailable (no such object) or NativeFault.
function Social.RequestExamine(target) end

---@return Api.Social.Examined? player # A new table; nil until the server answered. The game's own Examine window fills it too.
function Social.GetExamined() end

---@class Api.Mail.Attachment
---@field ItemId integer
---@field IsHQ boolean
---@field Count integer

---A letter in the open mailbox. A new table.
---@class Api.Mail.Letter
---@field Index integer # Position in the list, from 1. Moves up when an earlier letter is deleted.
---@field SenderId string # Exact decimal ID.
---@field SenderName string
---@field SentAt integer # Unix seconds.
---@field Kind "Player"|"Reward"|"GameMaster" # Reward: purchases and gifts of the game.
---@field IsRead boolean
---@field Preview string # The start of the message.
---@field Gil integer # Attached gil.
---@field Attachments Api.Mail.Attachment[] # Up to 5; empty once taken.

---The mailbox. The letters are loaded while the letter list (LetterList) of a mailbox or delivery
---moogle is open.
---@class Api.Mail
Mail = {}

---Unread letters, known without a mailbox.
---@return integer? count # Nil while it cannot be read.
function Mail.GetUnreadCount() end

---@return Api.Mail.Letter[]? letters # A new list, newest first; nil while no mailbox is open. Empty for a moment after it opened.
function Mail.GetLetters() end

---Take everything attached to a letter into the bags. The letter's Attachments are empty once the
---server answered; take from the next letter then.
---@param letter Api.Mail.Letter # From Mail.GetLetters.
---@return boolean submitted
---@return string status # Submitted, Stale (another letter stands there now; read the list again), Unavailable (mailbox closed or nothing attached) or NativeFault.
function Mail.TakeAttachments(letter) end

---Delete a letter. Refused while something is attached, which would be lost.
---@param letter Api.Mail.Letter # From Mail.GetLetters.
---@return boolean submitted
---@return string status # Submitted, Stale (another letter stands there now; read the list again), Unavailable (mailbox closed or something attached) or NativeFault.
function Mail.Delete(letter) end

---Party Finder categories, in the order of its window.
---@class Api.PartyFinderCategory
---@field None integer # 0.
---@field DutyRoulette integer # 1.
---@field Dungeons integer # 2.
---@field Guildhests integer # 3.
---@field Trials integer # 4.
---@field Raids integer # 5.
---@field HighEndDuty integer # 6.
---@field PvP integer # 7.
---@field GoldSaucer integer # 8.
---@field Fates integer # 9.
---@field TreasureHunt integer # 10.
---@field TheHunt integer # 11.
---@field GatheringForays integer # 12.
---@field DeepDungeons integer # 13.
---@field FieldOperations integer # 14.
---@field VariantAndCriterionDungeons integer # 15.
---@field Other integer # 16.
---@type Api.PartyFinderCategory
PartyFinderCategory = {}

---PartyFinderCategory names by value.
---@type table<integer, string>
PartyFinderCategoryNames = {}

---One place of a recruiting party.
---@class Api.PartyFinder.Slot
---@field ClassJobIds integer[] # ClassJob row IDs the place accepts.
---@field MemberClassJobId integer? # The job that took the place; nil while it is free.

---A Party Finder recruitment. A new table.
---@class Api.PartyFinder.Listing
---@field Id string # For PartyFinder.OpenListing.
---@field Category integer # PartyFinderCategory.
---@field ContentFinderConditionId integer? # The duty, when one is chosen.
---@field ContentRouletteId integer? # The roulette, when one is chosen.
---@field LeaderName string
---@field Comment string
---@field HomeWorldId integer # Of the leader.
---@field CurrentWorldId integer # Of the leader.
---@field SecondsLeft integer
---@field MinimumItemLevel integer # 0 for none.
---@field Languages integer[] # Language values the party speaks.
---@field Slots Api.PartyFinder.Slot[] # The places of the leader's party, at most 8.
---@field SlotCount integer # Places of the recruitment.
---@field MemberCount integer # Filled places.
---@field PartyCount integer # Parties of the recruitment.
---@field IsPrivate boolean # Joining needs a password.
---@field IsAllianceRaid boolean
---@field IsWorldOnly boolean # Only for players of the leader's current world.
---@field IsOnePlayerPerJob boolean
---@field IsDutyCompletion boolean # Objective "Duty Completion".
---@field IsPractice boolean # Objective "Practice".
---@field IsLoot boolean # Objective "Loot".
---@field IsUnrestricted boolean # Duty setting "Unrestricted Party".
---@field IsMinimumItemLevel boolean # Duty setting "Minimum IL".
---@field IsEchoSilenced boolean # Duty setting "Silence Echo".
---@field WelcomesBeginners boolean

---The Party Finder. The game holds recruitments only while its window (LookingForGroup) is open;
---Chat.Send("/pfinder") opens it and GameGUI.ClosePartyFinder closes it.
---@class Api.PartyFinder
PartyFinder = {}

---The recruitments of the last answer. One request returns at most 50, so ask per category for more.
---@return Api.PartyFinder.Listing[]? listings # A new list; nil while the window is closed.
function PartyFinder.GetListings() end

---Ask the server for recruitments. The answer replaces the list a moment later.
---@param category? integer # PartyFinderCategory; None asks for all. Default: repeat the last search.
---@return boolean submitted
---@return string status # Submitted, Pending within one second of the last request, Unavailable (window closed) or NativeFault.
function PartyFinder.RequestListings(category) end

---Open the details of a recruitment (window LookingForGroupDetail), where the player can join.
---@param id string # Listing.Id.
---@return boolean submitted
---@return string status # Submitted, Unavailable (window closed) or NativeFault.
function PartyFinder.OpenListing(id) end

---A submarine voyage sector (SubmarineExploration row). A new table.
---@class Api.Workshop.Sector
---@field Id integer # SubmarineExploration row ID.
---@field Map integer # SubmarineMap row ID.
---@field Name string # Destination.
---@field Letter string # Location, such as "J".
---@field Rank integer # RankReq.
---@field Exp integer # ExpReward.
---@field SurveyMinutes integer # SurveyDurationmin.
---@field SurveyDistance integer
---@field Fuel integer # CeruleumTankReq.
---@field X number
---@field Y number
---@field Z number
---@field UnlockedBy integer # The sector a voyage there unlocks this one from; 0 open from the start (community data).
---@field Breakpoints { Tier2: integer, Tier3: integer, Normal: integer, Optimal: integer, Favor: integer }? # Surveillance tiers, retrieval levels and favor (community data; sectors 69 to 149 probably extrapolated).

---A build's stats: four parts plus the rank's bonuses.
---@class Api.Workshop.Build
---@field Rank integer
---@field Surveillance integer
---@field Retrieval integer
---@field Speed integer
---@field Range integer
---@field Favor integer

---A voyage. A new table.
---@class Api.Workshop.Route
---@field Map integer
---@field Sectors integer[] # Sector IDs in visiting order.
---@field Distance integer # Must not exceed the build's Range.
---@field Duration integer # Seconds, with the 12 h base.
---@field Fuel integer # Ceruleum tanks.
---@field Exp integer # With the guaranteed retrieval bonus.
---@field InRange boolean
---@field Reason? "unlock"|"exp"|"value"|"salvage" # Why Workshop.ChooseRoute chose it.
---@field Value? number # "value": expected gil of the voyage.

---What Workshop.ChooseRoute knows of a vessel.
---@class Api.Workshop.Vessel
---@field Rank integer
---@field Build Api.Workshop.Build
---@field Unlocked integer[]|table<integer, boolean> # Unlocked sector IDs, such as Workshop.GetSectorProgress().Unlocked.
---@field Maps? integer[] # Maps the vessel may visit (the map selection's); nil for any.
---@field Fuel? integer # Tanks available; nil for no limit.

---A registered submarine's part from the inventory.
---@class Api.Workshop.Part
---@field ItemId integer
---@field PartId integer # SubmarinePart row ID.
---@field Slot integer # SubmarinePart Slot: 0 hull, 1 stern, 2 bow, 3 bridge.
---@field Condition number # 0 to 1; 0 = broken, the vessel cannot sail.
---@field RepairMaterials integer # Magitek repair materials (Workshop.RepairItemId) one repair uses.

---Free Company submarines: the registered vessels and the company's sectors (native,
---only inside the company workshop), and voyages as data and math (API-Lib). Sectors, maps,
---ranks and parts are read from the game sheets on first use; the unlock graph, breakpoints
---and loot table are community data shipped with API-Lib. Distance, duration and fuel equal
---the game's voyage planner: survey floor(SurveyDurationmin * 7000 / (speed * 100) * 60) s, travel
---floor(leg * 3990 / (speed * 100) * 60) s per 3D leg from the map's starting point, plus
---12 h; distance floor(leg * 0.035) + SurveyDistance per sector; fuel the sum of
---CeruleumTankReq. The workshop windows are GameGUI.GetWorkshopMenu and its neighbours.
---@class Api.Workshop
---@field FuelItemId integer # Ceruleum tank, 10155.
---@field RepairItemId integer # Magitek repair materials, 10373.
---@type Api.Workshop
Workshop = {}

---A registered submarine. A new table.
---@class Api.Workshop.Submarine
---@field Slot integer # Registration slot, 1 to 4 (Workshop.GetParts).
---@field Name string
---@field Rank integer
---@field Status "available"|"returned"|"underway" # returned: its report waits at the voyage panel.
---@field ReturnTime integer # Unix seconds (World.GetServerTime) of the current voyage's return; 0 in port.
---@field Exp integer
---@field NextExp integer # Exp the next rank needs.
---@field Parts integer[] # Four SubmarinePart row IDs: hull, stern, bow, bridge.
---@field Sectors integer[] # The voyage's sectors in order.
---@field Build Api.Workshop.Build # Stats with parts and rank, as Workshop.GetBuild returns them.

---The Free Company's registered submarines in registration order.
---@return Api.Workshop.Submarine[]? submarines # Nil outside the company workshop and until the voyage control panel listed the vessels once.
function Workshop.GetSubmarines() end

---The sectors the company has unlocked and explored, by SubmarineExploration row ID.
---@return { Unlocked: table<integer, boolean>, Explored: table<integer, boolean> }? progress # New sets; nil outside the company workshop and until the game loaded them.
function Workshop.GetSectorProgress() end

---@param sectorId integer SubmarineExploration row ID.
---@return Api.Workshop.Sector? sector # Nil for an unknown sector or a starting point.
function Workshop.GetSector(sectorId) end

---@param mapId integer SubmarineMap row ID.
---@return Api.Workshop.Sector[] sectors # In row order, without the starting point; empty for an unknown map.
function Workshop.GetSectors(mapId) end

---The rank cap: the last SubmarineRank row with a capacity.
---@return integer? rank # Nil without the sheet.
function Workshop.GetMaxRank() end

---@param partIds integer[] Four SubmarinePart row IDs.
---@param rank integer
---@return Api.Workshop.Build? build # Nil when a part or the rank row is missing.
function Workshop.GetBuild(partIds, rank) end

---A voyage of 1 to 5 sectors of one map in its shortest visiting order (all permutations),
---with its distance, duration, fuel and exp for the build.
---@param sectorIds integer[]
---@param build Api.Workshop.Build
---@return Api.Workshop.Route? route
---@return string? reason # Why the set is invalid.
function Workshop.GetRoute(sectorIds, build) end

---Expected gil of one visit: the loot table's chance at the build's surveillance tier times
---the mean quantity at its retrieval level times the price (Market.GetKnownPrice, else the
---vendor price). The favor's second roll is left out.
---@param sectorId integer
---@param build Api.Workshop.Build
---@return number value
---@return boolean known # An item of it has a market price.
function Workshop.GetSectorValue(sectorId, build) end

---Chooses a vessel's next voyage without settings: "unlock" while a sector it may visit can
---unlock another (most such sectors, then exp per hour), "exp" below the rank cap (best exp
---per hour), "value" at the cap (best expected gil per day), or "salvage" (the first commonly
---used Deep-sea Site route it can fly, MROJZ, JORZ, JOZ, OJ) while no loot item has a market
---price. Only routes within the range and the tanks. At most 10 candidate sectors are
---combined, at most 637 sets per call.
---@param vessel Api.Workshop.Vessel
---@return Api.Workshop.Route? route
---@return string? reason # Why none fits.
function Workshop.ChooseRoute(vessel) end

---The four parts of a registered submarine from the inventory (container 25004, five slots
---per vessel in registration order). Only inside the
---company's house, where the game loads it.
---@param vessel integer Registration slot, 1 to 4.
---@return Api.Workshop.Part[]? parts # Nil while a part is missing.
function Workshop.GetParts(vessel) end

---One timeline entry. Times are seconds from the timeline start.
---@class Api.Timeline.Entry
---@field time number
---@field name string
---@field id? string # Default "<timeline name>:<index>".
---@field duration? number
---@field sync? Api.Timeline.Sync # A matching event within the window (default 10 s each way; early by before, late by after) jumps the timeline here.
---@field jump? number # Time to jump to on sync; default this entry's time.
---@field forceJump? number # Time to jump to when this entry is reached, without a sync (loops).
---@field hidden? boolean # Kept for syncs and callbacks, left out of GetUpcoming.
---@field startsTimeline? boolean # With start "sync": this entry's sync starts a stopped timeline here, at any time.
---@field alert? string|{ text?: string, severity?: integer, seconds?: number, before?: number, sound?: integer } # Shown before seconds (default 3) ahead; sound is an Alerts.PlaySound ID.
---@field area? { shape: integer, position: { x: number, y?: number, z: number }, heading?: number, radius?: number, innerRadius?: number, halfAngle?: number, halfWidth?: number, length?: number, label?: string, mechanic?: string, validated?: boolean, replaceCast?: boolean, casterId?: integer, actionId?: integer, before?: number, duration?: number } # Scripted area shown before seconds ahead; converted to an AreaInput.

---Cutscenes (API-Lib): whether one plays, a duty's own cutscene, and skipping as the
---player does. A movie (WatchingCutscene, WatchingCutscene78) asks "Skip cutscene?";
---an event scene (OccupiedInCutSceneEvent, such as a duty's intro) ends on Escape.
---@class Api.Cutscene
---@type Api.Cutscene
Cutscene = {}

---What plays now. Makes no table; cheap every update.
---@return "movie"|"event"|nil kind
function Cutscene.IsPlaying() end

---A duty's cutscene (InstanceContent Cutscene) and whether the game lets it be skipped
---(CutsceneWorkIndex WorkIndex not 0). Whether this character saw it, which the game
---also checks, is not read.
---@param contentFinderConditionId? integer Default: the duty the character is in.
---@return integer? cutsceneId Cutscene row ID; nil without one, or for a duty that is no InstanceContent (a quest battle).
---@return boolean? skippable
function Cutscene.GetDutyCutscene(contentFinderConditionId) end

---One step of skipping what plays: answers "Skip cutscene?" with Yes when it shows, else
---presses Escape once the scene has played 2.5 seconds, then at most every 3 seconds. A
---System menu that opened within 4 seconds of its
---Escape (pressed before the scene took input, as the scene ended, or a scene the game does
---not let skip) is closed with Escape, pressed again while it stays; it tries again after 3
---seconds and leaves a scene alone after the third such menu. A System menu it did not open
---is left alone. An error message within 4 seconds of its Escape ("This scene cannot be
---skipped.") is a refusal as well. No Escape while a SelectYesno question or SelectString
---menu is open: Escape would cancel it. Each new scene waits its own 2.5 seconds: another kind, or the end credits
---(windows Credit, CreditScroll, CreditPlayer, CreditCast, CreditEnd, CreditCutCast), which
---follow the last scene under the same condition and take Escape only once they run.
---Call it every update while cutscenes should be skipped.
---@return boolean submitted
---@return string status Submitted, Pending (the scene began less than 2.5 seconds ago, Escape was pressed a moment ago, it waits after a refusal, or a question or menu is open), ClosingMenu (its Escape opened the System menu; closed again), Unavailable (nothing plays, or the scene refused three times) or NativeFault.
function Cutscene.Skip() end

---What jumps a timeline to its entry. event (default "CastStarted") names what
---is seen and the field it matches:
---actionId: "CastStarted" and "CastEnded" (an enemy cast bar), "Ability" (an action
---resolves; fed with Instance:Feed from Event.Combat.ActionEffect, and a cast that
---ends counts too).
---id: "MarkerAdded" (Lockon row), "TetherChanged" (tether ID), "StatusGained" and
---"StatusLost" (status ID), "MapEffectChanged" (the arena slot's index; state:
---only these new states).
---name or id: "Added" (an object with this name or BNpcBase ID appears),
---"TargetableChanged" (it becomes targetable or, with targetable = false,
---untargetable; nil: either). Names are in the client's language.
---text: "Text" (a chat line holding the words), or sheet and row: the longest
---literal piece of a LogMessage, NpcYell or InstanceContentTextData row, read in the
---client's language on first use; placeId also needs that PlaceName in the line
---(a zone seal names its area).
---@class Api.Timeline.Sync
---@field event? "CastStarted"|"CastEnded"|"Ability"|"MarkerAdded"|"TetherChanged"|"StatusGained"|"StatusLost"|"MapEffectChanged"|"Added"|"TargetableChanged"|"Text"
---@field actionId? integer|integer[]
---@field id? integer|integer[]
---@field name? string|string[]
---@field targetable? boolean
---@field text? string|string[]
---@field sheet? "LogMessage"|"NpcYell"|"InstanceContentTextData"
---@field row? integer|integer[]
---@field placeId? integer
---@field state? integer|integer[]
---@field window? number|{ before: number, after: number }

---Encounter timelines (API-Lib). A timeline belongs to the addon that created it:
---call Update from its OnUpdate so alerts and scripted areas belong to it too.
---@class Api.Timeline
---@type Api.Timeline
Timeline = {}

---@param definition { name?: string, start?: "combat"|"manual"|"sync"|{ actionId: integer|integer[] }, resetOnCombatEnd?: boolean, entries: Api.Timeline.Entry[] }
---@return boolean valid
---@return string[]? problems
function Timeline.Validate(definition) end

---Raises for an invalid definition. start: "combat" (default) starts it with combat,
---"manual" only by Start, "sync" when an entry with startsTimeline syncs (combat alone
---starts nothing), { actionId } on that cast. resetOnCombatEnd (default true) stops it
---when combat ends.
---@param definition { name?: string, start?: "combat"|"manual"|"sync"|{ actionId: integer|integer[] }, resetOnCombatEnd?: boolean, entries: Api.Timeline.Entry[] }
---@return Api.Timeline.Instance timeline
function Timeline.Create(definition) end

---@class Api.Timeline.Instance
local TimelineInstance = {}
---Advances time, combat start and end, alerts, areas and entry callbacks.
function TimelineInstance:Update() end
---@param at? number Seconds; default 0.
function TimelineInstance:Start(at) end
---Stops the clock; entries already fired stay fired until Reset.
function TimelineInstance:Stop() end
---Stops the clock and forgets which entries fired.
function TimelineInstance:Reset() end
---True between Start and Stop or Reset.
---@return boolean
function TimelineInstance:IsRunning() end
---Seconds since the timeline start; nil while it is not running.
---@return number? seconds
function TimelineInstance:GetTime() end
---@param callback fun(entry: Api.Timeline.Entry, timeline: Api.Timeline.Instance)
function TimelineInstance:OnEntry(callback) end
---Calls the callback with each entry an observed event synced to, right after
---the timeline jumped to it (a stopped "sync" timeline has just started there).
---@param callback fun(entry: Api.Timeline.Entry, timeline: Api.Timeline.Instance, eventName: string) # eventName: the sync event seen, such as CastStarted or Ability.
function TimelineInstance:OnSync(callback) end
---Feeds a sync event the timeline cannot see itself, such as an action that
---resolved: subscribe to Event.Combat.ActionEffect and pass "Ability", actionId.
---Any sync event can be fed the same way.
---@param eventName string # A sync event (Api.Timeline.Sync).
---@param key integer|string # The action ID, the ID, the object's name or the line of text.
---@param targetable? boolean # TargetableChanged: the new state.
function TimelineInstance:Feed(eventName, key, targetable) end
---Selector and handler pairs for the syncs: the cast bars always, the other events
---only when an entry syncs on them. Subscribe each with Event.On so they belong to
---your addon: for _, pair in ipairs(timeline:GetSubscriptions()) do Event.On(pair[1], pair[2]) end
---@return { [1]: Api.Event.Selector, [2]: function }[] pairs
function TimelineInstance:GetSubscriptions() end
---Entries not reached yet and not hidden, nearest first.
---@param within? number
---@param limit? integer
---@return { entry: Api.Timeline.Entry, remaining: number }[]
function TimelineInstance:GetUpcoming(within, limit) end
---The entries of GetUpcoming without new tables, for every update:
---for index, entry, remaining in timeline:IterateUpcoming(30) do ... end.
---Run one loop at a time per timeline; do not start another inside it.
---@param within? number
---@return fun(_: nil, index: integer): integer?, Api.Timeline.Entry?, number? iterator # Yields the entry's index in GetEntries, the entry and its remaining seconds.
---@return nil
---@return integer
function TimelineInstance:IterateUpcoming(within) end
---@return Api.Timeline.Entry[] entries Do not change them.
function TimelineInstance:GetEntries() end

---One cactbot trigger that names casts.
---@class Api.Cactbot.Trigger
---@field id string
---@field type string # cactbot trigger type, such as StartsUsing or Ability.
---@field actionIds integer[] # Cast IDs from netRegex; empty for pattern IDs.
---@field source? string # English caster name.
---@field response? string # cactbot Responses name, such as aoe or tankBuster.
---@field intent? string # MinionCore intent the response suggests (Cactbot.ResponseIntents).

---A cactbot trigger file (.ts).
---@class Api.Cactbot.TriggerSet
---@field id? string
---@field zoneNames string[] # ZoneId names, such as Ihuykatumu.
---@field zoneIds integer[] # Numeric zone IDs written directly in the file.
---@field timelineFile? string # File name of the timeline beside it.
---@field triggers Api.Cactbot.Trigger[]

---A territory's cactbot data.
---@class Api.Cactbot.Encounter
---@field territoryId integer
---@field zoneName? string
---@field triggersPath string # Path below ui/raidboss/data.
---@field timelinePath? string
---@field triggers Api.Cactbot.TriggerSet
---@field timeline? table # A Timeline.Create definition.
---@field notes string[] # What the parser did not take over.

---cactbot's public raid data (github.com/OverlayPlugin/cactbot, Apache License 2.0).
---API-Lib ships it bundled at one commit (GetStatus().bundledCommit): every call answers
---at once and nothing is fetched. Without the bundle it is read from GitHub through the
---DLL's restricted fetcher (API-Lib only; fixed URLs, cached on disk with ETags).
---Callers name a territory or a listed path, never a URL.
---Show Cactbot.Attribution wherever the data appears. The parsers work on any text.
---@class Api.Cactbot
---@field Attribution string
---@field ResponseIntents table<string, string> # Responses name -> intent.
---@type Api.Cactbot
Cactbot = {}

---Territory IDs by zone name from resources/zone_id.ts.
---@param text string
---@return table<string, integer>
function Cactbot.ParseZoneIds(text) end

---Timeline and trigger paths from the GitHub listing of ui/raidboss/data.
---@param json string
---@return { timelines: string[], triggers: string[], truncated: boolean }
function Cactbot.ParseListing(json) end

---@param text string A cactbot .ts trigger file.
---@return Api.Cactbot.TriggerSet
function Cactbot.ParseTriggers(text) end

---A cactbot .txt timeline as a Timeline.Create definition: its syncs with their
---windows (default 2.5 s each way), durations, jumps, forcejumps, labels and hidden
---entries. Ability and StartsUsing sync on actions; HeadMarker, Tether, GainsEffect,
---LosesEffect and MapEffect (with a location; the flags' low half is the new state)
---on IDs; AddedCombatant and NameToggle on the name or base ID; SystemLogMessage, NpcYell and BattleTalk2 on their sheet row's words
---(a zone seal also on its place); GameLog on its line. InCombat, ActorControl and
---pattern IDs stay time marks, listed in notes.
---@param text string
---@param name? string
---@return table definition
---@return string[] notes
function Cactbot.ParseTimeline(text, name) end

---Loads a territory's trigger file and timeline. Call again (each update) until the
---status is not "pending" (with the bundle the first call answers, and a territory it
---lacks is "none"). Files named like the zone are tried first, then every trigger file
---of the territory's expansion; parsed files stay for the session.
---@param territoryId integer
---@return "ready"|"pending"|"none"|"failed"|"unavailable" status
---@return Api.Cactbot.Encounter|string|nil result The encounter, or the reason.
function Cactbot.RequestEncounter(territoryId) end

---Every timeline in the listing, for a list to choose from; nil until loaded. territoryId is
---set when the file is named like its zone in cactbot's zone list.
---@return { path: string, folder: string, name: string, territoryId: integer? }[]? timelines
---@return string status
function Cactbot.ListTimelines() end

---Loads one listed timeline. Call again until the status is not "pending".
---@param path string A path from ListTimelines.
---@return "ready"|"pending"|"failed"|"unavailable" status
---@return table|string|nil definition The Timeline definition, or the reason.
---@return string[]? notes
function Cactbot.RequestTimeline(path) end

---Whether the data is available (bundled or fetched), the bundle's cactbot commit, and the index state.
---@return { available: boolean, bundledCommit: string?, index: string, timelines: integer, error: string? }
function Cactbot.GetStatus() end

---One reaction. on is an event kind from Reactions.Describe(): CastStarted, CastEnded,
---TetherChanged, StatusGained, StatusLost, Added, Removed, TargetableChanged, MarkerAdded,
---MapEffectChanged, ActionEffect, ChatMessage, Timeline or Update. match compares context
---fields with a number, a list of numbers or a boolean; onPlayer, fromPlayer, baseId and
---hostile are derived. hostile is true when the source is an enemy (TargetType.Enemy, not
---IsHostile, which only marks enemies that attack on sight). text matches a ChatMessage
---line that contains those words (case-sensitive), sender its sender's name exactly.
---ActionEffect (Event.Combat.ActionEffect) arrives once per hit target; a reaction acts
---once per resolution (the same sourceId and globalSequence).
---@class Api.Reactions.Reaction
---@field id string
---@field name? string
---@field on string
---@field match? table<string, number|number[]|boolean|string>
---@field when? fun(context: Api.Reactions.Context): boolean
---@field delay? number # Seconds before acting.
---@field cooldown? number # Seconds before this reaction can act again.
---@field alert? string|fun(context: Api.Reactions.Context): string|{ text: string|fun(context: Api.Reactions.Context): string, severity?: integer, seconds?: number, sound?: integer } # sound is an Alerts.PlaySound ID.
---@field area? { shape: integer, at?: "source"|"target"|"player"|{ x: number, y?: number, z: number }, radius?: number, innerRadius?: number, halfAngle?: number, halfWidth?: number, length?: number, heading?: number, faceSource?: boolean, duration?: number, mechanic?: string, label?: string }
---@field run? fun(context: Api.Reactions.Context)
---@field enabled? boolean

---Context passed to when, alert and run: the event kind, time and the callback
---arguments named as in Reactions.Describe().kinds.
---@class Api.Reactions.Context
---@field event string
---@field time number # Seconds of MonotonicNow.
---@field sourceId? integer
---@field targetId? integer
---@field actionId? integer
---@field statusId? integer
---@field tetherId? integer
---@field lockOnId? integer # MarkerAdded: the marker's Lockon row.
---@field globalSequence? integer # ActionEffect: the resolution's sequence.
---@field text? string # ChatMessage: the line.
---@field sender? string # ChatMessage: who said it.
local ReactionContext = {}
---The entity that caused the event, looked up now; nil when it is gone or there is none.
---@return Api.Entity?
function ReactionContext:GetSource() end
---The entity the event concerns, looked up now; nil when it is gone or there is none.
---@return Api.Entity?
function ReactionContext:GetTarget() end

---Reaction engines (API-Lib)
---@class Api.Reactions
---@type Api.Reactions
Reactions = {}

---Event kinds with their context field names, and the allowed match, reaction and area keys.
---@return { kinds: table<string, string[]>, match: string[], reaction: string[], area: string[] } description
function Reactions.Describe() end

---@param definition { name?: string, reactions: Api.Reactions.Reaction[] }
---@return boolean valid
---@return string[]? problems
function Reactions.Validate(definition) end

---Raises for an invalid definition. Subscribe the engine yourself so the events belong
---to your addon: for _, pair in ipairs(engine:GetSubscriptions()) do Event.On(pair[1], pair[2]) end
---@param definition { name?: string, reactions: Api.Reactions.Reaction[] }
---@return Api.Reactions.Engine engine
function Reactions.Create(definition) end

---@class Api.Reactions.Engine
local ReactionEngine = {}
---Feeds one event with the native callback arguments.
---@param kind string
function ReactionEngine:Handle(kind, ...) end
---@return { [1]: Api.Event.Selector, [2]: function }[] pairs
function ReactionEngine:GetSubscriptions() end
---Forwards a timeline's entries as "Timeline" events.
---@param timeline Api.Timeline.Instance
function ReactionEngine:AttachTimeline(timeline) end
---Runs delayed and "Update" reactions. Call once per update.
function ReactionEngine:Update() end
---Turns one reaction on or off by its ID; false for an unknown ID.
---@param id string
---@param enabled boolean
---@return boolean found
function ReactionEngine:SetEnabled(id, enabled) end
---@return { id: string, name: string?, on: string, enabled: boolean }[]
function ReactionEngine:GetReactions() end
---Counters since creation: reactions performed and failures.
---@return integer fired
---@return integer failures
function ReactionEngine:GetStats() end
---Drops delayed reactions and cooldowns and removes this engine's scripted areas.
function ReactionEngine:Reset() end
