# Changelog

## v0.3 — deployed to the Onyx testnet, 2026-12-12

Realm: `gno.land/r/g1a0fwy7tk56z9py5xcfclxmcxhscwqjyndlt6hh/numberstand` at height **1,791,848**
(tx `Ryn++P+NSOqWdIdBmOQgMGv39x7gkf4dQIefBaQgGkA=`), package name `numberstand`.

The queue now keeps its own evidence:

- **Service time, measured.** `CalledAt` and the serve time come from the counter's own
  transactions; the last 20 call→serve intervals are kept per stand and rendered as count, average,
  fastest and slowest. No serves, no estimate.
- **A public silence record.** `MarkStalled(standID)` can be called by any user except a counter,
  once per silence, when a stand with people waiting has been quiet for longer than twice its
  observed service time (floor: 10 minutes). The next call clears the mark. `Stalls` counts them.
- **Receipts.** Every number that leaves the queue — served, no-show, cancelled — becomes a
  `Record` with name, outcome, taken/ended times and held seconds, kept for the last 50 numbers and
  rendered at `stand/N/receipt/M`.
- **Staff counters.** `AddCounter` / `RemoveCounter` (owner only, up to 8). A counter may call,
  serve and skip; the owner cannot be removed.
- **Hand-over.** `Pass(standID, to)` moves a holder's ticket to another address, keeping its number
  and place; a called ticket cannot be passed.
- **Cancelled** is counted separately from no-shows, so `served + no-shows + cancelled + waiting`
  equals the numbers handed out.
- **Renderer.** New home board (average service per stand, `quiet` status), a stand page with the
  evidence block and the queue, a receipt page, and an `about` page that explains the three
  mechanisms.
- **Tests.** 33: rules, evidence, stall thresholds, staff, hand-over, receipts, renderer, two
  crossing-call tests, and a 400-step random walk over six invariants. `gno fmt` clean.
- **Scripts.** `scripts/deploy.sh` now writes the deployed path into `gnomod.toml` (Gno.land
  rejects a package whose name does not match the last path element) and `seed_demo.sh` signs real
  transactions with retries and waits out the public RPC's propagation lag.

## v0.2 — source only, 2026-12-11

- `Take` on a closed stand is refused in the rules layer; `TestClosedStandRefusesTickets` covers it.
- `TestDisplayNameCleaning`, `gno fmt` check plus `gno test` in CI, 15 tests with a random walk.

## v0.1 — deployed to the Onyx testnet, 2026-12-11

- Realm `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand` at height 1,767,212.
- Stands, tickets, call/serve/skip/cancel/close, gnoweb rendering, 12 tests.
- The live stand was seeded by five signed transactions: four addresses took #1–#4, #1 was
  served, #2 was called and skipped.

Why v0.3 lives at a different path: Gno.land publishes a package once and does not upgrade it in
place, and the package name must match the last path element, so a version with new state fields
and new crossing functions needs a new path. v0.1 stays deployed as the historical record; its
page still renders.
