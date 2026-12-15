---
kind: decision
decision_id: 2026-12-06-set-timer-warm-up-holds
title: Do warm-up holds get the set timer's count and chime?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-009
supersedes: none
code: Timer-Q4
---

## Question

FNS-009 (set timer and keypad, proposed in pull request #109) gives every timed set of a workout a Start: a 3-second count, the set counted down, a chime at zero, the seconds logged and the rest timer started. The programs' warm-ups hold for seconds too: the Forged program's first day warms up with "Hip CARs, 1 x 8 slow reps (or 30 sec hold)" (`seed/workouts.json`). The Flutter app shows no warm-ups today, and they are not logged (FNS-004 as built). FNS-009 leaves this open: do warm-up holds get the same count and chime?

- **A.** No timer on warm-ups: when the app shows them, they are a list to read, and the Start is on workout sets only. Claude's pick.
- **B.** The same Start, count and chime on every warm-up hold, once the app shows warm-ups, with nothing logged.
- **C.** Not now: FNS-009 is built without warm-ups, and this is asked again in the contract that first shows them.

**Why A:** the timer in FNS-009 exists to log a set's seconds and start the rest, and a warm-up has neither.

**A in full.** When warm-ups are shown he reads each line and times a hold himself; the workout's timed sets keep their Start. It costs nothing beyond FNS-009. Later, a timer can still be added to warm-ups by reusing the set timer, with a change to the warm-up screen. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing; a timer can be added later.

**Cons of A:** He times warm-up holds himself.

**B in full.** He taps Start on a warm-up hold and gets the count, the countdown and the chime; nothing is stored and no rest timer follows. It costs a warm-up screen first, which no contract plans yet, and a timer mode that logs nothing, with its own tests. Later, every warm-up line written in seconds has to be read as a timed hold, and a line such as "1 x 8 slow reps (or 30 sec hold)" is either one, so the row also needs a tick without the timer, as timed rounds have. No privacy, safety, scoring or licence consequence: sound is never the only signal, as for sets.

**Pros of B:** Timed warm-up holds.

**Cons of B:** Needs a warm-up screen no contract plans yet · Every timed line must be read as a hold.

**C in full.** FNS-009 says it does not cover warm-ups, and the question returns when a contract first shows them. It costs nothing now. Later, one more question at that time, with the warm-up screen in view. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing now; asked with the warm-up screen in view.

**Cons of C:** The question comes back later.

## Answer

Not answered yet.

## Consequences

What waits on it: whether FNS-009's timer reaches warm-ups, and so part of any later warm-up screen. FNS-009's timed sets and timed rounds do not wait on it.

This record does not approve FNS-009, and does not decide whether or when the app shows warm-ups.

## Source

FNS-009's line "Open, not decided: whether warm-up holds get the same count and chime" (`docs/features/set-timer-and-keypad/feature.md`, pull request #109), from the mockups the maintainer approved on 2026-11-24. The warm-up lines are quoted from `seed/workouts.json`; that the app shows no warm-ups is from `docs/features/workout-logging/doubtful-weight-names.md`. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
