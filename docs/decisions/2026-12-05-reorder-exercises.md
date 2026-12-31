---
kind: decision
decision_id: 2026-12-05-reorder-exercises
title: When he moves the exercises of a workout into another order, does it hold for that session only, and do a superset's two lifts move as one?
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item reorder
affects: FNS-004, FNS-007, FNS-005
supersedes: none
atlas_item: reorder
code: Workout-Q4
option: A
proposed_by: Chadillac12
answer_number: 192
updated: FNS-004, FNS-007, FNS-005, P07, docs/knowledge/WORK.md
---

## Question

The maintainer asked on 2026-11-21 that a man can drag the exercises of a workout into another order. Today they stand in the plan's order, copied into the session when he starts it, and cannot be moved. In the app on `main` a superset's two lifts stand side by side; the first of the two has no rest timer and the second has one, as FNS-004 was approved. Drawing the pair as one group is built and is a proposed addition to FNS-004, whose approval is the open record `2026-12-05-fns-004-add-a-set-and-supersets`. Does a new order hold for that session only, and do a superset's two lifts move as one?

- **A.** For that session only, and the two lifts of a superset move together as one block. Claude's pick.
- **B.** For that session only, and each lift moves alone; a superset whose two lifts no longer stand side by side stops being one, and each gets its own rest timer.
- **C.** The new order is kept for that day of his plan in later weeks too, and the two lifts of a superset move together as one block.

**Why A:** it gives him the order he wants today without touching his plan, and the superset's rest-timer rule stays as it is.

**A in full.** He drags an exercise, or a superset as one block, to another place in today's workout; next week the plan's order comes back. It costs a medium change: storing the new order in the session, a drag that works with large text and a screen reader, and tests including close and reopen. "Last time" is found by the exercise, not by its place, so it is not affected. Later, nothing to undo in his plan. If the superset grouping is not approved, the pair still moves as one, without the drawn group. No privacy, safety, scoring or licence consequence.

**Pros of A:** He gets today's order without touching his plan · "Last time" is unaffected · The superset rest-timer rule stays as it is.

**Cons of A:** Medium change, including an accessible drag.

**B in full.** He can split a superset by moving one of its lifts away. Putting the two back side by side makes them one superset again in that session. It costs what A costs and more: the superset mark is worked out again each time the pair is moved apart or back, and the rest timer needs a rule for a lift that was the first of a pair. Later, every feature that reads a session's supersets has to allow for a pair that came and went. No privacy, safety, scoring or licence consequence.

**Pros of B:** He can split a superset if he wants.

**Cons of B:** Costs more than A · The rest timer needs a new rule · Every feature that reads supersets must handle pairs that come and go.

**C in full.** He moves the exercises once and the plan remembers, with each superset kept together. It costs much more: a plan that stores its own order per day, which needs the plan setup still proposed in FNS-007 (pull request #109), and it touches whether his plan syncs (S4a's open record W3, FNS-005). Later, the program's own order and his diverge for good. No privacy, safety, scoring or licence consequence.

**Pros of C:** He reorders once and the plan remembers.

**Cons of C:** Costs much more and waits on plan setup (FNS-007) · Touches whether his plan syncs (S4a) · His order and the program's split for good.

## Answer

**A.** For that session only, and the two lifts of a superset move together as one block.

The maintainer's own answer, [answer 192](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/192), given on 2026-12-12.

His note, as typed:

```
> I think adding the option to update the workout for future workouts should be added as well
```

## Consequences

What waits on it: the work-board row "Reorder exercises within a workout" (no prompt yet) and the Atlas item `reorder`. The prototype has no way to reorder exercises (its "Move" moves a whole day of the plan), so no choice here is the prototype's behavior.

This record does not decide skipping or swapping an exercise, or adding one, which belong to the rest of the workout page.

## Source

The work-board row "Reorder exercises within a workout", which carries the maintainer's ask of 2026-11-21 and the two questions; FNS-004's superset section and its rest timer rule; the session's stored order on `main` (`WorkoutExercises.position` and the stored superset mark in `app_database.dart`). Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `reorder`.

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 192](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/192), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
