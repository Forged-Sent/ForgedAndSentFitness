---
kind: decision
decision_id: 2026-12-05-fns-004-add-a-set-and-supersets
title: Are the two additions to FNS-004, adding or removing a set and supersets drawn as one group, approved for the pilot?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item fns-004-additions
affects: FNS-004
supersedes: none
atlas_item: fns-004-additions
code: Workout-Q2
option: A
proposed_by: sfcsmithc-afk
answer_number: 225
---

## Question

Two things were built after the maintainer approved the workout contract FNS-004 on 2026-11-22, at his request of 2026-11-21 and to his rules of 2026-11-22 and 2026-11-23, and are written into FNS-004 as proposed additions: "Add set" and "Remove" during a workout, and a superset's two exercises drawn as one group with "Superset" above them and "A1" and "A2" before their names. Eight golden images of them are drawn and not approved. Are the two additions approved, and how?

- **A.** Approve both additions as written. Claude's pick.
- **B.** Approve with these named changes: the prescription line counts the sets he added ("3 x 5" becomes "4 x 5" after one more set), and a row he added is marked as added on the screen, not only by its "Remove" while it is empty.
- **C.** Not for the pilot: the pilot build hides "Add set", "Remove" and the superset group; sets already added and logged stay shown; the additions stay proposed.

**Why A:** both are built to his own rules and, as FNS-004 records, tested on both stores and on the Android emulator.

**A in full.** He sees "Add set" under an exercise, up to twelve rows, "Remove" on a row he added while it is empty, and a superset's pair standing together with "Superset", "A1" and "A2". It costs nothing more to build. Later: which rows are the plan's is read from the stored prescription text each time, so a change to how prescriptions are read could read a workout still in progress differently (FNS-004 says so); the superset mark is copied into each session (database schema version 4), so a later change to supersets has to carry sessions that hold the old mark. No privacy, safety, scoring or licence consequence: a set holds weights and reps only.

**Pros of A:** Nothing more to build · Built to his rules and tested on both stores and the Android emulator.

**Cons of A:** Plan rows are re-read from the prescription text, so a later change could read an open workout differently · A later superset change has to carry sessions with the old mark.

**B in full.** He sees what A shows, and the line above the rows and the rows themselves say how many sets he added. It costs a small change to the workout page and its tests, and the golden images drawn again. Later, the prescription line no longer reads as the plan wrote it, which a coach reading it later may not expect. No privacy, safety, scoring or licence consequence.

**Pros of B:** The screen says plainly how many sets he added.

**Cons of B:** Small extra build and redrawn golden images · The prescription line no longer reads as the plan wrote it.

**C in full.** He sees the workout as FNS-004 was approved: the plan's rows, and a superset's two exercises one after the other with nothing joining them. A set he already added and logged in an earlier build is still shown. It costs a switch in the pilot build, and tests that the switch hides both and still shows stored rows. Later, a phone that has already opened a build with schema version 4 keeps that version and its column; hiding the screens does not undo it. Turning both back on is a switch. No privacy, safety, scoring or licence consequence.

**Pros of C:** The pilot shows FNS-004 exactly as approved · Turning it back on is a switch.

**Cons of C:** Phones that opened schema version 4 keep it anyway · He loses add set and supersets in the pilot.

## Answer

**A.** Approve both additions as written.

Proposed by sfcsmithc-afk in [answer 225](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/225). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the work-board rows "Add or remove a set during a workout" and "Supersets are shown grouped together" (Done, with the approval left to him), the eight golden images, and the Atlas item `fns-004-additions`.

Approving this record does not approve the contract by itself. After the answer is merged, an agent changes the two sections of FNS-004 to say what was approved, in a pull request of its own (prompt P18); only the maintainer's merge of that makes them so. The eight golden images are not approved by this record: he looks at them and approves them apart, as the parity skill says. This record does not touch the third proposed addition to FNS-004, the rest alert, which is the record `2026-12-05-adr-0011-and-the-rest-alert-addition`.

## Source

The two sections of `docs/features/workout-logging/feature.md` headed "Proposed addition, written after the approval": "add or remove a set" and "supersets drawn as one group", including their "Limits, stated plainly", from which choice B's two changes are taken; and the two work-board rows. Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `fns-004-additions`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 225](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/225), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
