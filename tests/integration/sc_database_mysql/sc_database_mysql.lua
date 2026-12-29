#!/usr/bin/env lua
-- Integration test of sc_database with the mysql backend, against a real mysql/mariadb server.
-- Connection parameters are read from the DB_ADDRESS, DB_PORT, DB_NAME, DB_USER and DB_PASSWORD environment variables.

dofile("tests/packaging/mocks.lua")

local ok = true

local function assert_eq(label, expected, result)
  if expected == result then
    print("✓ " .. label)
  else
    print("✗ " .. label .. " (expected=" .. tostring(expected) .. " got=" .. tostring(result) .. ")")
    ok = false
  end
end

local function contains(text, pattern)
  return string.find(tostring(text), pattern, 1, true) ~= nil
end

local sc_logger = require("centreon-stream-connectors-lib.sc_logger")
local sc_common = require("centreon-stream-connectors-lib.sc_common")
local sc_params = require("centreon-stream-connectors-lib.sc_params")
local sc_trigger = require("centreon-stream-connectors-lib.sc_trigger")
local sc_database = require("centreon-stream-connectors-lib.sc_database")

local logger = sc_logger.new("/tmp/sc_database_mysql.log", 1)
local common = sc_common.new(logger)
local params = sc_params.new(common, logger)

local db_params = {
  db_address = os.getenv("DB_ADDRESS"),
  db_port = tonumber(os.getenv("DB_PORT")),
  db_name = os.getenv("DB_NAME"),
  db_user = os.getenv("DB_USER"),
  db_password = os.getenv("DB_PASSWORD")
}

-- return a copy of db_params with some values replaced
local function with(overrides)
  local copy = {}
  for name, value in pairs(db_params) do copy[name] = value end
  for name, value in pairs(overrides) do copy[name] = value end
  return copy
end

-- the database server needs some time to start
local probe = sc_database.new("mysql", common, logger, nil, params.params, with({}))
local deadline = os.time() + 120
while not probe:open_connection() do
  if os.time() > deadline then
    print("ERROR: database server not reachable at " .. tostring(db_params.db_address) .. ":" .. tostring(db_params.db_port))
    os.exit(1)
  end
  os.execute("sleep 2")
end
local version = probe:execute("SELECT VERSION() AS version")
print("Connected to database server version " .. tostring(version and version[1] and version[1].version))
probe:close_connection()

-- triggers
local trigger = sc_trigger.new(params.params, common, logger)
local seen = {open_success = 0}
trigger:register_trigger("sc_database_mysql:open_connection", "on-success", function(data)
  seen.open_success = seen.open_success + 1
  -- the session must be configured again after each reconnection
  data.db:execute("SET NAMES utf8mb4")
end)
trigger:register_trigger("sc_database_mysql:open_connection", "on-fail", function(data) seen.open_fail = data end)
trigger:register_trigger("sc_database_mysql:close_connection", "on-success", function(data) seen.close = data end)
trigger:register_trigger("sc_database:execute", "on-success", function(data) seen.execute_success = data end)
trigger:register_trigger("sc_database:execute", "on-fail", function(data) seen.execute_fail = data end)

-- connection failures
local wrong_password_db = sc_database.new("mysql", common, logger, trigger, params.params, with({db_password = "wrong_password"}))
local status, error_msg = wrong_password_db:open_connection()
assert_eq("open_connection(wrong password) → false", false, status)
assert_eq("open_connection(wrong password) → access denied error", true, contains(error_msg, "Access denied"))
assert_eq("open_connection on-fail trigger → error given", error_msg, seen.open_fail and seen.open_fail.error)
assert_eq("open_connection on-fail trigger → password not given", nil, seen.open_fail and seen.open_fail.db_password)

local unreachable_db = sc_database.new("mysql", common, logger, trigger, params.params, with({db_port = 1}))
assert_eq("open_connection(unreachable server) → false", false, (unreachable_db:open_connection()))

local unknown_db = sc_database.new("mysql", common, logger, trigger, params.params, with({db_name = "does_not_exist"}))
assert_eq("open_connection(unknown database) → false", false, (unknown_db:open_connection()))

-- connection parameters read from the sc_database.mysql.* params
local prefixed_params = {}
for name, value in pairs(db_params) do
  prefixed_params["sc_database.mysql." .. name] = value
end
local db = sc_database.new("mysql", common, logger, trigger, prefixed_params)
assert_eq("execute opens the connection", "1", (db:execute("SELECT 1 AS one") or {{}})[1].one)
assert_eq("open_connection on-success trigger fired", 1, seen.open_success)

-- schema
assert_eq("execute(DROP TABLE) → empty table", 0, #(db:execute("DROP TABLE IF EXISTS sc_test_values") or {nil}))
assert_eq("execute(CREATE TABLE) → empty table", 0, #(db:execute([[
  CREATE TABLE sc_test_values (
    id INT AUTO_INCREMENT PRIMARY KEY,
    label VARCHAR(64) NOT NULL,
    text_value TEXT CHARACTER SET utf8mb4 NULL,
    double_value DOUBLE NULL,
    bigint_value BIGINT NULL,
    bool_value TINYINT NULL
  )
]]) or {nil}))

-- escaped values must be stored exactly as they were given
local strings = {
  single_quote = "O'Brien",
  double_quote = 'say "hello"',
  backslash = [[C:\path\to\file]],
  quote_after_backslash = [[\']],
  injection = "x'); DROP TABLE sc_test_values; --",
  newline = "line 1\nline 2\r\n\ttab",
  nul_byte = "before\0after",
  percent_underscore = "100% _sure_",
  unicode = "héllo wörld 🚀",
  empty = ""
}
for label, value in pairs(strings) do
  local escaped = db:escape(value)
  db:execute("INSERT INTO sc_test_values (label, text_value) VALUES (" .. db:escape(label) .. ", " .. escaped .. ")")
  local rows = db:execute("SELECT text_value FROM sc_test_values WHERE label = " .. db:escape(label))
  assert_eq("escape(string " .. label .. ") → stored as is", value, rows and rows[1] and rows[1].text_value)
  local matches = db:execute("SELECT COUNT(*) AS total FROM sc_test_values WHERE text_value = " .. escaped)
  assert_eq("escape(string " .. label .. ") → usable in a WHERE clause", "1", matches and matches[1] and matches[1].total)
end
assert_eq("table still exists after the injection attempt", 1, #(db:execute("SHOW TABLES LIKE 'sc_test_values'") or {}))

local numbers = {
  {"one third", 1/3},
  {"0.1", 0.1},
  {"negative", -2.5},
  {"huge", 1e300},
  {"tiny", 5e-324}
}
for _, number in ipairs(numbers) do
  db:execute("INSERT INTO sc_test_values (label, double_value) VALUES (" .. db:escape(number[1]) .. ", " .. db:escape(number[2]) .. ")")
  local rows = db:execute("SELECT double_value FROM sc_test_values WHERE label = " .. db:escape(number[1]))
  assert_eq("escape(double " .. number[1] .. ") → no precision loss", number[2], tonumber(rows and rows[1] and rows[1].double_value))
end

-- 2^53 + 1 can't be represented by a double: integers must be sent with all their digits
db:execute("INSERT INTO sc_test_values (label, bigint_value) VALUES ('bigint', " .. db:escape(9007199254740993) .. ")")
local bigint_rows = db:execute("SELECT bigint_value FROM sc_test_values WHERE label = 'bigint'")
assert_eq("escape(integer 2^53 + 1) → no precision loss", "9007199254740993", bigint_rows and bigint_rows[1] and bigint_rows[1].bigint_value)

db:execute("INSERT INTO sc_test_values (label, bool_value, text_value) VALUES ('flags', " .. db:escape(true) .. ", " .. db:escape(nil) .. ")")
local flag_rows = db:execute("SELECT bool_value, text_value FROM sc_test_values WHERE label = 'flags'")
assert_eq("escape(true) → 1", "1", flag_rows and flag_rows[1] and flag_rows[1].bool_value)
assert_eq("escape(nil) → NULL", nil, flag_rows and flag_rows[1] and flag_rows[1].text_value)

-- query results
local rows = db:execute("SELECT label FROM sc_test_values WHERE label IN ('0.1', 'negative') ORDER BY label")
assert_eq("execute(select) → one table per row", "0.1,negative", rows and rows[2] and (rows[1].label .. "," .. rows[2].label))
assert_eq("execute on-success trigger → result given", rows, seen.execute_success and seen.execute_success.result)
assert_eq("execute(select without match) → empty table", 0, #(db:execute("SELECT id FROM sc_test_values WHERE label = 'nothing'") or {nil}))
assert_eq("execute(update) → empty table", 0, #(db:execute("UPDATE sc_test_values SET bool_value = 0 WHERE label = 'flags'") or {nil}))

-- query error on a live connection: no reconnection
local opens_before = seen.open_success
status, error_msg = db:execute("SELECT * FROM table_that_does_not_exist")
assert_eq("execute(unknown table) → false", false, status)
assert_eq("execute(unknown table) → error from the server", true, contains(error_msg, "table_that_does_not_exist"))
assert_eq("execute on-fail trigger → error given", error_msg, seen.execute_fail and seen.execute_fail.error)
assert_eq("execute(unknown table) → no reconnection", opens_before, seen.open_success)

-- lost connection: the connection is killed from another session, the query must be run again on a new connection
local killer = sc_database.new("mysql", common, logger, nil, params.params, with({}))
local connection_id = db:execute("SELECT CONNECTION_ID() AS id")[1].id
killer:execute("KILL CONNECTION " .. connection_id)
killer:close_connection()
rows = db:execute("SELECT CONNECTION_ID() AS id, @@character_set_client AS charset")
assert_eq("execute(killed connection) → result of the retry", true, rows and rows[1] and rows[1].id ~= connection_id)
assert_eq("execute(killed connection) → reconnected once", opens_before + 1, seen.open_success)
assert_eq("execute(killed connection) → on-success trigger configured the new session", "utf8mb4", rows and rows[1] and rows[1].charset)

-- close
assert_eq("execute(DROP TABLE) → empty table", 0, #(db:execute("DROP TABLE sc_test_values") or {nil}))
assert_eq("close_connection → true", true, db:close_connection())
assert_eq("close_connection on-success trigger → connection state", false, seen.close and seen.close.connection_state)
assert_eq("close_connection(already closed) → true", true, db:close_connection())

if not ok then
  os.exit(1)
end
print("\nAll tests passed!")
