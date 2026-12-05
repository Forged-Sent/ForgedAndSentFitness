---
kind: decision
decision_id: 2026-12-05-corrupt-database-recovery
title: When the app's database file on his phone cannot be opened, what is kept and what is he told?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item corrupt-database
affects: FNS-002, FNS-005
supersedes: none
atlas_item: corrupt-database
---

## Question

Everything he saves lives in one database file on his phone: his days, his finished workouts and the one in progress, his journal (on the phone only, decision Q8) and his settings. If that file is damaged, the app finds it at start-up, opens on the Build status page with "Local storage could not be opened. Nothing is saved on this device." and does the same at every start, until the app's data is cleared or it is installed again, which removes the file. What should the app keep, and what should it tell him?

- **A.** Ask him first: the page says his saved data could not be opened and offers "Start over"; nothing is moved until he taps it, and then the damaged file is set aside and an empty one is made. Claude's pick.
- **B.** Start over by itself: the damaged file is set aside, an empty one is made, and one message tells him what happened.
- **C.** Save what can be read: the app reads whatever can still be read out of the damaged file into a new one, then tells him what was kept and what was lost.

**Why A:** nothing he wrote is moved or lost without his say, and it costs about the same as B.

**A in full.** He sees a page that says plainly that his saved data could not be opened, and one button. Until he taps it the app does not save anything, as today; after it he has a working, empty app. It costs a small change to the start-up path, the page's words and a test with a damaged file. Later, a set-aside file keeps a copy of his private journal, readable on the phone and not encrypted, until something deletes it: when that happens is part of building it. The phone's own backup may hold the damaged file too (phone backups stay on, the maintainer's decision of 2026-11-17). Once S4a is built, his days and finished workouts on his account can come back after he signs in; his journal, his plan and an unfinished workout do not (proposed S4a contract). Losing his days resets what Today counts.

**B in full.** He sees the app open as new, with one message that his saved data could not be opened and was set aside. It costs a small change and a test. Later, the same set-aside copy as A, and a man who did not read the message may think his data was wiped by the app. Same privacy and backup consequences as A.

**C in full.** He sees what came back, for example his days and finished workouts, and a list of what did not. It costs much more: reading a damaged file table by table, deciding what is whole enough to keep, and tests with files damaged in many ways. Later, a part of a journal entry or a workout can come back as if it were whole. Privacy: his journal is read and copied again, still on the phone only.

## Answer

Not answered yet.

## Consequences

What waits on it: the work-board row "Recover from a corrupt database file" (no prompt yet), the App start screen in the Atlas ("A corrupt database file sends him to Build status at every start, with no way back") and the Atlas item `corrupt-database`.

This record does not decide when a set-aside file is deleted, whether the journal is encrypted (Q8 left it unencrypted), or anything about restoring from his account, which is S4a's and waits on that contract. It does not apply to a failed upgrade of the file's schema, which takes the same path today; building it should say whether it does.

## Source

The work-board row "Recover from a corrupt database file"; FNS-002 (`docs/features/today-devotional/feature.md`), which says the file is closed and left as it was with no way to recover inside the app; the Flutter code on `main` (`openCheckedAppDatabase` in `mobile/lib/src/storage/native_storage.dart`, `openLocalStoreOrFallback`, and the Build status page in `forged_sent_app.dart`); the S4a contract (FNS-005, proposed) for what would be on his account. The prototype keeps no database file on the phone and has no such case. Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `corrupt-database`.
