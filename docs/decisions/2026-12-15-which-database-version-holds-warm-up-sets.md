---
kind: decision
decision_id: 2026-12-15-which-database-version-holds-warm-up-sets
title: Which version of the phone's database adds the mark for warm-up sets?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-15, building the rules of choice A of the open record 2026-12-06-workout-warm-up-sets ahead of its answer
affects: FNS-004, FNS-005
supersedes: none
atlas_item: c-workout-warmup-version
---

## Question

Which version of the phone's database adds the mark that tells a warm-up set from a working set?

Whether he can log warm-up sets is the open record `2026-12-06-workout-warm-up-sets`; its choices A and C both need this mark, and its choice B does not. The mark has to be stored with each set. Without it, a warm-up set would be read back as a working set and counted in his totals. The database on `main` is at version 5. The next S4a step, pull request #176, is not merged and already uses version 6. A phone moves from one version to the next in order, so two different versions 6 cannot both reach a phone.

The same question comes back for anything else that needs a place in the database before that step is merged.

- **A.** Wait: warm-up sets come after #176 is merged, as version 7. Claude's pick.
- **B.** Now: warm-up sets take version 6 on `main`, and #176 moves its own to 7.
- **C.** On top of #176: warm-up sets are built as version 7 on its branch, and merge after it.

**Why A:** nothing that is already built and tested has to be renumbered, and no phone can meet two versions with the same number.

**A in full.** He gets warm-up rows only after #176 is merged. Until then the counting rules wait on `main` with their tests, and the app refuses to store such a row. It costs nothing now. Later it is the column and its move from version 6, "last time" read without warm-up sets, the rows, the summary, and the tests that close and reopen the app; B and C need the same. No privacy, safety, scoring or licence consequence.

**Pros of A:** Nothing to renumber · One order of versions on every phone.

**Cons of A:** Warm-up sets wait for #176.

**B in full.** He gets warm-up rows sooner. It costs a change to #176, which is tested: its version, the tests that upgrade from every earlier version, and the stored picture of the version, all made and reviewed again. A test phone that already ran a build of #176 holds a version 6 that means something else. It would need an upgrade step of its own, not worked out here, or the app removed and installed again. **Removing the app erases everything it holds, his private journal and his workouts among it, and there is no copy anywhere else.** So it is only for a phone with nothing on it he wants to keep. No scoring or licence consequence.

**Pros of B:** Warm-up sets do not wait for #176.

**Cons of B:** A tested pull request changes · A phone that ran its build needs its own upgrade step, or loses what the app holds.

**C in full.** He gets warm-up rows the day #176 is merged, which is sooner than A: the work is done before the merge instead of after it. It costs one more pull request on top of #176, to be brought up to date each time that one changes. Later, if #176 changes its version, this one changes too. No privacy, safety, scoring or licence consequence.

**Pros of C:** Ready the day #176 is merged, sooner than A.

**Cons of C:** The stack grows, and so does the work of keeping it in step.

## Answer

Not answered yet.

## Consequences

**Implementation note, 2026-12-30.** The version ordering below was a question while #176 was in flight. #176 has since landed as version 6 and #387 recorded choice C for counting. This branch tests the next unused version, 7, after #176. It leaves version 6 intact. The alternatives below are retained for review. This note does not record a maintainer answer.

What waits on it: the rows, the store and the summary of warm-up sets, in the proposed section "warm-up sets" of FNS-004, and the Atlas item `c-workout-warmup-version`. If `2026-12-06-workout-warm-up-sets` is answered with B, this question falls away for warm-up sets.

This record does not decide whether he can log warm-up sets, whether they count, or whether S4a sends them (FNS-005).

## Source

Found by the overnight run of 2026-12-15 on `claude/workout-warm-up-sets`. Brought up to date on 2026-12-30, after #175 put version 5 on `main`: version 6 is in `mobile/lib/src/storage/app_database.dart` on `claude/s4a-slice-04-local-data-for-sync`.
