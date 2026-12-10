# Deployments

| Version | Where | Deployed | What it has |
| --- | --- | --- | --- |
| v0.1 | `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand` (Onyx, height **1,767,212**, deploy tx `5qjQTLQVvQNnE0LNIFsbuWVXR2T0YOgYPOql7KX+TgY=`, gas used 18,219,565) | 2026-12-11 | Everything in this repository except the closed-stand guard in `rules.gno::take` |
| v0.2 | source in this repository | — | Adds `if s.Closed { panic("this stand is closed") }` and `TestClosedStandRefusesTickets` (13 tests) |

## Why v0.1 is still the live one

Gno does not upgrade a realm in place at the same package path: an `addpkg` to an existing path
is rejected. The live stand therefore keeps v0.1, and the page already hides the counter and
customer actions once a stand is closed — the difference is only whether a *direct* call to
`Take` on a closed stand is refused by the rules layer or not.

A v0.2 deployment at a new path would repeat the same on-chain state with a different URL and
would move every link this submission quotes. That trade was not worth it for one guard; the
source, the test and this record are the honest account.

## Deploying a new version

```bash
GNOKEY_PASS=… PKGPATH=gno.land/r/<your address>/numberstand ./scripts/deploy.sh
```

The script stages the `.gno` files without tests and prints the heights and tx hash.

## The live queue's state was written by real transactions

The stand on Onyx is not a mock: four keyring addresses (`alice`, `bob`, `carol`, `dave`) each took a
number, and the counter address called, served and skipped. `seed_demo.sh` reproduces the flow on any
deployment (`GNOKEY_PASS`, `GUEST_PASS`, `PKG`); the state it produced is what the stand page shows —
`served 1`, `skipped 1`, `last number 4`, `#3` and `#4` waiting.

## If the testnet resets

Onyx is a testnet and may be reset before judging. Recovery is three commands and about two
minutes:

```bash
GNOKEY_PASS=… PKGPATH=gno.land/r/<your address>/numberstand ./scripts/deploy.sh
PKG=gno.land/r/<your address>/numberstand GNOKEY_PASS=… GUEST_PASS=… ./seed_demo.sh
./scripts/healthcheck.sh
```

The second deployment is v0.2, so it also refuses a ticket at a closed stand. The state this
repository's README describes (`served 1`, `skipped 1`, `#3` and `#4` waiting) is what
`seed_demo.sh` recreates.

## Reading the healthcheck

`./scripts/healthcheck.sh` asks gnoweb over HTTPS (`curl`) whether the stand page still renders with
its counters, retries five times (the public endpoint load-balances over backends that can answer
`502` or lag behind the block holding the package), and prints the counters it saw, for example:

```
stand 1: Next to be called: #3 Waiting 2 Served 1 Skipped (no-show) 1 Last number handed out 4
OK: gnoweb renders stand 1 with its counters (attempt 1)
note: gnokey not installed — gnoweb check only (set GNOKEY=/path/to/gnokey for the RPC cross-check)
```

`gnokey` is optional: when it is on the PATH the same render is also requested through RPC and a
disagreement is reported as a note, not a failure. A missing `gnokey` is never reported as a dead
realm — exit 0 means the page a judge opens is live, exit 1 means all five attempts missed.
