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
verified_tests: mobile/test/features/settings/appearance_test.dart, mobile/test/features/settings/settings_repository_test.dart
implementation_paths: mobile/lib/src/features/settings/domain/appearance.dart, mobile/lib/src/features/settings/presentation/appearance_card.dart
verification: none
---

# Settings: the rest of the page

**Proposed and not approved. Appearance is decided and built** (see "Appearance" below); the rest is not built. Drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as the maintainer's decision D4 of 2026-12-05 asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). But for appearance, nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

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
| Daily reminders | This contract | Decided 2026-12-26 by record [`2026-12-06-settings-reminders`](../../decisions/2026-12-06-settings-reminders.md); not built. The record says which reminders there are |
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

**Decided by the maintainer on 2026-12-26:** choice B of [`2026-12-06-settings-appearance`](../../decisions/2026-12-06-settings-appearance.md), a choice of Dark, Light or follow the phone, kept on this phone. It is built. The rest of this contract stays proposed.

- Settings' first card, "Appearance", offers Dark, Light and Follow the phone. The app follows the phone until he chooses, as it does today.
- The app changes at once, while the phone stores his choice. If it cannot be stored, the app goes back to the last look that was, and the card says so, also if he had left Settings meanwhile.
- It is read before the first frame, so the app does not open in the other look first. If it cannot be read, the app follows the phone. If it has not been read after 3 seconds, the app opens all the same, following the phone, gives that read up, and takes his look when its next read is answered, so he may see it change just after it opened.
- What he chose since the app was opened comes before anything read from the phone. If the read after the start fails, the app stays in the look it was started with.
- The card says "Kept on this phone." where the settings are kept, and "Kept until the app is closed." where they are not, as in the web preview.
- It is one row in the settings table the phone already has. The database does not change. The app sends it nowhere, so a new install starts at Follow the phone, unless the phone's own backup puts the old data back; that was not tried.

**Tests:** `mobile/test/features/settings/appearance_test.dart` and `settings_repository_test.dart`: the three choices on a dark and on a light phone, close and reopen on a real SQLite file, a save that fails, what a screen reader is given (names, selection and actions; what one says aloud is not checked) and 3.12 times the text size. Golden images `settings_dark.png` and `settings_light.png`; the maintainer has not approved these images.

**Not verified:** any device or emulator, iOS, and the launch screen before the app draws, which follows the phone.

## Authorization, privacy and data ownership

| Actor | Resource | Read | Write |
|---|---|---|---|
| The man | The settings this contract owns (appearance, reminders, the download), on this phone | Yes | Yes |
| The man | What those settings send with his account | As FNS-005 lists | As FNS-005 lists |
| Anyone else | The settings this contract owns | **No** | **No** |

- The settings this contract owns are never read by another member, a leader or a server, except what FNS-005 lists as sent with his account. Every other control in Settings follows the data access of the contract that owns it: the switch that hides him from the individual ranking, for one, is honoured on the server under FNS-006 (Q2).
- An export, if its record chooses one, is made on the phone and goes only where he saves or shares it.
- A reminder, if its record chooses one, is scheduled on the phone, says nothing private on a locked screen, and quotes no scripture.

## Failure, offline and migration behavior

- A setting that cannot be saved says so, and the control stays where the store has it, as the preview switch does (FNS-002).
- A reminder whose permission he refuses is off, and the section says why, once.
- An export that fails says so and leaves nothing half-written where he chose to save it.
- New settings kept on the phone are added with a migration tested on a real file, as earlier schema changes were.
- Undecided items are named above, each with its open record.

## Evidence and traceability

- The Atlas: screen `settings` and its items Appearance, Profile, Logging, Service record, Goal and targets, Food mode, Reminders, Health, Privacy, Export and Legal; the parity row "Settings" (reminders and health are stubs in the prototype; delete is incomplete, U8).
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings page, sections `h-s-guide` to `h-s-acct`. Described, not decided; see the design page.
- `mobile/lib/src/features/settings/` implements the existing FNS-002 settings and Appearance under Settings-Q1 B.
- NOT VERIFIED: nothing here has run on a device or an emulator. Only appearance is built.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| Does the first release send daily reminders, and which? | `2026-12-06-settings-reminders`: decided 2026-12-26, B. This page is not brought into line with it yet | Reminders |
| Where does he download his data, and what does it gather? | `2026-12-06-settings-download-my-data`: decided 2026-12-26, A. This page is not brought into line with it yet | Export |
