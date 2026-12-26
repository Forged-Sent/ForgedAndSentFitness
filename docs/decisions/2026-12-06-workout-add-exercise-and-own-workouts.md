---
kind: decision
decision_id: 2026-12-06-workout-add-exercise-and-own-workouts
title: Can he add an exercise to his workout, and can he log a workout of his own beside his plan?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page and of Train as proposed sections of FNS-004
affects: FNS-004
supersedes: none
atlas_item: c-workout-add
code: Workout-Q10
option: B
proposed_by: sfcsmithc-afk
answer_number: 260
---

## Question

A session holds the plan's exercises and nothing else, and there is one session a day (FNS-004, approved). In the prototype he can add an exercise to the day's workout, from the movement library or typed by name, with sets, reps and a rest he picks, and remove it again; and on Train he can start "your own workout" with a name of his choosing ("Evening ruck", "Basketball"), add exercises to it and delete it, on any day, beside the planned one. What a rest-day activity is, and whether it checks Today's box, is the open record `2026-12-05-rest-day-activity`. Can he add an exercise to his workout, and can he log a workout of his own beside his plan?

- **A.** He can add an exercise from the movement library to the workout he is doing, with the sets, reps and rest he picks, and remove one he added; no workouts of his own. Claude's pick.
- **B.** As A, and on Train he can also log a workout of his own with a name he gives it, built from the library or typed, on any day, beside the plan.
- **C.** Neither in the first release: the session holds the exercises of the plan only.

**Why A:** it lets him do the extra lift he came to do, keeps every exercise tied to a movement in the library so its history holds, and leaves the rest-day question to its own record.

**A in full.** He sees "Add exercise" under the last exercise, a searchable list of the library, three boxes for sets, reps and rest, and the added exercise marked "Added by you" with "Remove exercise". It costs a medium slice: the picker, one more row in the session's exercise table for each added one, the rule that removes it (only while nothing in it is entered, as for an added set), and tests with close and reopen. Later, "last time" and a PR find an added lift by its movement like any other. Privacy: nothing new; a set holds weight and reps only. Safety: an added exercise is not checked against the restrictions of his plan setup (FNS-007, proposed, leaves applying them to added and custom exercises to a feature of its own, with no contract), so the picker says so until that feature exists. No scoring or licence consequence.

**Pros of A:** He can log the extra lift he came to do · Every exercise stays tied to the library, so history holds.

**Cons of A:** Medium slice · An added exercise is not checked against his plan's restrictions yet.

**B in full.** He sees A, and on Train "Add your own workout" with a name, a list of his own workouts for the day and a way to delete one. It costs A and much more: a second session on a day, against the rule of one session a day that FNS-004 was approved with, so the store, Train, the Workout box and the summary all change; and an exercise typed by name has no movement in the library, so its history keys on a name (the board row "Movements have stable ids"). Later, B needs two answers this record does not give: whether an own workout checks Today's Workout box (as approved, only finishing a workout of his plan does; on a rest day this is the open record `2026-12-05-rest-day-activity`), and whether a finished own workout can be deleted (as approved, a finished workout cannot be changed). Until both are answered, B keeps the approved rules: an own workout checks no box, and once finished it cannot be deleted. What S4a sends of it is FNS-005's. Privacy: the name he types is his own words; it stays on the phone and is never in a shared image or post (record `2026-12-06-workout-share` uses "My own workout"). Safety: as A, and a typed exercise has no instructions or restrictions at all. No licence consequence.

**Pros of B:** Also lets him log whole workouts of his own.

**Cons of B:** Much more: breaks the approved one-session-a-day rule · Typed exercises have no library movement, instructions or restrictions · Leaves two questions unanswered.

**C in full.** He sees what he sees today. It costs nothing. Later, a man who does an extra lift has nowhere to log it. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** An extra lift has nowhere to be logged.

## Answer

**B.** As A, and on Train he can also log a workout of his own with a name he gives it, built from the library or typed, on any day, beside the plan.

Proposed by sfcsmithc-afk in [answer 260](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/260). Accepted by the maintainer on 2026-12-26.

The note sfcsmithc-afk wrote with it, as typed:

```
> The man should be able to have their own custom workout that they built that is not one of current four options that have been built. More workout options may be added over time.
```

## Consequences

What waits on it: the "Add exercise" item of the workout page and the "Own workouts" item of Train, in the proposed sections of FNS-004 (`docs/features/workout-logging/feature.md`), which mark them BLOCKED, and the Atlas item `c-workout-add`.

This record does not decide whether anything checks Today's box on a rest day (record `2026-12-05-rest-day-activity`), what syncs (FNS-005), or points, and it does not approve either section.

## Source

FNS-004's session rules ("one session per day"); the work-board row "Movements have stable ids"; the prototype v254 (`openExPicker`, `drawExPicker`, `addExtraExercise`, `removeExtraExercise`, `drawOwnWorkouts`, `newOwnWorkout` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 260](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/260), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
