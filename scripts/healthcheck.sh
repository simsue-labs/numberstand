#!/usr/bin/env bash
# Verify the live realm still answers and still shows the seeded queue.
#   ./scripts/healthcheck.sh
# Exit 0 = the realm rendered the stand with the demo's counters.
#
# The public endpoint sits behind a load balancer and some backends answer 502,
# or lag behind the block that holds the package ("package not found"). A single
# miss is therefore not a failure: the script retries, and only reports a
# failure when every attempt missed.
set -uo pipefail
GNOKEY=${GNOKEY:-gnokey}
REMOTE=${REMOTE:-https://rpc.latest.testnets.gno.land:443}
PKG=${PKG:-gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand}
STAND=${STAND:-1}
TRIES=${TRIES:-5}

out=""
for i in $(seq 1 "$TRIES"); do
  out=$("$GNOKEY" query vm/qrender --data "$PKG:stand/$STAND" --remote "$REMOTE" 2>&1)
  if printf '%s' "$out" | grep -q "Last number handed out"; then
    echo "$out" | sed -n '3,11p'
    echo "OK: the realm renders stand $STAND with its counters (attempt $i)"
    exit 0
  fi
  printf 'attempt %s/%s missed: %s\n' "$i" "$TRIES" "$(printf '%s' "$out" | grep -m1 -E 'package not found|502|deadline|Error' || echo 'unexpected output')"
  sleep 4
done
echo "FAIL: stand $STAND did not render in $TRIES attempts"
printf '%s\n' "$out" | tail -5
exit 1
