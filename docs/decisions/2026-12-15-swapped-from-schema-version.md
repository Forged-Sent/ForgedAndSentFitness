---
kind: decision
decision_id: 2026-12-15-swapped-from-schema-version
title: Where does the database change for "Swapped from Back Squat" go, beside the versions of the sign-in build (S4a)?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-15, branch claude/workout-swap-this-session
affects: FNS-004, FNS-005
supersedes: none
atlas_item: swapped-from-schema
---

## Question

Choice A of the open record `2026-12-06-workout-swaps` says a lift he swapped shows "Swapped from Back Squat", and that this takes one more field on a workout's exercise for the planned movement. Nothing the phone stores today holds it, so it is a new schema version of the database. `main` is at schema version 4. The stack of pull requests for the sign-in build (S4a), still open, already holds versions 5 and 6. Where does this change go?

The rest of that choice is built on this branch without a schema change: he picks another lift for this workout, it is kept, and he can put the plan's lift back. Only the line that names the planned lift is missing. If the maintainer chooses "no swap" in that record, this question goes with it.

- **A.** He gets the line once the stack of the sign-in build (S4a) is merged: it is added then, as version 7. Claude's pick.
- **B.** He gets the line sooner: it is added on `main` now as version 5, and the versions of the sign-in build (S4a) are renumbered 6 and 7.
- **C.** He gets the line with the sign-in build (S4a): it is built on top of its slice 4 as version 7, inside its stack.

**Why A:** the swap works without the line, and the S4a stack, which is under review, stays as it is.

**A in full.** What he sees: a swapped lift under its own name, with no word of what it replaced, until the S4a stack is merged; then "Swapped from Back Squat" under it. To build: once S4a is on `main`, one pull request adds the field as version 7, with its schema frozen, a migration tested from every earlier version on a real SQLite file, and the line. Workouts swapped before then stay without the line, since what they replaced was never kept. Makes harder later: if the rest-day note (record `2026-12-13-rest-day-note-schema-version`) also waits for version 7, the two share it or take 7 and 8. Privacy: the planned movement stays on the phone; a workout that is sent carries only the movement he did. No safety, scoring or licence consequence.

**Pros of A:** No change to the S4a stack · The swap itself does not wait.

**Cons of A:** Until then nothing says which lift was swapped · Earlier swaps never get the line.

**B in full.** What he sees: the line soon after this is answered. To build: the field as version 5 on `main`, with the same tests; then every pull request of the S4a stack that holds a version moves up by one, changes its frozen schema and its migration tests, and is reviewed again. Makes harder later: a slip in the renumbering would show only as a migration fault on a phone that took the earlier numbers. Privacy as A.

**Pros of B:** He gets the line sooner.

**Cons of B:** Every pull request of the S4a stack that holds a version is changed and reviewed again · A risk of a slip in the renumbering.

**C in full.** What he sees: the line when the S4a stack is merged. To build: the field as version 7 on top of slice 4, as one more pull request in the stack. Makes harder later: the stack grows by work that is not S4a's. Privacy as A.

**Pros of C:** No renumbering · The line arrives with S4a.

**Cons of C:** Work outside S4a in the S4a stack · The stack's review grows.

## Answer

Not answered yet.

## Consequences

What waits on it: the line "Swapped from ..." on the workout page and in the finished workout's summary, part of choice A of record `2026-12-06-workout-swaps`; and the Atlas item `swapped-from-schema`.

This record does not decide whether he can swap a lift at all, or from which list: that is `2026-12-06-workout-swaps`, still open.

## Source

Found on 2026-12-15 while building choice A of record `2026-12-06-workout-swaps` ahead of its answer, on branch `claude/workout-swap-this-session`: the table `workout_exercises` in `mobile/lib/src/storage/app_database.dart` has no field for the planned movement.
