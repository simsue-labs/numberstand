# NumberStand

[![gno test](https://github.com/simsue-labs/numberstand/actions/workflows/test.yml/badge.svg)](https://github.com/simsue-labs/numberstand)

**An on-chain take-a-number queue that keeps its own evidence.** A barber, a clinic or a food
stall opens a stand; customers take a number; the counter calls the next one. The order is fixed
by the chain, each stand is a link anyone can check — and three things a paper roll never had:

1. **The stand publishes the service time it measured.** Every serve stores the seconds between
   the call and the serve; the page shows the average, fastest and slowest of the last 20 serves.
   With no serve yet it shows nothing rather than an invented estimate.
2. **Any customer can put a silence on the record.** If a stand has people waiting and stops
   calling for longer than twice its own observed service time (never less than 10 minutes),
   **any user — never the counter —** can mark the stand stalled. The next call clears the mark.
   The shop can explain a quiet counter; it cannot delete the record that the queue stood still.
3. **Every number leaves a receipt.** Served, no-show or cancelled — the number becomes a receipt
   with its name, when it was taken, when it ended and how long it was held, at a link
   (`…:stand/N/receipt/M`) a customer can point at and the shop cannot rewrite.

Demo video (1 min 53 s): https://simsue-labs.github.io/numberstand/demo/demo.mp4

Live on the Gno.land testnet (Onyx), deployed at height 1,791,382:

- Home, every stand: https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand
- A stand mid-shift (1 served, 1 no-show, 2 waiting, and a silence the page invites any customer to mark):
  https://onyx.testnets.gno.land/r/g1349djg9mczw8ypl9y6jdhmgsyvnw8grh39n7pu/numberstand:stand/1
- One number's receipt: …/numberstand:stand/1/receipt/1
- How it works: …/numberstand:about

## The problem

A paper roll of numbers answers one question — who is next — and nothing else. When the roll is
lost, when a regular gets called twice, or when a customer says "I was here first", there is no
record to check. Apps that solve this put the queue on a company's server, so the shop and the
customer trust somebody's private database instead. And every queue app estimates the wait from a
number the shop typed in, not from what the shop actually did.

NumberStand puts the queue in a realm. The tickets, the calls, the no-shows and the service times
are state on Gno.land; the page is rendered by the realm itself in gnoweb, so there is nothing to
install and no server to trust. The stand link is the whole app.

## What it does

| Action | Who | Rule |
| --- | --- | --- |
| `OpenStand(name)` | anyone | Opens a stand; the caller becomes its owner and first counter |
| `AddCounter(standID, staff)` | owner | Adds a second chair behind the counter (up to 8) |
| `RemoveCounter(standID, staff)` | owner | Takes an address off the counter list; the owner stays |
| `Take(standID, displayName)` | anyone | Hands out the next number; one address holds at most one ticket per stand |
| `CallNext(standID)` | counter | Marks the ticket at the head as called; one at a time |
| `Serve(standID)` | counter | Closes the called ticket, counts it served, records the call→serve seconds |
| `Skip(standID)` | counter | Voids the called ticket as a no-show; **the number is not reused** |
| `Cancel(standID)` | ticket holder | Removes your own ticket from anywhere in the queue, unless it has been called |
| `Pass(standID, to)` | ticket holder | Hands your ticket to somebody else, keeping its number and place |
| `MarkStalled(standID)` | **any user, never the counter** | Puts a silence on the record once the stand is past its observed service time |
| `CloseStand(standID)` | owner | Closes a stand whose queue is empty |

Numbers are never reused inside a stand. A skipped ticket leaves a permanent gap, which is the
difference between a queue that is honest about its no-shows and one that quietly rewrites them.

## A shop starts in a minute

1. Open the realm link and press **Open a stand**, type a name — the page returns a stand number.
2. Print or share the stand link (`…/numberstand:stand/1`). That link is the queue.
3. A customer opens the link and presses **Take a number**. Their number is theirs; the page shows
   their place, and the link to their receipt.
4. At the counter, press **call next**, then **served** — or **no-show** when nobody answers.
5. The page keeps the count — waiting, served, no-shows, cancelled — plus the service time it
   measured and any silence a customer put on the record.

Nothing is installed and no account is created: the wallet address that signs the call is the
customer, and the address that opened the stand is the counter.

## Why the evidence is the product

A wait-time estimate is only as good as the number behind it. NumberStand does not ask the shop
for that number. It reads `CalledAt` and the serve time from the transactions the counter itself
signed, keeps the last 20 intervals, and publishes them with their count — so a judge, a customer
or a competitor can check the claim against the queue's own history.

The stall record follows the same logic. The threshold is not a fixed timer chosen by the shop:
it is twice the stand's own observed service time, with a 10-minute floor so a fast stand is not
accused of stalling between customers. The counter is excluded from `MarkStalled` — a shop cannot
mark its own silence — and the next call clears the mark, so the record shows silences, not a
permanent accusation. One mark per silence, enforced in the rules layer.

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
- **The record is the product.** Served, skipped, cancelled, the service times and the silences
  are in the same state as the queue, so a dispute is settled by reading the stand.
- **One address, one place.** A phone cannot reserve a row of numbers.
- **Small enough to audit.** Roughly 500 lines of Gno across state, rules, crossing functions and
  renderer, plus 33 tests.

## Run it

```bash
# needs a gnolang/gno checkout (v1.8.1) for the standard library sources
export GNOROOT=/path/to/gno
gno test .          # 33 tests, no network
```

Deploy to a testnet (the Onyx endpoints are in `scripts/deploy.sh`):

```bash
GNOKEY_PASS=… PKGPATH=gno.land/r/<your address>/numberstand ./scripts/deploy.sh
GNOKEY_PASS=… GUEST_PASS=… PKG=gno.land/r/<your address>/numberstand ./seed_demo.sh
```

`deploy.sh` rewrites the `module` line of `gnomod.toml` to the path it deploys to (Gno.land
rejects a package whose name does not match the last path element) and never uploads the tests.
`seed_demo.sh` signs real transactions from five keyring accounts, waits out the public RPC's
state-propagation lag and retries transport errors, so it can be re-run against a half-seeded
stand.

## Layout

| File | What lives there |
| --- | --- |
| `state.gno` | `Stand`, `Ticket`, `Record`, the stand registry, the service-time ring and small text helpers |
| `rules.gno` | every rule as a plain function over `(stand, address)` — testable without a realm frame |
| `api.gno` | the crossing functions: user-call check, then delegate to the rules |
| `render.gno` | the gnoweb UI: the board, one stand, one receipt, and the "how it works" page |
| `numberstand_test.gno` | 32 rule and render tests, including service evidence, stall thresholds, staff counters, hand-over and receipts |
| `invariants_test.gno` | a 400-step random walk that re-checks six invariants after every action |

## Invariants the walk re-checks

1. `served + no-shows + cancelled + waiting == numbers handed out` — no number is lost or double-counted.
2. The queue is strictly ascending by number, with no repeated number or holder.
3. At most one ticket is marked called, and it is the head and the one being served.
4. The service-time ring never exceeds 20 samples and never holds a negative interval.
5. Receipts stay bounded at 50, name only numbers that were handed out, and carry one of the three outcomes.
6. Any state the rules allow renders without a panic.

## Limits, stated plainly

- The queue is bounded at 60 tickets and the counter list at 8; that keeps one render and one
  shift small enough for a single transaction.
- The stand's service evidence is a rolling window of the last 20 serves, not a lifetime average:
  a shop that gets faster is measured as faster.
- A silence is a signal, not a punishment. There is no slashing, no fee and no admin; the record
  is the whole mechanism.
- Receipts are kept for the last 50 numbers per stand; older ones fall out of the ring.
- The counter is a set of addresses the owner controls. Staff turnover is a transaction, not an
  org chart.
- The testnet may reset; the realm is deployed from source by `scripts/deploy.sh` at any time.
- **v0.1 of this project (12 tests) is still deployed at a different path**
  (`…/g1clg66…/numberstand`) and its stand page is a historical record. The code, the tests and
  the links in this README describe the v0.3 realm above. `docs/DEPLOYMENTS.md` records both.

## Roadmap

- **Wait from position and pace.** The evidence is already stored per serve; the next step is a
  per-place estimate with its own error bar, published for the customer at place N.
- **A caller path for other realms.** A booking realm could take a number for a user —
  explicitly, with the calling realm named in the record.
- **A neighbourhood board.** One realm that lists stands by area, so a customer opens a page
  instead of a link someone sent them.
- **Silence history.** Keep the last N silences with their durations on the stand page instead of
  a single counter.

## Hackathon

Built for the **Gnome Tavern Hackathon** (Gno.land, 2026). Judge checklist and evidence links:
[`docs/JUDGES.md`](docs/JUDGES.md).
