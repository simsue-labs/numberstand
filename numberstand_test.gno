package numberstand

import (
	"strings"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	carol = testutils.TestAddress("carol")
	dave  = testutils.TestAddress("dave")
	now   = time.Date(2026, 12, 11, 10, 0, 0, 0, time.UTC)
)

func expectPanic(t *testing.T, want string) {
	t.Helper()
	r := recover()
	if r == nil {
		t.Fatalf("expected panic %q, got none", want)
	}
	got := ""
	switch v := r.(type) {
	case string:
		got = v
	case error:
		got = v.Error()
	default:
		got = "non-string panic"
	}
	if !strings.Contains(got, want) {
		t.Fatalf("expected panic containing %q, got %q", want, got)
	}
}

// fresh opens a stand with no queue and returns it.
func fresh(t *testing.T, name string) *Stand {
	t.Helper()
	n := len(stands)
	defer func() { stands = stands[:n] }()
	id := openStand(alice, name, now)
	return stands[id-1]
}

func TestOpenAndOrder(t *testing.T) {
	s := fresh(t, "Corner barber")
	if s.ID < 1 || s.Owner != alice {
		t.Fatalf("bad stand: %+v", s)
	}
	if n := take(s, bob, "bob", now); n != 1 {
		t.Fatalf("first ticket should be #1, got #%d", n)
	}
	if n := take(s, carol, "carol", now); n != 2 {
		t.Fatalf("second ticket should be #2, got #%d", n)
	}
	if len(s.Queue) != 2 || s.Queue[0].Holder != bob || s.Queue[1].Holder != carol {
		t.Fatalf("queue order wrong: %+v", s.Queue)
	}
}

func TestStandNameRules(t *testing.T) {
	n := len(stands)
	defer func() { stands = stands[:n] }()

	func() {
		defer expectPanic(t, "stand name is required")
		openStand(alice, "   ", now)
	}()

	// A pipe would break the markdown table on the home page.
	id := openStand(alice, " Bar | Grill ", now)
	if got := stands[id-1].Name; got != "Bar / Grill" {
		t.Fatalf("name not cleaned: %q", got)
	}
}

func TestOneTicketPerAddress(t *testing.T) {
	s := fresh(t, "One per person")
	take(s, bob, "", now)
	defer expectPanic(t, "already hold a ticket")
	take(s, bob, "", now)
}

func TestOnlyCounterActs(t *testing.T) {
	s := fresh(t, "Counter only")
	take(s, bob, "", now)

	func() {
		defer expectPanic(t, "only the counter")
		callNext(s, bob, now)
	}()
	if n := callNext(s, alice, now); n != 1 {
		t.Fatalf("counter should call #1, got #%d", n)
	}
	func() {
		defer expectPanic(t, "serve or skip")
		callNext(s, alice, now)
	}()
	func() {
		defer expectPanic(t, "only the counter")
		serve(s, bob)
	}()
}

func TestServeLeavesTheQueue(t *testing.T) {
	s := fresh(t, "Serve flow")
	take(s, bob, "bob", now)
	take(s, carol, "carol", now)

	callNext(s, alice, now)
	serve(s, alice)

	if s.Served != 1 || s.Skipped != 0 || s.Serving != 0 || len(s.Queue) != 1 {
		t.Fatalf("after one serve: served=%d skipped=%d serving=%d queue=%d", s.Served, s.Skipped, s.Serving, len(s.Queue))
	}
	if s.Queue[0].Holder != carol {
		t.Fatalf("carol should be at the head")
	}
	if s.Next != 2 {
		t.Fatalf("numbers must not be reused, next=%d", s.Next)
	}
	func() {
		defer expectPanic(t, "no ticket is being called")
		serve(s, alice)
	}()
}

func TestSkipKeepsAGap(t *testing.T) {
	s := fresh(t, "Skip flow")
	take(s, bob, "", now)
	callNext(s, alice, now)
	skip(s, alice)

	if s.Skipped != 1 || s.Served != 0 || s.Serving != 0 {
		t.Fatalf("skip counted wrong: skipped=%d served=%d serving=%d", s.Skipped, s.Served, s.Serving)
	}
	if n := take(s, carol, "", now); n != 2 {
		t.Fatalf("a skipped number must not be reused, got #%d", n)
	}
}

func TestCancelOwnTicket(t *testing.T) {
	s := fresh(t, "Cancel flow")
	take(s, bob, "", now)
	take(s, carol, "", now)
	cancel(s, carol)

	if len(s.Queue) != 1 || s.Queue[0].Holder != bob {
		t.Fatalf("cancel removed the wrong ticket: %+v", s.Queue)
	}
	func() {
		defer expectPanic(t, "no ticket")
		cancel(s, carol)
	}()
}

func TestCalledTicketCannotBeCancelled(t *testing.T) {
	s := fresh(t, "Called flow")
	take(s, bob, "", now)
	callNext(s, alice, now)
	defer expectPanic(t, "has been called")
	cancel(s, bob)
}

func TestQueueFull(t *testing.T) {
	s := fresh(t, "Full flow")
	for i := 0; i < MaxQueue; i++ {
		who := testutils.TestAddress("guest-" + itoa(i))
		take(s, who, "", now)
	}
	func() {
		defer expectPanic(t, "queue is full")
		take(s, dave, "", now)
	}()
}

func TestCloseStandRules(t *testing.T) {
	s := fresh(t, "Close flow")
	take(s, bob, "", now)

	func() {
		defer expectPanic(t, "not empty")
		closeStand(s, alice)
	}()
	callNext(s, alice, now)
	serve(s, alice)
	closeStand(s, alice)
	if !s.Closed {
		t.Fatalf("stand should be closed")
	}
}

func TestClosedStandRefusesTickets(t *testing.T) {
	s := fresh(t, "Closed stand")
	closeStand(s, alice)
	func() {
		defer expectPanic(t, "stand is closed")
		take(s, bob, "", now)
	}()
	if s.Next != 0 || len(s.Queue) != 0 {
		t.Fatalf("a closed stand must not hand out numbers: next=%d queue=%d", s.Next, len(s.Queue))
	}
}

func TestDisplayNameCleaning(t *testing.T) {
	s := fresh(t, "Names")
	take(s, bob, "  Bob|the   barber  ", now)
	got := s.Queue[0].Name
	if strings.Contains(got, "|") || strings.Contains(got, "  ") {
		t.Fatalf("display name not cleaned: %q", got)
	}
	if len(got) > MaxDisplayLen {
		t.Fatalf("display name too long: %q", got)
	}
	if s.Queue[0].Name == "" {
		t.Fatalf("a cleaned name should not be empty")
	}
}

func TestRender(t *testing.T) {
	n := len(stands)
	defer func() { stands = stands[:n] }()
	id := openStand(alice, "Render | stand", now)
	s := stands[id-1]
	take(s, bob, "bob", now)

	home := Render("")
	if !strings.Contains(home, "NumberStand") || !strings.Contains(home, "stand/"+itoa(id)) {
		t.Fatalf("home page does not link the stand:\n%s", home)
	}
	page := Render("stand/" + itoa(id))
	if !strings.Contains(page, "Render / stand") {
		t.Fatalf("stand page should escape the pipe in its name:\n%s", page)
	}
	if !strings.Contains(page, "#1") || !strings.Contains(page, "bob") {
		t.Fatalf("stand page should show the ticket:\n%s", page)
	}
	if got := Render("stand/abc"); !strings.Contains(got, "404") {
		t.Fatalf("bad path should be a 404, got:\n%s", got)
	}
	if got := Render("stand/9999"); !strings.Contains(got, "404") {
		t.Fatalf("missing stand should be a 404, got:\n%s", got)
	}
}

// TestCrossingCall takes one number through the public crossing function, so the
// user-call check and the realm boundary are exercised as gnoweb exercises them.
func TestCrossingCall(cur realm, t *testing.T) {
	n := len(stands)
	defer func() { stands = stands[:n] }()

	testing.SetRealm(testing.NewUserRealm(alice))
	id := OpenStand(cross(cur), "Crossing")
	testing.SetRealm(testing.NewUserRealm(bob))
	if got := Take(cross(cur), id, "bob"); got != 1 {
		t.Fatalf("crossing Take should hand out #1, got %d", got)
	}
	if got := position(stands[id-1], bob); got != 1 {
		t.Fatalf("bob should be first in line, got %d", got)
	}
}
