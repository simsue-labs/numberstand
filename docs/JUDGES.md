# Judge checklist — NumberStand v0.3

Every row is a link on the live testnet or a command in this repository. Nothing here asks you to
trust a screenshot.

| What to check | Where |
| --- | --- |
| The realm is deployed and renders | https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand |
| A stand mid-shift (1 served, 1 no-show, 2 waiting, a measured service time) | https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand:stand/1 |
| One number's receipt | https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand:stand/1/receipt/1 |
| A second stand with two counters and a handed-over ticket | https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand:stand/2 |
| The design note the realm renders itself | https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand:about |
| The code | `state.gno`, `rules.gno`, `api.gno`, `render.gno` |
| The tests | `GNOROOT=… gno test .` → 33 tests, no network |
| Deployment | `scripts/deploy.sh` (Onyx testnet, chain id `onyx-1`, height 1,791,382) |

## What the live stands show

The state on the testnet was written by signed transactions from five keyring accounts, not by a
fixture:

1. **Stand 1 — "Busan Hair — Saturday"**: four addresses took numbers #1–#4; the counter called
   #1 and served it (served = 1, one measured service interval); the counter called #2 and skipped
   it as a no-show (no-shows = 1, number 2 never reused); #3 and #4 are still waiting in the order
   they arrived.
2. **Stand 2 — "Night Market — Tteokbokki"**: the owner added a second counter address; a
   customer handed her ticket to another address with `Pass`; the second counter called and served
   both tickets, so the stand shows two measured service intervals and two receipts.
3. **The silence.** Both seeded stands have been quiet for about an hour with people still waiting.
   The board shows that state (`quiet 57m`), and the stand page tells any customer — not the counter
   — that they can put it on the record, with the `MarkStalled` link. The rule is covered by four
   tests; on the live realm the mark itself is one signed call, and the public Onyx RPC was
   answering intermittently while this page was written, so the state on screen may still show
   `Stalls on the record: 0` with the offer above the queue.

## Rules, as tested

| Behaviour | Test |
| --- | --- |
| Numbers are handed out in order and never reused | `TestOpenAndOrder`, `TestSkipKeepsAGap` |
| One address holds one ticket per stand | `TestOneTicketPerAddress` |
| Only a counter calls, serves or skips | `TestOnlyCounterActs` |
| A served ticket leaves the queue; the next one is at the head | `TestServeLeavesTheQueue` |
| A no-show is counted and its number stays unused | `TestSkipKeepsAGap` |
| A holder can cancel from anywhere in the queue | `TestCancelOwnTicket` |
| A called ticket cannot be cancelled | `TestCalledTicketCannotBeCancelled` |
| The queue is bounded at 60 | `TestQueueFull` |
| A stand closes only when empty, by its owner | `TestCloseStandRules` |
| A closed stand refuses tickets and staff changes | `TestClosedStandRefusesTickets` |
| Names are cleaned for the markdown table | `TestDisplayNameCleaning` |
| No serve, no estimate | `TestNoEvidenceUntilServe` |
| Service evidence: count, average, fastest, slowest | `TestServiceEvidence` |
| The evidence ring keeps 20 samples | `TestServiceEvidenceKeepsLastSamples` |
| A stall cannot be marked inside the stand's service window | `TestStallNeedsSilence` |
| A customer can mark a silence; the page shows it | `TestStallByCustomer` |
| The counter cannot mark its own stand | `TestCounterCannotMarkOwnStall` |
| One mark per silence, cleared by the next call | `TestStallOnceAndClearedByCall` |
| The threshold follows the observed pace | `TestStallThresholdFollowsEvidence` |
| The owner adds and removes counters; limits hold | `TestAddCounter`, `TestCounterLimit`, `TestRemoveCounter` |
| A second counter runs the queue | `TestSecondCounterCanRunTheQueue` |
| A ticket can be handed over; a called one cannot | `TestPassTicket`, `TestCalledTicketCannotBePassed` |
| Every number that leaves leaves a receipt | `TestReceiptsWrittenOnEveryExit` |
| Receipts are bounded at 50 | `TestReceiptHistoryIsBounded` |
| The receipt page renders queued and closed numbers | `TestRenderReceiptPage` |
| The board, stand, about and 404 pages | `TestRender` |
| Crossing calls work through the realm boundary | `TestCrossingCall` |
| Six invariants hold after every step of a 400-step walk | `TestRandomWalkInvariants` |

## The user-call guard, and how it is checked

`assertUserCall(cur)` rejects a call whose previous frame is not a user account. It is exercised
by `TestCrossingCall`, which drives the crossing functions the way gnoweb does. A *rejection* is
not covered by a unit test on purpose: in a Gno test a panic raised inside a cross-realm call
cannot be recovered by the caller, so a test that asserts it would abort the whole run. The guard
is four lines at the top of `api.gno`, and the security note in the README says what it prevents.

## Honest limits

- Testnet only. Mainnet deployment needs GNOT, which this project does not have: the Gnome Tavern
  first GNOT batch did not go to this deployment, so the submission states that plainly instead of
  implying a mainnet link that does not exist.
- The service-time window is the last 20 serves; the stall floor is 10 minutes. Both are constants
  in `state.gno`, explained on the `about` page.
- Receipts are kept for the last 50 numbers per stand.
