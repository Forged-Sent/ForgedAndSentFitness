---
kind: feature-spec
feature_id: FNS-008
status: proposed
risk: high
owner: maintainer
source_ref: claude/health-contracts-flutter
source_sha: d99a4737c0028384f4bd4d58d2c4e614c56600bd
approved_by: none
test_plan: check-in rules for every combination of signals with two of three poor signals as the threshold, a drop in reps across two comparable sessions triggers the lighter suggestion, the lighter session lasts three sessions and cuts sets by the table with three or more reps left, pain or a little pain before a workout overrides every other signal, Stop Pain offers skip and end and never another loaded lift, the Stop screen shows exactly one fixed emergency line and stores nothing about it, the pain screens hold no diagnosis and no claim that core work protects the back, a privacy test that check-in answers and pain reports reach no shared document score log line analytics event or sync request, widget tests of the five screens
verified_tests: none
implementation_paths: none
verification: none
---

# Pre-session check-in and pain flow (proposed)

**Not approved.** A draft for the maintainer. It holds health-related data, so only the maintainer can approve it. Nothing here is built. See [design](design.md) and [tasks](tasks.md).

First drafted in pull request #100 (branch `claude/review-contracts-setup-and-check-in`, from `main` at 49104c9). Carried over to a branch from `main` and revised on 2026-11-30 with the maintainer's answers of 2026-11-28. **It is built for the Flutter app**, which is the pilot app (decided 2026-11-28).

## Approved user outcome and scope

**Source.** Feature 2 of the maintainer's response to the independent fitness review of 2026-11-24 (review copy at commit 49104c9). The maintainer looked at two versions of a five-screen mockup on 2026-11-24, cut the pain screens down, and said he was good with the second version. The rules below are written from his prompt, that session and his answers of 2026-11-28, **not from the HTML prototype**.

**The rule that governs every item:** there is no coach or clinician inside the app. When a signal is unclear, the app takes the easier option, stops, or refers him to his doctor.

**What he sees**

1. **A thirty-second check before a workout:** sleep last night, soreness (normal, more than usual, none), any pain right now (no, a little, yes), drive to train (low, normal, high). The app adds one line from his own log when recent performance has dropped. He can skip the check.
2. **Two of three poor signals, or a drop in reps across two sessions:** the poor signals are rough sleep, more soreness than usual, and low drive (decided, item 1). The app suggests a lighter session for three sessions (decided, item 2). The lighter session cuts sets by this table, and asks for three or more reps left in each set (decided, item 3):

   | Sets as written | Sets in the lighter session |
   |---|---|
   | 3 | 2 |
   | 4 | 3 |
   | 5 | 3 |
   | 6 | 4 |

   It shows what changes on each lift. He can train the lighter session, train it as written, or take a rest day. It is a suggestion and never a lock. These numbers are **pilot defaults** (decided), labelled as such. What makes two sessions comparable is not decided (item 5). What the lighter session does with two sets, or with no set count, is not decided either (record `2026-12-06-fns-008-lighter-outside-table`), nor which two sets of a three-set ramp it keeps (record `2026-12-06-fns-008-lighter-ramps`).
3. **Pain before the workout overrides every other signal.** "A little" pain is treated as pain (decided, item 4). One screen: "Rest today. You said you have pain right now. Do not train on it. If it does not ease, or it worries you, talk with your doctor." One action: mark today as rest. He can change his answer.
4. **A Stop · Pain button on every lift** in a workout.
5. **Stop · Pain:** "Stop this lift. Put the weight down and rest. Do not push through pain. If it does not ease, or it worries you, talk with your doctor." Two choices: skip this lift and carry on, or end the workout here. **No other lift is offered in its place.** Nor is the workout page's "Alt" offered on a lift where he tapped it (record [`2026-12-06-workout-swaps`](../../decisions/2026-12-06-workout-swaps.md), A, decided 2026-12-26).
6. **One fixed emergency line on the Stop screen** (decided, item 7): one line of text that never changes, with no symptom list, no question, and nothing stored. **Its words are proposed, not approved, and BLOCKED on the maintainer's approval of the exact words** (record `2026-12-05-emergency-line-words`). The draft, which the maintainer gave and has NOT approved:

   > For chest pain, fainting or trouble breathing, call emergency services.

**The maintainer's decision of 2026-11-24, which departs from his own prompt and the reviewer's list.** The prompt asked that Stop · Pain show the stop rules and that pain and emergency wording come from the coaching files. Shown that version, he said: "I don't want those options. To detailed and should be with there doctor." So the pain screens do **not** show a list of stop rules, a list of emergency signs, an "I need help now" button or a question about where it hurts, and the app stores no pain location. It is recorded here so a reviewer can see it was deliberate. **On 2026-11-28 he added the one fixed emergency line above**, and kept the rest out: "The stop-rule list and "where does it hurt" stay out."

**Acceptance (the maintainer's, as it stands after those decisions):** the pain screens make no diagnosis and no claim that core work protects the back. The Stop screen has exactly one emergency line, its text is fixed, and nothing about it is stored.

**Out of scope:** the health check at plan setup ([FNS-007](../plan-setup-and-screening/requirements.md)); progression from the log (feature 5); the after-workout check; any message to another person; any export or report of pain reports (decided, item 8).

## Authorization, privacy and data ownership

- **Private (the maintainer's rule):** "Injuries, symptoms, pain reports, body measurements and screening answers are private. They stay on the device unless I decide otherwise, and must never appear in group queries or scoreboards."
- **What is kept:** the check-in answers for a session; whether he took the lighter session; that Stop · Pain was tapped, on which lift and when. **Not kept:** where it hurt, a description, a severity, anything about the emergency line.
- **Where.** On the device only, in his own database file (decision Q8's pattern). No shared document, score, log line or analytics event. A skipped lift or a rest day taken for pain looks, to anyone else, like any other skipped lift or rest day.
- **Sign-in and sync.** The proposed S4a contract (FNS-005) sends a man's finished workouts to his own account and nothing about his body. Under it the check-in answers and the Stop · Pain records never leave the phone, and a finished workout that was shortened by Stop · Pain carries no mark that says so.
- **Scoring.** BLOCKED: whether a day marked as rest for pain, or a workout ended by Stop · Pain, counts for or against anything scored. Nothing is assumed. Record `2026-11-24-fns-008-scoring-rest-for-pain`.
- **Negative tests:** no check-in answer and no pain report reaches a group query, a board, a log line, a crash report or a sync request.

**Decided by the maintainer on 2026-11-28**, in conversation; each is a decision record:

- **Items 1 to 4** (record `2026-11-28-fns-008-items-1-to-4-pilot-defaults`): "Items 1 to 4: adopt the prototype's numbers as pilot defaults. Two of three poor signals (rough sleep, more soreness than usual, low drive) or a two-session drop in reps. Three sessions. Sets cut 3 to 2, 4 to 3, 5 to 3, 6 to 4, with three or more reps left. "A little" pain is treated as pain: rest."
- **Item 7** (record `2026-11-28-fns-008-item-7-one-emergency-line`): "Item 7: add ONE fixed emergency line on the Stop screen. No symptom list, no questions, nothing stored. Draft wording, which I have NOT approved: "For chest pain, fainting or trouble breathing, call emergency services." The stop-rule list and "where does it hurt" stay out."
- **Item 8** (record `2026-11-28-fns-008-item-8-he-asks-the-men`): "Item 8: I will ask the men directly. Nothing is built and nothing leaves the phone."
- **Item 9** (record `2026-11-28-fns-008-item-9-flutter`): "Item 9: Flutter." With it, "The men's first pilot runs on the Flutter app, not the HTML prototype." (record `2026-11-28-pilot-runs-on-flutter`).

**Unknown, so not approved.** Each waits on the maintainer as an open decision record, named beside it below. Numbers are kept from the first draft.

- **Item 5. "Comparable sessions."** What makes two sessions comparable for the drop in reps. Record `2026-11-24-fns-008-item-5-comparable-sessions`.
- **Item 6. After Stop · Pain.** The first mockup dropped later lifts that load the same area and asked about it at the next check-in. With no location stored, neither is possible. Confirm that the rest of the session simply continues as written when he chooses to carry on. Record `2026-11-24-fns-008-item-6-after-stop-pain`.
- **Item 7, its words.** The emergency line exists (decided); its exact words are not approved. Record `2026-12-05-emergency-line-words`.
- **Item 10. The Flutter workout contract.** [FNS-004](../workout-logging/feature.md), approved, says "The app stores and asks for nothing about his body". This feature stores check-in answers and Stop · Pain taps in the same app. It needs FNS-004 amended, in the pull request that builds it, and that amendment is the maintainer's to approve. Record `2026-11-24-fns-008-item-10-fns-004-and-body-data`.
- **Scoring** (above) and **a plain Back on Stop · Pain** (below) are BLOCKED too: records `2026-11-24-fns-008-scoring-rest-for-pain` and `2026-11-24-fns-008-plain-back-on-stop-pain`.
- **A lighter session outside the table** (two sets, or no set count): record `2026-12-06-fns-008-lighter-outside-table`; and which two sets of a three-set ramp it keeps: record `2026-12-06-fns-008-lighter-ramps`.
- **Phone backups** of check-in answers and Stop · Pain taps: record `2026-12-06-fns-008-phone-backups`.

## The prototype's build of 2026-11-24 (v256): a reference

At the maintainer's direction the HTML prototype carries this feature as v256, before this page is approved. **It is a reference, not a source of rules and not a target**: Flutter is the pilot app. On 2026-11-28 the maintainer took its numbers as the pilot defaults (above). Other things it does are not rules for Flutter: check-in answers and Stop · Pain taps are kept in the browser's storage on that device only, which no longer blocks anything; ending a workout through Stop · Pain counts as any finished workout does, which is the open scoring question; and its dialog has a close button that records nothing, which is the open question of a plain Back.

## Failure, offline and migration behavior

- **Everything is local**, so it works the same with no network. Whether these answers go into the phone's own backup is open: record `2026-12-06-fns-008-phone-backups`.
- **He skips the check:** the workout is as written. Skipping is not a poor signal.
- **No log yet** (a new man): the performance line is left out; the other four answers still work.
- **A save fails:** the screen says the check was not saved. If he answered pain or a little pain, the pain screen still shows and its one action, rest today, still holds: a failed save never opens the workout past a pain answer (rule 3). With no pain answer, the workout opens as written. Tested with a save that fails, for each of the three pain answers.
- **He taps Stop · Pain by mistake:** "Skip this lift and carry on" is not the only way back. BLOCKED: whether there is a plain Back that records nothing. Record `2026-11-24-fns-008-plain-back-on-stop-pain`.
- **Accessibility:** Stop · Pain is reachable with one tap and by a screen reader on every lift; its colour is not its only signal. The emergency line is read by a screen reader as part of the Stop screen.
- **Migration (Flutter):** the check-in and stop records are new tables in his database file. The migration is tested on a real file against the frozen schema of each earlier version, as the workout's was.
- **Rollback:** removing the feature leaves workouts as written and deletes the stored answers.

## Evidence and traceability

- Maintainer's prompt and session of 2026-11-24; the mockup "Feature 2 · Pre-session check-in and pain flow", version 2 (five screens), was shown in that session and is not in the repository.
- Decision Q8 on the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page. The maintainer's answers of 2026-11-28 are decision records under `docs/decisions/`, named by id above; they are on `main`, from the decision-records pull request (branch `claude/decision-records`). The open records for the items still undecided are added by this pull request, each named beside its item above, except the record for the words of the emergency line, `2026-12-05-emergency-line-words`, which is on `main`.
- Baseline: `main` at d99a473. The first draft's baseline was 49104c9.
- Checks run: `python3 tooling/knowledge/check.py`. NOT VERIFIED: everything in this file is intent.
