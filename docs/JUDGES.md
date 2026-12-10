# Judge checklist — NumberStand

Every row below is a link on the live testnet or a command in this repository. Nothing here asks
you to trust a screenshot.

| What to check | Where |
| --- | --- |
| The realm is deployed and renders | https://onyx.testnets.gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand |
| A stand mid-shift: 1 served, 1 no-show, 2 waiting | https://onyx.testnets.gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand:stand/1 |
| The queue contract | `state.gno`, `rules.gno`, `api.gno` |
| The UI the realm renders | `render.gno` |
| The tests | `gno test .` → 15 tests, no network |
| Deployment | `scripts/deploy.sh` (Onyx testnet, chain id `onyx-1`) |

## What the live stand shows

Stand #1 ("Busan Hair — Saturday") is a real queue on the Onyx testnet, seeded by five signed
transactions from four different addresses and the counter:

1. four addresses took numbers #1–#4;
2. the counter called #1 and served it (served = 1);
3. the counter called #2 and skipped it — a no-show. Number 2 is **not** reused (skipped = 1);
4. the page therefore shows #3 and #4 waiting, and "last number handed out 4".

That last point is the design claim: the gap at #2 is the evidence that somebody was called and
did not come.

## Rules, as tested

| Behaviour | Test |
| --- | --- |
| Numbers are handed out in order and never reused | `TestOpenAndOrder`, `TestSkipKeepsAGap` |
| One address holds one ticket per stand | `TestOneTicketPerAddress` |
| Only the counter calls, serves or skips | `TestOnlyCounterActs` |
| A served ticket leaves the queue; the next one is at the head | `TestServeLeavesTheQueue` |
| A no-show is counted and its number stays unused | `TestSkipKeepsAGap` |
| A holder can cancel from anywhere in the queue | `TestCancelOwnTicket` |
| A called ticket cannot be cancelled out of the record | `TestCalledTicketCannotBeCancelled` |
| The queue is bounded | `TestQueueFull` |
| A stand closes only when empty | `TestCloseStandRules` |
| A closed stand refuses a new ticket (source; see DEPLOYMENTS) | `TestClosedStandRefusesTickets` |
| The rendered page shows the queue and escapes pipes | `TestRender` |
| The public crossing call works as gnoweb calls it | `TestCrossingCall` |
| The invariants hold after every step of a random walk | `TestInvariantsUnderRandomWalk` |

## Which version is live

The Onyx realm is **v0.1** (deployed 2026-12-11, height 1,767,212). The source in this repository
is **v0.2**: it adds one guard — a closed stand refuses a new ticket in the rules layer. Gno does
not upgrade a realm in place, so the live page for a closed stand hides the actions rather than
having the realm reject the call. [`DEPLOYMENTS.md`](DEPLOYMENTS.md) is the record.

## What this is not

- Not a booking system: no times, no deposits, no reminders. It answers "who is next" and keeps
  the answer.
- Not multi-counter: one address per stand (see README limits).
- Not mainnet: deployed on the Onyx testnet, as the hackathon requires.

## Payout

`g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8` (the counter address of the live stand, also the
deployer; keys held by the builder).
