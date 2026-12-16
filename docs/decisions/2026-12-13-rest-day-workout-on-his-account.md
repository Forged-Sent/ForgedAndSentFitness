---
kind: decision
decision_id: 2026-12-13-rest-day-workout-on-his-account
title: Does a workout finished on a rest day reach his account in the sign-in build (S4a), though it checks no box?
status: open
decided_on:
decided_by: maintainer
recorded_from: the Codex review of branch claude/rest-day-activity at 227b1b1e, 2026-12-13
affects: FNS-005, FNS-004
supersedes: none
atlas_item: rest-day-workout-on-his-account
---

## Question

On the optional fourth day while it is off he can still do that day's workout, and finishing it checks no box (record `2026-12-05-rest-day-activity`, choice A, decided 2026-12-12; built on branch `claude/rest-day-activity`). So no completion event is made when he finishes it, though the workout keeps the event id every workout gets at its start. The sign-in build (S4a, feature contract FNS-005, proposed) sends a finished workout to his account once, when it is finished (W1, decided 2026-12-06), and its design sends it only after its finish event has reached the server, so that no phone shows a finished workout whose box another phone could not show. A rest day's workout has no such event, so as written it would wait for good and never be sent. Does it reach his account, and so his other phones?

- **A.** It reaches his account like any finished workout, sent without waiting for an event it does not have; his other phones show it in Train and in "last time", and their Workout box still reads "Rest day". Claude's pick.
- **B.** It stays on the phone it was done on: his other phones never show it or its sets.

**Why A:** it keeps his finished workouts whole on his account, as W1 decided, and leaves his rule that a rest day is not a to-do as it is.

**A in full.** What he sees: after sign-in, a workout he did on a rest day is on his other phones like any other, in Train's history and beside the same lifts as "last time"; on each phone Today's Workout box for that day reads "Rest day", because that phone reads the same plan (W3). To build, in S4a: the sync worker sends a finished workout whose finish event the phone does not hold without waiting for one (the event is written in the same transaction as the finish, so one that is not there after the finish never will be); the server's rules and the downloading phone accept a session whose `finishEventId` names no event; tests for both. No change on `main` before S4a. Makes harder later: nothing that A adds; if S4b ever counts workouts, a rest day's workout on his account is one of them, and points stay S4b's. Privacy: as any finished workout, on his own private path, read by him alone. No safety, scoring or licence consequence.

**Pros of A:** His history is the same on every phone · No new kind of event · The box rule is untouched.

**Cons of A:** One more case in S4a's sync worker and rules, with its tests.

**B in full.** What he sees: a rest day's workout only on the phone he did it on. On his other phones, or after he erases the phone or moves to a new one, it is gone, and "last time" there does not see its sets. To build, in S4a: such a workout never enters the outbox, and Settings and the warning before "Sign out and erase this phone" say that it stays on the phone; tests. Makes harder later: if he later wants it on his account, workouts kept back from before need a way to be sent then. Privacy: it never leaves the phone. No safety, scoring or licence consequence.

**Pros of B:** Nothing new for the server's rules.

**Cons of B:** His history differs between phones · It is lost when the phone is erased or replaced · The erase warning has one more thing to count.

## Answer

Not answered yet.

## Consequences

What waits on it: FNS-005's design under "Sending a workout" (its first step, which waits for the finish event) and its data table's row for finished workouts; S4a's slices that send and download workouts. Nothing on `main` changes until S4a is built. FNS-004 names this record in its section on the fourth day's workout.

This record does not decide whether a note of his own activity on a rest day leaves the phone (record `2026-12-05-rest-day-activity` leaves that to S4a; the note is not built and its database version is open record `2026-12-13-rest-day-note-schema-version`), anything about Today's box, or anything about points.

## Source

Found by the Codex review of branch `claude/rest-day-activity` at commit `227b1b1e`, on 2026-12-13, against FNS-005's design, "Sending a workout", step 1. Written in that branch's fix round, in the overnight run of 2026-12-12.
