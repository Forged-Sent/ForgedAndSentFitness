---
kind: feature-spec
feature_id: FNS-005
status: proposed
risk: high
owner: maintainer
source_ref: claude/s4a-contract-revision
source_sha: d99a4737c0028384f4bd4d58d2c4e614c56600bd
approved_by: none
test_plan: emulator rules tests for every row of the rules table with the negative cases listed under Negative tests, outbox tests for send-once and retry and replay and server read-back for events and for finished workouts, plan tests for a change confirmed by its id read back from the server and for the change the server receives last winning on two phones and for a plan the app makes never replacing the plan his account holds, ordering rule R2 tests on the phone including an event of another box that waits for a late arrival, adoption tests with the second tap on No, sign-out and erase and account-switch tests on a real SQLite file, account deletion tests with a request id including a retry that reaches the server before the first request, an account deletion test that lists every owned path, one two-device run on emulators with a box, a finished workout and a plan change
verified_tests: none
implementation_paths: none
verification: none
---

# S4a: sign-in, his own data on his account, sign-out, account deletion

The first half of build step S4 of the [prototype-to-Flutter review](../../reviews/2026-11-10-prototype-to-flutter/02-BUILD-PLAN.md). This is a **proposed** contract drafted by Claude, revised on 2026-11-30 with the maintainer's answers of 2026-11-28, and brought into line on 2026-12-07 with his answers to W1, W2 and W3. Only the maintainer can approve it. **Nothing in it is built.** There is no code under `mobile/`, `firebase/` or `functions/` for any of it, no `functions/` folder, and no cloud Firebase project.

Companion pages: [design](design.md) and [tasks](tasks.md). The second half, groups, teams, scoring and the board, is the [S4b stub](../groups-teams-board/requirements.md).

## Why there are two halves

On 2026-11-19 the maintainer split S4:

- **S4a** (this contract): sign-in, his own data kept on his account, sign-out, account deletion.
- **S4b**: groups, teams, scoring, the board.

The split, and every answer this contract rests on that the maintainer gave in conversation, is a decision record under `docs/decisions/`, named below by its id. Those records are added by the decision-records pull request (branch `claude/decision-records`). The [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page keeps Q1 to A3; the build plan still describes one S4.

**No points exist anywhere in S4a.** No Cloud Function reads a man's events or workouts, nothing is scored, and no other man can read anything of his. Today stays as decision Q5 leaves it: point values hidden, with the "preview, not official" switch.

## How to read this page

- **Decided** means the maintainer's answer is on the Decisions page (Q1 to A3), in an accepted record, or in a decision record, and it is quoted or cited.
- **Decided** with a date means the maintainer answered it in conversation that day. Its decision record is named.
- **Proposed** means Claude's draft. It is not a decision. Approving this contract approves the proposals in it.
- **BLOCKED** means the maintainer has not answered it. Each BLOCKED question lists its options, what each costs, and Claude's pick, and has an open decision record. Where the design depends on one, it is written for the pick so that the rest can be read, and the place says so. **Approving this contract does not answer a BLOCKED question.**
- **Parked** means it belongs to S4b. It is listed in the [S4b stub](../groups-teams-board/requirements.md) and is not asked here.

## Decisions this rests on

| Decision | The answer | Status |
|---|---|---|
| Q10, use before sign-in | A man may use the app before signing in, with a local profile adopted at first sign-in | Decided ([Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)) |
| Q9, day boundary | The device's local date at the moment of the action, stamped on the event with the UTC offset | Decided |
| Q8, journal | "Device-only with manual export for the pilot. But architect for future case of sync and encrypted" | Decided |
| Q5, points on screen | Hidden until server scoring exists; a Settings switch shows the prototype's values labelled "preview, not official" | Decided |
| The completion event's key | Option A: the event id is the only key (2026-11-11) | Decided ([Architecture](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md), journey J1) |
| Standing rules | Private prayers, reflections, nutrition, injuries and body measurements never appear in group queries. Emulator-first, no cloud project on contributor devices. Firebase's cache alone is not durable enough for offline work | Decided (`AGENTS.md`, ADR-0002) |
| Faith participation is private | No leader, admin client or Function reads a journal. Which box a man did on which day is his own | Decided (Q4; ADR-0009) |
| The split into S4a and S4b | As above | Decided 2026-11-19 (record `2026-11-19-s4-split-into-s4a-and-s4b`) |
| Which unreplaced completion event wins (was B1) | Rule R2: longest chain, then event id | Decided 2026-11-19 (record `2026-11-19-r2-which-unreplaced-completion-event-wins`). The rule is written out in [Architecture](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md), journey J1 |
| The account and the phone both have days (was B9) | Keep both. Never ask him about any of them | Decided 2026-11-19 (record `2026-11-19-s4a-keep-both-account-and-phone-days`) |
| A signed-out profile that holds something when he signs in | Ask once, "Are these yours?". "No" leaves that data untouched as a signed-out profile; it is never deleted or merged. An empty profile is not asked about | Decided 2026-11-19 (record `2026-11-19-s4a-are-these-yours`) |
| After a "No" | That signed-out profile is never offered again, to any account. It stays signed-out only | Decided 2026-11-20 (record `2026-11-20-s4a-declined-profile-never-offered-again`), and kept as written on 2026-11-28 (H3 below) |
| A second tap on "No" (was H3) | "keep my rule of 2026-11-20 as written. Add a second tap on "No" that says the days stay on this phone only." | Decided 2026-11-28 (record `2026-11-28-s4a-h3-second-tap-on-no`) |
| A "No" by mistake (was O4) | "a "No" is final, with the second tap from H3 as the guard." | Decided 2026-11-28 (record `2026-11-28-s4a-o4-no-is-final`) |
| What stays on the phone at sign-out (was B10) | His file stays on the phone, locked to his account. There is also a separate "Sign out and erase this phone" | Decided 2026-11-19 (record `2026-11-19-s4a-sign-out-keeps-file-and-separate-erase`) |
| Unsent events at sign-out, and what the phone shows after (was O3) | "default accepted (warn, keep unsent events, send at next sign-in; after sign-out the phone shows the signed-out profile)" | Decided 2026-11-28 (record `2026-11-28-s4a-o3-unsent-events-and-after-sign-out`) |
| Account deletion (was B14) | It is part of S4a. He is warned, then his file on that phone is erased. An export is offered only if the app already has one; S4a adds none | Decided 2026-11-19 (record `2026-11-19-s4a-account-deletion-in-s4a`) |
| A deletion receipt on the server (was H1) | "accept the rare case. No server receipt. Revisit before any cloud project." | Decided 2026-11-28 (record `2026-11-28-s4a-h1-no-deletion-receipt`) |
| A retry of a deletion request (was H2) | "accept the proposed fix (a request id made on the phone on every request, recorded with the marker; a retry is answered by that id; a refusal is final only for the id it was given to)" | Decided 2026-11-28 (record `2026-11-28-s4a-h2-request-id-on-every-deletion-request`) |
| His files on his other phones when he deletes his account (was O1) | "his files on his other phones are not erased. Default accepted." | Decided 2026-11-28 (record `2026-11-28-s4a-o1-other-phones-not-erased`) |
| Working out states again after a download (was H4) | "accept the proposed fix (also work out again every event that names a newly arrived id, whatever box it belongs to)" | Decided 2026-11-28 (record `2026-11-28-s4a-h4-rework-every-event-naming-an-arrival`) |
| Workout logs (was O2) | "CHANGED FROM THE DEFAULT. Workout logs sync in S4a." | Decided 2026-11-28 (record `2026-11-28-s4a-o2-workout-logs-sync`). What follows from it is under [Workout logs](#workout-logs-and-his-plan-what-is-decided) |
| Two of his phones change one workout (was W1) | "A workout travels once, when it is finished. Nothing in progress leaves the phone, so no two phones can change one workout. Two workouts of one day, from two phones, are both kept." | Decided 2026-12-06, option A (record [`2026-11-30-s4a-w1-two-phones-change-one-workout`](../../decisions/2026-11-30-s4a-w1-two-phones-change-one-workout.md)). The contract was written for this option |
| Rest-timer state (was W2) | "It never leaves the phone. A phone alerts only for a rest started on it." | Decided 2026-12-07, option A (record [`2026-11-30-s4a-w2-rest-timer-state-sync`](../../decisions/2026-11-30-s4a-w2-rest-timer-state-sync.md)). The contract was written for this option |
| His workout plan (was W3) | "It syncs as one document he replaces; the change the server receives last wins." | Decided 2026-12-07, option B (record [`2026-11-30-s4a-w3-workout-plan-sync`](../../decisions/2026-11-30-s4a-w3-workout-plan-sync.md)). The contract was written for option A; what B changes is listed [under W3](#w3-does-his-workout-plan-sync) |
| Per-device sign-out (was B15) | Build "Sign out of this phone" and "Sign out everywhere". Decide per-device sign-out later | Decided 2026-11-19 (record `2026-11-19-s4a-per-device-sign-out-later`; the earlier draft's default). It stands after the sign-in design's approval below |
| Server language and cloud project (was B19) | TypeScript on the Node version CI already uses, in the emulator only. No cloud project | Decided 2026-11-19 (record `2026-11-19-s4a-server-typescript-emulator-only`; the earlier draft's default) |
| The terms text (was O5) | "default accepted (checkbox built, placeholder text, emulator only)" | Decided 2026-11-28 (record `2026-11-28-s4a-o5-terms-placeholder`) |
| Sign-in: Apple, Google, or email and password, behind the 18+ terms checkbox; no app lock; the security baseline | "I approve it as written. Apple, Google, or email and password, behind the 18+ terms checkbox. No Face ID or app lock. The security baseline on that page." ([sign-in design](../../design/sign-in.md)) | Decided 2026-11-28 (record `2026-11-28-sign-in-design-approved`). Its Settings screen lists per-device sign-out; that stays for later, by the decision of 2026-11-19 above |

## Outcome to approve

Nothing in this section is approved yet. It is what the maintainer is asked to approve.

**What a man can see when S4a is done**

1. **Sign in.** He ticks the 18+ terms box and continues with Apple, with Google, or with email and password. He stays signed in on that phone until he signs out. (Decided 2026-11-28: the sign-in design.)
2. **His days come with him, if they are his.** When he signs in on a phone that was used signed out, he is asked once, "Are these yours?". Yes moves those days, that journal and those workouts into his account's data on the phone, and his plan as the design proposes (a plan he set there comes with him; the plan the app made there does not replace one his account's file already holds). No asks for a second tap, which says the days stay on this phone only; after it, they stay where they were, untouched, and that data is never offered to an account again. If nothing was there he is not asked. (Decided: Q10; decided 2026-11-19 and 2026-11-20; decided 2026-11-28: the second tap, and a No is final.) If his account already has days, both sets are kept and he is never asked to choose between them. (Decided 2026-11-19.)
3. **His completions are kept on his account, once each.** A box he checks offline is sent when the phone is back online. Sending it twice changes nothing. (Decided: the event id is the only key. Proposed: the outbox in [design](design.md).)
4. **A second phone shows the same days.** He signs in on another device and his days are there. If two devices changed the same box without seeing each other, rule R2 settles it, the same way on both. (Decided 2026-11-19: R2.)
5. **His finished workouts are kept on his account, and his other phones show them.** A workout he finishes offline is sent when the phone is back online, once. On his other phones it is in his history, and its sets are "last time" for each lift. A workout still in progress never leaves the phone it was started on, and a running rest timer never does either, so only that phone alerts him. (Decided 2026-11-28: workout logs sync. Decided 2026-12-06, W1: a workout travels once, when it is finished. Decided 2026-12-07, W2: rest-timer state never leaves the phone. Proposed: how.)
6. **His plan is the same on his phones.** His workout plan (the program, the equipment, the rest day, the lifting days, the fourth day and the start day) is kept on his account as one document. A change to it on one phone is on his other phones once each has reached the server; if two phones change it without seeing each other, the change the server receives last is his plan on every phone. The plan the app makes by itself, the first time Train opens on a phone, never replaces a plan his account already holds. No screen on `main` changes the plan yet: Train makes the default, and a screen that changes it is later work. (Decided 2026-12-07, W3: it syncs as one document he replaces; the change the server receives last wins. Proposed: how, and the rule for a plan the app makes.)
7. **Sign out.** His data stays on the phone and can be opened again only by signing in to his account. He is told how many days and workouts are not sent yet, and whether a change to his plan is not; they stay in his file and are sent at his next sign-in (decided 2026-11-28, O3, for days; proposed for workouts and the plan). The phone then shows its signed-out profile. A second account on the same phone sees none of his data. (Decided: build plan S4 "Done when"; decided 2026-11-19: the file is kept; decided 2026-11-28: O3.)
8. **Sign out and erase this phone.** A separate, explicit action removes his data from that phone. (Decided 2026-11-19.)
9. **Sign out everywhere.** Every phone signed in to his account is signed out. (Decided 2026-11-28: the sign-in design. Decided 2026-11-19: it is in S4a.)
10. **Delete his account.** Everything of his on the server is deleted, and the sign-in itself. He is warned, and then his data on that phone is erased, journal included. His files on his other phones are not erased. (Decided 2026-11-19; decided 2026-11-28: H1, H2, O1. Proposed: how.)

**Not in S4a**

- Groups, teams, points, the board, hiding from the ranking, owner tools, the "ask the brothers to pray" action: all S4b.
- Any sync of the journal or of body data (Q8). Nothing about his body syncs. Households and youth. A cloud deployment.
- Per-device sign-out (decided 2026-11-19: later). A deletion receipt on the server (decided 2026-11-28: not before a cloud project is looked at again).
- A workout in progress on his other phones: nothing in progress leaves the phone (decided 2026-12-06, W1). Rest-timer state: it never leaves the phone (decided 2026-12-07, W2).
- The phone's own settings (the preview-points switch, whether he has been asked to allow rest alerts) never leave the phone (proposed).

**Acceptance**

From the build plan's "Done when", the parts that belong to S4a:

- Rules tests: a man cannot read or write another man's events. A signed-out client reads and writes nothing.
- Airplane-mode completions reach his account after reconnect, once each. ("Appear on the board" belongs to S4b.)
- A second account on the same phone sees none of the first account's data.

Added by this contract:

- After account deletion, no document of his is left on the server. The test lists every path in the rules table.
- Two devices given the same events show the same day state, in any order of arrival.
- A workout finished in airplane mode reaches his account after reconnect, once, and a second device shows it with every set. A man cannot read or write another man's workouts.
- His plan changed on one phone is his plan on a second phone once both have reached the server. When two phones change it offline, both end with the change the server received last. A plan the app makes on a new phone never replaces the plan his account holds. A man cannot read or write another man's plan.

The build plan's "a member cannot read another group" and "cannot write totals" belong to S4b. In S4a every path outside a man's own is denied to every client, and the tests check that.

## Authorization, privacy and data ownership

### Actors

| Actor | Who |
|---|---|
| Signed-out client | No Firebase Auth user |
| The man (self) | Authenticated; the uid in the path is his |
| Another signed-in man | Authenticated; a different uid. There are no groups in S4a, so he is a stranger to every other account |
| Cloud Function | Server code using the Admin SDK. S4a has two: "Sign out everywhere" and account deletion. Neither reads the content of an event or a workout. Rules do not apply to Functions; their own checks are in [design](design.md) |

### Data, and who owns it

Written from what `main` stores today (`mobile/lib/src/storage/app_database.dart`, schema version 4) and from [FNS-004](../workout-logging/feature.md).

| Data | Owner | Leaves the phone in S4a? |
|---|---|---|
| His email address, display name and sign-in provider | The man | **Yes**, to Firebase Authentication. This is the first step that holds an identity for him |
| Completion events (which box, which local date, done or not done, when, what it replaces, chain length) | The man | **Yes**, to his own private path. Only he can read them |
| His finished workouts. For each session: its day, the program, the plan's day and week numbers, the title, the kind of session, its minutes, when it started and when it was finished (UTC instants with their offsets), the id of the completion event its finish recorded, and its superset mark. For each exercise: its place, the movement id, the name shown, the prescription text, what a set records, whether a set needs a weight, and the rest timer's full length. For each set: its place, what the plan asked for, the reps or seconds done, the weight on the bar or added to a bodyweight lift, and whether it was ticked | The man | **Yes**, to his own private path, once the workout is finished (decided 2026-11-28: workout logs sync; decided 2026-12-06, W1: a workout travels once, when it is finished). Only he can read them |
| A workout still in progress | The man | **No** (decided 2026-12-06, W1) |
| A rest timer's running end, and the seconds left on a paused one | The man | **No** (decided 2026-12-07, W2). Finishing a workout already clears both |
| His workout plan (program, equipment, rest day, lifting days, the fourth day, the start day) | The man | **Yes**, to his own private path, as one document he replaces; the change the server receives last wins (decided 2026-12-07, W3). Only he can read it. A plan the app makes by itself is sent only while his account holds none, and each change leaves a record of its id (both proposed) |
| His acceptance of the terms (version and server time) | The man | **Yes**, to his own private path |
| The time he last chose "Sign out everywhere"; while his account is being deleted, a marker with the deletion's request id; the server's decision on each deletion request id | The server, about him | Stored on the server; he can read it |
| Day state (what each box shows) | The man | **No.** Each device works it out from his events with rule R2 |
| Journal entries and their changes (Q8) | The man | **No** |
| Fasting (Q3) | The man | **No** |
| Weight, body measurements, injuries, nutrition | The man | **No.** None of them is stored on `main`. The only weight the workout tables hold is the weight on the bar, or the load added to a bodyweight lift; the box for it says not to enter body weight (FNS-004, "Nothing about the body") |
| The phone's settings (the preview-points switch; whether he was asked to allow rest alerts) | The man | **No** (proposed) |

### Rules that follow from decisions

- **Only he reads his events and his workouts.** An event says which box he did on which day; for the devotional that is his faith participation. A workout says what he lifted and when. No other client can read either, and no Function reads them in S4a.
- **Events are create-only, and the document id equals the event id** (decided: P08, journey J4). **Workout documents are create-only too, and each document id equals its row id** (proposed; it follows from W1, decided 2026-12-06: a workout is sent once, when it is finished, and a finished workout never changes).
- **His plan is a document a client may replace** (decided 2026-12-07, W3: "It syncs as one document he replaces; the change the server receives last wins."). Proposed: it is the only document a client may replace; it sits at a fixed path under his own uid; a write replaces all of it, and the rules check every field, as they do an event's; no client deletes it.
- **Clients write facts and his plan, and nothing else.** A client can create its own events, the documents of its own finished workouts and its own agreement record, and create or replace its own plan document. It can write nothing else, anywhere.
- **The journal never leaves the phone** (decided: Q8). The sync worker reads the events table, the three workout tables (sessions, exercises, sets) and the plan table (W3), and no other: not the journal or its changes, not the settings. From those five it sends only the fields in the [rules table](design.md#firestore-rules-as-a-table).
- **Nothing about his body leaves the phone.** On `main` the workout tables hold no body data. A later feature that stores any, such as the check-in and pain flow proposed as FNS-008, keeps it out of what is sent unless the maintainer decides otherwise.
- **Everything outside `users/{his uid}` is denied to every client.** There is no group path in S4a. The one exception is the emulator's smoke path, which exists today and is not part of this contract: it is removed before any ruleset is used with a cloud project.

The full rules table, by actor and resource, is in [design](design.md#firestore-rules-as-a-table). The negative tests are in [tasks](tasks.md#negative-tests).

### Abuse cases the design must stop

- A man reads another man's events, workouts, plan, agreement or anything else under another uid.
- A man writes an event, a workout document or a plan under another man's path, or with another man's uid inside it.
- A man changes or deletes an event or a workout document after it was sent, or deletes his plan or the record of a change to it.
- A man sends a field an event, a workout document or his plan does not allow, such as journal text, a note, his body weight, a health answer or a rest timer's running end, or a value outside its bounds.
- The app on a new phone replaces the plan his account holds with the default it makes the first time Train opens. Proposed: the sync worker stops this, not the rules, which allow any well-formed replace by the plan's owner; so a faulty or altered phone of his could still do it, and would harm only his own plan.
- A signed-out client reads or writes anything.
- A man sends the same event or workout many times: it is stored once.
- A faulty or altered client sends an event with a false chain length or a link that loops: rule R2 rejects it on every device.
- A faulty or altered client sends the pieces of a workout that do not fit together: a set of an exercise that is not in the session, a session whose pieces are not all there, or pieces of more than one session under one id. The phone that downloads it stores none of it and reports a defect.
- Someone holding his unlocked phone deletes his account or changes his password: both need a recent sign-in.
- A second account on his phone reaches his file.
- A man signs in on a phone another man used signed out, and that man's days, journal or workouts end up in his account without anyone choosing it.
- "Sign out and erase this phone" is cut short by the app being killed, and leaves him signed in, or his file half there, or his days downloaded again into a new file.
- A phone signed out by "Sign out everywhere" goes on writing to his account until its token runs out, or refreshes its token to get past the cutoff: the rules refuse it at once, by the time the session began.
- An event or a workout arrives while his account is being deleted and is left behind afterwards.
- A retry of his deletion request is refused while the first request is still on its way, and the first then succeeds: the server decides each request id once, so both get the same answer.

Six cases are **not** stopped, and are listed so they are not mistaken for solved:

- **A man can check a box he did not do, or log a set he did not lift.** Events and workouts are self-reported. Nothing in S4a turns them into points.
- **A signed-in man can fill his own path with well-formed events or workouts**, or send so many deletion requests that his own state document fills with refusals. It costs storage and touches nobody else's data; a full state document makes his own deletion request fail with no answer, and his phone tries again later. No rate limit is designed here.
- **A man who answers "Yes" to days, a journal and workouts that are not his takes them.** The question prevents an accident, not a theft. He could already read them: a signed-out profile is open to whoever holds the phone (Q10).
- **An erase cannot reach the phone's own backup.** Android and iOS include the database in the phone's backup. "Sign out and erase" and account deletion remove his file from this installation only.
- **"Locked to his account" is not encryption.** The app will not open his file without his sign-in. Someone who can read the phone's storage directly, or a backup of it, can read the file. Q8 leaves encryption for later.
- **An older change to his plan can replace a newer one.** The change the server receives last wins, whenever each was made (decided 2026-12-07, W3). A change made offline on one phone and sent later replaces a later change made on another phone. This is the rule as decided, written out so it is not taken for a defect. A change whose acknowledgement was lost is not sent again once the server has applied it: the record of each change tells the phone (proposed, [design](design.md#his-plan-on-his-account)).

One limit is **accepted** by the maintainer (decided 2026-11-28, H1): if the server records his account deletion, the answer is lost, and the phone's sign-in has stopped working by the time it asks again, the phone cannot tell, and leaves his file on that phone closed instead of erasing it. No receipt is kept on the server. This is to be looked at again before any cloud project.

## Failure, offline and migration behavior

| Case | Behavior | Status |
|---|---|---|
| No network when he checks a box | Saved on the phone at once, as today; queued in the outbox; sent when online. The box never waits for the network | Proposed |
| The send is retried, or the acknowledgement is lost | The event id is the document id, so a second create cannot make a second event. The phone confirms by reading that id back **from the server** | Proposed |
| The read-back gets no answer | The event stays pending and is tried again later. A read answered from the phone's own cache does not count as an answer | Proposed |
| The server refuses an event | The event stays on the phone, marked refused with the reason, and is not sent again unchanged. Later taps on that box for that day are held back as blocked, because no other device could count them. Today is unchanged: his day is saved on this phone. Settings tells him his other devices will not show those taps | Proposed |
| Two of his devices change the same box | Rule R2. Both devices show the same result once they hold the same events | Decided 2026-11-19 |
| An event arrives before the one it replaces | It is provisional under R2: it does not count until its chain is held. It is not rejected for arriving early | Decided 2026-11-19 |
| An event arrives that another box's event names as replaced | Every held event that names a newly arrived id is worked out again, whatever box it belongs to, and so is every event whose chain leads back to it | Decided 2026-11-28 (H4) |
| He is offline for days, then syncs old dates | The events are stored whatever their date. Whether a late event earns points is S4b's question | Proposed for S4a; parked for scoring |
| He finishes a workout with no network | Finished on the phone at once, as today. In the same transaction the workout is put in the workout outbox. It is sent when online. Finish never waits for the network | Proposed |
| A workout's send is retried, or an acknowledgement is lost | Each of its documents has its row's id, so a second create cannot make a second one. Each is confirmed by reading it back from the server, as an event is | Proposed |
| The server refuses a document of a workout | The workout stays on the phone, marked refused with the reason, and is not sent again unchanged. Its session document is never sent, so no other phone shows a part of it. Settings tells him his other devices will not show that workout | Proposed |
| A workout's finish event is refused, or blocked behind a refused event | The workout is marked blocked and is not sent, since no other phone could show its box. Settings and the erase warning name it, as for a refused workout | Proposed |
| Two of his phones change one workout without seeing each other | A workout is sent only once it is finished, and a finished workout cannot change, so this cannot happen | Decided 2026-12-06 (W1) |
| Two of his phones each have a workout for the same day | Both are kept, and each can be opened. The Workout box follows R2 from their two finish events | Decided 2026-12-06 (W1): both are kept. Rule R2 for the box: decided 2026-11-19. How each is opened: proposed |
| A rest timer is running on one of his phones | It never leaves that phone, so only that phone alerts him | Decided 2026-12-07 (W2) |
| He changes his plan with no network | Saved on the phone at once and marked to be sent; sent when online. Nothing waits for the network | Proposed |
| Two of his phones change his plan without seeing each other | The change the server receives last is his plan. Each phone takes it from the server once its own change is sent, so both show the same plan. A workout already started keeps what it prescribed | Decided 2026-12-07 (W3); the steps are proposed |
| A phone makes the default plan before his plan reaches it (a new phone, or one that was offline) | The default is sent only while his account holds no plan, and then only to create it. If his account holds one, the phone takes it and drops its default | Proposed |
| A plan change's send is retried, or its acknowledgement is lost | Each change carries an id made on the phone, and the same write creates a record of that id on the server. The phone reads the record back from the server: if it is there, the change was applied, and it is not sent again even if another phone's change has replaced it since; if the server answers that it is not there, the phone sends the change again, and it becomes the change received last | Proposed |
| The server refuses a plan change | The plan stays as he set it on this phone, marked refused with the reason, and is not sent again unchanged. Settings tells him his other devices will not show it. A later change he makes is sent as usual | Proposed |
| Sign-in fails or is cancelled | He stays where he was, with the signed-out profile untouched. Nothing is asked or moved until sign-in has succeeded | Proposed |
| He taps "No", then goes back | The second tap's screen has a way back to "Are these yours?". Nothing is recorded until he confirms the No on that screen | Decided 2026-11-28 (the second tap); the way back is proposed |
| The move after "Yes" is interrupted (app killed) | The signed-out profile is marked for one account before anything moves. On the next start the app finishes that move before it offers any sign-in, so no other account can take the same data. Each profile has its own id, used once, so the record of an earlier move is never taken for this one | Proposed |
| The account already has days and so does the phone | Both sets of events are kept. R2 settles each box. He is not asked about any box | Decided 2026-11-19 |
| He signs out with events or finished workouts not yet sent, or a change to his plan | He is told how many, and whether a plan change is not sent, and can go back. If he continues, they stay in his file and are sent at his next sign-in | Decided 2026-11-28 (O3) for events; for finished workouts and the plan, proposed |
| He chooses "Sign out and erase this phone" with events, workouts or a plan change not yet sent, with a workout in progress, or with a journal | He is told what will be lost, in words: unsent days and workouts, a plan change not sent, a workout in progress, and his journal, which is on no server. He is told that the phone's own backup may still hold a copy. He must confirm | Proposed |
| "Sign out and erase this phone" is interrupted (app killed) | The erase is recorded outside his file before anything is touched. On every start the app finishes a recorded erase before it restores a session, opens a file or syncs. It always ends with no file and no session | Proposed |
| "Sign out everywhere" | His other phones are refused by the rules at once, and show the signed-out state when they next reach the server. Their files stay, locked | Proposed |
| Account deletion with no network | Refused with a message. Deletion needs the server | Proposed |
| Account deletion is interrupted | The server finishes it without the phone: the request is recorded before anything is deleted, and a worker carries on from that record. An event or workout that arrives during deletion is refused, not left behind | Proposed |
| A retry of a deletion request reaches the server before the first request | Every send of one deletion request carries the same request id, made on the phone. The server decides each id once, accepted or refused, keeps the decision for as long as a send of that id can still be on its way, and gives every later send of that id the same answer, naming the id. The phone acts only on an answer that names its own id. A refusal is final only for the id it was given to | Decided 2026-11-28 (H2); the steps are proposed |
| His file on the phone when his account is deleted | On the phone where he deletes: warned, then erased, by the same safe erase, once the server has recorded the deletion. A definite refusal of his request's id erases nothing. If the answer is lost the phone asks again with the same id; if its sign-in stops working before a definite answer comes, the file is left closed, not erased, and he is told | Decided 2026-11-19; the limit is accepted, 2026-11-28 (H1); the steps are proposed |
| His files on his other phones when his account is deleted | Not erased. They stay closed and can no longer be opened. Removing the app removes them | Decided 2026-11-28 (O1) |
| Accessibility | Every new screen works with a screen reader and with large text. Sign-in buttons meet the providers' own rules for labels | Proposed |
| Database migration | S4a adds a chain length to each event, an outbox state, the record of a move, a send state for each finished workout, a send state and change id for his plan with a mark for a plan the app made by itself (W3), and replaces the database's key of one session per owner per day with the check made when a workout starts (W1). The migration is tested on a real file against the frozen schema of each earlier version, as the journal's and the workout's migrations are | Proposed |
| Rollback | Rules and Functions exist only in the emulator in S4a. Rolling back is reverting the pull request. No cloud data exists to migrate back | Decided (ADR-0002: emulator-first) |

## Workout logs and his plan: what is decided

**Decided 2026-11-28** (record `2026-11-28-s4a-o2-workout-logs-sync`): "Workout logs sync in S4a." That changes the earlier draft's default, which kept workouts on the phone.

**What a workout is on `main`** ([FNS-004](../workout-logging/feature.md), approved; schema version 4). A session is started by Amen and stored with its own copy of what the plan prescribed: one row per exercise and one per set. From then on every keystroke, tick and rest-timer button changes a row in place. There is one session per owner per day. Finishing is one transaction with the day's completion event, whose id the session got when it started; finishing clears every running or paused rest timer; nothing in a finished workout can be changed, on the screen or in the store. A workout begun on one day can be finished after midnight and keeps its day. Nothing about his body is stored.

**Proposed, and not changed by the answers to W1 to W3:** a workout's documents are his own, under `users/{uid}`; the sync worker sends only the fields in the rules table; nothing about his body is sent; the finish's completion event is an ordinary event and goes through the events outbox; the day's box follows R2 from events, never from a workout document.

Three questions were open, each in a decision record, and the design was written for Claude's pick of each. The maintainer answered all three on 2026-12-06 and 2026-12-07. For W1 and W2 he chose the option the contract was written for, so nothing else in it changed. For W3 he chose B, not the pick: what B changes is listed under W3 below. Each question's table is kept as he was asked it, so that the answer can be read against it.

### W1. Two of his phones change the same workout session without seeing each other

Record [`2026-11-30-s4a-w1-two-phones-change-one-workout`](../../decisions/2026-11-30-s4a-w1-two-phones-change-one-workout.md), decided 2026-12-06: **A**. Rule R2 is written for completion events, which state a target and name what they replace. A workout's rows are changed in place, and a set has three values, not one.

| Option | What happens | What it costs |
|---|---|---|
| **A. A workout travels once, when it is finished** *(Claude's pick; decided)* | Nothing of a workout in progress leaves the phone. At Finish the whole workout is put in the outbox and sent as create-only documents. A finished workout cannot change, so two phones can never change the same one, and nothing has to be merged. One case is left: two phones that each start a workout on the same day, without seeing each other's, end up with two finished workouts of that day, under two ids. Both are kept. The Workout box follows R2 from their two finish events, which both ask for done | He cannot start a workout on one phone and carry on on another; a workout is on his other phones only after Finish. A phone lost in the middle of a workout loses that workout, as today. The database's key of one session per owner per day becomes the check that starting a workout already makes (a day that holds a workout cannot start another), so that a download or a move after Yes can add a second finished workout to a day; a migration and tests. Train opens such a day on one of them and must offer the other (proposed: on the one finished last, with a way to open each), and "last time" must pick one (proposed: the one finished last). Rest timers never travel, so W2 does not arise |
| B. One phone owns a workout; the others see it as it goes | The phone that tapped Amen is the only one that can change or finish that workout. Each change it stores is sent as a new version of the workout's documents. His other phones download it and show it, and cannot change it | The rules must allow an update, checked by a version number one higher than the stored one, so "create-only" no longer holds for workouts. The phone that owns a workout is named by an id it makes itself, which the rules cannot check: a faulty client of his can claim it, which harms only his own data. A second phone needs a read-only state of the workout page. Many more writes: one for every keystroke that is stored. A running rest timer travels, so W2 must be answered. The same-day case of option A remains |
| C. Every change is an event, settled the way completion events are | Each change to a set (reps, weight, tick, a set added or removed) and Finish becomes a create-only event that names the change it replaces, with a chain length, and a rule like R2 settles each (set, value). Every phone can change every workout | The workout store, built in S3 as rows changed in place, is rebuilt as events and the rows worked out from them, with a migration of every stored workout. The most code and tests of the three. R2's weakness carries over: the phone with more taps wins, which is not always the later one. A new rule is needed for a change that arrives after another phone finished the workout. Rest timers travel unless they are kept out (W2) |

**Decided 2026-12-06** ([answer 143](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/143)): "A workout travels once, when it is finished. Nothing in progress leaves the phone, so no two phones can change one workout. Two workouts of one day, from two phones, are both kept." This is the option the contract was written for, so nothing else in it changed.

### W2. Does rest-timer state sync at all?

Record [`2026-11-30-s4a-w2-rest-timer-state-sync`](../../decisions/2026-11-30-s4a-w2-rest-timer-state-sync.md), decided 2026-12-07: **A**. Each exercise row stores the rest timer's full length, the instant a running rest reaches zero, and the seconds left on a paused one. The rest alert keeper merged with #106 (`mobile/lib/src/features/workout/application/rest_alert_keeper.dart`) reads the running rests of every unfinished workout of the owner from the store and sets one phone alert for each. So a running rest that arrives on his other phone makes that phone alert him too.

| Option | What happens | What it costs |
|---|---|---|
| **A. It never leaves the phone** *(Claude's pick; decided)* | The running end and the paused seconds are never sent. A phone alerts only for a rest started on it. The full length is sent with a finished workout's exercise, as part of what was prescribed | Nothing changes in the keeper. Under W1 option B or C, another phone that shows a workout in progress shows its timers at their full length, not counting down. Under W1 option A this is what happens anyway, because finishing clears both values |
| B. It syncs, and only the phone that started the rest alerts | A running rest is sent with the workout; every phone that holds it shows the countdown; the keeper sets an alert only for a rest this phone started | A mark on each exercise row, kept on the phone and never sent, saying the rest was started here; the keeper's read of running rests changes, with tests, in code merged with #106 and proposed in ADR-0011. A downloaded rest never alerts, even if he has put the first phone away |
| C. It syncs, and every phone that holds it alerts | A running rest is sent with the workout, and each phone's keeper sets an alert for it | One rest alerts on every phone of his that holds the workout, including a tablet left in a drawer. #106's "one alert for one rest" holds on each phone, not across them. Nothing to build beyond sending the two values |

**Decided 2026-12-07** ([answer 146](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/146)): "It never leaves the phone. A phone alerts only for a rest started on it." This is the option the contract was written for, so nothing else in it changed. The answer decides that rest-timer state never leaves the phone, and that a phone alerts only for a rest started on it. The rest timer's full length, which is part of what the plan prescribed and not its state, is sent with a finished workout's exercise (proposed). ADR-0011, its "Your call" items and the alert section of FNS-004 are unchanged by the answer; nothing here decides them.

### W3. Does his workout plan sync?

Record [`2026-11-30-s4a-w3-workout-plan-sync`](../../decisions/2026-11-30-s4a-w3-workout-plan-sync.md), decided 2026-12-07: **B**. The plan row (the program, the equipment, the rest day, the lifting days, the fourth day and the start day) is not a log of what he did, and the answer of 2026-11-28 names workout logs. Today Train makes a default plan the first time it opens on a phone, and the rest-day rule for the Workout box on Today reads the stored plan.

| Option | What happens | What it costs |
|---|---|---|
| A. Not in S4a *(Claude's pick; not chosen)* | Each phone keeps its own plan. On a second phone Train makes the default plan when it first opens, and he sets his plan again there | His week, and whether Today's Workout box is a rest day, can differ between his phones until he sets the plan there too. A finished workout is not affected: it carries its own copy of what its day prescribed |
| **B. It syncs as one document he replaces** *(decided)* | The plan is one document under his path; each change replaces it; the change the server receives last wins | The rules must allow an update of that document. Two phones that change the plan offline: the one that reaches the server last wins, which is not always the later change. Plan setup (FNS-007, proposed) would then send his goal, his days and his equipment; its health answers stay on the phone by that contract |

**Decided 2026-12-07** ([answer 148](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/148)): "It syncs as one document he replaces; the change the server receives last wins." The contract was written for A, Claude's pick. What B changes in it:

- **His plan leaves the phone** (decided). Proposed: to `users/{uid}/workoutPlan/current`, one document whose fields are listed once, in the [design](design.md#his-plan-on-his-account); only he can read it, and nothing about his body is in it.
- **The first document a client may replace** (decided: a document he replaces). Proposed: the rules let its owner create it or replace all of it, never delete it, with every condition of an "Own" row ([rules table](design.md#firestore-rules-as-a-table)); every other document a client writes stays create-only.
- **The sync worker reads the plan table too** (proposed), and sends only the plan's fields.
- **A plan the app makes by itself is sent only while his account holds none** (proposed). Without this, the default Train makes the first time it opens on a new phone would reach the server last and replace the plan he set.
- **A change carries an id** (proposed), and the record of that id, made in the same write, is read back from the server to confirm it (next item). A version number checked by the rules was not chosen: it would refuse the later of two offline changes, and the answer says the change received last wins.
- **Adoption, sign-out, erase and account deletion carry the plan** (proposed; [design](design.md#his-plan-on-his-account)), and the migration adds the plan's send state, its change id and the mark for a plan the app made (proposed).
- **One more case is not stopped**: an older change to his plan can replace a newer one, because the server's order decides (under the abuse cases above).
- **A field a later feature adds to the plan**, such as plan setup's (FNS-007, proposed in an open pull request), is not sent unless that feature's contract says so and the rules table gains it (proposed). The line about plan setup in option B's row above is what was asked; W3 does not decide which fields a later feature sends.
- **A record of each change** (proposed): the same write that changes the plan creates a small create-only record of the change's id, so a phone whose acknowledgement was lost can tell whether its change reached the server, and never sends again a change that a later one has replaced.
- **The tests**: the plan's rows in the rules table, its negative tests, and plan tests in the outbox, download, adoption, erase and deletion tests ([tasks](tasks.md)).

## Proposed addition, 2026-12-06: the terms outside sign-in

**This section is proposed, not approved, and nothing in it is built.** It was added by the overnight run of 2026-12-06 for the Atlas item `c-legal`, after the reviews listed below and apart from them; FNS-005 as a whole is still proposed. It says what S4a's terms box leaves open about the terms, and asks the one question that belongs to it.

**Already decided around it:** sign-in is behind the 18+ terms checkbox, the agreement is recorded on the server with its version and time, and a new version asks again (the [sign-in design](../../design/sign-in.md), approved 2026-11-28); S4a shows marked placeholder text and runs in the emulator only until the text exists (record `2026-11-28-s4a-o5-terms-placeholder`); a man may use the app before he signs in (Q10).

**What the prototype does** (v254; described, not decided): a "Before you begin" page before anything else, listing what he agrees to ("Not medical advice. Check with your doctor before you start." among them), an 18+ box and "I agree"; the version and time kept in his private settings on that device and not checked on any write; "We updated our terms" when the version changes; and a Legal section in Settings with the documents and the day he agreed.

**Proposed acceptance:**

1. **Whether a man using the app signed out agrees first** follows record `2026-12-06-terms-before-sign-in`.
2. **Settings shows what he agreed to:** the Legal section lists the documents of the version he agreed to and the day, once the text exists; until then the marked placeholder of O5, in the emulator only.
3. **A new version asks again**, as the approved sign-in design says ("Agreement recorded server-side with version and timestamp; a new version re-prompts"). A man who is signed in is asked in the app, without signing in again, and the server records the new version to his own account only. Whether a man using the app signed out is asked again follows record `2026-12-06-terms-before-sign-in`.
4. **An account's first agreement is made at its own sign-in.** Whatever the record decides about signed-out use, an account's first agreement is the 18+ box ticked at that account's sign-in, as S4a decides, and later versions are agreed while signed in to it; an agreement made on the phone while signed out is never sent, so on a phone two men share, one man's agreement is never recorded against the other's account. Tests: a second man signs in after the first agreed signed out; a man signed in on the old version agrees to the new one, and it is saved to his account only.
5. **Nothing about the agreement is in a group read**; it is his, on his own path (the table above).

**Parked in S4b, not asked here:** B16 (which terms text and version the app shows, and whether an email address must be verified before he joins a group).

## Review history

Advisory reviews by Codex. None is an approval.

| Pass | Verdict | What happened |
|---|---|---|
| First, 2026-11-19 | Changes required: 5 High, 3 Medium | All eight addressed in the first fix round |
| Second, 2026-11-19 | Changes required: 2 High, 3 Medium (F1 to F5) | The maintainer answered F1 and the account-deletion question and allowed one more fix round. All five addressed: F1 by the question "Are these yours?"; F2 by an erase that is recorded first and finished on start; F3 by leaving `receivedAt` out of the comparison; F4 by deleting the emulator's smoke documents too; F5 by requiring lowercase UUIDs and comparing ids exactly |
| Third, 2026-11-19 | Changes required: 4 High, 3 Medium (G1 to G7) | The maintainer allowed one last fix round. All seven addressed: G1 by giving every signed-out profile its own id, used once, and recording that id with the move; G2 by the maintainer's rule that a declined profile is never offered again; G3 by keeping the erase record unless the server definitely refuses; G4 by asking again while the token is accepted and otherwise leaving the file closed, with no receipt on the server; G5 by saying what an erase cannot reach; G6 and G7 on the architecture page |
| Fourth, 2026-11-20 | Changes required: 3 High, 1 Medium, and 2 Medium reported again (H1 to H4) | Not fixed in that round. On 2026-11-28 the maintainer answered all four. **H1** is an accepted limit (above, under the abuse cases). **H2** is fixed in this text: one request id on every send of a deletion request, decided once by the server. **H3**: his rule of 2026-11-20 stands, with a second tap on "No". **H4** is fixed in this text: every event that names a newly arrived id is worked out again. The review also reported G6 and G7 again; both fixes are in the text of the architecture page and of the full report, so those two reports were read as mistaken |
| Fifth, 2026-11-30, on `5ebfd29` | Slice 1 of 2: changes required, 2 High and 2 Medium. Slice 2 of 2: pass, with 2 Medium and 1 Low (J1 to J7) | All seven addressed in one fix round. J1 (High): a cap of ten refused ids could drop a refusal while a send of it was still on its way; refusals are now kept for two hours with no cap, and every decision until the marker is removed. J2 (High): "already recorded" under another id could make a phone that was refused erase its file; the decision on the id sent is now looked up first, every answer names its id, and the phone acts only on an answer naming its own. J3: a workout whose finish event is refused or blocked waited for ever; it is now marked blocked. J4: the earlier of two workouts of a day could not be opened; every workout of a day can now be opened. J5: download was in two task steps; it is now in one, which owns the two-device tests. J6: an adoption test with a workout of the same day in both files. J7 (Low): a task number |
| Sixth, 2026-11-30, on `9512c66` | Slice 1 of 2: changes required, 2 High and 2 Medium. Slice 2 of 2: changes required, 1 High and 1 Medium (K1 to K6) | **Not fixed, and no further round.** The maintainer's rule for this revision: address one review once, ask for one fresh review, and if it still has findings, list them here and stop. They are below, under Known problems |
| On the answers to W1 to W3, 2026-12-07, on `657b206` and `f2fda85` | First: changes required, 2 High, 2 Medium, 1 Low, and a focused review asked by name for anything that contradicts the answers or reads as decided when it is not: 9 findings. Fresh review: changes required, 1 High, 2 Medium, 1 Low, and the focused review: 9 findings | Reviews of the change that applied the answers, not of the whole contract. The first round was addressed once. The fresh review's findings were fixed once more with no further review, as the maintainer's rule for that night says, except one, listed as K7 below. Its Low finding, that the three decided questions keep `waitingOn: maintainer-decision` in the Atlas, was left: the Atlas closes each of them from its record |

### Known problems in this draft

K1 to K6 are from the sixth review, 2026-11-30, and K7 from the review of 2026-12-07. None of them is fixed. The contract should not be approved until each is fixed or set aside by the maintainer. "Pick" is Claude's proposal, not a decision. The fourth review's H1 to H4 are settled by the maintainer's answers of 2026-11-28 (above).

| # | Severity | Problem | Pick |
|---|---|---|---|
| K1 | High | **Every deletion decision is kept in one document, with no limit on refusals.** A Firestore document has a size limit. Once `account/state` is full, a valid deletion request cannot be recorded, and his account stays while his phone tries again. The requirements page lists this as a case that is not stopped; the review says it must be | Keep each decision in its own server-only document, keyed by the request id, read in the same transaction as `account/state` so that accepting a request still writes the marker in one step; keep it for the same window; delete it in step 6; test acceptance after more refusals than one document could hold |
| K2 | High | **Adoption can leave two workouts in progress on one day**, one from the signed-out profile and one in his account's file. Train is only said to open every *finished* workout of a day, so one workout in progress could not be reached | Train opens every workout in progress of a day by its id, as it does a finished one, and says the day has more than one; an adoption test restarts the app, then opens and finishes each of the two |
| K3 | Medium | **The download check does not check positions.** A workout whose exercises, or whose sets within an exercise, share a position can pass the counts and parent checks, and show a wrong summary or break a key on the phone | Before storing, check that every exercise's position is unique within its session and every set's within its exercise; a test with good ids, links and counts but repeated positions stores nothing |
| K4 | Medium | **A finish earlier than its start is refused by the rules**, but the phone's clock can be moved back between start and finish, also for a workout finished before the migration. The pieces of such a workout would be sent and its session then refused | Check the whole workout on the phone before any piece is sent; take the finish-after-start check out of the rules, or let the phone send what it stored and record that the clock moved; test an offline finish after a clock moved back, and a migrated workout like it |
| K5 | High | **The order of work does not hold.** Task 4 (adoption) moves two workouts of one day into one file, which the one-session-per-day key refuses until task 7 changes it | Move the change from the key to the check at start, and the handling of two workouts of a day, into task 4 or a task before it, and run the same-day adoption and restart test there |
| K6 | Medium | **The sync worker's list of tables leaves out the workout outbox** it must read to carry on after a restart | Name the workout outbox, and the events' send state, in the list of what the sync worker reads; test that a restarted worker carries on with a pending workout and leaves an uploaded one alone |
| K7 | Medium | **The rules cannot refuse the pieces of an unfinished workout.** W1 says nothing in progress leaves the phone. The app keeps that: it sends the pieces only of a finished workout, and a phone stores none without its finished session. But an exercise or set document is checked on its own, before its session document exists, so a faulty or altered phone of his can store reps and loads of a workout in progress on his own path. Nobody else can read them and no phone shows them | Send the whole workout, its session, exercises and sets, in one batched write, and let the rules accept a piece only when the same write holds its finished session; keep the bounds within one write's limit; rules tests that refuse an orphan piece and accept a whole finished workout |

## Evidence and traceability

- **Baseline:** `main` at `d99a4737c0028384f4bd4d58d2c4e614c56600bd` (see the front matter).
- **Decisions:** [Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md), rows Q4, Q5, Q8, Q9, Q10. Every later answer is a decision record under `docs/decisions/`, named by its id in the table above. The three questions W1 to W3 were open records added by the revision of 2026-11-30; the maintainer answered them on 2026-12-06 (W1) and 2026-12-07 (W2, W3), in the records `2026-11-30-s4a-w1-two-phones-change-one-workout`, `2026-11-30-s4a-w2-rest-timer-state-sync` and `2026-11-30-s4a-w3-workout-plan-sync`. Their answers were brought into this contract on 2026-12-07, branch `claude/s4a-apply-w-answers`.
- **Sign-in:** [sign-in design](../../design/sign-in.md), approved by the maintainer on 2026-11-28.
- **Records:** ADR-0002 (emulator-first Firebase), ADR-0005 (Riverpod, go_router, Drift) and ADR-0009 (faith participation and privacy) on `main`. ADR-0011 (the rest alert) is on `main` and proposed; this contract does not change it.
- **Workouts:** [FNS-004](../workout-logging/feature.md), approved, and its tables in `mobile/lib/src/storage/app_database.dart` at the baseline. The plan: the `WorkoutPlans` table, and `ensurePlan` and `savePlan` in `mobile/lib/src/features/workout/data/workout_repository.dart`, read at `main` `8bc025f` on 2026-12-07; no screen calls `savePlan` there. The rest alert keeper: `mobile/lib/src/features/workout/application/rest_alert_keeper.dart` and `WorkoutRepository.restEnds`.
- **Review:** [Architecture](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md) 5.6, 5.7 and journeys J1, J4 and J5; [Findings](../../reviews/2026-11-10-prototype-to-flutter/04-FINDINGS.md) L4 (one deletion routine with a test listing every owned path).
- **Prompts:** [P08](../../reviews/2026-11-10-prototype-to-flutter/prompts/P08-S4-contract-identity-groups-board.md) and [P09](../../reviews/2026-11-10-prototype-to-flutter/prompts/P09-S4-implement-identity-groups-board.md) were written for one S4. They have not been rewritten for the split. P09 must not be run as written: it would build groups and a board.
- **ADR-0008** (membership documents authorize) stays Proposed until S4b starts (decided 2026-11-19). S4a has no membership documents and does not depend on it.
- **Earlier draft:** one contract for the whole of S4 was drafted on 2026-11-19 and never published. Its review left six findings. How each is dealt with is in [design](design.md#the-earlier-drafts-six-review-findings).
- **Prototype:** not used as a source of rules.
- **Today's rules:** `firebase/firestore.rules` denies everything except a developer smoke path. That path is for the emulator and must not reach a cloud project; guarding it is listed in [tasks](tasks.md).
- **Firebase behavior checked against current documentation on 2026-11-19:** revoking refresh tokens ends every session of a user, not one device's, and a token already issued stays valid for up to an hour unless rules compare it with a stored revocation time; the Authentication emulator accepts mock Google and Apple ID tokens; deleting a document does not delete its subcollections; Firestore's offline persistence is on by default on Android and iOS and can be turned off. Nothing was run. Nothing new about Firebase was checked on 2026-11-30.
- **Checks actually run on this contract:** `python3 tooling/knowledge/check.py` and the independent reviews listed above. No rule, Function or app code exists to test.

## Design and task files

- [design.md](design.md): sign-in and the local profile, the outbox for events and for workouts, download and rule R2 on the phone, the rules table, sign-out, account deletion, the six findings, options considered.
- [tasks.md](tasks.md): the order of work, positive and negative tests, platform evidence, rollback.
