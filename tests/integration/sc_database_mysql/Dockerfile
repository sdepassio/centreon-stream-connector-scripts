FROM debian:bookworm

# lua-sql-mysql provides luasql.mysql for every Lua version shipped by Debian
RUN apt-get update \
  && apt-get install -y --no-install-recommends lua5.3 lua5.4 lua-sql-mysql \
  && rm -rf /var/lib/apt/lists/*

# the library is read from the repository mounted in /src
ENV LUA_PATH="/src/modules/?.lua;;"

WORKDIR /src
