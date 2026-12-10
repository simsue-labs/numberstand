# Deployments

| Version | Where | Deployed | What it has |
| --- | --- | --- | --- |
| v0.1 | `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand` (Onyx, height 1,767,212) | 2026-12-11 | Everything in this repository except the closed-stand guard in `rules.gno::take` |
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
