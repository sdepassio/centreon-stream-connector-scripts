# sc_database integration test (mysql backend)

This test runs the `sc_database` module with its mysql backend against a real MySQL or MariaDB server. Unlike the packaging test (`tests/packaging/library`), which mocks `luasql.mysql`, it checks the behavior of the real driver and server.

## Requirements

- Docker with the `docker compose` plugin
- Network access to pull the `debian:bookworm` and database images

Nothing is installed on your computer: the database and the test run in containers, which are removed at the end.

## Usage

```bash
# MariaDB 11.4, Lua 5.3 and Lua 5.4
./tests/integration/sc_database_mysql/run.sh

# another database server
DB_IMAGE=mysql:8.4 ./tests/integration/sc_database_mysql/run.sh

# a single Lua version
LUA_VERSIONS=5.4 ./tests/integration/sc_database_mysql/run.sh
```

The script returns 0 if all the tests passed, 1 otherwise.

## What is tested

- connection failures (wrong password, unreachable server, unknown database) and the `open_connection` / on-fail trigger (error given, password never given)
- connection parameters read from the `sc_database.mysql.*` parameters
- escaping: strings containing quotes, backslashes, a SQL injection attempt, line breaks, a NUL byte, unicode characters, and the empty string are stored and read back unchanged, and can be used in a `WHERE` clause. Doubles and integers (including 2^53 + 1) don't lose precision. `true` and `nil` become `1` and `NULL`
- query results (rows, empty result, write queries) and the `sc_database:execute` triggers
- a query error doesn't open a new connection, and its error message is given to the on-fail trigger
- a connection killed by the server is opened again, the query is run again, and the `open_connection` / on-success trigger configures the new session
- closing the connection

## Files

| File                    | Description                                                        |
| ----------------------- | ------------------------------------------------------------------ |
| `run.sh`                | starts the containers, returns the test result, removes everything |
| `docker-compose.yml`    | the database service and the test service                          |
| `Dockerfile`            | test image: Debian bookworm, Lua 5.3 and 5.4, `lua-sql-mysql`      |
| `sc_database_mysql.lua` | the test script                                                    |

The library is read from the `modules` directory of the repository, which is mounted read-only in the test container. The credentials written in `docker-compose.yml` are only used by the throwaway test database.
