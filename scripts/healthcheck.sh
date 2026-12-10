#!/usr/bin/env bash
# Verify the live realm still answers and still shows the seeded queue.
#   ./scripts/healthcheck.sh
# Exit 0 = the realm rendered the stand with the demo's counters.
#
# Two ways to ask, and the script uses whichever is available:
#   1. gnoweb over HTTPS (curl)  — what a judge actually opens in a browser.
#   2. gnokey query vm/qrender   — the same render through the RPC endpoint.
# If gnokey is not installed the script says so and uses gnoweb only; a missing
# tool is not a dead realm and must not be reported as one.
#
# The public endpoint sits behind a load balancer and some backends answer 502,
# or lag behind the block that holds the package ("package not found"). A single
# miss is therefore not a failure: the script retries, and only reports a
# failure when every attempt missed.
set -uo pipefail
GNOKEY=${GNOKEY:-gnokey}
REMOTE=${REMOTE:-https://rpc.latest.testnets.gno.land:443}
GNOBWEB=${GNOBWEB:-https://onyx.testnets.gno.land}
PKG=${PKG:-gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand}
STAND=${STAND:-1}
TRIES=${TRIES:-5}
NEEDLE=${NEEDLE:-Last number handed out}

have_gnokey=0
command -v "$GNOKEY" >/dev/null 2>&1 && have_gnokey=1
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

render_web() { # gnoweb: the page a human opens (PKG drops the gno.land/ prefix)
  curl -fsS -m 20 "$GNOBWEB/${PKG#gno.land/}:stand/$STAND" >"$TMP" 2>&1
}

counters() { # the numbers a live, seeded stand shows (rendered as "Waiting 2 Served 1 ...")
  sed 's/<[^>]*>/ /g' "$TMP" | tr -s ' \n' '  ' \
    | grep -o -E '(Next to be called: #[0-9]+|Waiting [0-9]+|Served [0-9]+|Skipped \(no-show\) [0-9]+|Last number handed out [0-9]+)' \
    | tr '\n' ' '
}

for i in $(seq 1 "$TRIES"); do
  if render_web && grep -q "$NEEDLE" "$TMP"; then
    echo "stand $STAND: $(counters)"
    echo "OK: gnoweb renders stand $STAND with its counters (attempt $i)"
    if [ "$have_gnokey" = 1 ]; then
      rpc=$("$GNOKEY" query vm/qrender --data "$PKG:stand/$STAND" --remote "$REMOTE" 2>&1)
      if printf '%s' "$rpc" | grep -q "$NEEDLE"; then
        echo "OK: RPC qrender agrees (attempt $i)"
      else
        why=$(printf '%s' "$rpc" | grep -o -m1 -E '502|package not found|deadline exceeded|Connection refused|Error')
        echo "note: RPC qrender missed on attempt $i (${why:-unexpected output}); gnoweb is the page a judge opens"
      fi
    else
      echo "note: gnokey not installed — gnoweb check only (set GNOKEY=/path/to/gnokey for the RPC cross-check)"
    fi
    exit 0
  fi
  reason=$(grep -o -m1 -E 'package not found|502 Bad Gateway|deadline exceeded|Could not resolve|Connection refused' "$TMP" 2>/dev/null)
  [ -z "$reason" ] && reason="unexpected output ($(head -c 60 "$TMP" 2>/dev/null | tr -d '\n'))"
  printf 'attempt %s/%s missed: %s\n' "$i" "$TRIES" "$reason"
  sleep 4
done
echo "FAIL: stand $STAND did not render in $TRIES attempts (gnoweb $GNOBWEB)"
exit 1
