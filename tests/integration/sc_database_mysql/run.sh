#!/usr/bin/env bash
# Run the sc_database mysql integration test in docker, then remove the containers.
# Usage: ./run.sh                      (MariaDB 11.4, Lua 5.3 and 5.4)
#        DB_IMAGE=mysql:8.4 ./run.sh   (any mysql or mariadb image)
set -euo pipefail

cd "$(dirname "$0")"

cleanup() {
  docker compose down --volumes --remove-orphans >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker compose up --build --abort-on-container-exit --exit-code-from tests --attach tests
