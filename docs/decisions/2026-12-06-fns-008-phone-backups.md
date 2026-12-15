---
kind: decision
decision_id: 2026-12-06-fns-008-phone-backups
title: Do check-in answers and Stop Pain taps go into the phone's own backup?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-008
supersedes: none
code: Check-in-Q9
---

## Question

FNS-008 (check-in and pain, proposed in pull request #109) keeps each check-in and each Stop Pain tap on the phone, in tables of their own in his database file, apart from the workout tables, so that the workout sync proposed in S4a can never carry them. The phone's own backup copies the whole database file: for the journal the maintainer decided on 2026-11-17 to leave phone backups on (FNS-003). For the screening answers of plan setup, the same question is open (record `2026-11-24-fns-007-item-12-backups-sign-out-export`). Do check-in answers and Stop Pain taps go into the phone's own backup?

- **A.** Yes, with the rest of his database file, as the journal does, so a restored phone has them.
- **B.** No: they are kept in a file of their own that the phone does not back up, so they never leave this phone.
- **C.** The same answer as the screening answers get in record 2026-11-24-fns-007-item-12-backups-sign-out-export, so all health answers on the phone follow one rule. Claude's pick.

**Why C:** check-in answers and screening answers are the same kind of health-related data on the same phone, and one rule is easier for him to understand and for the build to keep.

**A in full.** Nothing changes for him; on a new phone restored from a backup his check-ins are there. It costs nothing beyond FNS-008 as drafted. Later, the answers are in whatever cloud the phone backs up to, under the phone maker's protection and not the app's. Privacy: health-related answers leave the phone inside the backup, as the journal does. No safety, scoring or licence consequence.

**Pros of A:** Costs nothing; a restored phone keeps his check-ins.

**Cons of A:** Health answers leave the phone inside the backup.

**B in full.** On a new phone his past check-ins are gone, and the lighter-session rule starts again from nothing. It costs a second database file with its own migration and tests, the platform settings that keep it out of the backup, and a check on Android and iOS that a backup and restore leaves it out. Later, two files to keep in step, and the drop-in-reps rule reads from both. Privacy: the strongest; the answers never leave the phone. No safety, scoring or licence consequence.

**Pros of B:** Check-ins never leave this phone.

**Cons of B:** Lost on a new phone · A second database file to build and keep in step.

**C in full.** He sees what A or B gives, whichever the screening record chooses. It costs nothing until that record is answered, then A or B. Later, a change of rule for one changes both. Privacy as the chosen one. No safety, scoring or licence consequence.

**Pros of C:** One rule for all health answers, easier to understand.

**Cons of C:** Waits on the screening record's answer.

## Answer

Not answered yet.

## Consequences

What waits on it: where FNS-008 keeps its two kinds of record on the phone, and so its schema and migration. That they stay on the phone and out of every group read and every sync does not wait on it.

This record does not approve FNS-008 and does not answer the screening record it names.

## Source

FNS-008's design (`docs/features/session-check-in-and-pain/design.md`, What is stored) and FNS-003's requirements (`docs/features/private-journal/requirements.md`) for the journal's backups. Found by the review tool's review of the update of pull request #109 on 2026-12-06. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
