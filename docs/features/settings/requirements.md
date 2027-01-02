---
kind: feature-spec
feature_id: FNS-015
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-settings
source_sha: c41f76bf58667cdd192d6ed76d9919624f31e3a6
approved_by: none
test_plan: a Settings section is drawn only when the feature it serves is built, so no row does nothing, checked on every section; each section opens the page or setting its own contract describes; appearance kept across close and reopen; a reminder scheduled, moved and cancelled with a controlled clock and a change of time zone, if its record chooses one; the download in Settings holds each built area's part and nothing of another man, if its record chooses one download there; the Crossway notice and the preview points switch unchanged; screen reader labels and text scale 1.3 on every section
verified_tests: mobile/test/features/settings/devotional_reminder_keeper_test.dart, mobile/test/features/settings/devotional_reminder_section_test.dart, mobile/test/alerts/local_notification_devotional_reminders_test.dart, mobile/test/features/settings/appearance_test.dart, mobile/test/features/settings/settings_repository_test.dart
implementation_paths: mobile/lib/src/features/settings/application/devotional_reminder_keeper.dart, mobile/lib/src/features/settings/domain/devotional_reminder.dart, mobile/lib/src/features/settings/presentation/devotional_reminder_section.dart, mobile/lib/src/alerts/devotional_reminders.dart, mobile/lib/src/alerts/local_notification_devotional_reminders.dart, mobile/lib/src/features/settings/domain/appearance.dart, mobile/lib/src/features/settings/presentation/appearance_card.dart
verification: none
---

# Settings: the rest of the page

**FNS-015 is proposed. Appearance and the morning devotional reminder implement their approved decisions.** Companion pages: [design](design.md) and [tasks](tasks.md).

This contract covers the Atlas item `c-settings`. Appearance is built under [choice B](../../decisions/2026-12-06-settings-appearance.md). The other proposed sections still need approval. Settings keeps the preview points switch (Q5), the way into the journal, the scripture credits and the way to Build status as FNS-002 and FNS-003 describe them.

**Why a contract of its own.** Most of the prototype's sections serve features that have, or will have, contracts of their own: sign-in and deleting an account (FNS-005), the profile (FNS-014, proposed), Fuel (FNS-011), the weekly challenges (FNS-013), Rally (FNS-012), plan setup (FNS-007, proposed), the workout (FNS-004). This contract says which section belongs to which, proposes how the page grows as they are built, and asks the three questions that belong to Settings itself. FNS-002 is not the place: it is about Today and the reading.

## What is already decided

- **Q1** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): v254 for layout and navigation. Settings is opened from the profile button in Today's header, as built (FNS-002).
- **Q5**: point values are hidden until server scoring exists; the preview switch is built (FNS-002).
- **Q8**: journal and body data stay on the phone for the pilot, with a manual export, designed so that sync and encryption can come later.
- **Q10**: a man may use the app before he signs in.
- **The maintainer's decision of 2026-11-17** (FNS-003): the phone's own backups stay on, and the journal is reached from Settings, among other ways.
- **D3a of 2026-11-30:** the legacy log is archived, so its Settings section is out.
- **`AGENTS.md`**: private prayers, reflections, nutrition, injuries and body measurements never appear in group queries; what the app sends a man (communications) is the maintainer's to decide.

## Approved user outcome and scope

None yet. Proposed: Settings shows a man what he can set today, and grows one section at a time as each feature is built, never with a row that does nothing.

Proposed acceptance:

1. **A section is drawn only when its feature is built.** A section whose feature is not built is not on the page; no row says "coming soon" or does nothing. A test checks every section.
2. **Each control belongs to one contract**, and does what that contract says. A section shared by several contracts is drawn when at least one of its controls is built, and each control in it is tested by the contract that owns it:

| Section in v254 | Belongs to | As proposed here |
|---|---|---|
| Setup guide | FNS-007 (plan setup, proposed) and the tour record `2026-12-05-help-tour` | Drawn once plan setup is built, and opens setup again with his answers filled in; it offers the tour only if the tour record keeps one and the tour is built |
| Appearance | This contract | Drawn: Dark, Light or Follow the phone, kept on this phone ([`2026-12-06-settings-appearance`](../../decisions/2026-12-06-settings-appearance.md), B, decided 2026-12-26). See "Appearance" below |
| Your profile | FNS-014 (proposed) | Drawn once the profile is built |
| Workout logging (auto-fill, timer sound, injuries) | FNS-004 and FNS-007 | Not asked here; each setting comes with the contract that builds it |
| Service record (birthday, weight, height, activity) | FNS-011 and FNS-013, whose open records ask what uses them | Body data: on the phone only (Q8), never in a group read |
| Goal and calorie plan, targets | FNS-011 (record `2026-12-05-fuel-calorie-targets`, decided B on 2026-12-26) | Drawn: the app works out his target from his age, height, weight and activity, with a floor and the line to talk to his doctor. "How I track food" is not drawn: there are no food modes (record `2026-12-05-fuel-food-mode`, A, 2026-12-26) |
| Daily reminders | This contract | Decided 2026-12-26, choice B (record `2026-12-06-settings-reminders`): one, for the morning devotional. Built: see its section below |
| Health data | The steps area, which has no contract on `main` yet (FNS-021 is proposed in pull request #139) | Not asked here |
| Privacy and safety | FNS-012 (record `2026-12-05-rally-block`), FNS-014, and FNS-006 for the switch that hides him from the individual ranking (Q2, decided) | Each part drawn once its feature is built; the ranking switch with the Board. What it hides beyond the ranking is parked in S4b (B11) |
| Legacy log | Archived (D3a) | Out |
| Scripture | FNS-002 | Built; unchanged |
| Download my data | This contract, with each area's part; the journal's own export is record `2026-12-06-journal-export` (pull request #134) | Decided 2026-12-26 by record [`2026-12-06-settings-download-my-data`](../../decisions/2026-12-06-settings-download-my-data.md); not built. The record says what the download holds |
| Legal | The terms: S4a's placeholder text (FNS-005, record `2026-11-28-s4a-o5-terms-placeholder`) and the Atlas item `c-legal` | Not asked here |
| Delete your data | FNS-005 (sign out and erase, delete the account) | As FNS-005 says, which replaces the prototype's incomplete delete (U8) |
| Owner tools, test date | FNS-006, proposed section of 2026-12-06 | Never shown to a man who is not an owner; no test date in a release |

3. **Settings works offline** for what is on the phone; a section that needs the network says so when it cannot load.
4. **Out of scope:** the legacy log and Paul and Timothy (D3a); anything the table gives to another contract.

## Appearance

**Decided by the maintainer on 2026-12-26:** choice B of [`2026-12-06-settings-appearance`](../../decisions/2026-12-06-settings-appearance.md), a choice of Dark, Light or follow the phone, kept on this phone. It is built.

- Settings' first card, "Appearance", offers Dark, Light and Follow the phone. The app follows the phone until he chooses, as it does today.
- The app changes at once, while the phone stores his choice. If it cannot be stored, the app goes back to the last look that was, and the card says so, also if he had left Settings meanwhile.
- It is read before the first frame, so the app does not open in the other look first. If it cannot be read, the app follows the phone. If it has not been read after 3 seconds, the app opens all the same, following the phone, gives that read up, and takes his look when its next read is answered, so he may see it change just after it opened.
- What he chose since the app was opened comes before anything read from the phone. If the read after the start fails, the app stays in the look it was started with.
- The card says "Kept on this phone." where the settings are kept, and "Kept until the app is closed." where they are not, as in the web preview.
- It is one row in the settings table the phone already has. The database does not change. The app sends it nowhere, so a new install starts at Follow the phone, unless the phone's own backup puts the old data back; that was not tried.

**Tests:** `mobile/test/features/settings/appearance_test.dart` and `settings_repository_test.dart`: the three choices on a dark and on a light phone, close and reopen on a real SQLite file, a save that fails, what a screen reader is given (names, selection and actions; what one says aloud is not checked) and 3.12 times the text size. Golden images `settings_dark.png` and `settings_light.png`; the maintainer has not approved these images.

**Not verified:** any device or emulator, iOS, and the launch screen before the app draws, which follows the phone.

## The morning devotional's reminder

**The choice is decided; how it is built is proposed.** Decided 2026-12-26 (record [`2026-12-06-settings-reminders`](../../decisions/2026-12-06-settings-reminders.md), choice B): "One, for the morning devotional, at a time he sets, off until he turns it on, sent by the phone itself." The rest of this section is how it is built, and is approved with its pull request.

- **In Settings**, a section "Morning devotional" with one switch, "Remind me each morning", off. On, it shows the time, 6:00 AM until he picks another with the phone's own time picker. The section is drawn only where the phone can give a reminder, so not in the web preview.
- **Asking.** Turning it on checks whether the phone shows this app's notifications, and asks him only if it does not. If he says no, the switch stays off and the section says why. Opening the app or Settings never asks, and neither does another time for a reminder that is on. The phone has one permission for this and the rest timer's alert: if he says no here, the rest timer does not ask again by itself. If this kind of notification alone is turned off, the switch stays off too, and the section says the same. If he turns this reminder off in the phone's own settings later, the section says that none comes.
- **What it says:** "Today's reading is ready". One fixed line, on a locked screen too: nothing of his journal or his day, no reading's name, no scripture. It checks nothing: it comes also when he has read already.
- **A tap opens today's reading**, also when the app was closed or has been away since yesterday. If he left a journal entry open under Today, he is brought to that entry, because leaving it would lose what he typed.
- **At his time, by his clock.** The phone is given one reminder for each of the next 30 days, each worked out from his calendar. A change of clock time does not move it; a time the clocks skip that night comes an hour later. In another time zone the reminders move to the time there when he next opens the app. Each opening refreshes the schedule, and so does each new day while the app stays open. When travel takes him back over a date already used, the app may add one more calendar day to fill out 30 reminders. A later day never replaces an earlier alarm or one the phone may still deliver today.
- **Once per calendar date.** The app records recent dates for which the reminder no longer waits when it can confirm notifications are allowed. Those dates stay recorded if he later mutes the channel or confirms the same time. If the permission read fails, a past reminder that no longer waits keeps its original time and the app holds back that date until it can check again. If he sets a different time that is still to come today, that is a new reminder.
- **Reminders end after the last of up to 30 scheduled reminders unless he opens the app again.** iOS holds 64 for an app, and the rest timer needs a few.
- **On Android it can be late**, as the rest alert can, unless he has allowed "Alarms & reminders" for the rest timer. It does not ask for that. If the phone is late and he opens the app first, the reminder still comes that day; only if the phone was restarted before its time, that day's does not come, and the app cannot tell the two apart.
- **After the phone restarts or the app is updated, Android has forgotten them** until he opens the app; the section says so. Setting them again by itself needs a permission nobody has decided: BLOCKED on record [`2026-12-26-devotional-reminder-after-a-restart`](../../decisions/2026-12-26-devotional-reminder-after-a-restart.md).
- **Turning it off** takes every waiting reminder back. If the phone does not take one back, the others still go, the section says so, and the next opening of the app tries that one again. In the same way, a reminder the phone will not move to a new time is taken back, so none comes at the old one.
- **Stored** in the existing settings table on this phone: the reminder setting, the days and moments given to the phone, and the dates of recent observed reminders. If his file cannot be opened at a start, the section is not drawn and the phone keeps the reminders it has. While the saved setting is loading or unreadable, he cannot change it. A failed read leaves the phone's alarms alone. If the phone cannot confirm notification permission or exact timing, the section says the status is unknown and the app still tries to schedule the reminders. The database version stays the same, and the app sends nothing.
- **If this section is ever removed from the app,** the build that removes it must also take the waiting reminders back.

NOT VERIFIED: iOS, which has never been run; a real phone; TalkBack or VoiceOver on a device; a real change of time zone on a device; the night the clocks change, by the phone's own clock (the tests use a zone's rules in its place).

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write |
|---|---|---|---|
| The man | The settings this contract owns (appearance, reminders, the download), on this phone | Yes | Yes |
| The man | What those settings send with his account | As FNS-005 lists | As FNS-005 lists |
| Anyone else | The settings this contract owns | **No** | **No** |

- The settings this contract owns are never read by another member, a leader or a server, except what FNS-005 lists as sent with his account. Every other control in Settings follows the data access of the contract that owns it: the switch that hides him from the individual ranking, for one, is honoured on the server under FNS-006 (Q2).
- An export, if its record chooses one, is made on the phone and goes only where he saves or shares it.
- The reminder is scheduled on the phone, says nothing private on a locked screen, and quotes no scripture.

## Failure, offline and migration behavior

- A setting that cannot be saved says so, and the control stays where the store has it, as the preview switch does (FNS-002).
- A reminder whose permission he refuses is off, and the section says why, once.
- An export that fails says so and leaves nothing half-written where he chose to save it.
- New settings kept on the phone are added with a migration tested on a real file, as earlier schema changes were.
- Undecided items are named above, each with its open record.

## Evidence and traceability

- The Atlas: screen `settings` and its items Appearance, Profile, Logging, Service record, Goal and targets, Food mode, Reminders, Health, Privacy, Export and Legal; the parity row "Settings" (reminders and health are stubs in the prototype; delete is incomplete, U8).
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings page, sections `h-s-guide` to `h-s-acct`. Described, not decided; see the design page.
- The existing FNS-002 settings, Appearance and the morning devotional reminder are implemented in `mobile/lib/src/features/settings/`.
- Device verification gaps are listed under Appearance and the morning devotional reminder.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| Does the reminder survive a restart of an Android phone by itself? | `2026-12-26-devotional-reminder-after-a-restart` | The reminder after a restart or an update |
