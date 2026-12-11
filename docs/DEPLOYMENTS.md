# Deployments

| Version | Where | Deployed | What it has |
| --- | --- | --- | --- |
| **v0.3** | `gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand` (Onyx, height **1,791,382**) | 2026-12-12 | This repository: service-time evidence, the public silence record, receipts, staff counters, hand-over, 33 tests. Its stands were seeded before the seed script stopped quoting its arguments, so the names on chain carry quotation marks; the code is the version in this repository. |
| v0.3 (second deploy) | `gno.land/r/g1a0fwy7tk56z9py5xcfclxmcxhscwqjyndlt6hh/numberstand` (Onyx, height 1,791,848, tx `Ryn++P+NSOqWdIdBmOQgMGv39x7gkf4dQIefBaQgGkA=`) | 2026-12-12 | The same code from a dedicated deploy key, deployed to give the resubmission its own address. The public Onyx RPC accepted the deploy but never made the package queryable; from 1791400 on, every new `addpkg` on that network behaved this way, including a one-file probe package, so the submission points at the deployment that is actually live. |
| v0.3 (first attempt) | `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstandv3` (Onyx, height 1,791,315) | 2026-12-12 | The same code under a `v3` package name. Abandoned before seeding: Gno.land publishes the package name in every URL, and the project name should not change for a resubmission. |
| v0.1 | `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand` (Onyx, height **1,767,212**, tx `5qjQTLQVvQNnE0LNIFsbuWVXR2T0YOgYPOql7KX+TgY=`) | 2026-12-11 | The first submission: stands, tickets, call/serve/skip/cancel/close, 12 tests |

## Why v0.3 is at a new path

Gno.land publishes a package once: `addpkg` at an existing path is refused, and the package name
must match the last element of the path (a deployment to `…/numberstand3` carrying `package
numberstand` fails with `package name "numberstand" does not match path element`). A version with
new state fields and new crossing functions therefore needs a new path and a new deployer address
if the product name is to stay the same.

The v0.3 realm is deployed from `g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu`. If the Gnome Tavern
GNOT batch pays a build's testnet deploy address, it is this address that matters for this build;
the v0.1 realm stays under `g1clg66…`.

## Reproducing the live state

```bash
GNOKEY_PASS=… PKGPATH=gno.land/r/<your address>/numberstand ./scripts/deploy.sh
GNOKEY_PASS=… GUEST_PASS=… PKG=gno.land/r/<your address>/numberstand ./seed_demo.sh
```

`seed_demo.sh` runs 15 signed calls from five keyring accounts:

1. **Stand 1** — `OpenStand`, four `Take`s (#1–#4), `CallNext`/`Serve` for #1, `CallNext`/`Skip`
   for #2, leaving #3 and #4 waiting with one measured service interval and one no-show.
2. **Stand 2** — `OpenStand`, `AddCounter` (a second address), two `Take`s, one `Pass` (a holder
   hands her ticket to another address), then the second counter calls and serves both tickets.
3. **A silence** — after the counters go quiet with people still waiting, a customer address calls
   `MarkStalled`; the stand page shows the mark until the next call clears it.

The public Onyx RPC answers intermittently and a package becomes queryable a few minutes after its
block, so the script retries transport errors and pauses twelve seconds between calls. It logs a
rule rejection and continues, so it can be re-run against a half-seeded realm.

## Reading the realm without gnokey

- Board: `https://onyx.testnets.gno.land/r/g1a0fwy7tk56z9py5xcfclxmcxhscwqjyndlt6hh/numberstand`
- One stand: append `:stand/1`; one receipt: append `:stand/1/receipt/1`
- Design note: append `:about`

If the testnet resets, the two commands above recreate the deployment and the state.
