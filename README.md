# NumberStand

[![gno test](https://github.com/simsue-labs/numberstand/actions/workflows/test.yml/badge.svg)](https://github.com/simsue-labs/numberstand/actions/workflows/test.yml)

**An on-chain take-a-number queue for small shops.** A barber, a clinic, a food stall opens a
stand; customers take a number; the counter calls the next one. The order is fixed by the chain,
every call, skip and cancellation stays on the record, and each stand is a link anyone can check.

Demo video (66 s): https://simsue-labs.github.io/numberstand/demo/demo.mp4

Live on the Gno.land testnet (Onyx) — deployed at height 1,767,212:

- Home — all stands: https://onyx.testnets.gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand
- A stand mid-shift (served 1, skipped 1, two waiting): https://onyx.testnets.gno.land/r/g1clg66ctg04upf7tpaww5nmt0ymmuq0evm095h8/numberstand:stand/1

![The stand page on the Onyx testnet: 2 waiting, 1 served, 1 no-show, last number 4](docs/img/stand.png)

*What a customer and a counter see — the realm's own render in gnoweb, captured 2026-12-11 from
the live stand above (no screenshot mock: the page is `render.gno`).*

## The problem

A paper roll of numbers answers one question — who is next — and nothing else. When the roll is
lost, the queue jumps, a regular gets called twice, or a customer says "I was here first", there
is no record to check. Apps that solve this put the queue on a company's server, so the shop and
the customer are again trusting somebody's private database.

NumberStand puts the queue in a realm. The ticket numbers, the calls and the no-shows are state on
Gno.land; the page is rendered by the realm itself in gnoweb, so there is nothing to install and
no server to trust. A customer can open the stand link and see their place. A shop can show that
number 2 was called and nobody came.

## What it does

| Action | Who | Rule |
| --- | --- | --- |
| `OpenStand(name)` | anyone | Opens a stand; the caller becomes its counter |
| `Take(standID, displayName)` | anyone | Hands out the next number; one address holds at most one ticket per stand |
| `CallNext(standID)` | counter | Marks the ticket at the head as called; one at a time |
| `Serve(standID)` | counter | Closes the called ticket, counts it as served |
| `Skip(standID)` | counter | Voids the called ticket as a no-show; **the number is not reused** |
| `Cancel(standID)` | ticket holder | Removes your own ticket from anywhere in the queue, unless it has been called |
| `CloseStand(standID)` | counter | Closes a stand whose queue is empty |

Numbers are never reused inside a stand. A skipped ticket leaves a permanent gap, which is the
difference between a queue that is honest about its no-shows and one that quietly rewrites them.

## A shop starts in a minute

1. Open the realm link and press **Open a stand**, type a name — the page returns a stand number.
2. Print or share the stand link (`…/numberstand:stand/1`). That link is the queue.
3. A customer opens the link and presses **Take a number**. Their number is theirs; the page shows
   their place.
4. At the counter, press **call next**, then **served** — or **no-show** when nobody answers.
5. The page keeps the count: how many are waiting, how many were served, how many never came.

Nothing is installed and no account is created: the wallet address that signs the call is the
customer, and the address that opened the stand is the counter.

## Design note: user calls only

Every crossing function calls `assertUserCall(cur)`: if the frame's previous call was not a user
account, the transaction is rejected. A realm in between could otherwise act with its own
identity — one realm taking numbers on behalf of everyone, or calling a competitor's queue dry —
and the record would name the realm, not a person. The cost is that another realm cannot drive a
queue on a user's behalf; a shop that wants that would get an explicit, audited caller path in a
later version rather than an implicit one now.

## Why a realm and not a table in a database

- **No server to trust.** The realm renders its own page; the counter and the customers read the
  same state.
- **The record is the product.** Served, skipped and last-number-handed-out are in the same state
  as the queue, so a dispute is settled by reading the stand, not by asking the owner.
- **One address, one place.** A phone cannot reserve a row of numbers.
- **Small enough to audit.** Roughly 500 lines of Gno across the state, the rules, the crossing
  functions and the renderer.

## Run it

```bash
# needs a gnolang/gno checkout (v1.8.1) for the standard library sources
export GNOROOT=/path/to/gno
gno test .          # 15 tests, no network
```

Deploy to a testnet (the Onyx endpoints are in `scripts/deploy.sh`):

```bash
GNOKEY_PASS=… ./scripts/deploy.sh
./scripts/healthcheck.sh     # is the live realm still rendering the seeded stand? (curl only — no gnokey needed)
```

## Layout

| File | What lives there |
| --- | --- |
| `state.gno` | `Stand`, `Ticket`, the stand registry and small text helpers |
| `rules.gno` | every rule as a plain function over `(stand, address)` — testable without a realm frame |
| `api.gno` | the crossing functions: user-call check, then delegate to the rules |
| `render.gno` | the gnoweb UI: the list of stands and one stand's queue |
| `numberstand_test.gno` + `invariants_test.gno` | 15 tests: order, duplicate tickets, counter-only calls, serve, skip gaps, cancel, queue full, close, closed-stand refusal, name cleaning, render, crossing call, and a 400-step random walk that re-checks the invariants after every action |

## Limits, stated plainly

- The queue is per stand and bounded at 60 tickets; that bound keeps one render and one shift
  small enough for a single transaction.
- Wait-time estimates are deliberately not shown: a shop's service time is not on chain, and an
  invented estimate would be worse than none.
- The counter is a single address. A shop with several staff needs one key per shift, or a
  future version that adds counters as members.
- The testnet may reset; the realm is deployed from source in `scripts/deploy.sh` at any time.
- **The live Onyx realm is v0.1** (height 1,767,212). One guard landed after it: a closed stand
  now refuses a new ticket in the rules layer (`TestClosedStandRefusesTickets`). Gno does not
  upgrade a realm in place, so the live page hides the actions for a closed stand instead of the
  realm rejecting the call; the source in this repository carries the guard. See
  [`docs/DEPLOYMENTS.md`](docs/DEPLOYMENTS.md).

## Roadmap

- **Several counters per stand.** A shop with two chairs needs two keys; the state already keeps
  one queue, so this is a role set, not a rewrite.
- **A caller path for other realms.** A booking realm could take a number for a user — explicitly,
  with the calling realm named in the record, instead of the implicit identity confusion the
  user-call rule exists to prevent.
- **Wait-time from evidence.** Store each call's timestamp in the record and publish the observed
  gap between calls, not an estimate.
- **A shop index.** One realm that lists stands by neighbourhood, so a customer opens a page
  instead of a link someone sent them.

## Hackathon

Built for the **Gnome Tavern Hackathon** (Gno.land, 2026). Submission record:
[`docs/JUDGES.md`](docs/JUDGES.md).
