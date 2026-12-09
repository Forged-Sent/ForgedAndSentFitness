# S4a design: sign-in, his own data on his account, sign-out, account deletion

Design for [FNS-005](requirements.md). **Proposed, not approved, and not built.** The canonical metadata, the decisions, the maintainer's answers to W1 to W3 and to S4a-Q1, and what changed when the known problems K1 to K7 were fixed on 2026-12-08, are on the [requirements page](requirements.md). Work order and tests are in [tasks](tasks.md).

Everything below is a proposal unless it says "decided". Paths, field names and Function names are proposals for the implementing pull requests to confirm or change in review; the boundaries they express are the contract. Where a part depends on a question that is still open, it says so.

## Trust boundaries

```mermaid
flowchart LR
  subgraph Phone
    UI[Screens] --> Repo[Repositories]
    Repo --> Drift[(His Drift file: events, day state, workouts, plan, journal, outbox)]
    Sync[Sync worker] --> Drift
    Session[Session repository]
  end
  Session -- "sign in, sign out" --> Auth[Firebase Authentication]
  Sync -- "create and read own events" --> Events[users/uid/events]
  Sync -- "create and read own finished workouts" --> Workouts[users/uid/workoutSessions, workoutExercises, workoutSets]
  Sync -- "create, replace and read own plan" --> Plan[users/uid/workoutPlan/current]
  Session -- "create own agreement" --> Agree[users/uid/agreements]
  UI -- "calls" --> Fn[Two Functions: sign out everywhere, delete account]
  Fn --> State[users/uid/account/state]
  Fn -- "one decision for each deletion request id" --> Decisions[users/uid/deletionDecisions]
  Fn -- "delete" --> Events
  Fn -- "delete" --> Workouts
  Fn -- "delete" --> Plan
  Sync -- "create own change records" --> Changes[users/uid/workoutPlanChanges]
  Fn -- "delete" --> Changes
  Fn -- "revoke, delete user" --> Auth
```

- The phone is trusted for one thing: to say what its own owner tapped and lifted.
- Rules are the only guard between a client and Firestore. The two Functions use the Admin SDK, so rules do not protect against a mistake in them; their own checks are listed below and tested.
- No Function reads the content of an event or a workout in S4a. Nothing is scored.
- The journal, fasting, the phone's settings, the agreement made on the phone before sign-in and anything about his body stay inside the phone box in this diagram. The sync worker reads the events table with each event's send state, the three workout tables with the workout outbox, and the plan table with its send state (W3), and no other.

## Sign-in and the session

Decided 2026-11-28 (record `2026-11-28-sign-in-design-approved`): the maintainer approved the [sign-in design](../../design/sign-in.md) as written. The rules below come from it; where this contract adds to it, the addition is proposed.

- **Providers.** Firebase Authentication with Apple, Google, and email and password. The 18+ terms checkbox is in front of all three. No app lock: once signed in, he stays signed in on that phone until he signs out.
- **Email accounts.** Email is the user id. A verification link is sent on sign-up. Minimum 8 characters and a common-password check. "Forgot password" by email. Nothing in S4a waits for the email to be verified; whether joining a group needs it is parked with S4b.
- **Recent sign-in** is required before account deletion or a password change.
- **Where the Firebase types stop.** A `SessionRepository` in application code exposes "signed out", "signed in as (uid, display name)", sign-in and sign-out. Only its Firebase adapter imports the Auth SDK. Screens and view models never do (`AGENTS.md`, working agreement 5).
- **Agreement.** `users/{uid}/agreements/{version}` is created by the owner, once per version, with the server's time. He can read it. Nobody can change it. A new version prompts again. The text is a marked placeholder in S4a, which runs in the emulator only (decided 2026-11-28, O5).
- **The terms before sign-in.** Decided 2026-12-08 (record [`2026-12-06-terms-before-sign-in`](../../decisions/2026-12-06-terms-before-sign-in.md), S4a-Q1, choice A): "at first launch, before anything else, he ticks that he is 18 or older and agrees to the terms; that agreement is kept on the phone, and an account still gets its own at sign-in." Proposed:
  - **The page.** At a start where the phone holds no agreement to the current version of the terms, the app shows the terms page before Today and before every other screen: what he agrees to, the 18+ box and "I agree". It does not go past the page until the box is ticked and he agrees. That is the first launch, and the first start after a new version of the terms, signed in or not. Only work that shows nothing comes before it: finishing a recorded erase and an interrupted move (both below).
  - **What is kept.** The terms' version and the time he agreed, in a small file of the app's own, outside every database file. It belongs to the phone, not to an account, and it is never sent: not at sign-in, not by the sync worker, not to a Function.
  - **An account still gets its own.** At sign-in he ticks the 18+ box on the sign-in screen, and the agreement record above is created for that account. Nothing is copied into it from the phone's agreement, so on a phone two men share, one man's agreement is never recorded against the other's account. When a new version asks a man who is signed in, one page asks him once: his agreement is recorded to his account, as above, and the phone's own copy is brought to the same version. What the app does when the server cannot be reached at that moment is not settled here: it is known problem K16 on the requirements page.
  - **What stays.** The phone's agreement stays through sign-in, sign-out, a move after "Yes", "Sign out and erase this phone" and account deletion. It holds a version and a time and nothing of his, and the signed-out profile the phone shows next rests on it. Removing the app removes it.
  - **Settings** shows the version and the day he agreed, with O5's marked placeholder until the terms text exists.
- **Settings › Sign-in & security** shows: the sign-in method, Change password (email accounts only), the agreement he accepted, Sign out of this phone, Sign out and erase this phone, Sign out everywhere, Delete account. It has no list of devices: the sign-in design lists per-device sign-out, and the decision of 2026-11-19 (record `2026-11-19-s4a-per-device-sign-out-later`) leaves it for later.

## The signed-out profile and adoption

Decided: Q10 (a man may use the app before signing in, and the local profile is adopted at first sign-in). Decided 2026-11-19: when the account and the phone both have days, keep both and never ask about any of them. Decided 2026-11-19: when a man signs in on a phone whose signed-out profile holds something, he is asked once, "Are these yours?". "No" leaves that data untouched as a signed-out profile; it is never deleted and never merged. Decided 2026-11-20: after a "No", that signed-out profile is never offered again, to any account, and stays signed-out only. Decided 2026-11-28: that rule stands as written, with a second tap on "No" that says the days stay on this phone only (record `2026-11-28-s4a-h3-second-tap-on-no`); and a "No" is final, with that second tap as the guard (record `2026-11-28-s4a-o4-no-is-final`).

Proposed:

- **One signed-out profile at a time.** It is the local profile S1 already makes: its own database file with its own id, shown whenever nobody is signed in. A profile's id is never used twice.
- **It is open to whoever holds the phone.** No sign-in protects it. That is Q10, and it is unchanged.
- **"Holds something"** means it has at least one thing a man entered: a completion event, a journal entry, a workout he started, or a row of any other table of his that is on `main` when this is built. Settings alone do not count, and neither does the plan Train makes the first time it opens.

At a successful sign-in:

1. **The account's file is opened**, or made if this is his first sign-in on this phone.
2. **If the signed-out profile holds nothing, or is marked signed-out only**, he is asked nothing and nothing moves.
3. **Otherwise he is asked: "Are these yours?"** The question says how much there is (so many days, so many journal entries, so many workouts) and shows none of it.
   - **Yes.** Everything in the signed-out profile moves into his account's file, by the three steps below. That profile's file is then removed. The next time nobody is signed in, the app makes a new, empty signed-out profile with a new id, as it does on first launch. His days are put in the outbox, and so are his finished workouts. A workout still in progress moves with the rest and is put in the outbox when he finishes it (W1). If his account's file already holds a workout in progress for the same day, both are kept in progress, and Train opens each by its id ([two workouts of one day](#a-second-device)). His plan moves as [His plan on his account](#his-plan-on-his-account) says (W3). The journal moves on the phone and is not sent (Q8).
   - **No, then the second tap.** "No" does not record anything yet. It opens one more step, which says that these days stay on this phone only and will not be offered to any account again, and has two buttons: one that confirms the No, and one that goes back to "Are these yours?". (Decided 2026-11-28: the second tap and what it says. Proposed: its exact words and the way back.) **Once he confirms**, nothing moves and nothing is deleted. The data stays in the signed-out profile exactly as it was, and is there again when nobody is signed in. While he is signed in, no screen, query or repository reaches it. The profile is marked **signed-out only**: no account is ever asked about it again, whatever is added to it later, and nothing in it is ever moved or sent.
   - Proposed words for the second step: "These stay on this phone only. They will not be added to any account, now or later." Buttons: "Keep them on this phone" and "Go back".
   - The question has two answers and cannot be closed without one. If the app is killed while it shows, or while the second step shows, nothing is recorded and it is asked at the next sign-in.
   - So each signed-out profile is asked about at most once. A Yes removes it. A confirmed No closes it for good, and cannot be taken back (decided 2026-11-28, O4).
4. **If his account already has events or workouts on the server**, they are downloaded (below) and stored beside the phone's own. Rule R2 gives each box its state. He is not asked about any box.

**The move, after Yes.** Two files cannot share one transaction, so the move has three steps, each safe to repeat:

1. Write into the signed-out profile's file that it is being moved to this uid. From now on no other account can take it.
2. In one transaction on the account's file, copy every row across (apart from a plan the app made, when the account's file already holds a plan; see [His plan on his account](#his-plan-on-his-account)) and record the id of the profile that was moved. Events are inserted if their id is absent and put in the outbox. Finished workouts are copied with their exercises and sets and put in the workout outbox. Ids do not change, so sending them is idempotent. A workout copied onto a day for which his account's file already holds a workout is kept beside it, whether each is finished or in progress (W1). The plan is copied as [His plan on his account](#his-plan-on-his-account) says (W3).
3. Remove the signed-out profile's file.

On every start, before any sign-in is offered, the app finishes a move that was interrupted: a profile marked for a uid is copied into that uid's file if that file holds no record with this profile's id, and then removed. A profile's id is never used twice, so the record of one move can never be taken for another. Nothing is dropped silently: for each table that is on `main` when this is built, the implementing pull request says how its rows move and tests it, and stops to ask if a table cannot be moved without a choice.

- Sign-in that fails or is cancelled asks nothing and moves nothing.
- The question prevents an accident, not a theft. A man who answers Yes to data that is not his takes it. He could already read it: a signed-out profile is open to whoever holds the phone.

## His events on his account

Decided: completion events are sent once; the document id equals the event id; events are create-only (P08; journey J4; option A for the key).

Proposed:

- **What is sent.** One document per completion event at `users/{uid}/events/{eventId}` with exactly these fields: `id` (equal to the document id; a UUID in lowercase, as S1 already makes them), `owner` (equal to the uid), `localDate`, `item`, `done`, `tappedAtUtc`, `utcOffsetMinutes`, `replaces` (an event id or null), `chainLength`, `schema`, and `receivedAt`, which the rules require to equal the server's time. Nothing else is accepted: no text, no note, no points.
- **Why under `users/{uid}`.** An event is the man's own fact. Under his own path, no query by anyone else can return it. When groups exist (S4b) it still must not move under a group path.
- **The outbox is in Drift.** Each event row has a **send state**: pending, uploaded, refused (with the reason) or blocked. It is written in the same transaction as the event. The sync worker reads it to know what is left to send, so it carries on after a restart: a pending event is sent, and an uploaded, refused or blocked one is left alone. The Firestore SDK's own offline queue is not relied on to remember anything (`AGENTS.md`: Firebase's cache alone is not durable enough). Proposed: the SDK's offline persistence is turned off, so nothing of his is stored on the phone outside his file.
- **Uploaded means the server holds the event.** It does not mean scored. There is no "accepted" or "counted" state in S4a, because nothing on the server looks at the event.
- **Sending.** The sync worker runs when the app starts, when the network returns and after each new event, finished workout or change to his plan. For each pending event, oldest first, it creates the document. **An event is sent only after the event it replaces is uploaded**, so the server never holds an event whose chain it cannot hold. Then:
  - created: mark uploaded;
  - denied: a create-only rule denies a replay in the same way as any other denial, so the phone cannot tell which it was from the error. It reads that id back from his own path, **from the server and never from a cache**. If a document is there and the fields the phone wrote equal the local event's, mark uploaded. `receivedAt` is left out of the comparison: the server sets it, and a replay's time differs from the first attempt's. If a document is there and differs, mark refused with "id in use" and report it, since that can only be a defect. If the server answers that no document is there, the create itself was refused: mark refused with the denial and do not retry unchanged;
  - no answer, to the create or to the read-back: leave the event pending and try again later, with a growing wait. An event is never marked uploaded or refused without an answer from the server.
- **A refused event blocks what follows it.** Every later event for that box on that day that replaces it, directly or through others, is marked blocked and is not sent: another device could never confirm it under R2. A refusal should not happen with an honest client and correct rules, so it is reported as a defect. The box on this phone is still right. His other devices do not see the blocked taps, and the app says so: in Settings, and in the warning before "Sign out and erase this phone", which counts blocked events with unsent ones.
- **Send-once in what sense.** The network may deliver a create more than once. The event exists once, because its id is its key.
- **Who is asked to wait.** Nobody. The box is checked from the local transaction, as in S1.

## His finished workouts on his account

Decided 2026-11-28 (record `2026-11-28-s4a-o2-workout-logs-sync`): workout logs sync in S4a. Decided 2026-12-06 (W1, record `2026-11-30-s4a-w1-two-phones-change-one-workout`): a workout travels once, when it is finished. Decided 2026-12-07 (W2, record `2026-11-30-s4a-w2-rest-timer-state-sync`): rest-timer state never leaves the phone. This section was written for those two options, and they are unchanged. W3 was answered B, so his plan syncs too: that is the next section. Everything else in this section is proposed.

What a workout is on `main` is set out on the [requirements page](requirements.md#workout-logs-and-his-plan-what-is-decided): a session with its own copy of the plan's day, its exercises and its sets, changed in place while it is in progress and fixed for good once it is finished.

- **What is sent.** Three kinds of document, one per row, each at the row's id:
  - `users/{uid}/workoutSessions/{sessionId}`: `id`, `owner`, `localDate` (the day the session was started on), `program`, `planDay`, `planWeek`, `title`, `sessionType`, `minutes`, `startedAtUtc`, `startUtcOffsetMinutes`, `finishedAtUtc`, `finishUtcOffsetMinutes`, `finishEventId`, `supersetPlaces` (text or null), `exerciseCount`, `setCount`, `schema`, `receivedAt`.
  - `users/{uid}/workoutExercises/{exerciseId}`: `id`, `owner`, `sessionId`, `position`, `movementId`, `name`, `prescription`, `measure` (`reps`, `seconds` or `tick`), `weightMode` (`required`, `optional` or `none`), `restBaseSeconds`, `schema`, `receivedAt`.
  - `users/{uid}/workoutSets/{setId}`: `id`, `owner`, `sessionId`, `exerciseId`, `position`, `target`, `reps` (a number or null), `weightLb` (a number or null), `ticked`, `schema`, `receivedAt`.
  - Nothing else is accepted. In particular **no running rest end and no paused seconds** (W2), **no field that only the plan has**, such as its lifting weekdays (the plan is a document of its own, in the next section; a session keeps only its own copy of `program`, `planDay` and `planWeek`), no note, no text he typed, and nothing about his body. The only weight is the weight on the bar or the load added to a bodyweight lift, as FNS-004 stores it.
- **Why one document per row.** The rules can then check every field of every document exactly, as they do for an event. One document holding the whole workout was considered; its exercises and sets would be lists inside it, which the rules would check less closely (see "Options considered").
- **Only a finished workout is sent** (W1, decided 2026-12-06). A workout in progress is changed in place many times a minute and is not sent. Finishing on `main` already stops every rest timer and fixes the workout for good, so what is sent can never need to change.
- **Who keeps W1.** The sync worker sends only a finished workout, and sends it whole. The rules keep W1 as well (proposed): they accept a session document only when it is finished, and an exercise or set document only in the write that creates its session document, so a piece can never be on the server without its finished session. A faulty or altered phone of his therefore cannot leave the pieces of a workout in progress on his own path. The downloading phone still stores pieces only with their session document. The rules do not keep the reverse: they cannot count a session's pieces, so they cannot refuse a finished session document that comes with fewer than it names (see the paragraph under the [rules table](#firestore-rules-as-a-table)).
- **The workout outbox is in Drift.** Each finished workout has a **send state**: pending, uploaded, refused (with the reason) or blocked. It is written in the same transaction as the finish. The send state belongs to the workout as a whole. The sync worker reads it to know what is left to send, so it carries on after a restart: a pending workout is sent, and an uploaded, refused or blocked one is left alone.
- **Sending a workout.** Oldest finish first:
  1. Wait until the workout's finish event (the completion event with the session's `finishEventId`) is uploaded. So no phone holds a finished workout whose box another phone could not show. **If that event is refused, or blocked behind a refused event, the workout is marked blocked** and is not sent: it can never meet this condition. Like a blocked event it is reported as a defect, Settings says his other devices will not show that workout, and the warning before "Sign out and erase this phone" counts it.
  2. **Check the whole workout on the phone.** Before any document of the workout is sent, the phone checks it against everything the rules require of its documents: every id, every field's type and bound, the counts, and that its session, exercises and sets fit in one write. A workout that fails is marked refused with the reason, and no document of it is sent; it is reported as a defect, as a refusal by the server is. Its finish event is on the server by then (step 1), as any event of his would be: his other phones show the box and not the workout, as after a refused write. A finish earlier than its start is not a failure. The phone's clock can be moved back between a workout's start and its finish, also for a workout finished before the migration, so the rules do not compare the two times, and such a workout is sent with the times the phone stored.
  3. **Create the session document and every exercise and set document in one batched write.** The write is all or nothing: the server stores every document of that write or none of them, so a workout the app sends is on the server whole or not at all. The rules accept an exercise or a set only in the write that creates its finished session, so the pieces cannot be sent apart from it. The rules cannot count, though: they do not refuse a session document that comes with fewer pieces than it names. Sending a workout whole is the phone's to keep; a phone that downloads one checks it, and stores none of a workout that does not fit (below).
  4. When the write is confirmed, mark the workout uploaded.
  - The write is confirmed as an event's create is. Written: mark uploaded. Denied: a create-only rule denies a replay in the same way as any other denial, so the phone reads the workout back **from the server and never from a cache**: the session document, and the exercises and sets that name it. If the session document is there and every document equals the phone's, `receivedAt` left out, the write was applied: mark uploaded. If the session document is there and anything differs or is missing, mark the workout refused with "id in use" and report it. If the server answers that the session document is not there, the write itself was refused: mark the workout refused with the denial. No answer, to the write or to the read-back: leave the workout pending and try again later, with a growing wait. A retry sends the whole write again; if the first one was applied, the retry is denied and the read-back confirms it.
  - **A refused write refuses the workout.** The workout is marked refused with the reason and is reported as a defect. Nothing of it is on the server, so his other phones never show a part of it. Settings says that his other devices will not show that workout, and the warning before "Sign out and erase this phone" counts it.
- **Who is asked to wait.** Nobody. Finish locks the workout from the local transaction, as in S3.

## His plan on his account

Decided 2026-12-07 (record [`2026-11-30-s4a-w3-workout-plan-sync`](../../decisions/2026-11-30-s4a-w3-workout-plan-sync.md), W3): "It syncs as one document he replaces; the change the server receives last wins." Everything else in this section is proposed. The contract had been written for option A, under which the plan stayed on the phone.

What the plan is on `main` (schema version 4): one row per owner in his file, the `WorkoutPlans` table, holding the program, the equipment, the weekly rest day, the three lifting weekdays, whether the fourth day is on, and the start day. Train makes the default plan the first time it opens (`ensurePlan`), and never replaces a plan that exists. The repository can replace the plan (`savePlan`), but no screen on `main` calls it: there is no plan editor yet. A session never reads the plan again once it is started ([FNS-004](../workout-logging/feature.md)), so a plan that arrives cannot change a workout already started.

- **What is sent.** One document, `users/{uid}/workoutPlan/current`, with exactly these fields: `owner` (equal to the uid), `program`, `equipment`, `restWeekday`, `liftWeekdays` (as the store writes them, for example `1,3,5`), `fourthDay`, `startDay` (`YYYY-MM-DD`), `changeId` (a lowercase UUID the phone makes for each change), `schema`, and `receivedAt`, which the rules require to equal the server's time. Nothing else: no goal, no health answer, no note, nothing about his body. A field a later feature adds to the plan, such as plan setup's (FNS-007, proposed in an open pull request), is not sent unless that feature's contract says so and the rules table gains it.
- **A record of each change.** In the same batched write as the plan, the phone creates `users/{uid}/workoutPlanChanges/{changeId}`, with exactly `changeId` (equal to the document id), `owner` and `receivedAt`. It is create-only, like an event, and holds nothing of the plan. The rules accept a write of the plan only when the same write creates the record of its `changeId` (checked with the documents as they will be after the write). So the server keeps, for every change it ever applied, a record that outlives a later change, and a phone can tell a change that reached the server from one that never did.
- **Why one document at a fixed path.** The answer names one document he replaces. With a fixed id a write can only ever replace his plan, and a phone never has to search for it.
- **Two kinds of plan on the phone.** The plan row gains a mark that says whether the app made it by itself, and a **send state** (none, pending, uploaded or refused, with the reason) with the id of its latest change. Both are written in the same transaction as the plan. They are added before adoption is built, since the move needs them ([tasks](tasks.md)).
  - **A plan he sets** (any call to `savePlan`, from a screen built later) is his change. It is marked pending and sent as a replace of the whole document. Whatever the server held, the change it receives last is his plan (decided).
  - **A plan the app makes by itself** (`ensurePlan`) is sent only to create the document, and only while his account holds no plan: the phone writes it, with its change record, in a transaction that reads the plan first and writes only if it is absent, so it needs the network. A plan that reaches the server while the transaction runs makes it fail and read again, so the default never lands on a plan that exists. If the server already holds a plan, the phone takes that plan, stores it as uploaded and drops its own. Either result is applied in a local transaction that first checks that the row still holds the default that was tried: if he set a plan meanwhile, the result is dropped, and his change stays pending and is sent as a replace. So a new phone, or one that made its default while offline, never replaces the plan his account holds. The rules cannot tell the two kinds apart and do not try: a faulty phone of his harms only his own plan.
- **Sending a change.** The sync worker sends the pending plan when it sends events. Each result below is applied in one local transaction, and only if the plan row still holds the change that was sent (the same `changeId`); a newer change he made while it was on its way stays pending and is sent next. Then:
  - written: mark uploaded;
  - no answer: read this change's record, `workoutPlanChanges/{changeId}`, back **from the server and never from a cache**. If it is there, the change was applied: mark uploaded, even if another phone's change has replaced it since, and do not send it again. If the server answers that it is not there, the change never arrived: leave it pending and send it again later, with a growing wait; when it arrives, it is the change the server received last, as the answer says. If the read gets no answer, leave it pending;
  - denied: the record of a change is create-only, so a retry of a change that already reached the server is denied in the same way as a real refusal, and the phone cannot tell which it was from the error. The first write may have been applied and its answer lost: the app was killed before it recorded the answer, or a first read-back found no record while that write was still on its way. So, as for an event, it reads this change's record, `workoutPlanChanges/{changeId}`, back **from the server and never from a cache**. If it is there, the change was applied: mark uploaded, as above, and do not send it again. If the server answers that it is not there, the write itself was refused: mark refused with the reason and report it as a defect, since a well-formed plan of his own is always allowed. The plan on this phone stays as he set it, Settings says his other devices will not show it, and the warning before "Sign out and erase this phone" names it. A later change he makes is a new change, with a new id, and is sent. If the read gets no answer, leave it pending. A change is never marked uploaded or refused without an answer from the server, so a change the server applied is never kept on this phone as refused, and the download below replaces it when another phone's change arrives.
- **Download.** At each sync, after its own pending change is sent or confirmed, the phone reads `users/{uid}/workoutPlan/current` from the server. If the server's `changeId` differs from the phone's and the phone has no change pending, the phone replaces its plan with the server's in one transaction, stored as uploaded. If the phone has a change pending or refused, it keeps its own: a pending change, once sent, is the one received last; a refused change is his only copy of that plan, and stays, with its warning, until he makes a new change. The replace is applied in a local transaction that first checks that no change of his became pending since the read. If the server holds no plan and the phone's plan was made by the app, it is sent as above. So two phones that changed the plan without seeing each other both end with the change the server received last.
- **What follows on the phone.** Train shows its week from the plan it holds, and the rest-day rule for Today's Workout box reads that plan, both as they do today. A workout already started keeps what it prescribed. Nothing here is scored, and no Function reads the plan.
- **Adoption, after Yes.** The plan row moves with everything else. A plan he set while signed out comes into his account's file as his change, pending, and is sent as a replace, so it becomes his plan on every phone as the change the server receives last. A plan the app made by itself comes across only if his account's file holds no plan; otherwise his account's plan is kept. On `main` every plan is one the app made, because no screen changes it.
- **Sign-out, erase and deletion.** The plan is in his file: kept, closed, at sign-out, with a pending change counted in the warning and sent at his next sign-in; deleted with the file by "Sign out and erase this phone"; deleted from the server by account deletion (step 4).

## A second device

- **Download of events.** Three steps, so that no event is missed for good. Receiving an event it already holds changes nothing. A downloaded event is stored with send state uploaded.
  1. *The usual path.* A device asks for its owner's events with `receivedAt` later than the newest it has stored, less an overlap of a few minutes, because two creates can be committed in a different order from their times. This is fast and is not complete on its own.
  2. *A missing event is fetched by its id.* A provisional event names the event it waits for. After each download the device reads each such id directly. This repairs exactly the case that would leave a tap uncounted.
  3. *A full pass.* At each sign-in on a device, and then at most once a week, the device reads all of his events and stores any it lacks. This catches an event the usual path skipped and nothing else pointed to.
- **Download of workouts.** The same three steps for session documents. For each session document it does not hold, the device then reads that session's exercises and sets from his own path, by `sessionId`, from the server. It stores the workout, in one transaction and as finished, **only when everything fits**: exactly `exerciseCount` exercises and `setCount` sets, every one with his uid in `owner` and this session's id, every set's `exerciseId` one of this session's exercises, every id a lowercase UUID, no two exercises of the session at the same `position`, and no two sets of one exercise at the same `position`. Otherwise it stores none of it and tries again at the next download; if a full pass still finds it does not fit, it is reported as a defect and nothing of it is shown. A downloaded workout is stored with send state uploaded and, like every finished workout, can never be changed on that phone.
- **Two workouts of one day** (W1, decided 2026-12-06: both are kept; how Train opens them is proposed). A downloaded workout, or one moved in after "Yes", can land on a day for which the phone already holds a workout. Both are kept. Starting a workout is still refused on a day for which the phone holds one, as it is today, so a second workout of a day only ever comes from another phone or from the signed-out profile. A download only ever brings a finished workout. A move after "Yes" can bring one in progress, so a day can hold two in progress: the signed-out profile's and his account's. Train opens a day as it does today, on a workout in progress if there is one (on the one started last, if there are two), otherwise on the one finished last. That page says the day has more than one workout and opens each of the others: every workout of a day can be opened by its own id, a finished one on its locked summary and one in progress on its own page, where he can carry it on and finish it. Each finish records its own completion event, and the Workout box follows R2 from them. "Last time" for a lift uses the one finished last.
- **Day state is worked out on each device.** Whenever events are stored, from a tap, a finish or a download, the device works out in the same transaction the state of every event that could have changed: each newly stored event; **every held event that names a newly stored id in `replaces`, whatever its owner, date or item** (decided 2026-11-28, H4); and, from each of those, every event whose chain leads back to it, in order from the arrival outward. It then writes the day state row S1 already has for every (owner, date, item) whose events changed state. R2 depends only on the events held, so two devices holding the same events show the same boxes with no server step, and working out only what changed gives the same answer as working out everything.
- **The three states** of R2 (confirmed, provisional, rejected) are worked out on the phone as the [architecture page](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md) defines them. A provisional event waits for its missing event to be downloaded. A rejected event is kept and counts for nothing. An event that names an event of another date or item is rejected; that is the case the H4 rule exists for, since the event it names can arrive after it.
- **The Workout box.** It follows R2 from completion events, never from a workout document. A downloaded workout whose finish event has not arrived yet shows in Train's history; the box checks when the event comes.
- **Migration.** The event table gains `chainLength`. The migration fills it for existing rows by following the replacement links within each owner, date and item, not from S1's counter. The workout tables gain the send state of each finished workout, and every workout already finished when the migration runs is pending, so it is sent at his first sign-in. The database's key of one session per owner per day becomes the check that `startSession` already makes, so that a second workout of a day can be stored: a finished one by a download, and a finished one or one in progress by a move after "Yes" (W1). The plan row gains its send state, the id of its latest change and the mark for a plan the app made by itself (W3); a plan already on the phone when the migration runs is marked as made by the app, because no screen on `main` changes a plan.
- **The server does not check chain lengths in S4a.** A false one harms only the sender's own boxes, and every device rejects it. S4b's scoring must run the same check before it gives credit.

## Firestore rules as a table

"Own" means the uid in the path equals `request.auth.uid`. "Function" is not governed by rules; the column says what it does. Anything not in this table is denied to every client.

Every "Own" row also requires both of these, read from `users/{uid}/account/state` in one document read: the session began after the last "Sign out everywhere", and the account is not being deleted.

- **When a session began** is the token's `auth_time`, the moment he signed in. It does not change when a token is refreshed, so a phone that refreshes its token after the cutoff is still refused. Times are whole seconds: a session passes only if it began in a later second than the cutoff. A sign-in in the same second is refused, and he signs in again.
- **A missing state document** means there has been no "Sign out everywhere" and no deletion: the request is judged on the rest of its row. Nothing has to be created when an account is made.
- **The smoke path** exists today for the emulator check, and the tests assert it on its own. In S4a its rule gains the same two conditions as every "Own" row, and account deletion removes what is under it, so nothing of his is left there. Before any ruleset is used with a cloud project the path is removed, and a test asserts that it is then denied.
- **Bounds** (proposed; the implementing pull request confirms each against the seed): text fields have a length limit each; `restWeekday` 1 to 7; `liftWeekdays` three weekdays from 1 to 7, none of them `restWeekday`; `startDay` a date written `YYYY-MM-DD`; `position` 0 to 63; `exerciseCount` 1 to 40; `setCount` at most 12 for each exercise, the most `main` allows (`maxSets`); a session, its exercises and its sets at most 250 documents together (`exerciseCount` + `setCount` + 1), so that one batched write holds them: a write holds 500 writes, and the server's time on a document counts as one more; `reps` 0 to 10,000; `weightLb` 0 to 2,000; `minutes` 0 to 600; `restBaseSeconds` 0 to 3,600; UTC offsets -840 to 840 minutes; every id a lowercase UUID.

| Resource | Actor | Read | Write (create or update) | Delete |
|---|---|---|---|---|
| `users/{uid}/events/{eventId}` | Signed-out | No | No | No |
| | Own | Yes | Create only, when the document id equals `id` and is a lowercase UUID, `owner` equals the uid, the fields are exactly the allowed ones with the right types and bounded lengths, and `receivedAt` is the server's time. Never update | No |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| `users/{uid}/workoutSessions/{sessionId}` | Signed-out | No | No | No |
| | Own | Yes | Create only, when the document id equals `id` and is a lowercase UUID, `owner` equals the uid, `finishEventId` is a lowercase UUID, `finishedAtUtc` is set (W1), `exerciseCount` + `setCount` + 1 is at most 250, the fields are exactly the allowed ones with the right types and bounds, and `receivedAt` is the server's time. `finishedAtUtc` is not compared with `startedAtUtc`: the phone's clock can be moved between the two. Never update | No |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| `users/{uid}/workoutExercises/{exerciseId}` | Signed-out | No | No | No |
| | Own | Yes | Create only, on the same terms: id equal to the document id, `owner` the uid, `sessionId` a lowercase UUID, exactly the allowed fields and bounds, no rest end and no paused seconds (W2), `receivedAt` the server's time; and only in the write that creates its session: `workoutSessions/{sessionId}` is absent before the write and there after it, finished, with his uid in `owner`. Never update | No |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| `users/{uid}/workoutSets/{setId}` | Signed-out | No | No | No |
| | Own | Yes | Create only, on the same terms: id equal to the document id, `owner` the uid, `sessionId` and `exerciseId` lowercase UUIDs, exactly the allowed fields and bounds, `receivedAt` the server's time; and only in the write that creates its session, as for an exercise. Never update | No |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| `users/{uid}/workoutPlan/current` | Signed-out | No | No | No |
| | Own | Yes | Create or replace (W3), when `owner` equals the uid, `changeId` is a lowercase UUID, the same write creates `workoutPlanChanges/{changeId}`, the fields are exactly the allowed ones with the right types and bounds, and `receivedAt` is the server's time | No |
| `users/{uid}/workoutPlanChanges/{changeId}` | Signed-out | No | No | No |
| | Own | Yes | Create only, when the document id equals `changeId` and is a lowercase UUID, `owner` equals the uid, the fields are exactly `changeId`, `owner` and `receivedAt`, and `receivedAt` is the server's time. Never update | No |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| | Any other signed-in man | No | No | No |
| | Function | Never reads the content | Never | Only in account deletion |
| `users/{uid}/agreements/{version}` | Own | Yes | Create only, with the server's time. Never update | No |
| | Anyone else, signed in or not | No | No | No |
| | Function | No | No | Only in account deletion |
| `users/{uid}/account/state` | Own | Yes | No | No |
| | Anyone else, signed in or not | No | No | No |
| | Function | Reads | Writes: the time of "Sign out everywhere"; the deletion marker | Removes the marker after deletion (below) |
| `users/{uid}/deletionDecisions/{requestId}` | Any client, its owner included | No | No | No |
| | Function | Reads the decision on a request id | Writes it, once for each id | Deletes a refusal two hours after it was given, when no deletion is under way; deletes every decision in step 6 of account deletion, before it removes the marker (below) |
| Every other path under `users/{uid}` not listed above, including any other document under `workoutPlan` | Any client | No | No | No |
| `groups/**` and every other path, and all of Storage | Any client | No | No | No |
| Collection-group queries over any of the above | Any client | No | | |
| `developer_smoke/{uid}/**` (exists today, emulator only) | Own | Yes | Yes | Yes |
| | Function | No | No | Only in account deletion |

Each request reads at most one extra document (`account/state`); a write of the plan also checks its change record as the write leaves it, and a write of an exercise or a set also reads its session document, before the write and as the write leaves it. In the one write that holds a whole workout, every piece reads the same two documents, and a repeated read of one document is not counted again against the limit on what the rules may read (see [Not verified in this design](#not-verified-in-this-design)). The rules cannot check that a set's `exerciseId` names an exercise of its session, that a session's counts match its pieces, or that no two pieces share a position; the downloading phone checks all three (above), and a mismatch harms only his own history. So the rules keep a piece from being stored without its finished session, and do not keep a session from being stored without all its pieces: a session document created with too few can never be completed, because a piece is accepted only in the write that creates its session, and every phone that downloads it stores none of it and reports a defect. The app sends a workout whole, in one write, so this can only come from a faulty or altered phone of his.

## Sign-out and account switching: what stays on the device

Decided: a second account on the same phone sees none of the first account's data (build plan S4). Decided 2026-11-19: at sign-out his file is kept, locked to his account, and there is a separate "Sign out and erase this phone". Decided 2026-11-28 (record `2026-11-28-s4a-o3-unsent-events-and-after-sign-out`): at sign-out he is warned, unsent events are kept and sent at his next sign-in, and after sign-out the phone shows the signed-out profile.

Proposed:

- **Sign out of this phone.** In this order: stop the sync worker and cancel every listener; close his database file; throw away every provider that held his data (architecture 5.7); sign out of Firebase Authentication. No read or write is made as the wrong user.
- **Locked to his account** means: the file is tied to his uid, and the app opens it only after a successful sign-in as that uid. No screen, query or repository can reach it otherwise. It is not encrypted (Q8 leaves that for later), and the requirements page says so under the cases that are not stopped.
- **Unsent events and unsent finished workouts at sign-out** stay in his file. He is told how many before he signs out, and they are sent at his next sign-in (O3, which names events; the same for finished workouts is proposed). So does a change to his plan that is not sent yet, and the warning says so (proposed). A workout in progress stays in his file too, and is there when he signs in again.
- **After sign-out** the app shows the phone's signed-out profile, which can be used without signing in (O3, Q10). It is empty, or holds what a "No" left there. Signing in as another account opens that account's file or makes a new one. No query can reach across files.
- **The rest alert at sign-out.** The keeper merged with #106 reads the running rests of the signed-in owner. When his file is closed, the phone's alert for a running rest of his is taken back, so a phone that is signed out does not alert him for a workout it can no longer open (proposed; #106 was built before sign-in, so the keeper has no change of owner yet).
- **Sign out and erase this phone.** He is told what will be lost: any unsent or blocked days, any unsent or refused workouts, a change to his plan not sent yet, a workout in progress, and his journal, which is on no server. It works without a network. After he confirms, the erase is done so that it finishes even if the app is killed halfway:
  1. Write an **erase record** for his uid in a small file outside his database, and flush it to disk. From this moment the app treats his file as gone.
  2. Stop the sync worker, cancel every listener, take back the phone's rest alerts for his workouts, close his file, and throw away every provider that held his data.
  3. Sign out of Firebase Authentication.
  4. Delete his database file and its side files.
  5. Remove the erase record.

  **On every start, before anything else**, the app looks for an erase record: before a session is restored, before any account's file is opened, and before sync starts. If there is one, it runs steps 2 to 5 again; each is safe to repeat. So a kill at any point ends the same way: no file, no session, and nothing downloaded into a new file. If the file cannot be deleted, the record stays, his file is never opened, and the app says so and tries again at the next start.
- **What the erase covers.** It removes his file from this installation of the app. It cannot reach a copy in the phone's own backup: Android and iOS include the database in the phone's backup, and the maintainer decided on 2026-11-17 to leave that on. The warning says so. A backup restored later can bring his file back; it comes back as a kept file, closed, and opened only by signing in to his account.
- **Erasing the phone does not delete his account.** Days, workouts and the plan already sent stay on his account and come back if he signs in again. The journal, unsent days and unsent workouts do not.
- **Sign out everywhere.** A Function, called by the signed-in man, writes the current time to `users/{uid}/account/state` as the cutoff and then revokes his refresh tokens. The rules compare the moment each request's session began with the cutoff, so his other phones are refused at once, not after their tokens run out, and a token refreshed between the two steps does not get through. Both Functions make the same comparison themselves and check that the token is not revoked, because rules do not apply to them. The phone he used signs out as above. Each other phone shows the signed-out state when it next reaches the server; its file stays, locked. It needs a network; "Sign out of this phone" does not.

| On the phone | Sign out of this phone | Sign out and erase this phone |
|---|---|---|
| His database file (events, day state, workouts, plan, journal) | Kept, closed; opened again only when he signs in to the same account | Deleted |
| Unsent events, unsent finished workouts and an unsent plan change | Kept in his file; sent at his next sign-in | Lost, after a warning that names them |
| A workout in progress | Kept in his file | Lost, after a warning that names it |
| Anything of his in memory | Thrown away | Thrown away |
| What the app shows next | The phone's signed-out profile | The phone's signed-out profile |

## Account deletion

Decided 2026-11-19: account deletion is part of S4a. Finding L4 asks for one server-side deletion routine with a test that lists every owned path. Decided 2026-11-28: every request carries a request id made on the phone, recorded with the marker; a retry is answered by that id; a refusal is final only for the id it was given to (H2, record `2026-11-28-s4a-h2-request-id-on-every-deletion-request`). Decided 2026-11-28: no receipt is kept on the server, and the rare case it would close is accepted (H1, record `2026-11-28-s4a-h1-no-deletion-receipt`).

Proposed: a request the man makes, and a worker that needs no client.

**The request id.** When he confirms deletion, the phone makes a request id (a lowercase UUID) and keeps it in the erase record (below). Every send of that request carries the same id. If his request is definitely refused and he asks to delete his account again later, that is a new request, with a new id.

**The request**, a Function called by the signed-in man. **Each id is decided once, accepted or refused, and every answer names the id it answers.** The decision on an id is a document of its own, `users/{uid}/deletionDecisions/{requestId}`, which only the Functions read and write. Steps 0 to 2 run in one transaction that reads `users/{uid}/account/state` and this id's decision document, so two sends of the same id can never get different answers: whichever commits first decides, and every later send of that id reads the decision.

0. **Already decided?** The decision on this request's id is looked up first.
   - If this id was refused, the Function gives the same refusal again, naming this id, and does nothing else.
   - If this id was accepted, it answers "recorded" for this id and does nothing else.
   - If this id has no decision yet but a deletion is already recorded under another id (he asked on another phone too), it records this id as accepted, as part of that deletion, and answers "recorded" for this id. This needs only a token that still proves who he is, and skips the checks in step 1, because by then his refresh tokens are revoked. The phone that sent it asked for the deletion and was warned, so its erase is the one he confirmed there.
1. **Checks.** He is signed in; his session began after the last "Sign out everywhere"; his token has not been revoked; he signed in within the last few minutes (the sign-in design's "recent sign-in"; proposed: five). If any check fails, the Function records this id as refused, with the reason, and answers "refused" for this id. The app then asks him to sign in again and make a new request, with a new id.
2. **Close the door and record the request.** Record this id as accepted, in its decision document, and in the same commit write the deletion marker to `users/{uid}/account/state`: that deletion was requested, when, under this id, and how far it has got. From this moment the rules refuse every read and write by any phone of his, whatever token it holds. The marker is the durable record of the request; everything after this step works from it.

- **How long a decision is kept.** While a deletion is under way, every decision document stays until step 6 deletes it, just before the marker is removed, so step 4's deletion of his data never removes one. With no deletion under way, a refusal is kept for two hours after it was given (proposed): the request treats an older one as no decision, and the scheduled sweep deletes it. There is no limit on how many refusals there are, and none is needed: each is a document of its own, so no number of them can fill a document or stop a request from being recorded. A send of a refused id can only still be on its way within that time: it carries a token made before the phone learned of the refusal, a token lives at most an hour, and the Function is set to time out well inside the rest of the window. After two hours, a send of that id can only come from a phone that never received the refusal and so still holds its erase record; deciding it again then does no harm. A decision holds an id, a time and a reason, and nothing else of his.

**The worker**, a Function started by the marker and also run by a scheduled sweep. It uses no token of his and needs no second request, so it can finish a deletion that was interrupted at any point:

3. **Revoke** his refresh tokens.
4. **Delete** every document under `users/{uid}`, subcollections included, **except `account/state` and the decision documents under `deletionDecisions`**: his events, his workout sessions, exercises and sets, his plan and the records of its changes, and his agreements; and everything under `developer_smoke/{uid}` where that path exists. Deleting a document does not delete its subcollections, so the routine walks them. The list of paths is the rules table's, and the test fails if the table gains a path the routine does not know. The marker records that the data is gone.
5. **Delete the Firebase Authentication user.** The marker records it.
6. **Delete every decision document, then remove the marker**, once no token issued before the request can still be valid (proposed: two hours after step 5). By then no request of his can arrive, so no new decision is written. The decision documents are deleted first, a bounded number at a time, with the marker still set; the marker is removed last, when none is left. A run that is cut short carries on at the next sweep: the marker is still there to find it by, and deleting a document twice does no harm. Until then the marker holds a uid, the times, the request id and the progress, and nothing else of his.

- Each step is safe to repeat. The sweep picks up any marker whose deletion is not finished and carries on from the step it records.
- The marker stays in place from step 2 to step 6. That is what stops a phone with a still-valid token from writing an event or a workout after the data has been deleted.

**His file on the phone where he deletes** (decided 2026-11-19): he is warned, then his file on that phone is erased. The warning says that his journal is in that file and on no server, names any days or workouts not sent yet, a change to his plan not sent yet (proposed) and a workout in progress, and says that the phone's own backup may still hold a copy. No export is offered: the app has none, and S4a does not add one.

1. An erase record is written for his uid, marked "waiting for the server" and holding the request id, before the request is sent.
2. The request is sent with that id. **The phone acts only on an answer that names the id in its erase record.** When the server answers "recorded" for that id, the mark is taken off and the erase runs as in "Sign out and erase this phone".
3. If the server gives a **definite refusal of this request's id** (for example, it wants a fresh sign-in), the record is removed and nothing on the phone changes. An answer that names another id is treated as no answer.
4. **No answer is not a refusal.** If the answer is lost, or the app is killed, the record stays and the phone sends the same request, with the same id, again, then and on each start. While the phone's token is still accepted (up to an hour), the server answers from its decision for that id: "recorded", and the erase runs; or the same refusal, and the record is removed; or, if no send of it arrived before, it decides the id now.
5. **If the phone's sign-in stops working before any definite answer has come**, the phone cannot tell whether the deletion was recorded. It does the safe thing: it removes the record, erases nothing, and leaves his file closed, as on his other phones. He is told that his account may have been deleted, and that removing the app removes what is left on this phone.

Nothing about a deletion is kept for the phone to read later, and nothing about it can be read without a sign-in. The price is step 5: in that rare case his file on that phone is left closed, not erased. **The maintainer accepted that case on 2026-11-28 and decided on no receipt (H1), to be looked at again before any cloud project.** The receipt that was considered, under a random id from the phone and readable without a sign-in, would close that case, and would add a document that outlives the account and a read that needs no sign-in.

**His other phones** are not erased (decided 2026-11-28, O1). Their files stay closed, and can no longer be opened because the account is gone. Removing the app removes them. S4a adds no other way.

- Neither Function reads the content of what it deletes.

## The earlier draft's six review findings

One contract for the whole of S4 was drafted and reviewed on 2026-11-19, and never published. Its second review left six findings. Each is dealt with here or carried to S4b, where it applies.

| # | Finding | What happened to it |
|---|---|---|
| 1 | High. Standings documents carried each man's ledger revision, so a peer could see that he had done something private | S4a has no standings and no document another man can read. Carried to the [S4b stub](../groups-teams-board/requirements.md) as a constraint: revisions live in server-only data |
| 2 | High. Standings were not tied to the roster they were computed from | S4a has no roster. Carried to the S4b stub as a constraint |
| 3 | High. A removed member, offline, could be shown cached standings | S4a has no board. Proposed here: the Firestore SDK's cache is turned off, so nothing is shown from it. Carried to the S4b stub as a constraint: membership is confirmed by the server before any board data is shown |
| 4 | Medium. The read-back after a denied create had to be a server read, and an unanswered read-back had to leave the event pending | Fixed, under "Sending" above and in the tests; workouts use the same read-back |
| 5 | Medium. "Accepted" was written before scoring committed, and the phone had no state for it | Fixed for S4a by removing it: the phone's states are pending, uploaded, refused and blocked, and nothing on the server marks an event. Carried to the S4b stub: "counted" is written only after scoring commits, and the phone has a name for every value the server can write |
| 6 | Low. The board row "Say which unreplaced completion event wins" still said "before P08 runs" | Fixed: the row is rewritten in the same pull request as this contract |

## Options considered

| Question | Chosen in this draft | Other option | Why |
|---|---|---|---|
| Where events live | Under `users/{uid}` | Under a group path | An event is his own fact, and for the devotional it is his faith participation |
| How a denied create that was a replay is told from a real refusal | Read the id back from the server and compare the fields | Allow an update that changes nothing | Keeps the rule strictly create-only, as P08 words it |
| Where day state is worked out | On each device, with R2 | On the server | R2 needs only the events. A server step would add a Function that reads his events, with nothing to score yet |
| How a second device finds new events | A server time on each event and a cursor with an overlap | Listen to the whole collection | The collection grows every day; the cursor reads only what is new |
| The Firestore SDK's offline cache | Off | On, cleared at sign-out | The outbox is in Drift. With the cache off, nothing of his is on the phone outside his file |
| How "Sign out everywhere" takes effect | A stored time the rules compare with the token | Revoking tokens only | A token already issued stays valid for up to an hour after revocation |
| His file at sign-out | Kept, locked (decided 2026-11-19) | Erased | The journal is on no server (Q8) |
| When a workout is sent (W1, decided 2026-12-06) | Once, when it is finished | Each change as it is stored; each change as an event | On the requirements page, under W1 |
| A workout's shape on the server | One document per session, exercise and set, all created in one batched write | One document per workout, with its exercises and sets as lists inside it; or one document per row, each sent on its own with the session last | One document per row lets the rules check every field exactly, as for events, and keeps each document small. One write for all of them lets the rules refuse a piece that comes without its finished session, and leaves nothing half sent. Costs more writes: one per set |
| A finish earlier than its start | Not checked by the rules; the phone checks the whole workout before it sends, and sends the times it stored | Refused by the rules; or allowed by the rules when the phone marks that its clock moved | The phone's clock can be moved back between start and finish, so the order of the two times proves nothing. A mark for a moved clock would put the check in two places, the rules and the phone |
| Rest-timer state (W2, decided 2026-12-07) | Never sent | Sent, with an alert on one phone or on all | On the requirements page, under W2 |
| His plan (W3, decided 2026-12-07) | One document he replaces; the change the server receives last wins | Not sent | On the requirements page, under W3 |
| Which plan a phone sends | His own change, as a replace; a plan the app made, only to create the document while his account holds none | Every plan, the app's default included | A new phone's default would reach the server last and replace the plan he set |
| How a plan change is confirmed | An id on each change, with a create-only record of it made in the same write, read back from the server | Reading back the plan alone; a version number the rules check | Reading back the plan cannot tell a change that was replaced from one that never arrived, so a resend could undo a later change; a version check would refuse the later of two offline changes, and the answer says the change the server receives last wins |
| How a retried deletion request is answered (decided 2026-11-28, H2) | One request id on every send, decided once by the server | Answer each send on its own | Without it a retry can be refused while the first send still succeeds, and the phone forgets to erase |
| Where the decision on a deletion request id is kept | A document of its own for each id, read in the same transaction as `account/state` | All of them in `account/state` | A document has a size limit and refusals have none, so a full `account/state` could not record a valid request |

## Not verified in this design

- No rule, Function or app code exists. The rules table has not been written as rules or run against the emulator.
- The cursor's overlap is a design choice, not a measured one.
- How the common-password check is done was not designed.
- Whether a scheduled sweep can be exercised in the emulator the way step 6 of account deletion needs was not checked.
- Apple and Google sign-in against the real providers cannot be exercised until a cloud project exists. The emulator accepts mock ID tokens for both (checked in the documentation, not run).
- The bounds on workout fields are proposals, not checked against every program in `seed/`.
- How many writes and reads a workout costs on a real project was not measured.
- The write of a whole workout was probed once in the Firestore emulator on 2026-12-08, with scratch rules (requirements page, under Evidence). It has not been written as this contract's rules. Until the test of the largest workout passes against the rules as built (task 1), 250 documents is a proposed limit and not a verified one; if the built rules cannot evaluate that write, the limit is lowered in that pull request, and the phone's check with it. On a cloud project, the limits on one batched write and on the documents the rules may read for it are the documentation's, and were not run.
- How the scheduled sweep finds the refusals older than two hours (proposed: a query over every `deletionDecisions` collection, which a Function may run and no client may) was not run.
- Where the app keeps the agreement made on the phone before sign-in (a small file of its own) and how its start-up puts the terms page first were not built or run.
- Whether the rules can check the lifting weekdays as the store writes them (text such as `1,3,5`) was not checked; the implementing pull request may send them as a list instead.
- How the phone writes a plan the app made only when the document is absent (a transaction that reads first) was not run against the emulator.
- The rest alert keeper merged with #106 was built before sign-in exists: it serves one owner for the life of the app and has no change of owner. Taking back a signed-out owner's alerts is new work, not read from its code.
