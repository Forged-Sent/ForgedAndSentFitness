---
kind: decision
decision_id: 2026-12-13-rest-day-note-schema-version
title: Where does the database change for a rest-day activity note go, beside the versions of the sign-in build (S4a)?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-12, branch claude/rest-day-activity
affects: FNS-004, FNS-005
supersedes: none
atlas_item: rest-day-note-schema
---

## Question

On any rest day he may log his own activity in a few words, such as "walk, stretch", and it checks no box (record `2026-12-05-rest-day-activity`, choice A, decided 2026-12-12). The note has to be kept with its day on his phone, and nothing the phone stores today can hold it: the day's boxes keep only done or not done, the settings table is for small settings of the app, and no contract lets the note be kept as a journal entry. So the note needs a new table or column, which is a new schema version of the database. `main` is at schema version 4. The stack of pull requests for the sign-in build (S4a), still open, already holds versions 5 and 6. Where does the note's change go?

The other half of that record is built on this branch without a schema change: on the optional fourth day while it is off he can still start that day's workout, and it checks no box.

- **A.** He gets the note once the stack of the sign-in build (S4a) is merged: it is added then, as version 7. Claude's pick.
- **B.** He gets the note sooner: it is added on `main` now as version 5, and the versions of the sign-in build (S4a) are renumbered 6 and 7.
- **C.** He gets the note with the sign-in build (S4a): it is built on top of its slice 4 as version 7, inside its stack.

**Why A:** it leaves the S4a stack, which is under review, as it is, and costs only waiting.

**A in full.** What he sees: on a rest day, nothing to write until the S4a stack is merged; then a quiet way to write a few words, kept with the day. The fourth day's workout is there before that, from this branch. To build: once S4a is on `main`, one pull request adds the note's table or column as version 7, with its schema frozen beside the others, a migration tested from every earlier version on a real SQLite file, a close-and-reopen test and the page's tests. Makes harder later: nothing beyond the wait; FNS-005 has to say by then whether the note leaves the phone. Privacy: the note is his own words, kept on his phone only, until FNS-005 says otherwise. No safety, scoring or licence consequence.

**Pros of A:** No change to the S4a stack · The note's sync can be settled in FNS-005 first.

**Cons of A:** The note waits until S4a is merged.

**B in full.** What he sees: the note soon after this is answered. To build: the note as version 5 on `main`, with the same tests as in A; then every pull request of the S4a stack that holds a version moves up by one: each changes its version number, its frozen schema file and its migration tests, and is reviewed again. Makes harder later: the stack's reviews so far were of versions 5 and 6, and a slip in the renumbering would show only as a migration fault on a phone that took the earlier numbers, which no phone in use has yet. Privacy as A; the note is on `main` before FNS-005 says whether it may leave the phone, and S4a has to leave it out of what it sends until it does.

**Pros of B:** He gets the note sooner.

**Cons of B:** Every pull request of the S4a stack that holds a version is changed and reviewed again · A risk of a slip in the renumbering.

**C in full.** What he sees: the note when the S4a stack is merged, as in A. To build: the note as version 7 on top of slice 4, as one more pull request in the stack, with the same tests as in A; FNS-005 has to say whether the note leaves the phone before that slice merges. Makes harder later: the stack grows by work that is not S4a's, and its review has more in it. Privacy as A.

**Pros of C:** No renumbering · The note arrives with S4a.

**Cons of C:** Work outside S4a in the S4a stack · The stack's review grows.

## Answer

Not answered yet.

## Consequences

What waits on it: the note of his own activity on a rest day, the second half of record `2026-12-05-rest-day-activity`; the work-board row "An optional or extra activity on a rest day"; and the Atlas item `rest-day-note-schema`, which holds Train's item "His own activity on a rest day, in a few words". The first half, the fourth day's workout while it is off, is built on branch `claude/rest-day-activity` and does not wait on this. A second thing waits on the same schema change: keeping with the fourth day's workout, from its start, whether it checks the box. Today the box follows the plan's fourth-day setting when he finishes, so a fourth day turned on or off between Amen and Finish decides it (FNS-004, the known limit in its section on the fourth day's workout).

This record does not decide what the note looks like, how long it may be, or where on the screen it is written; whether the note ever leaves the phone, which is S4a's question (FNS-005), as record `2026-12-05-rest-day-activity` says; or anything about points.

## Source

Found on 2026-12-13 while building record `2026-12-05-rest-day-activity` on branch `claude/rest-day-activity`, in the overnight run of 2026-12-12: neither FNS-004 nor the tables in `mobile/lib/src/storage/app_database.dart` give a place to keep the note without a schema change. The S4a stack's versions are those of prompt P19's slices.
