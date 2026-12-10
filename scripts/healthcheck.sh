#!/usr/bin/env bash
# Verify the live realm still answers and still shows the seeded queue.
#   ./scripts/healthcheck.sh
# Exit 0 = the realm rendered the stand with the demo's counters.
set -uo pipefail
GNOKEY=${GNOKEY:-gnokey}
REMOTE=${REMOTE:-https://rpc.latest.testnets.gno.land:443}
PKG=${PKG:-gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand}
STAND=${STAND:-1}

out=$("$GNOKEY" query vm/qrender --data "$PKG:stand/$STAND" --remote "$REMOTE" 2>&1)
code=$?
if [ $code -ne 0 ]; then
  echo "FAIL: qrender exited $code"; echo "$out" | tail -3; exit 1
fi
echo "$out" | sed -n '3,12p'
for want in "Waiting" "Served" "Skipped" "Last number handed out"; do
  if ! printf '%s' "$out" | grep -q "$want"; then
    echo "FAIL: the stand page no longer contains \"$want\""; exit 1
  fi
done
echo "OK: the realm renders stand $STAND with its counters"
