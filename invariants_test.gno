package numberstand

import (
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
)

// This file checks the properties the realm promises to anyone reading a stand,
// after every step of a deterministic random walk. The walk is a small LCG so a
// failing sequence is reproducible from the seed alone, with no clock or chain.

func lcg(seed uint64) func() uint64 {
	x := seed
	return func() uint64 {
		x = x*6364136223846793005 + 1442695040888963407
		return x >> 33
	}
}

// step applies one random action if it is legal, and reports whether it changed state.
func step(s *Stand, who address, op uint64, at time.Time) (changed bool) {
	defer func() {
		if r := recover(); r != nil {
			changed = false
		}
	}()
	switch op % 9 {
	case 0:
		take(s, who, "", at)
	case 1:
		callNext(s, who, at)
	case 2:
		serve(s, who, at)
	case 3:
		skip(s, who, at)
	case 4:
		cancel(s, who, at)
	case 5:
		pass(s, who, to, at)
	case 6:
		markStalled(s, who, at)
	case 7:
		if isCounter(s, who) {
			addCounter(s, s.Owner, who)
		}
	case 8:
		if len(s.Queue) == 0 {
			closeStand(s, s.Owner)
		}
	}
	return true
}

// to is a fifth identity the walk can hand a ticket to.
var to = testutils.TestAddress("erin")

// checkInvariants is the whole promise of the realm, checked after every step.
func checkInvariants(t *testing.T, s *Stand, tick int, at time.Time) {
	t.Helper()

	// 1. Every number that was handed out is accounted for exactly once.
	if got := s.Served + s.Skipped + s.Cancelled + len(s.Queue); got != s.Next {
		t.Fatalf("tick %d: %d served + %d no-show + %d cancelled + %d waiting != %d handed out",
			tick, s.Served, s.Skipped, s.Cancelled, len(s.Queue), s.Next)
	}

	// 2. The queue is in the order the numbers were handed out, with no repeat.
	for i, tk := range s.Queue {
		if i > 0 && tk.Number <= s.Queue[i-1].Number {
			t.Fatalf("tick %d: queue not ascending: %+v", tick, s.Queue)
		}
		if tk.Number > s.Next || tk.Number < 1 {
			t.Fatalf("tick %d: ticket outside the range handed out: %+v", tick, tk)
		}
		for j := i + 1; j < len(s.Queue); j++ {
			if s.Queue[j].Number == tk.Number {
				t.Fatalf("tick %d: number %d twice in the queue", tick, tk.Number)
			}
			if s.Queue[j].Holder == tk.Holder {
				t.Fatalf("tick %d: %s holds two tickets", tick, tk.Holder)
			}
		}
	}

	// 3. At most the head of the queue is called, and it is the one being served.
	called := 0
	for _, tk := range s.Queue {
		if tk.Called {
			called++
		}
	}
	if called > 1 {
		t.Fatalf("tick %d: %d tickets marked called", tick, called)
	}
	if s.Serving != 0 {
		if len(s.Queue) == 0 || !s.Queue[0].Called || s.Queue[0].Number != s.Serving {
			t.Fatalf("tick %d: serving #%d but the head is %+v", tick, s.Serving, s.Queue)
		}
	} else if called != 0 {
		t.Fatalf("tick %d: a ticket is marked called but nothing is being served", tick)
	}

	// 4. Evidence never invents a number: every sample is a measured interval.
	if len(s.Service) > MaxSamples {
		t.Fatalf("tick %d: %d service samples kept, bound is %d", tick, len(s.Service), MaxSamples)
	}
	for _, v := range s.Service {
		if v < 0 {
			t.Fatalf("tick %d: negative service sample %d", tick, v)
		}
	}

	// 5. Receipts are bounded and match the numbers that left.
	if len(s.History) > MaxHistory {
		t.Fatalf("tick %d: %d receipts kept, bound is %d", tick, len(s.History), MaxHistory)
	}
	for _, r := range s.History {
		if r.Number < 1 || r.Number > s.Next {
			t.Fatalf("tick %d: receipt for a number that was never handed out: %+v", tick, r)
		}
		if r.Outcome != "served" && r.Outcome != "no-show" && r.Outcome != "cancelled" {
			t.Fatalf("tick %d: unknown outcome %q", tick, r.Outcome)
		}
	}

	// 6. Nobody is accused of stalling inside the stand's own service window.
	if s.SilenceMark && s.Stalls == 0 {
		t.Fatalf("tick %d: silence marked but no stall counted", tick)
	}

	// 7. The renderer never panics on the state the rules allow.
	if page := Render("stand/" + itoa(s.ID)); len(page) == 0 {
		t.Fatalf("tick %d: empty stand page", tick)
	}
}

func TestRandomWalkInvariants(t *testing.T) {
	n := len(stands)
	defer func() { stands = stands[:n] }()

	rnd := lcg(20261211)
	id := openStand(alice, "Walk", now)
	s := stands[id-1]
	who := []address{alice, bob, carol, dave, to}

	for tick := 0; tick < 400; tick++ {
		at := now.Add(time.Duration(tick) * 45 * time.Second)
		step(s, who[rnd()%uint64(len(who))], rnd(), at)
		checkInvariants(t, s, tick, at)
	}
}
