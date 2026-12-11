#!/usr/bin/env bash
# Deploy NumberStand to a Gno network. Never deploys the tests.
#
#   GNOKEY_PASS=… ./scripts/deploy.sh
#
# Environment:
#   GNOKEY        gnokey binary                  (default: gnokey on PATH)
#   GNOKEY_HOME   keyring directory              (default: ~/.config/gno)
#   KEY_NAME      signing key                    (default: deploy)
#   REMOTE        RPC endpoint                   (default: Onyx testnet)
#   CHAINID       chain id                       (default: onyx-1)
#   PKGPATH       package path                   (default: gno.land/r/<your address>/numberstand)
set -euo pipefail

GNOKEY=${GNOKEY:-gnokey}
GNOKEY_HOME=${GNOKEY_HOME:-$HOME/.config/gno}
KEY_NAME=${KEY_NAME:-deploy}
REMOTE=${REMOTE:-https://rpc.latest.testnets.gno.land:443}
CHAINID=${CHAINID:-onyx-1}
GAS_FEE=${GAS_FEE:-1000000ugnot}
GAS_WANTED=${GAS_WANTED:-30000000}
PKGPATH=${PKGPATH:?set PKGPATH to gno.land/r/<your address>/numberstand}

: "${GNOKEY_PASS:?set GNOKEY_PASS to the keyring passphrase}"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp "$(dirname "$0")"/../*.gno "$(dirname "$0")"/../gnomod.toml "$STAGE"/
rm -f "$STAGE"/*_test.gno
# The module line must name the path the package is deployed to.
sed -i "s|^module = .*|module = \"$PKGPATH\"|" "$STAGE/gnomod.toml"
echo "network : $CHAINID ($REMOTE)"
echo "package : $PKGPATH"
echo "staged  : $(ls "$STAGE" | tr '\n' ' ')"

printf '%s\n' "$GNOKEY_PASS" | "$GNOKEY" maketx addpkg \
  --home "$GNOKEY_HOME" --insecure-password-stdin \
  -pkgpath "$PKGPATH" -pkgdir "$STAGE" \
  -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" \
  -broadcast -chainid "$CHAINID" -remote "$REMOTE" "$KEY_NAME"
