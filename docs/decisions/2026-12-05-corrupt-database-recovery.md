---
kind: decision
decision_id: 2026-12-05-corrupt-database-recovery
title: When the app's database file on his phone is damaged, what is kept and what is he told?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item corrupt-database
affects: FNS-002, FNS-005
supersedes: none
atlas_item: corrupt-database
code: Today-Q1
---

## Question

Everything he saves lives in one database file on his phone: his days, his finished workouts and the one in progress, his journal (on the phone only, decision Q8) and his settings. If that file is damaged, the app finds it at start-up, opens on the Build status page with "Local storage could not be opened. Nothing is saved on this device." and does the same at every start, until the app's data is cleared or it is installed again, which removes the file. What should the app keep, and what should it tell him? These choices are for a file the app finds damaged. A file that is whole but failed to upgrade to a new version is not this question, and is not offered any of them.

- **A.** Ask him first: the page says his saved data could not be opened and offers "Start over"; nothing changes until he taps it, and then the damaged file is set aside on the phone until he deletes it from Settings, and an empty one is made.
- **B.** Ask him first in the same way; when he taps "Start over" the damaged file is deleted and an empty one is made. Claude's pick.
- **C.** Start over by itself: the damaged file is set aside, an empty one is made, and one message tells him what happened.
- **D.** Save what can be read: the app reads whatever can still be read out of the damaged file into a new one, then tells him what was kept and what was lost.

**Why B:** the app waits for his say before it deletes anything, and no copy of his private journal is left in the app's storage; the cost is that nothing in the damaged file can be saved later.

**A in full.** He sees a page that says plainly that his saved data could not be opened, and one button. Until he taps it the app saves nothing, as today; after it he has a working, empty app, and Settings shows the set-aside file with a way to delete it. It costs a small change to the start-up path, the page's words, a Settings entry and tests with a damaged file. Later, a recovery tool could read the set-aside file. Privacy: until he deletes it, a copy of his journal stays on the phone, unencrypted, readable by anything that can read the app's files. The phone's own backup may hold the damaged file too (phone backups stay on, the maintainer's decision of 2026-11-17). Losing his days resets what Today counts.

**Pros of A:** Nothing changes until he taps · A recovery tool could read the file later.

**Cons of A:** A copy of his private data stays in the app until he deletes it.

**B in full.** He sees the same page; the button's words say that what was saved on this phone is deleted. After it he has a working, empty app. It costs a small change and tests, a little less than A. Later, no tool in the app can save anything from the damaged file, even what could still have been read. Privacy: nothing of the damaged file stays in the app's own storage; the phone's own backup may still hold it. Losing his days resets what Today counts. If S4a is built as its proposed contract says, his days and finished workouts on his account come back when he signs in; his journal, his plan and an unfinished workout do not.

**Pros of B:** The app waits for his say · No copy of his journal is left in the app.

**Cons of B:** Nothing in the damaged file can be saved later.

**C in full.** He sees the app open as new, with one message that his saved data could not be opened and was set aside. It costs a small change and a test. Later, a man who did not read the message may think the app wiped his data, and the set-aside copy has the privacy cost of A without a way for him to delete it unless one is built. Losing his days resets what Today counts.

**Pros of C:** No tap needed.

**Cons of C:** He may think the app wiped his data · Keeps A's copy without a way to delete it.

**D in full.** He sees what came back, for example some days and finished workouts, and a list of what did not. It costs much more: reading a damaged file table by table, deciding what is whole enough to keep, and tests with files damaged in many ways. Later, part of a journal entry or a workout can come back as if it were whole, and Today and its counts read whatever days came back and miss the rest. Privacy: his journal is read and written again into the app's file on the phone; the phone's backup may hold older copies.

**Pros of D:** Saves whatever can still be read.

**Cons of D:** Costs much more · Part of an entry can come back as if whole.

## Answer

Not answered yet.

## Consequences

What waits on it: the work-board row "Recover from a corrupt database file" (no prompt yet), the App start screen in the Atlas ("A corrupt database file sends him to Build status at every start, with no way back") and the Atlas item `corrupt-database`.

This record does not decide whether the journal is encrypted (Q8 left it unencrypted), or anything about restoring from his account, which is S4a's and waits on that contract. How the app tells a damaged file from one that failed to upgrade is part of building the answer; a failed upgrade leaves his file as it is.

## Source

The work-board row "Recover from a corrupt database file"; FNS-002 (`docs/features/today-devotional/feature.md`), which says the file is closed and left as it was with no way to recover inside the app; the Flutter code on `main` (`openCheckedAppDatabase` in `mobile/lib/src/storage/native_storage.dart`, `openLocalStoreOrFallback`, and the Build status page in `forged_sent_app.dart`); the S4a contract (FNS-005, proposed) for what would be on his account. The prototype keeps no database file on the phone and has no such case. Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `corrupt-database`.
