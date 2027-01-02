---
kind: feature-spec
feature_id: FNS-002
status: approved
risk: medium
owner: maintainer
source_ref: claude/s1b-v254-readings
source_sha: 449b9473cc1ba4259f08fa241f4778482289490d
approved_by: Chad (GitHub Chadillac12), 2026-11-19, https://github.com/Forged-Sent/ForgedAndSentFitness/pull/81#issuecomment-7030512672
test_plan: completion-event rules against the Drift and in-memory stores, close and reopen on a real SQLite file, streak rule, clock and midnight rollover, bundled content and ESV limit checks, Today and reading widget tests including screen-reader activation, golden images at 390x844 in dark and light, one emulator run of complete, kill, relaunch
verified_tests: mobile/test/features/today/your_two_test.dart, mobile/test/features/today/drift_day_repository_test.dart, mobile/test/features/today/memory_day_repository_test.dart, mobile/test/features/today/streak_test.dart, mobile/test/features/today/full_day_test.dart, mobile/test/features/today/grace_test.dart, mobile/test/features/today/first_orders_test.dart, mobile/test/features/today/today_features_together_test.dart, mobile/test/features/today/today_page_test.dart, mobile/test/features/today/today_golden_test.dart, mobile/test/features/devotional/devotional_page_test.dart, mobile/test/features/devotional/bundled_content_test.dart, mobile/test/design/fs_components_test.dart, mobile/test/features/settings/settings_page_test.dart, mobile/test/features/no_firebase_import_test.dart, mobile/test/core/clock_test.dart, mobile/test/core/local_date_test.dart, mobile/test/storage/sqlite_available_test.dart, mobile/test/storage/corrupt_database_test.dart, mobile/integration_test/restart_1_complete_test.dart, mobile/integration_test/restart_2_verify_test.dart, mobile/integration_test/shell_tabs_test.dart, mobile/integration_test/settings_restart_1_switch_test.dart, mobile/integration_test/settings_restart_2_verify_test.dart, mobile/integration_test/devotional_undo_restart_1_undo_test.dart, mobile/integration_test/devotional_undo_restart_2_verify_test.dart, mobile/integration_test/next_day_restart_1_first_day_test.dart, mobile/integration_test/next_day_restart_2_day_after_test.dart, mobile/integration_test/next_day_restart_3_rest_day_test.dart, mobile/integration_test/midnight_reading_test.dart, mobile/integration_test/storage_failure_test.dart, mobile/integration_test/screens_audit_test.dart, mobile/test/app/largest_text_sizes_test.dart, mobile/test/features/today/sit_out_test.dart, mobile/test/features/today/sit_out_repository_test.dart, mobile/test/features/today/sit_out_today_test.dart
implementation_paths: mobile/lib/src/features/today, mobile/lib/src/features/devotional, mobile/lib/src/features/settings, mobile/lib/src/core, mobile/lib/src/storage, mobile/lib/src/app/local_store.dart, mobile/lib/src/app/open_local_store.dart, mobile/assets/content, mobile/lib/src/design/fs_hero_header.dart, mobile/lib/src/design/fs_whole_words.dart
verification: see the pull request that adds this page for the commands and their output; for the device tests added on 2026-12-09, `mobile/README.md` under "The device tests that walk the built screens" says what each shows and where it ran
---

# Today and the day's devotional, saved on the device

Build step S1 of the [prototype-to-Flutter review](../../reviews/2026-11-10-prototype-to-flutter/02-BUILD-PLAN.md), built from prompt [P05](../../reviews/2026-11-10-prototype-to-flutter/prompts/P05-S1-today-and-devotional.md). Step S1b, on 2026-11-12, replaced the readings' words with v254's and added the headline, the tags and the "In Jesus" section; see [The readings are v254's](#the-readings-are-v254s-decided-by-the-maintainer-on-2026-11-12). This page is a contract drafted by Claude and **approved by the maintainer** on 2026-11-19; the record is below.

The decisions it rests on are the maintainer's, on the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page: Q5 (points), Q6 (streak), Q7 (translations), Q9 (day boundary), Q10 (use before sign-in), and the completion event's key (option A, 2026-11-11, in [the architecture page](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md), journey J1).

**Approved by the maintainer, Chad (GitHub `Chadillac12`), on 2026-11-19**, in [his comment on pull request #81](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/81#issuecomment-7030512672): "I approve FNS-002". This contract was still `proposed` when S1 merged ([#65](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/65), 2026-11-12) and when S1b merged ([#67](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/67), 2026-11-13); his approval is of this page as the record of what S1 does. An agent may draft a contract and may not mark one approved ([how contracts work](../README.md)); this record was written after his comment existed.

## User outcome

A man opens the app and sees today: the date, a mission line, a ring that shows how many of the day's boxes are done, and the boxes. He taps Daily Devotional and gets today's reading. When he has scrolled to the end he can say Amen. That checks the box, and it is still checked after the app is killed and opened again. He can undo it. Nothing leaves his phone.

## Acceptance and failure cases

**What he sees**

- **Today:** the date, the streak line, the mission line, the ring with Spirit, Body and Brotherhood counts and the streak, and seven boxes. Daily Devotional can be opened and checked. Since S3 the Workout box opens Train and checks itself when a workout is finished there; a workout begun on an earlier day and finished later, also with "Finish now" on Train's "Workout in progress" card, checks the box of the day it was begun on and not today's, and one he discards there checks nothing (decided 2026-12-12, record `2026-12-05-workout-never-finished`, A); on a day his plan holds no workout it says so ("Rest day", "Plan starts Monday", "Plan complete"), offers no tap and is left out of the ring and the counts (the rule is in the [workout contract](../workout-logging/feature.md)). What he does on a rest day, the fourth day's workout or a few words of his own, does not check it: it still reads "Rest day" (record `2026-12-05-rest-day-activity`, A). The fourth day's workout is built; the few words are not yet (open record `2026-12-13-rest-day-note-schema-version`). The other five are drawn faded, say "Not active yet", offer no tap, and are announced to a screen reader as not available.
- **The reading:** the month and its theme, the date, the series line where the reading has one, the reading's headline, its tag where it has one, and the month's line; then Open in prayer, Reading, In Jesus, Reflect and Act. Each of those labels is drawn in capitals with nothing in front of it: the prototype's two slashes ("// READING") are left out, the maintainer's decision of 2026-11-21. Amen is disabled, and says what it waits for, until he is within 12 points of the end. The page is always at least 220 points taller than the screen, so there is always an end to reach. Amen returns him to Today. Once the box is checked the button reads "Amen. Undo".
- **Tags:** a reading may carry one of two tags under its headline, "Sent: take it to someone" or "Spirit-led". They are words to read. They have no tap, nothing is saved or counted from them, and a screen reader hears them as text.
- **Translations (Q7):** the verse opens in the BSB every time. A BSB / ESV tab switches it. The Crossway notice is shown wherever ESV text is, under the verse, and in Settings. Its wording is Crossway's own notice as its permissions page gave it on 2026-11-21, which names the text edition (2025) and adds two sentences on Creative Commons and translation; the prototype's Settings still carries the older, shorter wording. A verse with no ESV text bundled shows "ESV limit reached until we have a licence" on its ESV tab, and no ESV notice.
- **Points (Q5):** no point values, and no totals, anywhere. A switch in Settings, off by default, shows the prototype's value on each box under the words "Points: preview, not official".
- **Streak (Q6, amended by Today-Q7 B).** Count consecutive devotional days. An unfinished day today cannot break the streak. A missed day in a confirmed sit-out holds the streak without adding a day. A completed devotional still counts.

**What is saved, and how**

- A completion is an event with a client-generated id, which is its only key. What a box shows is a separate row for (owner, local day, box). Both are written in one transaction.
- An event states its target (done or not done). Sending the same event again changes nothing. A second tap for the state the box already has stores nothing.
- The later of two events is the one with the higher counter in that database, never the one with the later time on the phone.
- **Day boundary (Q9):** a completion belongs to the local date at the moment of the tap. Past local midnight Today is a new, unchecked day and shows the new date, also when the app was left open or is resumed. While the new day loads he sees its date and a loading indicator. Yesterday's controls are hidden. If the new day cannot be read, it has the new date, nothing of yesterday, and "Try again".
- **Amen just after midnight (decided by the maintainer on 2026-11-12):** if midnight passes while a reading is open and he taps Amen before the page has changed, the tap is refused and nothing is saved, for the old day or for the new one. The page shows the new day's reading from the top with Amen locked again, and one line says why: "It is a new day. This is today's reading." He is not credited for a reading he has not opened, and yesterday's box is not checked late. The same line appears when the page changes by itself at midnight.
- **Amen follows the reading on screen:** Amen unlocks only for the reading he has scrolled to its end, and only while that reading's date is today's. For a moment after the day changes the page can still show yesterday's reading while today's loads; reaching its end then unlocks nothing, and when today's reading arrives it is shown from the top with Amen locked. In normal use nothing on screen differs. (A review finding of S1, fixed on branch `claude/amen-lock-follows-reading`.)
- **Tap time:** stored as an instant in UTC and, beside it, the phone's offset from UTC at that moment. Neither is folded into the other, so the instant stays exact and the time on his clock can still be shown.
- **While a save is in progress.** Amen returns to Today only if he still has the same reading open in the same store. Changing tabs leaves his new screen in place. An old Amen or Undo error cannot appear on a new day’s reading or in a different store. See `devotional_page.dart` and `devotional_page_test.dart` for delayed success and failure, the Walk draft, SQLite reopen, midnight and a store switch.
- **Undo after the clock has moved:** an undo clears the box on the day the completion was recorded, also when the clock has moved to another day since.
- **Owner (Q10):** before sign-in the owner is a local profile, made on first launch. Each owner has his own database file. Adopting the profile at sign-in is not built.

**Failure and edge states**

- **A save fails:** he stays on the reading and reads "That did not save. Try again." The box is not shown as checked.
- **A setting cannot be saved:** the preview points switch stays where the store has it, and a line under it reads "That did not save. Try again." Today goes on showing what is saved. The line goes when a change is saved, and it is announced to a screen reader when it appears.
- **The day cannot be loaded:** Today says so and offers "Try again". The header still shows the date.
- **Storage cannot be opened or read at start-up:** the database file is read once before the first screen. If that fails, for example because the file is corrupt, the app opens on the status page and says nothing is saved on this device; Today works and says the same. The file is closed and left as it was.
- **Nothing can be kept (the web preview):** Today and the reading say "Nothing you check here is saved."
- **No reading for the date:** the page says "No devotional today". The bundled file has all 366 dates, so this cannot happen today.

**Known gaps, on the [work board](../../knowledge/WORK.md)**

- The bundled BSB and ESV verse text has not been checked against a published source. (Before public release.)
- The readings' own text quotes scripture inline; those quotations have not been checked against a published text, inline ESV wording is not counted toward the 499-verse limit, and no ESV notice is shown beside it. The [full list](inline-scripture-in-v254.md). (Owner: the maintainer. Before public release.)

- A corrupt database file is found at start-up, and the app says nothing is saved, but there is no way to recover from it inside the app.

**What must not change**

- Nothing is written to Firebase, and no feature code imports its SDK.
- The app computes no score and no total.

## The readings are v254's (decided by the maintainer on 2026-11-12)

**The decision, in the maintainer's words:** "the readings inside versions/app-v254.html on origin/app/v241-bold are the real readings for the pilot." That file is at commit `3ff4a6f`. `index.html` on `main` holds the same 366 readings.

**What step S1b took from v254, and what it left as it was**

| Part of a reading | Where it comes from now | Dates that changed |
|---|---|---|
| Headline | v254 (`headline`) | New on all 366 |
| "In Jesus" paragraph | v254 (`jesus`) | New on all 366 |
| Tags | v254 (`sent`, `spirit`) | New: 48 Sent, 55 Spirit-led, never both on one date |
| Open in prayer | v254 | 365 |
| Reflect | v254 | 318 |
| Act | v254 | 366 |
| Verse reference | Unchanged. v254 has the same reference on every date | 0 |
| Verse text, BSB | Unchanged: the text `seed/devotionals.json` already had | 0 |
| Verse text, ESV | Unchanged: `seed/esv-verses.json` | 0 |
| Series line, month names, themes and month lines | Unchanged. v254 has the same | 0 |

v254 has a reading for every one of the 366 dates and no empty field, so no date kept its earlier reading.

**Scripture text was not touched.** v254 quotes its verses in the ESV. Its wording differs from `seed/esv-verses.json` on 108 dates: on 56 only in the shape of quotation marks and apostrophes, on 46 in a capital first letter or a final full stop where the verse ends with a comma, and on 6 in an added closing quotation mark. Which wording is the published ESV was not checked, and none was typed or recalled, so the maintainer's direction was to leave all scripture text as `seed/` has it. Checking it against a published source is on the board.

**The tags are shown and nothing more.** In v254 they are drawn by `drawDevo` with no handler, and nothing else in the prototype reads them. The same in the app. One difference in color, decided by the maintainer on 2026-11-12: in the light theme the Sent tag is the same bright orange as the Spirit-led tag, where v254 uses a dark orange that is hard to read on the dark header.

**Inline scripture (decided by the maintainer on 2026-11-12).** The headline, prayer, "In Jesus" paragraph and action of some readings quote scripture themselves: 23 clear quotations on 23 dates, and 35 quoted spans the repository cannot identify. The [full list](inline-scripture-in-v254.md) is beside this page. The maintainer's decision: build with v254's text unchanged, keep the ESV limit test counting `seed/esv-verses.json` only, and put the checking on the board.

**The ESV limits (Q7), before and after S1b**

| Limit | Before | After |
|---|---|---|
| At most 499 distinct verses | 437 | 437 |
| No more than half of any one book | Philippians, 15.4% | Philippians, 15.4% |
| Under 25% of the bundled text | 22.8% | 16.2%, because the readings' own text is longer |

## Rules taken from the prototype, confirmed by the maintainer on 2026-11-12

These two rules are the prototype's, read from `index.html` (identical on `main` at `dd35157` and in v254). The project's rule is that product behavior is not inferred from the prototype, so they were put to the maintainer, who **confirmed both as they are on 2026-11-12**: the reading by month and day, repeating yearly, and the mission line by the day of the year modulo 14.

| Rule | How it works | What shows after the last entry |
|---|---|---|
| **Which reading is today's** (`devoToday`) | By the calendar month and day of the local date. There are 366 readings, one for every date including February 29 | After December 31 the year starts again at January 1. The same date shows the same reading every year. February 29 has its own reading and is skipped in other years |
| **Which mission line is today's** (`drawHeader`) | The day of the year (January 1 is 1) modulo the number of lines, which is 14 | After the 14th line the list starts again. The count restarts every January 1, so the position in the list jumps at New Year: December 31 and January 1 show the same line in an ordinary year |

One deliberate difference: the prototype works out the day of the year from elapsed milliseconds. During daylight-saving time that is an hour short, so for the first hour after midnight it shows the previous day's line. The app uses the calendar.

## Proposed addition, written after the approval: Today's remaining cards and boxes

**This section is not part of what the maintainer approved on 2026-11-19, and nothing in it is built, except items 2, 3, 5, 6 and 9, whose records the maintainer decided on 2026-12-26 (see the sections on a full day, a line of grace and first orders below).** It was drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as his decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. It covers the Atlas item `c-today`, the cards and boxes on Today that S1 left out. Apart from what those records decide it is **proposed** until he approves it, and each open question is decided only by its record. It changes nothing approved above; where a choice in a record would change an approved rule (the streak of Q6, or FNS-004's rule that the app stores nothing about his body), the record says so, and the change is made after his answer with prompt P18.

**Already decided, or proposed elsewhere, and not asked again here**

- **Q5** (point values hidden until server scoring, with the preview switch), **Q6** (the streak counts devotional days), **Q7** (BSB by default, ESV within its limits and with its notice), **Q8** (journal and body data on the phone for the pilot, with a manual export) and **Q9** (the day boundary).
- **The Hydrate and Calories boxes** are the proposed Fuel contract FNS-011 and its records; **the Rally Call box** is the proposed Rally contract FNS-012 and its record `2026-12-05-rally-call-box`; **the Steps box** waits on steps and health data, the Atlas item `c-steps`; **the campaign card** waits on teams and S4b (`c-team`). The Workout box is FNS-004's, and what a rest day may hold is decided (record `2026-12-05-rest-day-activity`, A, 2026-12-12): on the optional fourth day while it is off he can still start that day's workout, and on any rest day he can log his own activity in a few words; neither checks the Workout box, which stays "Rest day".
- **The mission line he writes himself** (FNS-014): his group always sees it, and the box where he writes it says so before he writes ([`2026-12-05-profile-mission-line`](../../decisions/2026-12-05-profile-mission-line.md), A, decided 2026-12-26). The record has it shown on Today too. It is not built, and it is not the bundled line Today shows now (the day of the year modulo 14, above); how the two sit together on Today is designed with FNS-014.
- **Out of every proposal here:** Bold Step (left out until scoring is decided, Q1), and the legacy log, the family report and the junior challenge (archived, D3a of 2026-11-30).

**What he sees, as proposed.** Each item is proposed here, or is decided or waits as the record named beside it says.

1. **My Mission.** Choice A in [the creed decision](../../decisions/2026-12-06-today-my-creed.md) calls for a private sentence kept on the phone. Implementation is separate from this change.
2. **First orders.** Decided by [`2026-12-06-today-first-orders`](../../decisions/2026-12-06-today-first-orders.md) (A, 2026-12-26): from his first day, a short list of first steps that exist in the build, each checking itself when done, which he can close. Built; see [First orders](#first-orders) below.
3. **Your two.** [Today-Q9 A](../../decisions/2026-12-06-today-your-two-habits.md) lets a member name up to two private habits below the program boxes. Checking or unchecking a named habit changes only his personal ring. A new local day starts unchecked. A rename keeps the checks. Removing a habit clears its name and daily marks, and a replacement starts fresh. A failed write leaves the previous state intact so he can try again.

   **Local storage.** Each habit has a distinct identifier. The app keeps the two names and their checked dates together under an owner-specific key in the existing settings table. This uses the owner file's existing backup behavior. Neither names nor marks enter program events, streaks, daily completion, scores, logs, shared views or the outbox. The program tally is unchanged under the [full-day decision](../../decisions/2026-12-06-today-mission-complete.md).
4. **The Stand Firm creed card.** Proposed: a card above Today's boxes, "The Stand Firm creed", with 1 Corinthians 16:13–14, read-only, counting nothing, under Q7 as a whole: the BSB by default, a BSB and ESV tab, and Crossway's notice wherever ESV text shows. Today only verse 13 is bundled, in ESV (`seed/esv-verses.json`); the BSB text of both verses and the ESV of verse 14 are a change to the bundled scripture files, taken from a published text and checked as the work board's row on checking bundled scripture asks, never typed or copied from the prototype, and counted in Q7's ESV limits. FNS-004 records that the workout prayer echoes the same verses, and the work board's "Scripture licence" row carries that echo.
5. **The grace card.** Decided by [`2026-12-06-today-grace-reset`](../../decisions/2026-12-06-today-grace-reset.md) (A, 2026-12-26): a line of grace with a verse the morning after a missed day, and no change to the streak. The prototype's "Own it" reset is not built. Built; see [A line of grace after a missed day](#a-line-of-grace-after-a-missed-day) below.
6. **Sitting out a week.** [Today-Q7 B](../../decisions/2026-12-06-today-sit-out.md) is implemented. Below the boxes tap Sit out a week, check the seven local dates starting today and confirm. The card shows the final protected date. Tap I’m back and confirm to make today an ordinary day again. An immediate return protects no days and still counts as a start. Allow at most two confirmed starts in the 90 dates ending today and require at least one ordinary day between spans. A missed protected date never triggers a grace card. The grace message on ordinary days still follows its separate decision.

   The owner’s device settings retain earlier spans because they can still connect a long streak. No completion events are fabricated or changed. A span has no group label, score or outbox entry. Changing accounts or crossing midnight invalidates a pending confirmation. An earlier date than the last saved start or return cannot change the history. Unreadable history remains intact for recovery.
7. **The Sabbath weigh-in.** The maintainer chose a box that counts in his own ring on his Sabbath ([record](../../decisions/2026-12-06-today-weigh-in.md), B). He enters his weight in pounds and sees the last weigh-in as a hint. Train shows his weigh-ins as a chart. The check fills one slot in his private ring. It earns no points and has no effect on group scores. The project never receives the weight, date or check. Only an [encrypted phone backup](../../decisions/2026-12-07-body-data-in-the-phones-encrypted-backup.md) may include them. Export requires its own decision. The box is not built. The keypad remains a separate question in FNS-009. The backup and sync boundaries below must be met before it is built.
8. **Sabbath photos.** [Choice B](../../decisions/2026-12-06-today-progress-photos.md) provides a reminder card and keeps photos on the phone. The card does not count toward the ring. Implementation is separate from this change.
9. **A full day.** Decided by [`2026-12-06-today-mission-complete`](../../decisions/2026-12-06-today-mission-complete.md) (A, 2026-12-26): when every program box active that day is checked, a line on Today and, once that day, a short dialog with a line and a verse; his own habits and the Sabbath weigh-in and photos boxes do not count. Built; see [A full day](#a-full-day) below.

Where a card above appears "on his Sabbath", that is the weekly rest day of his stored plan (FNS-004), or Sunday, the default plan's rest day, if he has none yet, as the weigh-in and photos records say.

**Authorization, privacy and data**

- **Owner and place:** as above. Everything here is his, on his phone, in his own database file.
- **What is new in the store**, each only if its item is built: that first orders are done or closed; his private creed sentence (choice A); his habit names and their daily checks; sit-out spans; his weight per date; the mark that the full-day dialog was shown that day. The photos card reads the photos from where the Profile contract keeps them on the phone, and stores nothing of its own. Your two, sit-out history, the full-day mark and the first-orders mark use the existing settings table without a schema migration. Additions that change the schema require migration tests from every earlier version; all saved data must survive a restart.
- **Nothing here is in a group read, a score or a log line.** His creed, habits, grace and sit-out, weight and photos are his alone. Neither a habit nor the grace card opens a Rally post.
- **Phone backups:** everything this section stores is in his database file, which the phone's own backup copies, as it copies the journal (kept on for the journal by the maintainer on 2026-11-17). His weight per date and the photos the card reads are body data, and the maintainer decided on 2026-12-07 that they may be in the phone's encrypted backup ([record](../../decisions/2026-12-07-body-data-in-the-phones-encrypted-backup.md), B). So the design keeps them out of any backup the phone does not encrypt, and says how on each platform. "Never sent" below means never to the project.
- **What S4a may send:** the proposed S4a contract (FNS-005) sends completion events for Today's boxes. Before any box or card of this section is built, FNS-005 has to list it as kept on the phone, or its checks go by a path of their own that never enters S4a's outbox; nothing from this section goes with his days: no habit name or check, no creed or its check, no sit-out span, no weigh-in or photos (not the values, not a card's state, not when), and no count made from any of them. Sending any body data would change Q8, which keeps it on the phone for the pilot.
- **Scoring:** none; points stay hidden (Q5). Personal habits count in the ring. Once built, the My Creed box and Sabbath weigh-in box will also count. The Sabbath photo card stays outside the ring.
- **Negative tests, proposed:** no habit name or check, creed, sit-out span, weight, photo or photo detail reaches a log line, a platform message, a sync request, S4a's outbox, or anything a group could read, checked at the payload; a full day changes no streak and no count beyond the ring; a Sabbath card never shows on another day; after a restart a sit-out still holds, the photos card reads right, and the full-day dialog does not show twice.

During a new-day load Today shows the new date and loading state, hides the previous day’s program and personal controls, and rejects gestures begun on the prior day. It restores the reader’s scroll position and keyboard focus when the current day is ready, subject to the same owner and screen still being active. This prevents old program marks from being mixed with the new day’s private habits.

**Failure and offline.** All local, as above. A box or a value that cannot be stored says "That did not save. Try again." and shows what is stored, as Today's boxes already do.

**Not verified:** nothing in this section is built or run, except items 2, 3, 5, 6 and 9. The Your two and sit-out widget and repository tests include their interaction in `mobile/test/features/today/sit_out_today_test.dart`; Android and iOS habit and sit-out runtime are unverified.

## A full day

**This section and the two after it are one pull request,** because all three change the same page. Together: a man on his first day has first orders and no line of grace. A man who read on his first day, has not trained and then missed a day has both, the line of grace above the first orders, unless reading had already put the list away, as it does on a day with no workout step. Amen takes the line of grace away, so on a full day the dialog opens over Today without it. A new man with no plan yet has no rest day, and his Workout box is an ordinary one (the approved rule in the [workout contract](../workout-logging/feature.md)), so on his first Sunday Amen ends his first orders and brings no dialog. `today_features_together_test.dart` holds this.

**Decided by the maintainer on 2026-12-26:** choice A of [`2026-12-06-today-mission-complete`](../../decisions/2026-12-06-today-mission-complete.md). Built on 2026-12-15, before the answer, and checked against it since. This section was written after his approval of 2026-11-19 and is not part of it.

**What he sees.** When every box he can check that day is checked, "Every box checked today." stands under the boxes. The first time that day, when he is on Today, a dialog says "Mission complete" with one line and its verse, and "Onward" closes it. He checks the last box on another page, the reading or a workout, so the dialog waits until he is back on Today.

**The rules:**

- **Which boxes count:** the boxes on the list that are active that day. A box that says "Not active yet" does not count, nor does the Workout box on a day with no workout, so on a rest day Amen alone makes a full day. The app does not yet offer the Sabbath weigh-in box or photo card. Personal habits do not count toward a full day.
- **The ring** counts personal habits and every box on the list, so "Every box checked today." can stand beside "2/7" and five boxes that say "Not active yet". The words are the decision's. What the ring should count, and so how the line reads beside it, is not decided: it is the open record [`2026-12-15-today-ring-counts-boxes-not-active-yet`](../../decisions/2026-12-15-today-ring-counts-boxes-not-active-yet.md).
- **Once a day:** once the dialog is on the screen, or he has closed it while it was still coming up, the day is kept in the settings table that was already there, so it does not come again after an undo and a second Amen, or after the app is closed. Each shown date gets one local flag. Moving the clock back to an earlier date cannot trigger its dialog a second time. Existing flags continue to count. It opens only if the boxes are still checked in the store at that moment, so an undo made while it was on its way stops it, and it comes when the day is full again. While it cannot be read whether it was shown, the dialog does not come, and it is asked again when he is back on Today. If the day cannot be kept, the dialog may come again after a restart; so it may if the app is stopped in the moment the day is being written.
- **Only on Today, and only for today:** if he has gone to another tab by the time it is ready, it waits until he is back; after midnight it does not come for the day before. One that is open at midnight stays until he closes it.
- **The lines** are five of the prototype's eight, one a day in order. Two are left out because the BSB text of their verse is not bundled (1 Corinthians 16:13 and Galatians 6:9), and one because it says he trained his body and stood with his brothers, which is not so on a rest day or without Rally.
- **The verse** is that of a bundled reading, never typed, under Q7 as a whole: the BSB every time it opens, a BSB and ESV tab, and the translation's notice.
- A full day changes no streak and no count, earns nothing, and is sent nowhere.

**Tests:** `full_day_test.dart` (the lines, the rule, the dialog once, the ESV tab, the largest text size) and `settings_repository_test.dart` on both stores. Device test: `today_full_day_restart_1_amen_test.dart`, `today_full_day_restart_2_reopen_test.dart`; the pull request says where they ran. No schema change. **Not verified:** a real phone; Android; a screen reader on a device.

## A line of grace after a missed day

**Decided by the maintainer on 2026-12-26:** choice A of [`2026-12-06-today-grace-reset`](../../decisions/2026-12-06-today-grace-reset.md). Built on 2026-12-15, before the answer, and checked against it since. This section was written after his approval of 2026-11-19 and is not part of it.

**What he sees.** On a day after one he missed, a card above Today's boxes: "Grace for yesterday. Today is a new start." and Lamentations 3:22–23. It goes when he has read today's devotional. It asks nothing of him, and offers no way to keep the streak.

**The rules:**

- A missed day is one with no devotional done, as the streak counts (Q6). The card shows when yesterday was missed, today's devotional is still to do, and he did something in the app, a devotional or a workout, on a day before today. A man with nothing done on an earlier day is new, not late, and sees nothing; a man away for a week sees it, and so does one who trained yesterday and did not read.
- The streak, its line in the header and every count are as they were.
- The verse is that of the bundled reading of January 2, never typed, under Q7 as a whole: the BSB every time, a BSB and ESV tab, and the translation's notice.
- Nothing is stored: the card is worked out from what he has done each day. Nothing is sent.

**Tests:** `grace_test.dart` (the rule, the card, the ESV tab, the largest text size). Device test: `today_grace_restart_1_read_test.dart`, `today_grace_restart_2_missed_test.dart`; the pull request says where they ran. No schema change. **Not verified:** a real phone; Android; a screen reader on a device.

## First orders

**Decided by the maintainer on 2026-12-26:** choice A of [`2026-12-06-today-first-orders`](../../decisions/2026-12-06-today-first-orders.md). Built on 2026-12-15, before the answer, and checked against it since. This section was written after his approval of 2026-11-19 and is not part of it.

**What he sees.** A new man sees "First orders" above Today's boxes: "Read today's devotional", which opens the reading, and "Log your first workout", which opens Train. Each checks itself when it is done. "Close" puts the list away, and it goes by itself when every step it shows is done.

**The rules:**

- **The devotional step** is done once he has said Amen that day, as its box is, so on another day it is to do again; **the workout step** once he has finished a workout on any day.
- **The workout step shows only on a day he could start a workout:** a training day of his plan or, before he has one, of the plan Train would give him. On any other day it is left out, and nothing says why. It stands beside a workout he has begun and not finished, as the Workout box does. Looking at Today never makes him a plan. Plan setup's health check (FNS-007) and a day of rest for pain (FNS-008) are not built; whoever builds them leaves the step out on those days.
- **Who is new:** a man who, when Today first opens, has no plan and nothing done on an earlier day. The plan Train makes him if he goes there at once does not count, unless the app is stopped before it has kept that he is new. If the mark or his plan cannot be read at first, or the mark cannot be kept, it is asked or kept again when he comes back to Today; a plan first read then does not count if it is the one Train gives a new man that day. So a man who trained or read before this list existed never sees it; one who had only written in his journal does.
- **Gone is for good.** On a day with no workout the devotional is the whole list, so reading that day's puts the list away, and the workout step does not come later. Where the plan or the program cannot be read, the workout step is left out and the list is not put away. A list whose steps are all done goes at once, also when the phone has no room to keep that; it is kept the next time Today is read. If the app was stopped before that, the earlier days say it: he had read on a day on which he had finished a workout by then, or could not have started one. Recovery checks each week's saved trades and the earliest actual finish across sessions, including optional workouts without a program check. A workout begun that day and finished on a later one was not done by then. Only an undo after such a list was gone, and before it could be kept, can bring it back after a restart.
- One mark is kept, that he has the list or that it is gone, in the settings table that was already there. Nothing is sent. The steps are not boxes: the ring, the counts and the streak are as they were.
- If closing it cannot be stored, the list stays and says "That did not save. Try again."

**Tests:** `first_orders_test.dart` and `settings_repository_test.dart` cover the list and storage. The trade, traded-history and optional-workout tests cover changes to the program. `first_orders_earliest_finish_test.dart` covers multiple finishes on one filed day and a pending event during recovery. Device test: `first_orders_restart_1_first_day_test.dart`, `first_orders_restart_2_closed_test.dart`; the pull request says where they ran. The other widget tests and the golden images draw Today for a man past his first steps, so no golden image changes; none shows the list. No schema change. **Not verified:** a real phone; Android; a screen reader on a device.

## Built after the approval: the streak line at the largest text sizes

**This section is not part of what the maintainer approved on 2026-11-19.** It says what was built on his decision of 2026-12-10 (Workout-Q21, record [`2026-12-09-text-that-does-not-fit-at-the-largest-sizes`](../../decisions/2026-12-09-text-that-does-not-fit-at-the-largest-sizes.md), choice A), in the pull request that records that decision; the record is decided only once he merges it. None of this page's approved words is changed: this page promises nothing about text size.

**What he sees.** On Today the streak line stands to the left of the round buttons. On an iPhone SE at 3.12 times the buttons left it a narrow column and its words broke inside themselves: "FOR YE / STERDA / Y.". Where a word of the line is wider than the room the buttons leave, the line now takes a row of its own above the buttons, the whole width, and the buttons stay at the right under it. Where every word fits beside the buttons, as at the default size on the screens tested and at 3.12 times on an iPhone 18 Pro Max, the line stands beside them as before. The rule is the width of the line's widest word against the room, not the text size: on a screen narrower than 327 points the line takes its own row at the default size too, where "YESTERDAY." was broken before.

The six tab labels at the foot of every page, which no feature contract covers, now keep a gap between them at the largest sizes; the [design system page](../../design/DESIGN-SYSTEM.md) says how.

**Tests** (`mobile/test/app/largest_text_sizes_test.dart`, groups 6 and 5): the line's five words whole, above the buttons, at 3.12 times on 375 by 667 and on 402 by 874, where before the fix the last word was drawn as "YE", "STERDA", "Y." and as "YEST", "ERDAY."; beside the buttons, on their middle line, at 3.12 times on 440 by 956 and at the default size on 390 by 844, 402 by 874 and 375 by 667. The tab labels at least 8 points apart at 3.12 times on three screens, where before they touched, and at their own size in the middle of their tabs at the default size on four screens.

**Not verified:** a phone; Android; the golden images, compared on Windows only (no image file changed); a streak line with a count ("Streak: 12 days"), whose words are shorter than "YESTERDAY." and so fit wherever that does.

## Boundaries and evidence

- **Source:** `mobile/lib/src/features/today/`, `devotional/` and `settings/`; `mobile/lib/src/core/` (local date, clock, event ids); `mobile/lib/src/storage/` (Drift tables, the local profile, the database file); `mobile/assets/content/` (bundled readings, ESV text, boxes, mission lines).
- **Architecture:** [ADR-0005](../../architecture/ADR-0005-flutter-client-stack.md) (Riverpod, go_router, Drift) and [SYSTEM](../../architecture/SYSTEM.md).
- **Prototype:** layout, and since S1b the readings' words, from `versions/app-v254.html` at `3ff4a6f` (decision Q1, and the decision of 2026-11-12 above); reference pictures in `docs/design/reference/s1-today/`. What differs from it is listed on the [parity page](../../knowledge/PROTOTYPE-PARITY.md).
- **Tests:** the files in `verified_tests` above. The emulator test is two files run one after the other with the app's process killed in between; how to run it is in `mobile/README.md`.

**Not verified**

- iOS: built by CI's simulator job. Complete, kill, relaunch passed on 2026-11-19 on one iPhone 17 simulator only (iOS 27.2), with a debug simulator build made on the maintainer's Mac (Xcode 27.2, Flutter 3.47.8): `restart_1_complete_test.dart`, the app's process stopped, then `restart_2_verify_test.dart`. No CI lane runs it, and nothing has run on a physical iPhone. The first run that day failed, because on iOS a drag can pass the end of the reading and spring back, which left Amen unlocked below the screen; `readToTheEnd` in `integration_test/restart_support.dart` now brings Amen onto the screen before the tap. Whether a finger can leave Amen below the screen in the same way was not checked, and the Android emulator run passed again with the changed helper on 2026-11-20, on the S3 build.
- The emulator test of complete, kill, relaunch passed on 2026-11-12 on one emulator only: an emulator made for this test, `FS_S1_Restart_API_36`, from the installed `system-images;android-36;google_apis_playstore;x86_64` image (Android 16, API 36), on the maintainer's Windows workstation. No CI lane has an emulator. Nothing has run on a physical phone, and no other Android version was tried.
- The golden images are compared on Windows only.
- S1b was not run on a phone or an emulator. It changes what the reading shows, not what is saved.
- Schema migration: the database is at version 1, so there is nothing to migrate yet.
- That Crossway's permission covers an app. That is the maintainer's to confirm before public release (Q7).

## Tasks

- [x] Storage: Drift tables, the local profile, one database file per owner.
- [x] Rules: event id as the only key, target not toggle, counter order, undo on the completion's day.
- [x] Content: readings, ESV text, boxes and mission lines bundled, each checked against its source.
- [x] Screens: Today, the reading, and Settings with the preview points switch.
- [x] Tests for each acceptance item, and golden images in dark and light.
- [x] Maintainer: confirmed the two rules taken from the prototype, on 2026-11-12.
- [x] S1b: v254's readings in `seed/devotionals.json` and the app's copy; the headline, the tags and "In Jesus" on the reading; tests and golden images.
- [ ] Maintainer: approve this contract, or say what to change.

## Proposed addition, written after the approval: Settings after the profile decision of 2026-12-07

**This section is not part of what the maintainer approved on 2026-11-19, and nothing in it is built.** It records what his decision on the profile (record [`2026-12-07-c-profile`](../../decisions/2026-12-07-c-profile.md), answer 156) changes in this contract, which covers Settings as S1 built it. It changes nothing approved above.

**Decided 2026-12-07**, the parts of his answer that touch this page:

- "Settings: one switch, "Show my lift numbers to the group," off by default."
- What the switch is about, from the same answer: "Keep one PR system, not two. PRs come only from logged workouts, matched to the exact lift and equipment"; "If a man wants to enter his old maxes, he can save them as private starting numbers. They aren't PRs and they never score."; shared with the group is "the fact that he hit a PR (which lift and the date)"; private by default is "the PR weight and reps". The switch is about those numbers. It does not hide the fact of a PR, which the answer shares, and it does not share his private starting numbers.
- "Private by default: the PR weight and reps, progress photos, body weight and measurements, food and fasting, journal, and faith points (we already decided those stay hidden for each man)." Faith points stay as Q5 and ADR-0009 leave them: never shown to another man, and on his own Today no point values, apart from the preview switch above, off by default.

**What follows here:**

- Proposed: Settings gains the switch "Show my lift numbers to the group", off by default, once there is a group to show lift numbers to and a profile another man can open. Neither exists before groups (S4b, FNS-006) and the profile (the Atlas item `c-profile`), so nothing is built yet, and Settings offers Appearance, the preview points switch, the scripture credits and the build status.
- Where the switch is kept, and how another man's view of his profile is held to it, belong to the contract that builds the profile, with the answer's own test: "another man's profile never shows a private field". Group reads are authorized on the server (`AGENTS.md`), so a switch kept only on his phone could not hold another man's view to it. Proposed, beside the answer's test: with the switch on, a man outside his group still cannot read his lift numbers.

**Not verified:** nothing in this section is built or run.
