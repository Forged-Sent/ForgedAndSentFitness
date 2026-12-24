---
kind: decision
decision_id: 2026-12-12-r2-an-event-that-names-a-malformed-id
title: What rule R2 does with an event from elsewhere that names, as the event it replaces, an id that is not a lowercase UUID
status: open
decided_on:
decided_by: maintainer
recorded_from: the fresh review of S4a slice 3 (pull request 175), overnight 20, 2026-12-11
affects: FNS-005
supersedes: none
---

## Question

An event that comes from another phone (a download, slice 8) can name, as the event it replaces, an id that is not a lowercase UUID. Such an id is never stored: `storeArrived` keeps only events whose own id is a lowercase UUID, and the phone makes no other kind. So the event it names can never arrive. Under R2 as the [architecture page](../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md) defines it, an event whose replaced event is not held is provisional, and "rejection comes only from a check that fails between two held events, or from a rejected event further up the chain". This event therefore stays provisional for good, and so does every event after it in its chain that fits the one it replaces. They count for nothing either way, so no box changes. The difference shows later, in what sync does with them (slice 6): a rejected event blocks what follows it, and a provisional one waits. What should happen to such an event?

- **A.** It is kept and stays provisional, as R2 says today. Nothing changes.
- **B.** It is kept and rejected: R2 gains a rule that naming a malformed id is a failed check. The architecture page and FNS-005's design change to say so.
- **C.** It is not stored, like an event whose own id is malformed: `storeArrived` leaves it out at the door, and R2 stays as it is. An event after it in its chain, with sound ids, is still stored and still waits for good. Claude's pick.

**Why C:** it keeps R2's rule that only held events are judged, and the same door already turns away malformed ids, so no new state or exception is needed. It does not end the waiting: it moves it one event down the chain.

**A in full.** What he sees: nothing different; the box shows what it shows today. Cost: nothing. Harder later: sync (slice 6) must treat an event that waits for ever as waiting, so it never blocks or reports it. Privacy, safety and scoring: nothing.

**Pros of A:** Costs nothing · R2 stays as it is.

**Cons of A:** Sync must treat an event that waits for ever as waiting.

**B in full.** What he sees: nothing different in the box. Cost: one rule in `rule_r2.dart`, its tests, and both pages. Harder later: R2 judges an event by something other than two held events, which every device has to do the same way. Privacy, safety and scoring: nothing.

**Pros of B:** Such an event, and every event after it in its chain, has a final state instead of waiting for ever.

**Cons of B:** R2 judges an event by something other than two held events, the same way on every device · Both pages change.

**C in full.** What he sees: nothing different in the box. Cost: one check in `storeArrived`, in both stores, with tests; FNS-005's design names it beside the existing check. Harder later: an event that another phone holds is missing on this one, which the download must count as refused, not lost. And C refuses only the event that names the malformed id. Say B names a malformed id and D, with sound ids, names B: B is left out, D is stored, and D stays provisional for good, because B will never be held. So sync (slice 6) must still treat an event that waits for ever as waiting, as under A; only B gives the whole chain a final state. Privacy, safety and scoring: nothing.

**Pros of C:** R2 stays as it is · Uses the check that already turns malformed ids away.

**Cons of C:** An event another phone holds is missing on this one, and the download must count it as refused · Events after it in its chain still wait for ever, as under A.

## Answer

Not answered yet.

## Consequences

Waits on it: R2's handling of such an event in `mobile/lib/src/features/today/domain/rule_r2.dart` and `storeArrived` in both day stores, and FNS-005's design. Until it is answered the code does A, as R2 says today.

## Source

The fresh review of S4a slice 3, pull request 175, on 2026-12-11 (overnight 20): review.py with Codex found that such an event waits for ever, and R2 as decided gives it no other state.
