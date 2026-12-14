# LocalDB

LocalDB is SQLite storage owned by the addon: up to 8 databases per addon, opened by name
with `LocalDB.Open`, optionally encrypted for the Windows user. `database:Execute` runs a
statement that returns no rows; `database:Prepare` gives a statement to bind, step and read.
Read settings once in `OnLoad` and write only when a value changes, never every update.
Every call raises on an SQL error.

Parameters, returns and failures: the declarations in `../FFXIVMinion.d.lua` and
`../FFXIVMinion.GUI.d.lua`. Risky recipes are functions you call yourself.

## Recipes

### Store and read records in an addon database

Create a table, insert rows in one transaction, read them back with column names and types, and close.

Changes game state. Uses `LocalDB.Open`, `Api.AddonDatabase:Execute`, `Api.AddonDatabase:Begin`, `Api.AddonDatabase:Commit`, `Api.AddonDatabase:Rollback`, `Api.AddonDatabase:Prepare`, `Api.AddonDatabase:LastInsertId`, `Api.AddonDatabase:GetChanges`, `Api.AddonDatabase:Close`, `Api.DatabaseStatement:Bind`, `Api.DatabaseStatement:BindInt64`, `Api.DatabaseStatement:BindBlob`, `Api.DatabaseStatement:Step`, `Api.DatabaseStatement:Reset`, `Api.DatabaseStatement:Iterate`, `Api.DatabaseStatement:GetValue`, `Api.DatabaseStatement:GetValues`, `Api.DatabaseStatement:GetColumnCount`, `Api.DatabaseStatement:GetColumnName`, `Api.DatabaseStatement:GetColumnType`, `Api.DatabaseStatement:Close`.

```lua
local database

-- Call from OnLoad: creates the file on first use.
local function OpenSales()
    database = LocalDB.Open("sales") -- LocalDB.Open("sales", true) encrypts it
    database:Execute([=[CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY, itemId INTEGER, quantity INTEGER, gil REAL, buyer TEXT, contentId INTEGER, note BLOB)]=])
end

-- sales: { { itemId = 5106, quantity = 99, gil = 1200, buyer = "Name", contentId = "18014398509481984" }, ... }
local function SaveSales(sales)
    database:Begin()
    local ok, failure = pcall(function()
        local insert = database:Prepare(
            "INSERT INTO sales (itemId, quantity, gil, buyer, contentId, note) VALUES (?, ?, ?, ?, ?, ?)")
        for _, sale in ipairs(sales) do
            insert:Bind(1, sale.itemId)
            insert:Bind(2, sale.quantity)
            insert:Bind(3, sale.gil)
            insert:Bind(4, sale.buyer)
            insert:BindInt64(5, sale.contentId) -- above 2^53: exact decimal text
            insert:BindBlob(6, "\0raw")
            insert:Step()
            insert:Reset() -- bind and step again
        end
        insert:Close()
    end)
    if not ok then
        database:Rollback()
        error(failure)
    end
    database:Commit()
    return database:LastInsertId(), database:GetChanges()
end

local function PrintSales(itemId)
    local query = database:Prepare("SELECT itemId, quantity, gil, buyer FROM sales WHERE itemId = ?")
    query:Bind(1, itemId)
    local header = {}
    for column = 1, query:GetColumnCount() do
        header[column] = query:GetColumnName(column)
    end
    log(table.concat(header, ", "))
    for _, row in query:Iterate() do
        local id, quantity, gil, buyer = row:GetValues()
        local isText = row:GetColumnType(4) == DatabaseColumnType.Text
        log(string.format("%d x %d for %s gil to %s (%s)", id, quantity, tostring(gil), tostring(buyer),
            isText and "named" or "no name"))
    end
    query:Reset()
    if query:Step() then
        log("First quantity: " .. tostring(query:GetValue(2)))
    end
    query:Close()
end

-- Call from OnUnload, or let the runtime close it after OnUnload returns.
local function CloseSales()
    database:Close()
end
```

## Shown in recipes

- `LocalDB.Open(name, encrypted)`: Opens or creates one database of this addon. See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Prepare(sql)`: Prepares one SQL statement (at most 64 open statements per database). See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Execute(sql, ...)`: Runs one statement that returns no rows. See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Begin()`: Starts an immediate transaction. See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Commit()`: Commits the transaction Begin started. See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Rollback()`: Discards the transaction Begin started. See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:LastInsertId()`: See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:GetChanges()`: See recipe "Store and read records in an addon database".
- `Api.AddonDatabase:Close()`: Closes the database and every statement prepared on it. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:Bind(index, value)`: Binds one parameter. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:BindInt64(index, text)`: See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:BindBlob(index, bytes)`: See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:Step()`: Advances to the next row. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:Iterate()`: Iterates the remaining rows: `for index, row in statement:Iterate() do ... end`, where row is the statement itself positioned on the current row. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:GetValue(column)`: Reads one column of the current row. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:GetValues()`: Returns every column of the current row as separate values. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:GetColumnCount()`: Number of result columns of the statement (0 for one that returns no rows). See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:GetColumnName(column)`: See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:GetColumnType(column)`: See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:Reset()`: Clears the row state so the statement can be bound and stepped again. See recipe "Store and read records in an addon database".
- `Api.DatabaseStatement:Close()`: Frees the statement; later calls on it raise. See recipe "Store and read records in an addon database".
