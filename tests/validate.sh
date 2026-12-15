#!/usr/bin/env bash
# Validates nomad-redis.nomad.hcl locally under Nomad and Wander.
# NOMAD_ADDR points at a closed port so validation never contacts a cluster.
set -u
cd "$(dirname "$0")/.."

export NOMAD_ADDR="http://127.0.0.1:1"
JOB="nomad-redis.nomad.hcl"
failures=0

check() {
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS  $name"
  else
    echo "FAIL  $name"
    failures=$((failures + 1))
  fi
}

# Static port in the rendered job JSON, or none for a dynamic port.
static_port() {
  "$1" job run -output -var "port=$2" "$JOB" 2>/dev/null \
    | grep -o '"Value": *[0-9]*' | head -1 | grep -o '[0-9]*$'
}

check "nomad fmt -check" nomad fmt -check "$JOB"

for bin in nomad wander; do
  check "$bin validate default"      "$bin" job validate "$JOB"
  check "$bin validate static port"  "$bin" job validate -var port=6380 "$JOB"
  check "$bin validate dynamic port" "$bin" job validate -var port=0 "$JOB"
  check "$bin static port is 6380"   test "$(static_port "$bin" 6380)" = "6380"
  check "$bin dynamic port is 0"     test "$(static_port "$bin" 0)" = "0"
done

if [ "$failures" -gt 0 ]; then
  echo; echo "$failures failure(s)"; exit 1
fi
echo; echo "all checks passed"
