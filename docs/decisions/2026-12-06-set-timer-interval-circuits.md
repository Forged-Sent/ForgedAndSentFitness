---
kind: decision
decision_id: 2026-12-06-set-timer-interval-circuits
title: Do interval circuits get a timer?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-009, FNS-004, FNS-005
supersedes: none
code: Timer-Q3
---

## Question

Some workouts end with a circuit written as rounds of work and rest, from "3 rounds of the circuit: 30 sec on / 30 sec off" to "50 sec on / 10 sec off" (`seed/workouts.json`). In the Flutter app today such an exercise has one "Done?" tick and no weight box (FNS-004 as built). FNS-009 (set timer and keypad, proposed in pull request #109) times single sets and two-sided rounds, and leaves this open: do interval circuits get a timer?

- **A.** No timer for circuits: they keep the one Done tick, and he times them with his own watch or the gym clock.
- **B.** A circuit timer: one Start runs every round, work and rest, with a chime at each change, and ticks the exercise when the last round ends. Claude's pick.
- **C.** The circuit timer of B, and the number of rounds he finished is stored with the workout, so a circuit stopped early says how far he got.

**Why B:** a circuit is the one place in the program where he would otherwise watch a clock at every change, which is what FNS-009 sets out to remove.

**A in full.** He sees the circuit as he does today: its prescription and one Done tick. It costs nothing. Later, nothing to keep in step. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing.

**Cons of A:** He watches a clock at every change.

**B in full.** He taps Start once; the screen shows the round and whether it is work or rest, counts each period down and chimes at each change; when the last round ends the exercise is ticked, and Stop ends it early and leaves the tick to him. It costs a repeating work-and-rest phase in FNS-009's timer, with tests on a controlled clock, and a way to read the rounds and seconds: today they are only words in the prescription, so either the words are parsed or `seed/` gains fields for them, which is a seed change with its own review. Later, a new circuit wording that cannot be read falls back to the Done tick. Safety: the screen shows each change, so sound is never the only signal. No privacy, scoring or licence consequence: nothing new is stored.

**Pros of B:** No clock-watching during circuits, which FNS-009 sets out to remove.

**Cons of B:** A repeating timer phase to build and test.

**C in full.** As B, and the rounds he finished are kept with the workout and shown in its summary. It costs B plus a new stored value, which is a change to the workout database with a tested migration, so FNS-004 is amended for it; and because S4a's contract (FNS-005) lists the fields a finished workout sends, sending the count needs that list amended too, or the count stays on the phone. Later, a stored count is something a score could read, which would need a decision of its own. No safety or licence consequence.

**Pros of C:** The summary shows how far he got.

**Cons of C:** Needs FNS-004 and FNS-005 amended for a new stored value.

## Answer

Not answered yet.

## Consequences

What waits on it: whether FNS-009's timer has a third kind, the circuit, and so its timer tests and possibly a change to `seed/`. Timed sets, timed rounds and the keypad do not wait on it.

This record does not approve FNS-009 and does not change how a circuit is counted when the workout is finished.

## Source

FNS-009's line "Open, not decided: ... whether interval circuits ("30 sec on / 30 sec off") get a timer" (`docs/features/set-timer-and-keypad/feature.md`, pull request #109), from the mockups the maintainer approved on 2026-11-24. The circuit wordings are quoted from `seed/workouts.json`; the Done tick is from `docs/features/workout-logging/doubtful-weight-names.md`. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
