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
verified_tests: mobile/test/features/journal/journal_entry_test.dart, mobile/test/features/journal/drift_journal_repository_test.dart, mobile/test/features/journal/memory_journal_repository_test.dart, mobile/test/features/journal/write_it_down_test.dart, mobile/test/features/journal/journal_page_test.dart, mobile/test/features/journal/on_this_day_test.dart, mobile/test/features/journal/saved_card_test.dart, mobile/test/features/journal/self_check_test.dart, mobile/test/features/journal/journal_features_together_test.dart, mobile/test/features/journal/journal_privacy_test.dart, mobile/test/features/journal/journal_golden_test.dart, mobile/test/storage/schema_migration_test.dart, mobile/integration_test/journal_restart_1_write_test.dart, mobile/integration_test/journal_restart_2_verify_test.dart, mobile/integration_test/keyboard_journal_test.dart, mobile/integration_test/journal_edit_restart_1_change_test.dart, mobile/integration_test/journal_edit_restart_2_delete_test.dart, mobile/integration_test/journal_edit_restart_3_gone_test.dart, mobile/integration_test/shell_tabs_test.dart, mobile/integration_test/screens_audit_test.dart, mobile/test/app/largest_text_sizes_test.dart
implementation_paths: mobile/lib/src/features/journal, mobile/lib/src/storage/app_database.dart, mobile/drift_schemas, mobile/lib/src/design/fs_text_area.dart, mobile/lib/src/app/local_store.dart, mobile/lib/src/app/fs_router.dart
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
- **Ways in:** the Walk tab, which is the journal (the maintainer's decision of 2026-11-17: the journal lives on Walk, as in v254, without the Brothers and Prayers parts until they exist); the "My journal" button after a save; "Open my journal" in Settings; and the pen in Today's header, which opens a new entry. The Walk tab and the page under Today are the same page over the same entries; on Walk it is the tab's first page and has no Back. Settings says: "Private. It is not sent to any server, and it is never scored." It does not say "on this phone only", because of the open backup question below.
- **Writing is optional.** Amen does not look at the box. The devotional can be completed with the box empty, with an unsaved draft in it, or when the journal cannot save at all.

**Out of scope (prompt P06):** prayer tabs, tags, search, export, sync, sharing. Also not built: "On this day", the saved card with its shortcuts, the pen on the four placeholder tabs and on Walk.

## Authorization, privacy and data ownership

- **Owner.** An entry belongs to one owner. Before sign-in the owner is the local profile (decision Q10). Each owner has his own database file, and the store also refuses a read or a change that names another owner.
- **Where it is kept (Q8).** The app keeps it in his SQLite file in the app's private folder on the phone and puts it nowhere else. Not encrypted. Nothing is sent to a project server, and there is no account to send it to yet. The phone's own backup, where he has it on, copies that file with the rest of the app's data: see item 1 below.
- **Never shared, scored or logged.** Journal text is not part of any shared document, score, log line or analytics event. Nothing in the journal feature imports Firebase; the Firebase connector imports nothing from the app. No scoring exists yet; Today's rules and stores do not read the journal. Printing an entry or a change shows its length, not its words.
- **Delete.** Deleting empties the entry's text and its question in the database row and marks the row deleted. The row stays, empty, for a later sync.
- **Web preview.** Nothing is saved, and every journal screen says "Nothing you write here is saved." After a save the box under the reading says "Added to your journal for now. It is not kept when the app closes.", not "Saved".

**Decided by the maintainer on 2026-11-17** (while approving an earlier plan for this step, on the Windows workstation): the phone's own backups stay on, and "device-only" means never on our servers and never in scoring; sign-out is decided in step S4. Item 1 below is therefore answered and kept here for the facts; items 2 to 4 are open.

**Unknown, so not approved. BLOCKED on the maintainer:**

1. **Phone backups: answered, they stay on.** Checked on 2026-11-19 in the host projects and the `path_provider` source, not by making and restoring a backup. Android: the manifest sets no `android:allowBackup`, `fullBackupContent` or `dataExtractionRules`, and the database is under `getFilesDir()`, which Auto Backup includes; with his phone's backup on, the file goes to his Google account and travels in a device-to-device transfer. iOS: the file is in `Library/Application Support`, which iCloud Backup and a computer backup include, and nothing sets the exclude-from-backup flag. So a man's journal, not encrypted by the app, can be in his own Google or iCloud backup. The other choices were to turn backups off for the app (which also stops Today's completions being restored on a new phone) or to exclude only the database. Not changed in this step.
2. **Sign-out.** Q8's question also asked whether the journal is kept after sign-out. The answer does not say. There is no sign-in yet (step S4), so nothing is built either way.
3. **Deleted words on disk.** SQLite does not overwrite freed space by default, so the bytes of a deleted entry may remain in the file until that space is reused. `PRAGMA secure_delete` would overwrite them, at some cost on every delete. Not decided.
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

## Built ahead of a decision: "On this day"

**The three sections below are one pull request,** because all three change the journal's pages. Together: on his Sabbath "Be watchful" stands first and "On this day" under it; the self-check keeps its own way of saying it is saved, on its card, and shows no saved card; a self-check he wrote a year ago is named by "On this day" like any entry, by its date and none of its words. `journal_features_together_test.dart` holds this.

**Not approved, and not decided.** Built on 2026-12-15 on Claude's pick, choice A, of the open record [`2026-12-06-journal-on-this-day`](../../decisions/2026-12-06-journal-on-this-day.md), because the maintainer asked for features to be built ahead as drafts. The record stays open. The pull request that adds this section holds three features and may merge only after he decides the record of each with choice A; another answer changes or removes what this section says.

**What he sees.** When he wrote an entry one year ago today or, with none, one month ago today, a card above the list on the Journal page says "On this day, one year ago, Nov 10, 2025", with "Read it", which opens the entry. The card shows none of his words, drawn or to a screen reader. The entry's own row in the list shows its start as every row does.

**The rules:**

- On the Journal page only, from Today or on the Walk tab: never on Today, in a notification or anywhere else, and never a deleted entry.
- The same day of the month. A day the month or the year before did not have, as the 31st after a month of thirty days or February 29, brings nothing back rather than another day's entry. Of several entries that day, the one with the latest time, as the list orders them.
- It is found among the entries the page already holds. Nothing is stored, logged or sent. There is no setting to turn it off; the record leaves that for later.

**Tests:** `on_this_day_test.dart` (month ends, February 29, January, a deleted entry, midnight, no words in the card, the largest text size). Device test: `journal_on_this_day_restart_1_write_test.dart`, `journal_on_this_day_restart_2_year_later_test.dart`; the pull request says where they ran. No schema change. **Not verified:** a real phone; Android; a screen reader on a device; golden images (none shows the card).

## Built ahead of a decision: the saved card

**Not approved, and not decided.** Built on 2026-12-15 on Claude's pick, choice A, of the open record [`2026-12-06-journal-after-a-save`](../../decisions/2026-12-06-journal-after-a-save.md), because the maintainer asked for features to be built ahead as drafts. The record stays open. The pull request that adds this section holds three features and may merge only after he decides the record of each with choice A; another answer changes or removes what this section says. It changes an approved step above: today a save from the pen or from "New entry" goes to the Journal page. The approved words are not edited; with choice A they are, with prompt P18.

**What he sees.** After he saves a new entry from the pen or from "New entry", a card in place of the box: "Saved to your journal.", the start of what he wrote (as much as the list shows, 220 characters), and "Only you can read it." Under it:

- **Done** goes back to the page he came from: Today from its pen, the Journal page from "New entry".
- **Write another** gives an empty box, and what he writes there is an entry of its own.
- **My journal** goes to the Journal page, with the entry at its top. "‹ Back" and Android back do the same.

**What stays as approved:** the box under the reading and its own line; an entry he changes, which goes back to the Journal page with no card; a save that fails, which keeps his words in the box; and, where nothing is kept after the app closes, a line that does not say "Saved". The prototype's line about Praying for waits on record `2026-12-06-journal-tags-and-prayers`.

**Privacy:** the card shows his own words on his own phone and sends them nowhere. A screen reader is told that the entry is saved; his words are read only when he moves to them. The card takes the words from the journal itself, so an entry he changed on the other tab shows as it is now, and one he deleted there shows nothing of it.

**Tests:** `saved_card_test.dart`, and the privacy test in `journal_privacy_test.dart` now goes through the card. Device test: `journal_saved_card_restart_1_save_test.dart`, `journal_saved_card_restart_2_verify_test.dart`; the pull request says where they ran. No schema change. **Not verified:** a real phone; Android; a screen reader on a device; golden images (none shows the card).

## Built ahead of a decision: the Sabbath self-check

**Not approved, and not decided.** Built on 2026-12-15 on Claude's pick, choice A, of the open record [`2026-12-06-journal-sabbath-self-check`](../../decisions/2026-12-06-journal-sabbath-self-check.md), because the maintainer asked for features to be built ahead as drafts. The record stays open. The pull request that adds this section holds three features and may merge only after he decides the record of each with choice A; another answer changes or removes what this section says.

**What he sees.** On his Sabbath a card "Be watchful" stands at the top of the Journal page, under Today and on the Walk tab. "Start" opens a page with three questions and a box under each: "Where was I weak this week?", "What is pulling at me?" and "Where did I see God?". Under them "Guard yourself this week" asks where he needs a hedge. "Save privately" makes one entry in his journal, and the card then says "Done today. Saved to your journal."

**The rules:**

- **His Sabbath** is the weekly rest day of his stored plan (FNS-004), from the plan's start to its end. A man with no plan yet sees no card, and looking makes him none. The optional fourth day while it is off is not his Sabbath.
- **The entry** holds each question he answered with his answer under it. One answer is enough; a question left empty is left out; with none, nothing is saved. It is an ordinary entry: he opens, changes and deletes it like any other. If he deletes it that day, the card is there to start again. It is stored as [design.md](design.md) proposed: source `watch`, question "Sabbath self-check", in columns that were already there. The source is how the card knows it is done, whatever he changes in the entry since. A build older than this one does not know that source and cannot read a journal that holds one.
- **Each box takes 1,200 characters**, so three full answers with their questions always fit in one entry (4,000).
- **Open on both tabs**, the second to save is told that one is saved already, keeps his answers, and can save them as well. Where the journal cannot be read to look, nothing is saved, his answers stay and he can try again. Two saves made in the very same moment on both tabs can still both be stored. Answers begun before midnight stay, and the entry is of the day he first taps Save; boxes he never touched go. The page opened by its address on another day, or once today's is done, offers no boxes.
- **The guard line only asks.** It counts nothing: the app stores nothing about his body.
- **Private:** no share button, no score, no log line. The boxes ask the keyboard not to learn from what he types (iOS has no such setting). Leaving without saving keeps nothing, as on the entry page; a save that fails keeps his answers.
- No tag is added: tags wait on record `2026-12-06-journal-tags-and-prayers`. No verse is shown; the record leaves that to be asked.

**Tests:** `self_check_test.dart` (the day it shows, the entry, retries, deletion, the keyboard, the largest text size). Device test: `sabbath_self_check_restart_1_answer_test.dart`, `sabbath_self_check_restart_2_verify_test.dart`; the pull request says where they ran. No schema change. **Not verified:** a real phone; Android; a screen reader on a device; golden images (none shows the card or the page).

## Proposed addition, written after the approval: the rest of the journal

**This section is not part of what the maintainer approved on 2026-11-19, and nothing in it is built, except choice A of items 3, 4 and 7, each built ahead as a draft (see the three sections "Built ahead of a decision" above).** It was drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as his decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. It covers the Atlas item `c-journal`, the parts of the prototype's journal that S2 left out (prompt P06 put tags, prayer tabs, search, export, sync and sharing out of scope). It is **proposed** until he approves it, and each open question is decided only by its record. It changes nothing approved above; the [design](design.md) and [tasks](tasks.md) pages carry its proposed parts too.

**Already decided, or proposed elsewhere, and not asked again here**

- **Q8:** on the phone for the pilot, with a manual export, designed so that sync and encryption can come later. **Phone backups** stay on (answered 2026-11-17, item 1 above). **Sign-out** keeps his file and erasing is a separate action (record `2026-11-19-s4a-sign-out-keeps-file-and-separate-erase`, for the proposed S4a contract FNS-005).
- **Private and never scored:** the journal, its tags and its prayers never appear in a group read, a score, a log line or an analytics event (`AGENTS.md`, above).
- **Archived, and in no proposal here** (D3a of 2026-11-30): sharing an entry with a Paul, and the legacy log.
- **The pen on the placeholder tabs and on Walk** is the help contract FNS-010 (proposed).
- **Asking his brothers to pray** for something is Rally's and S4b's, not the journal's: a prayer in his journal is never sent anywhere.

**What he sees, as proposed.** Each item is either proposed here, or waits on the open record named beside it.

1. **Tags, and the prayer lists.** Tags on an entry, and "Praying for" and "Answered" views of the entries tagged as prayers, with "Mark answered" and "Undo": **BLOCKED** on record `2026-12-06-journal-tags-and-prayers`. Proposed whatever it decides: tags, an answered date and any prayer flag are part of the entry's content, as private as the words: they go through the same text codec as the body, so that encryption (Q8) covers them; a delete clears them with the words in the same transaction; and the change list holds none of them.
2. **Search.** Proposed: a search box on the Journal page that finds his entries by their words and their question, and by their tags if record `2026-12-06-journal-tags-and-prayers` adds tags, newest first; it reads the entries the page already holds, on the phone, and keeps no index of words in the file, so a later encryption leaves nothing readable behind. The box asks the keyboard not to learn from what he types, as the journal's box does (iOS has no such setting). With nothing found it says so.
3. **"On this day."** Whether the Journal page brings back an entry from one year or one month ago today, and whether it shows any of its words before he taps: **BLOCKED** on record `2026-12-06-journal-on-this-day`. Proposed whatever it decides: on the Journal page only, never on Today or in a notification, and never a deleted entry.
4. **The saved card and its shortcuts.** Whether a save from the pen or "New entry" shows a saved card with "Write another", "My journal" and "Done" in place of the approved landing on the Journal page: **BLOCKED** on record `2026-12-06-journal-after-a-save`. The box under the reading keeps its own approved line in every choice.
5. **Export.** Q8's manual export: **BLOCKED** on record `2026-12-06-journal-export` for where it is, what it holds and its form. Proposed whatever it decides: the app never sends an export itself, never makes one without his tap, and never includes a deleted entry.
6. **Deleted words on disk.** Item 3 of the open list above, now a record: **BLOCKED** on record `2026-12-06-journal-deleted-words`.
7. **The Sabbath self-check, "Be watchful".** **BLOCKED** on record `2026-12-06-journal-sabbath-self-check`.
8. **"Write about this workout."** Whether the finished workout's summary (FNS-004) has a button that opens a new private entry about it: **BLOCKED** on record `2026-12-06-journal-write-about-a-workout`.

**Authorization, privacy and data**

- **Owner and place:** as above. Everything here is his, on his phone, in his own database file.
- **What is new in the store**, each only if its item is built: tags, an answered date or a prayer flag on an entry (through the codec, cleared on delete, as item 1 says); nothing for search or "On this day", which read what is there. A schema change, with a migration tested from every earlier version, as S2's was.
- **Where it can go:** the app sends nothing of the journal to any server. The phone's own backups, which stay on (item 1 above), copy his database file with the rest of the app's data, as approved. Beyond that, only what he sends himself: an export he makes (record `2026-12-06-journal-export`), or, under choice B of the self-check record, his answers through the phone's share sheet.
- **Negative tests, proposed:** no tag, prayer, answered date, prayer flag or search term reaches a log line, a platform message other than the keyboard's, or anything outside the journal's tables (the S2 privacy test extended), except the one payload of an export or share he has just confirmed; after a cancelled or failed export, or a process killed during one, no copy of the file is left by the next launch; the search box and the self-check's boxes ask the keyboard not to learn, like the journal's box; a deleted entry, and its tags and answered date, are in no export, no search result and no "On this day"; a delete clears tags and the answered date with the words; the store refuses tags or an answered date for another owner's entry.

**Failure and offline.** All local, as above. A tag or "Mark answered" that cannot be stored says "That did not save. Try again." and keeps the entry as it was; an export that cannot be written says so and leaves nothing half written behind.

**Not verified:** nothing in this section is built or run, except items 3, 4 and 7, as the three sections "Built ahead of a decision" say.
