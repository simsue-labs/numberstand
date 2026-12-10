#!/usr/bin/env bash
# Seed a deployed NumberStand with the small queue the live stand shows.
# Every line is one signed transaction on the testnet.
#
#   GNOKEY_PASS=… ROUND_STAND=1 ./seed_demo.sh
#
# The counter key and the customer keys must already exist in the keyring and be
# funded; the passwords are supplied per key through GNOKEY_PASS (counter) and
# GUEST_PASS (customers).
set -uo pipefail
GNOKEY=${GNOKEY:-gnokey}
GNOKEY_HOME=${GNOKEY_HOME:-$HOME/.config/gno}
COUNTER=${COUNTER:-counter}
GUESTS=${GUESTS:-"alice bob carol dave"}
STAND=${STAND:-1}
REMOTE=${REMOTE:-https://rpc.latest.testnets.gno.land:443}
CHAINID=${CHAINID:-onyx-1}
PKG=${PKG:?set PKG to the deployed package path}

: "${GNOKEY_PASS:?set GNOKEY_PASS to the counter key passphrase}"
: "${GUEST_PASS:?set GUEST_PASS to the customer key passphrase}"

call() { # pass key func
  local pass=$1 key=$2 f=$3; shift 3
  printf '%s\n' "$pass" | "$GNOKEY" maketx call --home "$GNOKEY_HOME" --insecure-password-stdin \
    -pkgpath "$PKG" -func "$f" "$@" -gas-fee 1000000ugnot -gas-wanted 20000000 \
    -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$key" 2>&1 | grep -E "^OK!|Data:" | head -1
}

call "$GNOKEY_PASS" "$COUNTER" OpenStand --args "Busan Hair — Saturday"
for who in $GUESTS; do
  call "$GUEST_PASS" "$who" Take --args "$STAND" --args "$who"
done
call "$GNOKEY_PASS" "$COUNTER" CallNext --args "$STAND"
call "$GNOKEY_PASS" "$COUNTER" Serve --args "$STAND"
call "$GNOKEY_PASS" "$COUNTER" CallNext --args "$STAND"
call "$GNOKEY_PASS" "$COUNTER" Skip --args "$STAND"
