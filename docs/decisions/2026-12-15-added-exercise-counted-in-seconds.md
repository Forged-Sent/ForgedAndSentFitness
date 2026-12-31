---
kind: decision
decision_id: 2026-12-15-added-exercise-counted-in-seconds
title: When he adds an exercise, can he count its sets in seconds as well as in reps?
status: open
decided_on:
decided_by: maintainer
recorded_from: the 2026-12-15 work on adding an exercise, later included in Workout-Q10 B on 2026-12-26
affects: FNS-004
supersedes: none
atlas_item: c-workout-add-seconds
---

## Question

When he adds an exercise to today's workout, can he count its sets in seconds as well as in reps?

The maintainer chose [Workout-Q10 B](2026-12-06-workout-add-exercise-and-own-workouts.md) on 2026-12-26. The form for adding an exercise asks for sets, reps and rest. The movement library also holds movements that are not counted in reps, such as planks, stretches and runs. The program writes those as a time ("3 x 30 sec"), and the app already reads that. In the prototype the picker has a Reps or Seconds switch. A timer for a timed set is proposed in FNS-009 and is not asked here.

- **A.** He chooses Reps or Seconds for the exercise he adds, as in the prototype. Claude's pick.
- **B.** Reps only. A plank is added as reps.
- **C.** Reps only, and the list leaves out the movements that are held or timed.

**Why A:** a plank written as "3 x 10" tells him nothing about how long to hold it, and the app already knows how to show a set counted in seconds.

**A in full.** Above the boxes he sees Reps and Seconds, with Reps chosen. With Seconds the middle box asks for seconds per set, and the exercise stands in his workout as the program's own timed sets do. It costs a small slice: the switch, one more form of the prescription text, and tests. Later, a set timer (FNS-009) would work on these sets too. No privacy, safety, scoring or licence consequence.

**Pros of A:** A hold or a stretch is logged as what it is · Matches how the program writes them.

**Cons of A:** One more choice on the sheet.

**B in full.** He sees three boxes and nothing else. It costs nothing more: this is what is built ahead now. Later, what he logged as reps for a plank stays reps in his history. No privacy, safety, scoring or licence consequence.

**Pros of B:** The simplest sheet · Nothing more to build.

**Cons of B:** A hold has no honest way to be logged.

**C in full.** He sees a shorter list, and a search for "plank" finds nothing. It costs a small slice and a new mark on each movement in `seed/movements.json`, since nothing there says today which are held or timed. Later, the mark has to be kept for every new movement. No privacy, safety, scoring or licence consequence.

**Pros of C:** Nothing in the list is logged as the wrong thing.

**Cons of C:** He cannot add a plank at all · The library needs a new mark on every movement.

## Answer

Not answered yet.

## Consequences

What waits on it: the sheet "Add exercise" opens, in the proposed section "add an exercise to today's workout" of FNS-004, and the Atlas item `c-workout-add-seconds`. Workout-Q10 B permits adding exercises. Whether to count a timed addition in seconds remains open.

This record does not decide whether he can add an exercise, or whether a timed set gets a timer (FNS-009).

## Source

The question arose on `claude/workout-add-exercise` on 2026-12-15, before [Workout-Q10 B](2026-12-06-workout-add-exercise-and-own-workouts.md) was decided. The accepted scope includes the exercise form that prompted it. The prototype's switch is in `drawExPicker` in `versions/app-v254.html` on branch `app/v241-bold`.
