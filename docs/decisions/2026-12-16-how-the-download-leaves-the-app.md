---
kind: decision
decision_id: 2026-12-16-how-the-download-leaves-the-app
title: What may the app use to hand his downloaded data to the phone's share sheet?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-16, about to build choice A of the open record 2026-12-06-settings-download-my-data ahead of its answer
affects: FNS-015, FNS-003
supersedes: none
atlas_item: c-settings-export-sheet
---

## Question

What may the app use to hand his downloaded data to the phone's share sheet?

Whether Settings has "Download my data" at all is the open record `2026-12-06-settings-download-my-data`. Its choice A ends with the phone's save or share sheet. Flutter has no way of its own to open that sheet, and none of the app's packages opens it. A new package is the maintainer's decision (`AGENTS.md`, working agreement 3). His decision `2026-12-08-d4-packages-s4a-may-add` covers the sign-in and sync work (S4a) only. It does not allow a package for this.

Checked on pub.dev on 2026-12-16: Flutter's own `file_selector` 1.1.0 cannot save a file on Android or iPhone. `share_plus` 13.3.1 opens the share sheet on both; its publisher is Flutter Community (fluttercommunity.dev), not Google or Flutter, and its licence is BSD-3-Clause.

The same sheet is needed by the journal's export (record `2026-12-06-journal-export`) and by sharing a workout (record `2026-12-06-workout-share`), if those are answered with a choice that shares.

- **A.** Add the package `share_plus`, pinned to one version, behind the app's own small interface. Claude's pick.
- **B.** Write and keep up the part that opens the sheet ourselves, in Kotlin for Android and in Swift for iPhone.
- **C.** Put this choice off: nothing is built now, and it is asked again before the pilot starts. His decision Q8, a manual export for the pilot, stands.

**Why A:** it is widely used, both phones are covered by one call, and keeping it behind our own interface means it can be replaced by B later without touching a page.

**A in full.** He taps "Download my data", reads that the file holds private things, and the phone's own sheet opens: Save to Files, AirDrop, Drive, mail. It costs one new package, with those it brings with it, and a file of his data kept in the app's private folder for as long as the sheet needs it, then deleted. Later, the package has to be kept up to date with Flutter. Privacy: the package hands the file to the phone and the phone to the app he picks; on Android it may keep a copy in the app's cache folder, which the slice must clear. The copy the other app takes is out of our hands. No safety or scoring consequence. Licence: BSD-3-Clause, which the app may use with its notice.

**Pros of A:** One call for both phones · Widely used and kept up · The journal's export and sharing a workout can use it too.

**Cons of A:** A package that is not Google's or Flutter's handles the file with his most private data · One more thing to keep up to date.

**B in full.** He sees the same sheet. It costs phone code for each system, with tests on each (how much is not known until the three points below are tried), and the iPhone half can only be built and tested on the Mac. Later, we keep both working when Android and iOS change. Privacy: no one else's code touches the file before the phone does. No safety, scoring or licence consequence.

**Pros of B:** No new package · We decide exactly where the file stands and when it is deleted.

**Cons of B:** Two pieces of phone code to write, test and keep · The app has no phone code of its own today.

**C in full.** He sees no download in Settings for now. It costs nothing now. Later, Q8's export still has to be built before the pilot, and this question is asked again then, with less time to test it. Privacy: no new way for his data to leave the app until then; the phone's own backups go on as they do now. No safety, scoring or licence consequence.

**Pros of C:** Nothing to build or keep yet.

**Cons of C:** Until then he has no copy he can make himself: what comes back on a new phone depends on the phone's own backup, which has not been tested · The pilot's export is built late.

**Not known yet, for A and for B.** The slice has to show these before it is done:

- when the other app has finished reading, so that our copy is not deleted too early;
- that a hand-over that fails is told;
- what happens if the app he picks fails to write its copy. The proposed contract FNS-015 promises that a failed export "leaves nothing half-written where he chose to save it". Once the other app has the file, we may not be able to see or clean that. If so, that promise has to be made smaller, and that would be a decision of its own.

## Answer

Not answered yet.

## Consequences

What waits on it: the Export item of Settings in the Atlas (`c-settings-export-sheet`), the export section of the proposed contract FNS-015, and item 5 of the journal's proposed section in FNS-003. If `2026-12-06-settings-download-my-data` is answered with B, the question still stands for the journal's export, if its record chooses a way that shares.

This record does not decide whether there is a download, what it holds, or where it stands.

## Source

Found by the overnight run of 2026-12-16 before building `claude/settings-download-my-data`: `mobile/pubspec.yaml` on `main` at `620937b` has no package that shares or saves a file. The packages' pages on pub.dev, read on 2026-12-16: `file_selector` (its table of features by platform) and `share_plus`.
