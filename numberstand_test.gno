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

// at returns now plus d, for tests that need time to pass.
func at(d time.Duration) time.Time { return now.Add(d) }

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

// fresh opens a stand with no queue and returns it. The stand stays in the
// realm state so the renderer can be exercised against it.
func fresh(t *testing.T, name string) *Stand {
	t.Helper()
	stands = nil
	id := openStand(alice, name, now)
	return stands[id-1]
}

func TestOpenAndOrder(t *testing.T) {
	s := fresh(t, "Corner barber")
	if s.ID < 1 || s.Owner != alice {
		t.Fatalf("bad stand: %+v", s)
	}
	if len(s.Counters) != 1 || s.Counters[0] != alice {
		t.Fatalf("the owner should be the first counter: %+v", s.Counters)
	}
	if n := take(s, bob, "bob", now); n != 1 {
		t.Fatalf("first ticket should be #1, got #%d", n)
	}
	if n := take(s, carol, "carol", at(time.Minute)); n != 2 {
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
	take(s, bob, "", at(time.Minute))
}

func TestOnlyCounterActs(t *testing.T) {
	s := fresh(t, "Counter only")
	take(s, bob, "", now)

	func() {
		defer expectPanic(t, "only the counter")
		callNext(s, bob, now)
	}()
	if n := callNext(s, alice, at(time.Minute)); n != 1 {
		t.Fatalf("counter should call #1, got #%d", n)
	}
	func() {
		defer expectPanic(t, "serve or skip")
		callNext(s, alice, at(time.Minute))
	}()
	func() {
		defer expectPanic(t, "only the counter")
		serve(s, bob, at(time.Minute))
	}()
}

func TestServeLeavesTheQueue(t *testing.T) {
	s := fresh(t, "Serve flow")
	take(s, bob, "bob", now)
	take(s, carol, "carol", at(time.Minute))

	callNext(s, alice, at(2*time.Minute))
	serve(s, alice, at(5*time.Minute))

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
		serve(s, alice, at(6*time.Minute))
	}()
}

func TestSkipKeepsAGap(t *testing.T) {
	s := fresh(t, "Skip flow")
	take(s, bob, "", now)
	callNext(s, alice, at(time.Minute))
	skip(s, alice, at(4*time.Minute))

	if s.Skipped != 1 || s.Served != 0 || s.Serving != 0 {
		t.Fatalf("skip counted wrong: skipped=%d served=%d serving=%d", s.Skipped, s.Served, s.Serving)
	}
	if n := take(s, carol, "", at(5*time.Minute)); n != 2 {
		t.Fatalf("a skipped number must not be reused, got #%d", n)
	}
	if len(s.Service) != 0 {
		t.Fatalf("a no-show teaches nothing about service time: %+v", s.Service)
	}
}

func TestCancelOwnTicket(t *testing.T) {
	s := fresh(t, "Cancel flow")
	take(s, bob, "", now)
	take(s, carol, "", now)
	cancel(s, carol, at(time.Minute))

	if len(s.Queue) != 1 || s.Queue[0].Holder != bob {
		t.Fatalf("cancel removed the wrong ticket: %+v", s.Queue)
	}
	func() {
		defer expectPanic(t, "no ticket")
		cancel(s, carol, at(2*time.Minute))
	}()
}

func TestCalledTicketCannotBeCancelled(t *testing.T) {
	s := fresh(t, "Called flow")
	take(s, bob, "", now)
	callNext(s, alice, at(time.Minute))
	defer expectPanic(t, "has been called")
	cancel(s, bob, at(2*time.Minute))
}

func TestQueueFull(t *testing.T) {
	s := fresh(t, "Full flow")
	for i := 0; i < MaxQueue; i++ {
		who := testutils.TestAddress("guest-" + itoa(i))
		take(s, who, "", now)
	}
	func() {
		defer expectPanic(t, "queue is full")
		take(s, dave, "", at(time.Minute))
	}()
}

func TestCloseStandRules(t *testing.T) {
	s := fresh(t, "Close flow")
	take(s, bob, "", now)

	func() {
		defer expectPanic(t, "not empty")
		closeStand(s, alice)
	}()
	callNext(s, alice, at(time.Minute))
	serve(s, alice, at(3*time.Minute))
	func() {
		defer expectPanic(t, "only the owner")
		closeStand(s, bob)
	}()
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
	func() {
		defer expectPanic(t, "stand is closed")
		addCounter(s, alice, bob)
	}()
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
	if got == "" {
		t.Fatalf("a cleaned name should not be empty")
	}
}

// --- v0.3: service-time evidence ------------------------------------------

func TestNoEvidenceUntilServe(t *testing.T) {
	s := fresh(t, "Evidence")
	take(s, bob, "", now)
	if n, _, _, _ := observed(s); n != 0 {
		t.Fatalf("a stand that served nobody has no evidence, got n=%d", n)
	}
	page := Render("stand/" + itoa(s.ID))
	if !strings.Contains(page, "No serve has been measured yet") {
		t.Fatalf("the page must say the evidence is empty rather than invent an estimate:\n%s", page)
	}
}

func TestServiceEvidence(t *testing.T) {
	s := fresh(t, "Evidence two")
	take(s, bob, "", now)
	take(s, carol, "", at(time.Minute))
	take(s, dave, "", at(2*time.Minute))

	callNext(s, alice, at(3*time.Minute))
	serve(s, alice, at(4*time.Minute)) // 60s
	callNext(s, alice, at(5*time.Minute))
	serve(s, alice, at(8*time.Minute)) // 180s

	n, avg, fastest, slowest := observed(s)
	if n != 2 || avg != 120 || fastest != 60 || slowest != 180 {
		t.Fatalf("evidence wrong: n=%d avg=%d fastest=%d slowest=%d", n, avg, fastest, slowest)
	}
	page := Render("stand/" + itoa(s.ID))
	for _, want := range []string{"Service time, observed", "2m 00s", "1m 00s", "3m 00s"} {
		if !strings.Contains(page, want) {
			t.Fatalf("stand page should show %q:\n%s", want, page)
		}
	}
}

func TestServiceEvidenceKeepsLastSamples(t *testing.T) {
	s := fresh(t, "Ring")
	for i := 0; i < MaxSamples+5; i++ {
		who := testutils.TestAddress("ring-" + itoa(i))
		take(s, who, "", now)
		callNext(s, alice, at(time.Duration(i)*time.Minute))
		serve(s, alice, at(time.Duration(i)*time.Minute+30*time.Second))
	}
	if len(s.Service) != MaxSamples {
		t.Fatalf("the ring should keep %d samples, has %d", MaxSamples, len(s.Service))
	}
}

// --- v0.3: the public stall record ----------------------------------------

func TestStallNeedsSilence(t *testing.T) {
	s := fresh(t, "Stall early")
	take(s, bob, "", now)
	func() {
		defer expectPanic(t, "still inside its observed service time")
		markStalled(s, bob, at(5*time.Minute))
	}()
}

func TestStallByCustomer(t *testing.T) {
	s := fresh(t, "Stall")
	take(s, bob, "", now)
	take(s, carol, "", at(time.Minute))

	markStalled(s, carol, at(11*time.Minute))
	if s.Stalls != 1 || !s.SilenceMark {
		t.Fatalf("the silence should be on the record: stalls=%d marked=%v", s.Stalls, s.SilenceMark)
	}
	page := Render("stand/" + itoa(s.ID))
	if !strings.Contains(page, "silence is on the record") {
		t.Fatalf("the stand page should show the marked silence:\n%s", page)
	}
}

func TestCounterCannotMarkOwnStall(t *testing.T) {
	s := fresh(t, "Stall self")
	take(s, bob, "", now)
	func() {
		defer expectPanic(t, "cannot mark its own stand")
		markStalled(s, alice, at(11*time.Minute))
	}()
}

func TestStallNeedsWaitingPeople(t *testing.T) {
	s := fresh(t, "Stall empty")
	func() {
		defer expectPanic(t, "nobody is waiting")
		markStalled(s, bob, at(11*time.Minute))
	}()
}

func TestStallOnceAndClearedByCall(t *testing.T) {
	s := fresh(t, "Stall once")
	take(s, bob, "", now)
	take(s, carol, "", at(time.Minute))
	markStalled(s, carol, at(11*time.Minute))
	func() {
		defer expectPanic(t, "already on the record")
		markStalled(s, bob, at(12*time.Minute))
	}()

	callNext(s, alice, at(13*time.Minute))
	if s.SilenceMark {
		t.Fatalf("the next call should clear the mark")
	}
	serve(s, alice, at(14*time.Minute))
	markStalled(s, bob, at(30*time.Minute))
	if s.Stalls != 2 {
		t.Fatalf("a second silence should be markable, stalls=%d", s.Stalls)
	}
}

func TestStallThresholdFollowsEvidence(t *testing.T) {
	s := fresh(t, "Stall pace")
	take(s, bob, "", now)
	callNext(s, alice, at(time.Minute))
	serve(s, alice, at(9*time.Minute)) // 8 minutes per serve
	take(s, carol, "", at(10*time.Minute))

	// Twice the observed 8 minutes is 16 minutes, more than MinSilence.
	if got := silenceThreshold(s); got != 16*60 {
		t.Fatalf("threshold should follow the observed pace, got %ds", got)
	}
	func() {
		defer expectPanic(t, "still inside its observed service time")
		markStalled(s, carol, at(16*time.Minute))
	}()
	markStalled(s, carol, at(18*time.Minute))
	if s.Stalls != 1 {
		t.Fatalf("after the threshold the mark should land, stalls=%d", s.Stalls)
	}
}

// --- v0.3: staff counters --------------------------------------------------

func TestAddCounter(t *testing.T) {
	s := fresh(t, "Two chairs")
	func() {
		defer expectPanic(t, "only the owner")
		addCounter(s, bob, carol)
	}()
	addCounter(s, alice, bob)
	if !isCounter(s, bob) {
		t.Fatalf("bob should work this counter: %+v", s.Counters)
	}
}

func TestSecondCounterCanRunTheQueue(t *testing.T) {
	s := fresh(t, "Two chairs run")
	addCounter(s, alice, bob)
	take(s, carol, "carol", now)
	if n := callNext(s, bob, at(time.Minute)); n != 1 {
		t.Fatalf("the second counter should call #1, got %d", n)
	}
	serve(s, bob, at(2*time.Minute))
	if s.Served != 1 {
		t.Fatalf("the second counter should be able to serve, served=%d", s.Served)
	}
	func() {
		defer expectPanic(t, "already works this counter")
		addCounter(s, alice, bob)
	}()
}

func TestCounterLimit(t *testing.T) {
	s := fresh(t, "Many chairs")
	for i := 0; i < MaxCounters-1; i++ {
		addCounter(s, alice, testutils.TestAddress("staff-"+itoa(i)))
	}
	func() {
		defer expectPanic(t, "too many counters")
		addCounter(s, alice, dave)
	}()
}

func TestRemoveCounter(t *testing.T) {
	s := fresh(t, "Remove counter")
	addCounter(s, alice, bob)
	func() {
		defer expectPanic(t, "owner cannot be removed")
		removeCounter(s, alice, alice)
	}()
	removeCounter(s, alice, bob)
	func() {
		defer expectPanic(t, "only the counter")
		callNext(s, bob, now)
	}()
	func() {
		defer expectPanic(t, "does not work this counter")
		removeCounter(s, alice, bob)
	}()
}

// --- v0.3: handing a ticket over ------------------------------------------

func TestPassTicket(t *testing.T) {
	s := fresh(t, "Pass")
	take(s, bob, "bob", now)
	take(s, carol, "carol", now)

	pass(s, bob, dave, at(time.Minute))
	if position(s, bob) != 0 || position(s, dave) != 1 {
		t.Fatalf("the ticket should now belong to dave: %+v", s.Queue)
	}
	if s.Passed != 1 {
		t.Fatalf("the hand-over should be counted, passed=%d", s.Passed)
	}
	func() {
		defer expectPanic(t, "already holds a ticket")
		pass(s, dave, carol, at(2*time.Minute))
	}()
	func() {
		defer expectPanic(t, "already your ticket")
		pass(s, dave, dave, at(2*time.Minute))
	}()
	func() {
		defer expectPanic(t, "no ticket")
		pass(s, bob, carol, at(2*time.Minute))
	}()
}

func TestCalledTicketCannotBePassed(t *testing.T) {
	s := fresh(t, "Pass called")
	take(s, bob, "", now)
	callNext(s, alice, at(time.Minute))
	defer expectPanic(t, "can no longer be handed over")
	pass(s, bob, carol, at(2*time.Minute))
}

// --- v0.3: receipts --------------------------------------------------------

func TestReceiptsWrittenOnEveryExit(t *testing.T) {
	s := fresh(t, "Receipts")
	take(s, bob, "bob", now)
	take(s, carol, "carol", at(time.Minute))
	take(s, dave, "dave", at(2*time.Minute))

	callNext(s, alice, at(3*time.Minute))
	serve(s, alice, at(6*time.Minute))
	cancel(s, dave, at(7*time.Minute))
	callNext(s, alice, at(8*time.Minute))
	skip(s, alice, at(9*time.Minute))

	if len(s.History) != 3 {
		t.Fatalf("every number that left should have a receipt, got %d", len(s.History))
	}
	if s.History[0].Outcome != "served" || s.History[0].HeldSec != 6*60 {
		t.Fatalf("first receipt wrong: %+v", s.History[0])
	}
	if s.History[1].Outcome != "cancelled" || s.History[1].Number != 3 {
		t.Fatalf("second receipt wrong: %+v", s.History[1])
	}
	if s.History[2].Outcome != "no-show" || s.History[2].Number != 2 {
		t.Fatalf("third receipt wrong: %+v", s.History[2])
	}
	if _, ok := findRecord(s, 1); !ok {
		t.Fatalf("number 1 should still be findable")
	}
}

func TestReceiptHistoryIsBounded(t *testing.T) {
	s := fresh(t, "Many receipts")
	for i := 0; i < MaxHistory+5; i++ {
		who := testutils.TestAddress("hist-" + itoa(i))
		take(s, who, "", now)
		cancel(s, who, now)
	}
	if len(s.History) != MaxHistory {
		t.Fatalf("history should keep %d receipts, has %d", MaxHistory, len(s.History))
	}
	if _, ok := findRecord(s, 1); ok {
		t.Fatalf("the oldest receipt should have fallen out of the ring")
	}
}

func TestRenderReceiptPage(t *testing.T) {
	s := fresh(t, "Receipt page")
	take(s, bob, "bob", now)
	queued := Render("stand/" + itoa(s.ID) + "/receipt/1")
	if !strings.Contains(queued, "Still in line") {
		t.Fatalf("a queued number should show it is still in line:\n%s", queued)
	}
	callNext(s, alice, at(time.Minute))
	serve(s, alice, at(4*time.Minute))
	page := Render("stand/" + itoa(s.ID) + "/receipt/1")
	for _, want := range []string{"Receipt", "served", "bob", "4m 00s"} {
		if !strings.Contains(page, want) {
			t.Fatalf("receipt page should show %q:\n%s", want, page)
		}
	}
	if got := Render("stand/" + itoa(s.ID) + "/receipt/99"); !strings.Contains(got, "no record") {
		t.Fatalf("a number with no receipt should say so:\n%s", got)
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
	if about := Render("about"); !strings.Contains(about, "silence") {
		t.Fatalf("the about page should explain the stall record:\n%s", about)
	}
	if got := Render("stand/abc"); !strings.Contains(got, "404") {
		t.Fatalf("bad path should be a 404, got:\n%s", got)
	}
	if got := Render("stand/9999"); !strings.Contains(got, "404") {
		t.Fatalf("missing stand should be a 404, got:\n%s", got)
	}
}

// TestCrossingCall takes one number through the public crossing functions, so the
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
	Pass(cross(cur), id, carol.String())
	if got := position(stands[id-1], carol); got != 1 {
		t.Fatalf("the ticket should have moved to carol, got %d", got)
	}
	// The crossing functions read chain time, so make the stand quiet by hand.
	stands[id-1].OpenedAt = time.Now().Add(-time.Hour)
	stands[id-1].LastCallAt = time.Time{}
	testing.SetRealm(testing.NewUserRealm(bob))
	MarkStalled(cross(cur), id)
	if stands[id-1].Stalls != 1 {
		t.Fatalf("a passing customer should be able to mark the silence")
	}
}
