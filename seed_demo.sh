#!/usr/bin/env bash
# Seed (or top up) the live NumberStand realm: every call is
# retried while the failure is a transport error, and a rule rejection is logged
# and skipped, so a run can be repeated against a partially seeded stand.
set -uo pipefail

GNOKEY=${GNOKEY:-gnokey}
GNOKEY_HOME=${GNOKEY_HOME:-$HOME/.config/gno}
REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}
CHAINID=${CHAINID:-onyx-1}
FEE=${FEE:-100000ugnot}
GAS=${GAS:-6000000}
PKG=${PKG:?set PKG}
: "${GNOKEY_PASS:?}" ; : "${GUEST_PASS:?}"

call() {
  local key=$1 pass=$2 func=$3; shift 3
  local args=()
  for a in "$@"; do args+=("-args=$a"); done
  local i out
  for i in 1 2 3 4 5 6 7 8; do
    out=$(printf '%s\n' "$pass" | timeout 90 "$GNOKEY" maketx call \
      --home "$GNOKEY_HOME" --insecure-password-stdin \
      -pkgpath "$PKG" -func "$func" "${args[@]}" \
      -gas-fee "$FEE" -gas-wanted "$GAS" \
      -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$key" 2>&1)
    if echo "$out" | grep -q "^OK!"; then
      echo "  ok   $func($*) [$key]"
      sleep 12
      return 0
    fi
    if echo "$out" | grep -q "context deadline exceeded\|unable to send request\|unable to call RPC\|internal error\|502"; then
      echo "  retry($i) $func — transport/not-ready"; sleep 10; continue
    fi
    echo "  skip $func($*) [$key]: $(echo "$out" | grep -A1 'Data:' | tr '\n' ' ' | cut -c1-160)"
    sleep 6
    return 0
  done
  echo "  FAIL $func($*) [$key] after retries"
}

BOB_ADDR=g1ypm5jf6zfdym0r3xh0s470vpf5a65kk9hcnnxn
DAVE_ADDR=g1tmaxxdxksmvz99apgu48zkc7q4l0nt87nfte9t

MODE=${1:-all}

if [ "$MODE" = all ] || [ "$MODE" = s1 ]; then
  echo "== Stand 1: Busan Hair — Saturday"
  call roundtab "$GNOKEY_PASS" OpenStand 'Busan Hair — Saturday'
  call alice "$GUEST_PASS" Take 1 'Mina'
  call bob "$GUEST_PASS" Take 1 'Jae'
  call carol "$GUEST_PASS" Take 1 'Sora'
  call dave "$GUEST_PASS" Take 1 'Jun'
  call roundtab "$GNOKEY_PASS" CallNext 1
  sleep 4
  call roundtab "$GNOKEY_PASS" Serve 1
  call roundtab "$GNOKEY_PASS" CallNext 1
  call roundtab "$GNOKEY_PASS" Skip 1
fi

if [ "$MODE" = all ] || [ "$MODE" = s2 ]; then
  echo "== Stand 2: Night Market — Tteokbokki"
  call roundtab "$GNOKEY_PASS" OpenStand 'Night Market — Tteokbokki'
  call roundtab "$GNOKEY_PASS" AddCounter 2 "$BOB_ADDR"
  call carol "$GUEST_PASS" Take 2 'Hana'
  call alice "$GUEST_PASS" Take 2 'Yuna'
  call alice "$GUEST_PASS" Pass 2 "$DAVE_ADDR"
  call bob "$GUEST_PASS" CallNext 2
  sleep 5
  call bob "$GUEST_PASS" Serve 2
  call bob "$GUEST_PASS" CallNext 2
  sleep 3
  call bob "$GUEST_PASS" Serve 2
fi
echo "== done"
