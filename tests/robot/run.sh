#!/usr/bin/env bash
# Run the robot suites for one distro (or all of them) in Docker.
# Usage: tests/robot/run.sh <el8|el9|el10|bullseye|bookworm|trixie|jammy|noble|all> [suite.robot]
# Without a suite, every file under connectors/ runs in one robot invocation.
set -euo pipefail

cd "$(dirname "$0")"

DISTROS=(el8 el9 el10 bullseye bookworm trixie jammy noble)
ROBOT_ROOT=/opt/centreon-stream-connector-scripts/tests/robot

target="${1:?usage: $0 <distro|all> [suite.robot]}"
suite="${2:-}"

service_for() {
  # el9 is the reference distro and keeps the historical service name.
  if [[ "${1}" == "el9" ]]; then
    echo robot-tests
  else
    echo "robot-tests-${1}"
  fi
}

run_one() {
  local service
  service="$(service_for "${1}")"
  docker compose build "${service}"
  docker compose run --rm "${service}" \
    robot --outputdir "${ROBOT_ROOT}/results" "${ROBOT_ROOT}/connectors${suite:+/${suite}}"
}

if [[ "${target}" == "all" ]]; then
  rc=0
  for distro in "${DISTROS[@]}"; do
    echo "=== ${distro} ==="
    if ! run_one "${distro}"; then
      rc=1
    fi
  done
  exit "${rc}"
fi

run_one "${target}"
