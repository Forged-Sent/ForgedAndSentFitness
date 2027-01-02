---
kind: feature-spec
feature_id: FNS-003
status: approved
risk: high
owner: maintainer
source_ref: claude/s2-private-journal
source_sha: 1c1339b25dad47a5760ea7b7eb4ab12fb260c4c4
approved_by: Chad (GitHub Chadillac12), 2026-11-19, https://github.com/Forged-Sent/ForgedAndSentFitness/pull/77#issuecomment-7030503692
test_plan: journal store rules against the Drift and in-memory stores, close and reopen on a real SQLite file, a forced save failure and its retry, schema migration from version 1, the box under the reading, the Journal page and the entry page as widget tests, a privacy test that records every platform message and every printed line, golden images at 390x844 in dark and light, one Android emulator run of write, kill, relaunch
verified_tests: mobile/test/features/journal/journal_entry_test.dart, mobile/test/features/journal/drift_journal_repository_test.dart, mobile/test/features/journal/memory_journal_repository_test.dart, mobile/test/features/journal/write_it_down_test.dart, mobile/test/features/journal/journal_page_test.dart, mobile/test/features/journal/journal_privacy_test.dart, mobile/test/features/journal/journal_golden_test.dart, mobile/test/features/journal/deleted_words_test.dart, mobile/test/features/journal/write_about_workout_test.dart, mobile/integration_test/workout_write_about_test.dart, mobile/test/storage/schema_migration_test.dart, mobile/integration_test/journal_restart_1_write_test.dart, mobile/integration_test/journal_restart_2_verify_test.dart, mobile/integration_test/keyboard_journal_test.dart, mobile/integration_test/journal_edit_restart_1_change_test.dart, mobile/integration_test/journal_edit_restart_2_delete_test.dart, mobile/integration_test/journal_edit_restart_3_gone_test.dart, mobile/integration_test/shell_tabs_test.dart, mobile/integration_test/screens_audit_test.dart, mobile/test/app/largest_text_sizes_test.dart, mobile/test/features/journal/journal_tags_test.dart, mobile/test/features/journal/journal_body_codec_test.dart, mobile/test/features/journal/journal_prayer_page_test.dart
implementation_paths: mobile/lib/src/features/journal, mobile/lib/src/storage/native_storage.dart, mobile/lib/src/storage/app_database.dart, mobile/drift_schemas, mobile/lib/src/design/fs_text_area.dart, mobile/lib/src/app/local_store.dart, mobile/lib/src/app/fs_router.dart, mobile/test/app/largest_text_sizes_test.dart
verification: see the pull request that adds this page for the commands and their output; for the device tests added on 2026-12-09, `mobile/README.md` under "The device tests that walk the built screens" says what each shows and where it ran
---

# Private journal, kept on the device

Build step S2 of the [prototype-to-Flutter review](../../reviews/2026-11-10-prototype-to-flutter/02-BUILD-PLAN.md), built from prompt [P06](../../reviews/2026-11-10-prototype-to-flutter/prompts/P06-S2-private-journal.md). Design: [design.md](design.md). Tasks and evidence: [tasks.md](tasks.md).

This page was drafted by the agent that built the step. **Approved by the maintainer, Chad (GitHub `Chadillac12`), on 2026-11-19**, in [his comment on pull request #77](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/77#issuecomment-7030503692): "I approve FNS-003." The items listed below as unknown and blocked on him stay unknown; his approval is of this page as it is written. It is filed as high risk because the journal is private data.

## Approved user outcome and scope

The decision it rests on is the maintainer's Q8 answer on the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page: "Device-only with manual export for the pilot. But architect for future case of sync and encrypted (Don't design so that this change would be a complete rework)". Prompt P06 sets the scope and the acceptance tests.

**What he sees**

- **Under the day's reading**, after Act and before Amen: "Write it down". It shows the reading's reflection question, a box with the hint "Answer it honestly. Only you can read this.", and "Save to my journal". Under it: "Today's reflection question starts the entry. Private, and never scored." While he is writing in the box with the keyboard open, the page keeps "Save to my journal" in view under the box, above the tab bar, for as long as the box and the button fit on the page together; when what he has written is too long for that, the line he is typing stays in view instead. (A fix of 2026-11-23, after this page was approved: a text field brings only its own line into view, which left the button out of sight below the page's foot: 86 points down on the Android emulator with its own keyboard, and more with a taller one.)
- **After a save:** "Saved to your journal. Only you can read it.", the box is empty again, and a "My journal" button opens the Journal page.
- **The Journal page:** "My journal", his entries newest first. Each shows when it was written ("Today · Devotional", "Today · 7:30 AM", "Yesterday", "Tue, Nov 3") and its first 220 characters. "New entry" starts one. With nothing written it says how to start.
- **An entry:** its date and time, the reflection question if it answers one, his words in a box, "Save changes", "Close", and "Delete this entry", which needs a second tap ("Tap again to delete this entry"). The wording promises no more than the app does: see "Deleted words on disk" below.
- **Ways in:** the Walk tab, which is the journal (the maintainer's decision of 2026-11-17: the journal lives on Walk, as in v254, without the Brothers and Prayers parts until they exist); the "My journal" button after a save; "Open my journal" in Settings; and the pen in Today's header, which opens a new entry. The Walk tab and the page under Today are the same page over the same entries; on Walk it is the tab's first page and has no Back. Settings says: "Private. It is not sent to any server, and it is never scored." It does not say "on this phone only", because the phone's own backups stay on (item 1 below).
- **Writing is optional.** Amen does not look at the box. The devotional can be completed with the box empty, with an unsaved draft in it, or when the journal cannot save at all.

**Out of scope (prompt P06):** prayer tabs, tags, search, export, sync, sharing. Also not built: "On this day", the saved card with its shortcuts, the pen on the four placeholder tabs and on Walk.

## Authorization, privacy and data ownership

- **Owner.** An entry belongs to one owner. Before sign-in the owner is the local profile (decision Q10). Each owner has his own database file, and the store also refuses a read or a change that names another owner.
- **Where it is kept (Q8).** The app keeps it in his SQLite file in the app's private folder on the phone and puts it nowhere else. Not encrypted. Nothing is sent to a project server, and there is no account to send it to yet. The phone's own backup, where he has it on, copies that file with the rest of the app's data: see item 1 below.
- **Never shared, scored or logged.** Journal text is not part of any shared document, score, log line or analytics event. Nothing in the journal feature imports Firebase; the Firebase connector imports nothing from the app. No scoring exists yet; Today's rules and stores do not read the journal. Printing an entry or a change shows its length, not its words.
- **Delete.** Deleting empties the entry's text and its question in the database row and marks the row deleted. The row stays, empty, for a later sync.
- **Web preview.** Nothing is saved, and every journal screen says "Nothing you write here is saved." After a save the box under the reading says "Added to your journal for now. It is not kept when the app closes.", not "Saved".

**Decided by the maintainer on 2026-11-17** (while approving an earlier plan for this step, on the Windows workstation): the phone's own backups stay on, and "device-only" means never on our servers and never in scoring; sign-out is decided in step S4. Item 1 below is therefore answered and kept here for the facts. Item 3 was decided on 2026-12-26. Items 2 and 4 were open when this page was approved; the section below says what has been decided since.

**Unknown when this page was approved, and not part of that approval.** Items 1 and 3 have been answered since; items 2 and 4 are not settled on this page:

1. **Phone backups: answered, they stay on.** Checked on 2026-11-19 in the host projects and the `path_provider` source, not by making and restoring a backup. Android: the manifest sets no `android:allowBackup`, `fullBackupContent` or `dataExtractionRules`, and the database is under `getFilesDir()`, which Auto Backup includes; with his phone's backup on, the file goes to his Google account and travels in a device-to-device transfer. iOS: the file is in `Library/Application Support`, which iCloud Backup and a computer backup include, and nothing sets the exclude-from-backup flag. So a man's journal, not encrypted by the app, can be in his own Google or iCloud backup. The other choices were to turn backups off for the app (which also stops Today's completions being restored on a new phone) or to exclude only the database. Not changed in this step.
2. **Sign-out.** Q8's question also asked whether the journal is kept after sign-out. The answer does not say. There is no sign-in yet (step S4), so nothing is built either way.
3. **Deleted words on disk.** SQLite does not overwrite freed space by default, so the bytes of a deleted entry may remain in the file until that space is reused. `PRAGMA secure_delete` would overwrite them, at some cost on every delete. **Decided on 2026-12-26, choice A** (record `2026-12-06-journal-deleted-words`): they are overwritten. See item 6 of the section below.
4. **Export.** Q8 names a manual export for the pilot. P06 leaves export out of this step; nothing schedules it yet.

## Failure, offline and migration behavior

- **Everything is local**, so there is no offline case: the journal works the same with no network.
- **The database refuses a change:** the store reports a failure that carries nothing. The database's own error, which can quote his words, is dropped inside the store and never reaches a screen, a log or a crash report.
- **A save fails:** his text stays in the box, the screen says "That did not save. Your entry is still here. Try again.", and nothing is stored. It never says "Saved".
- **Retry:** a new entry gets its id and its time at the first save attempt and keeps both through every retry. A retry can only write that same entry. This holds also when the first attempt was in fact stored and only its answer was lost.
- **He changed the entry in his journal while its draft was still in the box.** This can happen only after a save that was stored without its answer coming back: the box still holds the draft, and the entry is in his journal. If he changes the entry there and then saves different words from the box, the box's older draft does not replace his edit. Nothing is written; the box keeps his words and says "Not saved yet. This entry was changed or deleted in your journal. Save again to keep these words as a new entry." (the maintainer's wording, 2026-11-19). The next save does that. Saving the very same words again changes nothing, the edit stands, and the box says "Saved": those words were saved, and he changed them himself (the maintainer's decision, 2026-11-19).
- **He deleted the entry in his journal while its draft was still in the box.** The same beginning, and then he deletes the entry. Saving from the box, the same words or others, never says "Saved": the box keeps his words, says the same sentence, and the next save writes them as a new entry.
- **The same entry open twice.** The Walk tab and Today each keep their own pages, so one entry can be open on both. A save from the entry page names the revision its box was filled from and the changes that page has itself sent. If the entry was changed somewhere else since, nothing is written: the page keeps what he typed, says the same sentence, and goes on as a new entry, so the next save keeps both. A save of that page's own that was stored without its answer is not "somewhere else".
- **Discard:** after a failed save under the reading, "Discard draft and start a different entry" (second tap: "Tap again to discard this draft") empties the box; what he writes next is a different entry.
- **Saving on its way:** the button says "Saving…" and takes no second tap. On the entry page he also cannot leave until the save or the delete has answered: Close, Back in the page's bar, Android's back and a tap on the tab he is already on all wait, so a failure still finds his words on screen and tells him. (The tab tap was added after this page was approved, at the maintainer's direction of 2026-11-19: without it that tap returned the tab to its first page and closed the entry page.) Going to another tab is not stopped: each tab keeps its own pages, so the entry page is as he left it when he comes back.
- **Empty:** "Write something first." Nothing is stored.
- **Length:** the box stops at 4000, counted as the prototype counts (UTF-16 code units, so an emoji is two or more), and never cuts a character in half.
- **Midnight while writing:** the entry answers the question he began with, and is filed under the date he saved it.
- **A delete fails:** "That did not delete. Your entry is still here. Try again." and it asks again before it deletes.
- **Day boundary (Q9):** an entry is filed under the phone's local date at its first save attempt.
- **An entry that is gone** (opened by an old link, or deleted on the other tab while it was open here with nothing of his typed over it): "This entry is no longer in your journal."
- **An entry deleted on the other tab while he was changing it here.** The box and what he typed stay. The page says the same sentence as for a refused save and goes on as a new entry, so the next save keeps his words. A box he had emptied, or had not changed, holds nothing of his to keep, and the page says the entry is gone. (Added after this page was approved, at the maintainer's direction of 2026-11-19: before it, what he had typed was gone.)
- **A row stored in a form this build cannot read** (written by a later build): the journal shows "Your journal could not be read." It does not show garbage, and the error names the format, never the contents.
- **Migration:** the database goes from schema version 1 to 2. A phone that ran step S1 keeps its completions and settings and gains the journal tables. Each version's schema is frozen in `mobile/drift_schemas/`, and a test checks that the upgraded file has exactly the frozen version 2. A build from before this step cannot open a version 2 file and leaves it untouched.
- **Leaving an entry without saving** keeps nothing, as closing the prototype's dialog does. A draft under the reading is kept while the app is open, and is gone when the app is closed.
- **Accessibility:** the boxes have a spoken name; the result of a save is a live region; nothing overflows at 1.3 and 2.0 times the text size on a 320 by 568 screen.

## Evidence and traceability

- **Prototype source:** `index.html` on `main` at `1c1339b`: `jrDraftId`, `jrWrite`, `jrSave`, `jrAction` (lines 10344 to 10404), the box under the reading (`#jr-devo`, line 2177, wired at line 10538), `openJournal` (line 10418) and `drawJournalPage` (line 10548). Journey J3 in the review's [architecture page](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md).
- **ADR:** [ADR-0005](../../architecture/ADR-0005-flutter-client-stack.md), with its section "Added in build step S2".
- **Checks actually run, and those not run:** in [tasks.md](tasks.md) and in the pull request description.

## Design and task files

- [design.md](design.md)
- [tasks.md](tasks.md)

## Built after the approval: the hint at the largest text sizes

**This section is not part of what the maintainer approved on 2026-11-19.** It says what was built on his decision of 2026-12-10 (Workout-Q21, record [`2026-12-09-text-that-does-not-fit-at-the-largest-sizes`](../../decisions/2026-12-09-text-that-does-not-fit-at-the-largest-sizes.md), choice A), in the pull request that records that decision; the record is decided only once he merges it. None of this page's approved words is changed. Its promise that nothing overflows is for 1.3 and 2.0 times the text size on a 320 by 568 screen; an iPhone goes to 3.12 times.

**What he sees.** Under the day's reading the empty box showed its hint cut at three lines at 3.12 times: "Answer it honestly. Only you can read …" on an iPhone 17 and "… Only you can rea…" on an iPhone SE, so the promise that only he can read it was cut. The hint now takes the lines it needs, as many as the box itself may grow to, and the empty box holds them. At the default size the hint never needed more than its three lines, so nothing changes there. The entry page uses the same box (`FsTextArea`), so its hint follows the same rule; no test of its own checks it there.

**Tests** (`mobile/test/app/largest_text_sizes_test.dart`, group 1): every word of the hint drawn, inside the box, at 3.12 times on 402 by 874 and on 375 by 667, where before the fix the words drawn ended at "read" and at "rea"; at the default size on 390 by 844, 402 by 874 and 375 by 667 the hint is whole in no more than three lines.

**Not verified:** a phone; Android; the golden images, compared on Windows only (no image file changed); a hint longer than the box's twelve lines, which no screen has.

## Built after the approval: "Write about this workout"

**This section is not part of what the maintainer approved on 2026-11-19.** It says what was built on his decision of 2026-12-26 (Journal-Q8, record [`2026-12-06-journal-write-about-a-workout`](../../decisions/2026-12-06-journal-write-about-a-workout.md), choice A). None of this page's approved words is changed.

**What he sees.** At the foot of a finished workout's summary there is one button, "Write about this workout". It opens the entry page, empty, with the workout's date and title as the question line: "Workout, Mon, Nov 9: Full Body A: Back Squat". Nothing is stored until he saves. After a save he is back on the summary, and under the button it says "Saved to your journal. Only you can read it.", the approved line of the box under the reading (in the web preview, "Added to your journal for now. It is not kept when the app closes."). The line stands only while the entry is in his journal, and is said once: it goes when he leaves the summary. Close and Back return to the summary and store nothing. An entry he has begun is still there when he comes back from another tab, by the Train tab or by the Workout box on Today; a save that is stored while he is on another tab leaves him where he is. He can write as many as he likes; each is its own entry. In the journal the line above such an entry reads "Today · Workout", as "Today · Devotional" does for the reading.

**It is an ordinary private entry.** Everything on this page holds for it: where it is kept, the failed save that keeps his words, the retry that never makes a second entry, changing it, and the delete that empties its words and its question.

**What passes between the two.** To the journal: the workout's date and title, copied on the phone at the tap, and nothing else of the workout, not even its id. Back to the workout: nothing of the entry. The summary holds the entry's id while the line is on screen, to ask the journal whether the entry is still there, and never stores it. The date and title travel beside the page's address and never in it; the address holds the date alone, as the workout page's own does.

**What is stored.** A third value of the existing `source` column, `workout`, and the question in the existing `prompt` column. No schema change and no migration. A build from before this change does not know the value: its journal would say "Your journal could not be read." and change nothing. Do not ship an older build over this one.

**Where he lands after a save is an open question:** record `2026-12-30-journal-after-a-save-from-a-workout`. What is built is its choice A, the summary with the approved "Saved" line; the landing is not approved until the record is answered.

**Two details the record does not say, built the plainest way and easy to change:** the words "Today · Workout" in the list (the prototype's line names the workout there); and the title as the plan writes it, with the day's main lift ("Full Body A: Back Squat"), where the record's example stops at "Full Body A".

**Tests** (`mobile/test/features/journal/write_about_workout_test.dart`): the entry's source, question, owner, day and words, and the workout and the day's boxes the same before and after a save, a change and a delete; Close and both Backs; two entries; a failed save and its retry; another tab and back with half an entry typed, by the tab and by Today's Workout box; a slow save answered while he is on Today; the address opened alone; every message to the phone and every printed line searched for his words and the title; the preview's wording; twice the text size and a screen reader, which found the button joined to the heading above it, now fixed. Both stores keep and return every source. On a device: `mobile/integration_test/workout_write_about_test.dart`.

**Not verified:** a phone (an emulator is not one); iOS; a screen reader on a device; the four golden images, which are new and which the maintainer has not looked at.

## Proposed addition, written after the approval: the rest of the journal

**This section is not part of what the maintainer approved on 2026-11-19, and items 1, 6 and 8 are now implemented.** It was drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as his decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. It covers the Atlas item `c-journal`, the parts of the prototype's journal that S2 left out (prompt P06 put tags, prayer tabs, search, export, sync and sharing out of scope). It is **proposed** until he approves it, and each open question is decided only by its record. It changes nothing approved above; the [design](design.md) and [tasks](tasks.md) pages carry its proposed parts too.

**Already decided, or proposed elsewhere, and not asked again here**

- **Q8:** on the phone for the pilot, with a manual export, designed so that sync and encryption can come later. **Phone backups** stay on (answered 2026-11-17, item 1 above). **Sign-out** keeps his file and erasing is a separate action (record `2026-11-19-s4a-sign-out-keeps-file-and-separate-erase`, for the proposed S4a contract FNS-005).
- **Private and never scored:** the journal, its tags and its prayers never appear in a group read, a score, a log line or an analytics event (`AGENTS.md`, above).
- **Archived, and in no proposal here** (D3a of 2026-11-30): sharing an entry with a Paul, and the legacy log.
- **The pen on the placeholder tabs and on Walk** is the help contract FNS-010 (proposed).
- **Asking his brothers to pray** for something is Rally's and S4b's, not the journal's: a prayer in his journal is never sent anywhere.

**What he sees, as proposed.** The seven linked choices were decided on 2026-12-26. The remaining implementation and review of the full section are separate.

1. **Tags and prayer lists.** Implemented under [Journal-Q7 A](../../decisions/2026-12-06-journal-tags-and-prayers.md). In a new or existing entry, choose any of Workout, Win, Struggle, Family, Work, Grateful, Prayer and God showed me. No tag is automatic. The Journal opens on Entries. Tag filtering is available only on the Walk tab. When a tag narrows the Entries list there, choose it to see matching entries in their usual order. Clear filter restores all entries. The filter stays on the device in memory, clears on a change of store and leaves both prayer lists complete. Choose Praying for to see unanswered prayers. Tap Mark answered to move one to Answered with today's local date. Reopen moves it back. The confirmation offers Open prayer for the moved entry while it is current. Closing that entry without editing leaves Undo available. Undo reverses either action, including restoring the original answer date. Editing the words preserves tags and the date. Removing Prayer clears the date, even if that tag is added again. Deleting the entry clears its content in the same transaction. A failed save preserves the draft. A stale change cannot replace a newer edit.
2. **Search.** Proposed: a search box on the Journal page that finds his entries by their words and their question, and by their selected tags, newest first; it reads the entries the page already holds, on the phone, and keeps no index of words in the file, so a later encryption leaves nothing readable behind. The box asks the keyboard not to learn from what he types, as the journal's box does (iOS has no such setting). With nothing found it says so.
3. **"On this day."** Choice A in `2026-12-06-journal-on-this-day` calls for a date and "Read it" on the Journal page only. Keep his words hidden until he taps. Never show deleted entries, reminders on Today or notifications for this feature.
4. **The saved card and its shortcuts.** Whether a save from the pen or "New entry" shows a saved card with "Write another", "My journal" and "Done" in place of the approved landing on the Journal page: decided on 2026-12-26 by record `2026-12-06-journal-after-a-save`, and not built. The box under the reading keeps its own approved line in every choice.
5. **Export.** Choice A in `2026-12-06-journal-export` calls for one text file from "Export my journal", oldest entry first, with the date, time, question, tags and words. Warn that the file is unprotected before opening the phone share sheet. Export requires his tap and excludes deleted entries.
6. **Deleted words on disk.** Implemented on native storage. Decided 2026-12-26 (record [`2026-12-06-journal-deleted-words`](../../decisions/2026-12-06-journal-deleted-words.md), choice A): "Yes, as far as the app can reach". He sees nothing new, and the delete line says no more than before.
   - **When he deletes an entry**, SQLite overwrites the space the transaction frees, including the entry and question text. The same applies to space freed by edits. A delete that cannot be stored keeps the entry intact and tells him.
   - **Space freed by an earlier build** may contain words from an older version of a current entry as well as words from entries already deleted. A one-time rewrite clears these copies. The app tries at startup and retries after a committed journal delete or its replay until it records success. If the file is busy or space runs out, a stored delete stays stored. Older copies may remain until a later attempt succeeds. The journal stays usable. There is no telemetry or claim of complete device erasure.
   - **One part of the record is not needed, and not built: emptying the write-ahead file after a delete.** The record took it that the app's database keeps one. It does not: SQLite is in its ordinary mode, where a change that is being stored keeps what was there before in a file beside the database and deletes that file as it is stored. The legacy rewrite above has its own retry marker. It is independent of any write-ahead checkpoint. A test fails if a later build turns a write-ahead file on, because that build has to add the step.
   - **Limits of deletion.** The app cannot erase an earlier backup, an export or underlying flash copies. [SQLite removes temporary files](https://www.sqlite.org/tempfiles.html) such as the rollback journal in DELETE mode. Removing those files does not guarantee that their old storage blocks are overwritten. Tests cover the files left in the app directory.
7. **The Sabbath self-check, "Be watchful".** Choice B in `2026-12-06-journal-sabbath-self-check` calls for a card on the weekly rest day of his stored plan. Save the three answers together as one private entry. Show the exact text before he chooses to share his saved answers through the phone share sheet. The guard question keeps no count.
8. **"Write about this workout."** Decided on 2026-12-26, choice A, and built: see the section "Built after the approval: 'Write about this workout'" above (record `2026-12-06-journal-write-about-a-workout`).

**Authorization, privacy and data**

- **Owner and place:** as above. Everything here is his, on his phone, in his own database file.
- **What is new in the store.** Words, selected tags and any answer date go through one body codec. Existing rows keep their original format until saved again. No new table or column is needed. Search and “On this day” can read existing entries.
- **Where it can go:** the app sends nothing of the journal to any server. The phone's own backups, which stay on (item 1 above), copy his database file with the rest of the app's data, as approved. Beyond that, only what he sends himself: an export he makes (record `2026-12-06-journal-export`), or, under choice B of the self-check record, his answers through the phone's share sheet.
- **Negative tests, proposed:** no tag, prayer, answered date, prayer flag or search term reaches a log line, a platform message other than the keyboard's, or anything outside the journal's tables (the S2 privacy test extended), except the one payload of an export or share he has just confirmed; after a cancelled or failed export, or a process killed during one, no copy of the file is left by the next launch; the search box and the self-check's boxes ask the keyboard not to learn, like the journal's box; a deleted entry, and its tags and answered date, are in no export, no search result and no "On this day"; a delete clears tags and the answered date with the words; the store refuses tags or an answered date for another owner's entry.

**Failure and offline.** All local, as above. When an entry save with tags fails, the editor keeps the draft and says "That did not save. Your entry is still here. Try again." When Mark answered, Reopen or Undo cannot be confirmed, the Journal says "Could not confirm the prayer update. Try again." The update may already be stored. Retry prayer update resends the same change so a committed update is applied only once. An export that cannot be written says so and leaves nothing half written behind.

Items 1, 6 and 8 are built. Windows tests examined real SQLite files for item 6. Item 8 lists its checks separately. **Not verified for items 1 and 6** are physical Android and iPhone behavior and spoken screen reader output.
