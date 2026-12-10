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
func step(s *Stand, who address, op uint64, now time.Time) (changed bool) {
	defer func() {
		if r := recover(); r != nil {
			changed = false
		}
	}()
	switch op % 6 {
	case 0:
		take(s, who, "", now)
	case 1:
		callNext(s, who, now)
	case 2:
		serve(s, who)
	case 3:
		skip(s, who)
	case 4:
		cancel(s, who)
	case 5:
		closeStand(s, who)
	}
	return true
}

func checkInvariants(t *testing.T, s *Stand) {
	t.Helper()
	if len(s.Queue) > MaxQueue {
		t.Fatalf("queue grew past the cap: %d", len(s.Queue))
	}
	// Numbers in the queue are unique and ascending.
	for i := 1; i < len(s.Queue); i++ {
		if s.Queue[i].Number <= s.Queue[i-1].Number {
			t.Fatalf("queue is not ascending at %d: %+v", i, s.Queue)
		}
	}
	// Every queued number was handed out, and nothing above Next is queued.
	for _, tk := range s.Queue {
		if tk.Number < 1 || tk.Number > s.Next {
			t.Fatalf("ticket #%d outside 1..%d", tk.Number, s.Next)
		}
	}
	// Serving is either empty or the head of the queue.
	if s.Serving != 0 && (len(s.Queue) == 0 || s.Queue[0].Number != s.Serving) {
		t.Fatalf("serving #%d is not the head of the queue", s.Serving)
	}
	// Served, skipped, waiting and cancelled must account for every number.
	cancelled := s.Next - s.Served - s.Skipped - len(s.Queue)
	if cancelled < 0 {
		t.Fatalf("more accounted tickets than handed out: next=%d served=%d skipped=%d wait=%d",
			s.Next, s.Served, s.Skipped, len(s.Queue))
	}
}

func TestInvariantsUnderRandomWalk(t *testing.T) {
	responders := []address{
		alice, testutils.TestAddress("w1"), testutils.TestAddress("w2"),
		testutils.TestAddress("w3"), testutils.TestAddress("w4"), testutils.TestAddress("w5"),
	}
	handedOut, finished := 0, 0
	seed := uint64(20261211)
	for run := 0; run < 6; run++ {
		n := len(stands)
		s := &Stand{ID: 1, Owner: alice, Name: "walk", OpenedAt: now}
		rnd := lcg(seed + uint64(run))
		for i := 0; i < 400; i++ {
			who := responders[int(rnd())%len(responders)]
			step(s, who, rnd(), now)
			checkInvariants(t, s)
		}
		handedOut += s.Next
		finished += s.Served + s.Skipped
		stands = stands[:n]
	}
	// A walk that never handed out or finished a ticket would pass vacuously.
	if handedOut == 0 || finished == 0 {
		t.Fatalf("the walk did not exercise the realm: handedOut=%d finished=%d", handedOut, finished)
	}
}
