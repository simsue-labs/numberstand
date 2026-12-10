# Changelog

## v0.2 — source (not yet deployed)

- `Take` on a closed stand is refused in the rules layer (`this stand is closed`);
  `TestClosedStandRefusesTickets` covers it. The v0.1 realm on Onyx predates this guard and Gno
  does not upgrade a realm in place — see `docs/DEPLOYMENTS.md`.
- `TestDisplayNameCleaning`: a pipe and repeated spaces in a display name are cleaned before it
  reaches the queue table.
- CI: `gno fmt` diff check and `gno test .` on every push (`.github/workflows/test.yml`).
- 15 tests, including a 400-step random walk over the rules that re-checks the invariants
  (ascending unique numbers, serving is the head, served + skipped + waiting + cancelled = handed out).

## v0.1 — deployed to the Onyx testnet, 2026-12-11

- Realm `gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand` at height 1,767,212.
- Stands, tickets, call/serve/skip/cancel/close, gnoweb rendering, 12 tests.
- The live stand was seeded by five signed transactions: four addresses took #1–#4, #1 was
  served, #2 was called and skipped.
