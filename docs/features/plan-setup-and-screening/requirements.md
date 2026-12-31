---
kind: feature-spec
feature_id: FNS-007
status: proposed
risk: high
owner: maintainer
source_ref: claude/health-contracts-flutter
source_sha: d99a4737c0028384f4bd4d58d2c4e614c56600bd
approved_by: none
test_plan: placement rules for every level and history answer, a red-flag answer stops plan building for each of the four questions, no beginner prescription holds a single above RPE 7, Foundation applied as level modifiers for four weeks and offered as a choice to every level but beginner, equipment inventory to movement matching with a missing pattern reported, a privacy test that screening answers reach no shared document score log line analytics event or sync request, setup screens as widget tests, restart keeps the plan and the answers on a real SQLite file
verified_tests: none
implementation_paths: none
verification: none
---

# Plan setup and health screening (proposed)

**Not approved.** A draft for the maintainer. It holds health-related data, so only the maintainer can approve it. Nothing here is built. See [design](design.md) and [tasks](tasks.md).

First drafted in pull request #100 (branch `claude/review-contracts-setup-and-check-in`, from `main` at 49104c9). Carried over to a branch from `main` and revised on 2026-11-30 with the maintainer's answers of 2026-11-28. **It is built for the Flutter app**, which is the pilot app (decided 2026-11-28).

## Approved user outcome and scope

**Source.** Feature 1 of the maintainer's response to the independent fitness review of 2026-11-24 (review copy at commit 49104c9): the reviewer's verdict was a conditional pilot, and asked that the app place a man on a plan he can do safely. The maintainer looked at a mockup of six screens on 2026-11-24 and said he was good with it. The rules below are written from his prompt, that session and his answers of 2026-11-28, **not from the HTML prototype**.

**The rule that governs every item:** there is no coach or clinician inside the app, so each safeguard works alone. When an answer is unclear, the app takes the easier option, stops, or refers him to his clinician.

**What he sees: five steps, then a plan**

1. **You and your goal.** Main goal (get stronger, build muscle, conditioning, athletic and combat), how long he has trained with weights, how consistent he has been in the last three months, and his level (beginner, intermediate, advanced). The app suggests a level from his answers and he can change it.
2. **Your week.** Three training days or three plus an optional fourth, time per session (30 minutes, 45 minutes, longer is fine), his rest day, and his lifting days. With three, the fourth day is a rest day on which he can still start its workout, and that workout does not check Today's Workout box (record `2026-12-05-rest-day-activity`, A, decided 2026-12-12).
3. **What you have.** An inventory he ticks: bench, rack with safeties, barbell and plates, dumbbells, pull-up bar, bands, a secure anchor for bands, kettlebell, medicine ball, sled, stairs or a step, floor space to lie down. One more question: whether jumping and running are fine or he wants low impact. When a movement pattern cannot be matched with what he has (for example an overhead pull with no bar and no secure anchor), the app says so on this step and again on the plan.
4. **Health check.** The red-flag questions, and the body areas to work around (knee, hip, low back, shoulder, elbow or wrist, nothing). The maintainer confirmed on 2026-11-24 that these questions stay as shown in the mockup and are not shortened. The red-flag questions are the four in his prompt, with no question added (decided, item 1); the mockup's fifth question, which this draft had added, is gone.
5. **Your plan.** The program the app recommends, what it changed for him (swaps for a body area, a missing pattern), and the Foundation start.

**Swaps for a body area, and lasting swaps, belong here.** On the workout page he can put another lift in one's place for that session only, from the seed's alternates for missing equipment or low impact (decided by the maintainer on 2026-12-26, record [`2026-12-06-workout-swaps`](../../decisions/2026-12-06-workout-swaps.md), A). That list is not checked against the restrictions he gives here, and says so.

**Red flags stop the build.** The prompt names: chest pain; dizziness or fainting during exercise; recent surgery; a medication that affects exercise; and, for the women's library, pregnancy or postpartum. Any one of them stops plan building. "Recent surgery" has no time limit (decided, item 2). He sees "Talk with your clinician first", with no diagnosis and no plan. The rest of the app (devotional, journal, his brothers) stays open to him.

**Foundation.** Foundation is built as level modifiers on his program for four weeks (decided, item 3). The maintainer's answers of 2026-11-24 put them, for the prototype, as one fewer set, effort 5 to 7 and low impact; his prompt's Foundation also has no singles. Foundation is mandatory for a beginner and a choice for every other level (decided, item 4). Which three easier movements it uses is not decided (item 6).

**Heavy singles** are blocked for beginners only (decided, item 5). Other levels keep the programs' singles.

**Acceptance (the maintainer's):** no beginner is placed on a prescription with a single above RPE 7.

**Out of scope:** the pre-session check-in and pain flow ([FNS-008](../session-check-in-and-pain/requirements.md)); applying restrictions to warm-ups, recovery days, challenges and custom routines (feature 3, no contract yet); progression and missed sessions (feature 5); calorie or macro targets; body measurements.

## Authorization, privacy and data ownership

- **Private (the maintainer's rule):** "Injuries, symptoms, pain reports, body measurements and screening answers are private. They stay on the device unless I decide otherwise, and must never appear in group queries or scoreboards."
- **Owner.** The answers belong to one owner. Before sign-in the owner is the local profile (decision Q10).
- **Where they are kept.** On the device only, in his own database file on the phone, as decision Q8 has it for the journal and body data. Not sent to a project server, not part of any shared document, score, log line or analytics event. The red-flag answers and the body areas are the sensitive part; goal, days and equipment are plan settings.
- **Sign-in and sync.** The proposed S4a contract (FNS-005) sends a man's finished workouts to his own account. Under it the screening record never leaves the phone, and nothing about his body is sent. Whether his plan settings sync was S4a's question W3, decided on 2026-12-07, choice B (record [`2026-11-30-s4a-w3-workout-plan-sync`](../../decisions/2026-11-30-s4a-w3-workout-plan-sync.md)): they do.
- **No server authority is involved.** Nothing here writes a score.
- **Negative tests:** a screening answer, a body area or the fact that plan building was stopped never reaches a group query, a board, a log line, a crash report or a sync request.

**Decided by the maintainer on 2026-11-28**, in conversation; each is a decision record:

- **Items 1 to 5** (record `2026-11-28-fns-007-items-1-to-5-prototype-answers-hold`): "Items 1 to 5: my prototype answers of 2026-11-24 hold for Flutter too. The four health questions in my prompt and no added question. No time limit on "recent surgery". Foundation as level modifiers for four weeks. Foundation mandatory for a beginner and a choice for others. Heavy singles blocked for beginners only."
- **Item 10** (record `2026-11-28-fns-007-item-10-flutter-is-the-pilot-app`): "Item 10: Flutter is the pilot app." With it, "The men's first pilot runs on the Flutter app, not the HTML prototype." (record `2026-11-28-pilot-runs-on-flutter`).
- **Item 11** no longer blocks anything: the prototype is a reference, so where it keeps these answers does not decide how Flutter keeps them.

**Decided by the maintainer on 2026-12-12**, record `2026-12-05-reorder-exercises`, choice A: a new order he gives the exercises of a workout holds for that session only, and the two lifts of a superset move together as one block. His plan is not changed by it, and next week the plan's order comes back. Nothing in this contract stores an order of his own for a day's exercises. Whether his plan should keep a new order for the same workout in later weeks, as his note with that answer asks, is the open record `2026-12-12-keep-a-new-exercise-order-for-later-weeks`.

**Unknown, so not approved.** Each waits on the maintainer as an open decision record, named beside it below. Numbers are kept from the first draft.

- **Item 6. The three easier movements for Foundation** (hands-elevated push-up, band-assisted pull-up, knee plank are named as candidates). Record `2026-11-24-fns-007-item-6-foundation-easier-movements`.
- **Item 7. The 45-minute promise** (a ceiling with an elective arm finisher is the maintainer's lean, not a decision). It sets what "45 minutes" in step 2 commits the app to. Record `2026-11-24-fns-007-item-7-the-45-minute-promise`.
- **The 30-minute choice in step 2.** What choosing 30 minutes commits the app to. Record `2026-12-06-fns-007-the-30-minute-choice`.
- **Item 8. Coming back after a red flag.** The mockup has "I have talked with my clinician", which asks the questions again. Whether his say-so is enough is not decided. Record `2026-11-24-fns-007-item-8-back-after-a-red-flag`.
- **Item 9. Wording.** This flow says "clinician"; the pain screens in FNS-008 say "doctor", as the maintainer put it on 2026-11-24. One word or both. Record `2026-11-24-fns-007-item-9-clinician-or-doctor`.
- **Item 12. Phone backups, sign-out and export** for these answers: the journal's answers ([FNS-003](../private-journal/requirements.md)) are not assumed to carry over. Record `2026-11-24-fns-007-item-12-backups-sign-out-export`.

## The prototype's build of 2026-11-24 (v256): a reference

At the maintainer's direction the HTML prototype carries this feature as v256, before this page is approved. **It is a reference for the screens and for his answers of that day, not a source of rules and not a target**: Flutter is the pilot app. His answers that day, which settled items 1, 3, 4 and 5 for the prototype and which he kept for Flutter on 2026-11-28: the health check is the four questions in his prompt (no added question, no time limit on "recent surgery"); Foundation is level modifiers for four weeks (one fewer set, effort 5 to 7, low impact); Foundation is mandatory for a beginner and a choice for others; heavy singles are blocked for beginners only. In the prototype the health-check result is kept in the browser's storage on that device only, and body areas stay with his private settings, as before; that no longer blocks anything. Added there and not in the mockup: a "Cables and machines" item in the inventory, which is not part of this contract unless the maintainer adds it.

## Failure, offline and migration behavior

- **Everything is local**, so it works the same with no network.
- **He leaves partway.** Nothing is a plan until step 5 is confirmed. BLOCKED: whether partial answers are kept. Record `2026-11-24-fns-007-partial-answers`.
- **A save fails:** the screen says so, his answers stay on screen, and no plan is started. A new red flag that cannot be saved still stops training: while it is not stored, Start is not offered on his existing plan, and the screen offers to save it again. If the app is closed before it is stored, the answer was never kept, so the next health check starts from his stored answers; nothing claims more than that. Tested with an existing plan, a save that fails, and a reopen of the page.
- **He changes an answer later** (a new restriction, new equipment, a new red flag): the plan is rebuilt from the answers; a new red flag stops training until he has cleared it. BLOCKED: whether changing the program restarts the plan's day count. Record `2026-11-24-fns-007-program-change-and-day-count`.
- **A man who already has a plan** (today every member in Flutter gets Forged, a full gym, rest on Sunday): BLOCKED, whether he is asked the health check before his next workout. Record `2026-11-24-fns-007-existing-plan-and-health-check`.
- **The library is not there yet.** The women's seed folder, the six coaching files and the program fixes land on another branch. Field names are not assumed; ask before using one.
- **Accessibility:** every question is answerable with large touch targets and a screen reader; colour never carries a meaning alone.
- **Migration (Flutter):** the plan settings and the screening record are new data in his database file. The migration is tested on a real file against the frozen schema of each earlier version, as the workout's was.
- **Rollback:** removing the feature leaves the earlier fixed plan working and deletes the stored answers.

## Evidence and traceability

- Maintainer's prompt and session of 2026-11-24; the mockup "Feature 1 · Onboarding and plan setup" (six screens) was shown in that session and is not in the repository.
- Decisions Q8 and Q10 on the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page. The maintainer's answers of 2026-11-28 are decision records under `docs/decisions/`, named by id above; they are on `main`, from the decision-records pull request (branch `claude/decision-records`). The open records for the items still undecided are added by this pull request, each named beside its item above.
- The Flutter app's plan today: [FNS-004](../workout-logging/feature.md) and the plan row in `mobile/lib/src/storage/app_database.dart` (program, equipment, rest day, lifting days, the fourth day, the start day).
- Baseline: `main` at d99a473. The first draft's baseline was 49104c9. The work board's Later row "Plan setup and editor" is the Flutter gap this fills.
- Checks run: `python3 tooling/knowledge/check.py`. NOT VERIFIED: everything in this file is intent.
