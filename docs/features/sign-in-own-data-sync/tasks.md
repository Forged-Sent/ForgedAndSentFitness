# S4a tasks: sign-in, his own data on his account, sign-out, account deletion

Tasks for [FNS-005](requirements.md), approved on 2026-12-16. Slices 1 and 3 have landed. See [P19](../../reviews/2026-11-10-prototype-to-flutter/prompts/P19-build-s4a.md) for dependencies. The [design](design.md) says how; the maintainer's answers to W1 to W3 are on the [requirements page](requirements.md#workout-logs-and-his-plan-what-is-decided).

## Session regression cases for slice 2

Exercise these cases against controlled adapters before extending the UI. Check any proposed design against approved FNS-005. A draft design cannot amend the contract. Use one source of session state for agreement, account and file ownership. Test state transitions in code before asking for another review of the design.

| Starting state and event | Assertion |
|---|---|
| Fresh install, no agreement, restored auth callback | No protected content or account data is rendered before the required agreements |
| Local agreement, new identity | The phone agreement cannot satisfy the account agreement |
| Signed in as A, switch to B while A has a pending write | Close A before opening B. No overlapping files, leaked content or reassigned writes |
| A callback completes after B takes ownership | Discard the stale result. The screen and writes continue to belong to B |
| Opening or closing storage fails or hangs | Keep data hidden and prevent a second open. Exercise controlled failure and restart without assuming the first write failed |
| Interrupted adoption, restart at each durable step | Resume from the recorded state. Verify no duplicates or lost local data |
| Offline restart, token revoked or sign-out interrupted | Exercise the contract paths separately. Keep each file and outbox bound to its owner |

Retain the existing deletion and two-device requirements. Resolve any conflict with the contract before implementing that particular transition.

## Before any code

- [x] The fourth review's H1 to H4 are settled: the maintainer answered all four on 2026-11-28 (H1 accepted as a limit; H2, H3 and H4 fixed in the text).
- [x] The answers this contract rests on that were given in conversation are decision records under `docs/decisions/`, named by id on the requirements page. They are added by the decision-records pull request (branch `claude/decision-records`); they count once that pull request is merged.
- [x] The maintainer approved the [sign-in design](../../design/sign-in.md) on 2026-11-28. Tasks 2 and 9 no longer wait on it. Per-device sign-out stays for later (decided 2026-11-19).
- [x] The maintainer answered W1 on 2026-12-06 (A: a workout travels once, when it is finished), and W2 (A: rest-timer state never leaves the phone) and W3 (B: his plan syncs as one document he replaces; the change the server receives last wins) on 2026-12-07, in the records `2026-11-30-s4a-w1-two-phones-change-one-workout`, `2026-11-30-s4a-w2-rest-timer-state-sync` and `2026-11-30-s4a-w3-workout-plan-sync`. The design had been written for A on all three. W3's answer added his plan to the rules, the plan row's columns, adoption, upload and download (tasks 1, 4, 5, 7 and 8, as they are numbered since 2026-12-08) and to the tests below.
- [x] The maintainer answered S4a-Q1 on 2026-12-08 (A: at first launch, before anything else, he ticks that he is 18 or older and agrees to the terms; that agreement is kept on the phone, and an account still gets its own at sign-in), in the record `2026-12-06-terms-before-sign-in`. It added the first-launch terms page to task 2 and to the tests below.
- [x] The known problems K1 to K7 (K1 to K6 from the sixth review, K7 from the review of 2026-12-07) are fixed, as their picks say, on the maintainer's decision D1 of 2026-12-08, and the contract is reviewed again: one review, one fix round and one fresh review, on 2026-12-08. What changed for each is in the [review history](requirements.md#review-history).
- [x] The known problems K8 to K28 (found while K1 to K7 were fixed, or by the two reviews of that change) are fixed as their picks say, apart from K12 and K24, which the maintainer keeps as accepted limits, on his decision D5 of 2026-12-09. What changed for each is in the [review history](requirements.md#review-history); K12 and K24 are under [Accepted limits](requirements.md#accepted-limits).
- [x] That change is reviewed: one review, one fix round and one fresh review, on 2026-12-09, each listed in the review history. The fresh review's findings were listed as K30 to K43, with K29 from the first review; they are fixed now (next item), each with its row in the review history.
- [x] The known problems K29 to K43 are fixed as their picks say, on the maintainer's decision D8 of 2026-12-10, which also keeps K11's departure that K32 named; where applying a pick needed a choice (K30's keep of a refusal for an id ahead), the review history says which. What changed for each is in the [review history](requirements.md#review-history) on the requirements page. That change was reviewed once and fixed once on 2026-12-10; its fresh review is listed in the review history.
- [x] The known problems K68 to K84, apart from K73, are fixed as their picks say (K72's exit from a second refusal is an open record, `2026-12-11-fns-005-k72-a-second-terms-record-refused`), on the maintainer's decision D14 (record `2026-12-11-d14-fns-005-k68-to-k84-fixed-k73-an-open-record`); K73 is the open record `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`, and stays listed until he answers it. Each fixed one has its row in the [review history](requirements.md#review-history).
- [x] The known problems K44, K47 to K57, K59 and K60 to K67 are fixed as their picks say (K59's fix went beyond its pick: K73), on the maintainer's decision D13 of 2026-12-10 (record `2026-12-10-d13-fns-005-k44-to-k67-fixed-as-their-picks-say`); no pick needed a product choice it does not name, so no open record was written. Each has its row in the [review history](requirements.md#review-history).
- [x] The maintainer answered the open records for K46 and M3 on 2026-12-10, in his decision D10 (record `2026-12-10-d10-fns-005-k46-a-accepted-limit-and-m3-a`): K46 is choice A and kept as an accepted limit, under [Accepted limits](requirements.md#accepted-limits); M3 is choice A, and K58 is fixed as it says, with its row in the [review history](requirements.md#review-history).
- [x] Every problem still listed under [Known problems](requirements.md#known-problems-in-this-draft) on the requirements page is fixed or set aside by the maintainer: K85 to K99 set aside on 2026-12-16 by his decision D15, to be fixed as their picks say in the slices; K72 and K73 decided, choice A each.
- [x] The maintainer approves this contract. `status` and `approved_by` on the requirements page are changed by him or on his recorded decision, not by an agent: approved on his decision D15 of 2026-12-16 (record `2026-12-16-d15-fns-005-approved-k85-to-k99-fixed-in-the-slices`), once its pull request is merged.
- [x] A prompt for building S4a exists: [P19](../../reviews/2026-11-10-prototype-to-flutter/prompts/P19-build-s4a.md), Build S4a. It stops at its first step until this contract reads approved. [P09](../../reviews/2026-11-10-prototype-to-flutter/prompts/P09-S4-implement-identity-groups-board.md) was written for the whole of S4 and must not be run as written.
- [ ] `firebase-security-review` is run on the rules table and the two Functions' checks before they are implemented, and again on the implementation.

## Order of work

Each step is its own small pull request, with its tests. Rules and Functions run in the emulator only (ADR-0002). The steps are the ten slices of [P19](../../reviews/2026-11-10-prototype-to-flutter/prompts/P19-build-s4a.md), one for one.

1. **Rules and their tests.** Write `firebase/firestore.rules` and `firebase/storage.rules` from the [rules table](design.md#firestore-rules-as-a-table), workouts and his plan included, with the Storage smoke path's one object (D6, K39): an exercise or a set is accepted only in the write that creates its finished session, and no client reads or writes a deletion decision. Each row has a test under `tooling/firebase/tests/` for every outcome it names, allowed and refused; a row that refuses everything has only refusals to test. What a Function does is not seen by the rules, and is tested with the Functions, in tasks 9 and 10. A day (`startDay`, `localDate`) must be a day of the calendar: a test for each month length and for 29 February in a leap year and outside one (D6, K38). Keep the developer smoke path out of anything but the emulator.
2. **Session.** `SessionRepository` and its Firebase Auth adapter; the send gate the sync worker will ask, and the mark in his file that his account must agree again when its terms record is refused for good, with the terms page at every start until he agrees (K59, K78; open record K73); the first-launch terms page and the agreement kept on the phone (S4a-Q1); the sign-in, create-account and email sign-in screens; the agreement record with its placeholder text; a new version agreed while signed in, recorded to his account and to no other, and, with no network, noted in his account's file as owed and recorded when the server is next reached; Settings' Legal section with the documents of the version he agreed to, the version and the day, with O5's marked placeholder in place of the documents.
3. **Rule R2 on the phone.** The chain length column, its migration tested on a real file, the three states, and the day state worked out from them, including every held event that names a newly stored id, whatever its box. This step needs no server and comes before sync.
4. **Local data that sync needs.** The database's key of one session per owner per day becomes the check that starting a workout already makes, in one transaction with its insert, which still refuses a second start that day, also when two starts are begun together. Train opens every workout of a day by its id, in progress or finished, and says when the day has more than one. The send state of each event and of each finished workout is added, a finished workout's written in the finish transaction, with nothing sent yet. The plan row gains its mark, send state and change id. One migration, tested on a real file. This step needs no server. It comes before adoption, which can put a second workout on a day and puts what it copies in the outboxes.
5. **The signed-out profile and adoption.** The question "Are these yours?", the second tap on "No", the move after Yes with its record, his plan's move as the design says, and what a confirmed No leaves in place. The same-day adoption tests, each with a restart, are run here: two finished workouts of one day, and two in progress.
6. **Outbox and upload of events.** The sync worker, which reads each event's send state, carries on after a restart, and asks the session code's send gate before each send, the gate admitting and handing off each send in one step (K50, K71, K76); the server read-back on a denied create.
7. **Upload of finished workouts and of his plan.** The sync worker reads the workout outbox and the plan's send state, carries on after a restart, and asks the send gate before each send (K50, K76). Upload of a finished workout: its finish event first, then the phone's check of the whole workout, then its session, exercises and sets in one batched write; a workout whose finish event is refused or blocked marked blocked. A change he makes to the plan sent as a replace, with the record of its change id in the same write, and, when the write gets no answer, confirmed by reading that record back from the server; a plan the app made sent only to create the document while his account holds none, and, when the server already holds one, that one stored in its place. That read is the only download in this step; every other download is task 8. FNS-004 is amended in the same pull request: it says today that nothing leaves his phone.
8. **Download.** A second device fetches its owner's events, finished workouts and plan, stores a workout only when it fits, positions included, takes the server's plan unless a change of its own is pending or refused (checked again in the local transaction that applies it), and works out day state. This step owns the two-device tests, for boxes, for workouts and for the plan.
9. **Sign-out.** "Sign out of this phone", "Sign out and erase this phone" with its erase record, account switching, taking back a signed-out owner's rest alerts, and the Function for "Sign out everywhere". This adds the `functions/` folder: TypeScript on the Node version CI already uses.
10. **Account deletion.** The request with its request id, a UUID of version 7 that carries the time it was made and ends two hours later (K30); an id accepted at most once and a kept decision never changed, each in a document of its own (K70), with two refusals that store nothing: an id more than five minutes ahead and a malformed id (D9, K48, K75); the worker, the marker, the sweep, and `account/state` deleted as the last act; the erase on the phone, with a record waiting for the server sent again at start and never erased there, and, while that send gets no answer, his file closed, no sync, and the line that his account is being deleted with "Try again" before every other screen, the terms page included (D10, M3); and the test that lists every path.

## Positive tests

- Sign in with each provider the emulator supports, using mock ID tokens for Apple and Google; the session survives a restart.
- The agreement is recorded once per version with the server's time; a new version prompts again.
- First launch, with no account deletion waiting: the terms page is shown before Today. Until the 18+ box is ticked and he agrees, no other screen can be reached, also after the app is closed and opened again. Once he agrees, the app opens; the version and the time are kept on the phone and are still there after a restart, and Settings' Legal section shows the documents of that version (O5's marked placeholder until the text exists), the version and the day. A new version of the terms shows the page again at the next start, signed in or not.
- Two accounts on one phone. The first man is signed in on the old version; a new version asks him, and he agrees once: the server records the new version to his account, the other account holds nothing new, and the phone's copy names the same version.
- A signed-in man agrees to a new version with no network: his account's file notes that the record is owed, then the phone's copy is saved, and he goes on. The app killed after the note and before the phone's copy: the next start shows the page again, and agreeing again leaves one note. The app is restarted, then reconnects: his account's record of that version is created before anything else of his is sent, once, and the note is gone. A second start does not create it again.
- The phone's copy is at the current version, and an account that holds no agreement of that version signs in on it: the agreement made at that sign-in is recorded to the account, and the page is not shown again.
- A man with days, a finished workout and a workout in progress in the signed-out profile signs in and answers Yes: every event is in the outbox with its original id, the finished workout is in the workout outbox, the workout in progress is not, his days read the same before and after, the journal is in his account's file and has not left the phone, and the old signed-out profile is gone, replaced by a new, empty one with a new id.
- A man signs in on a phone whose signed-out profile is empty: he is asked nothing.
- Two starts of a workout for the same owner and day, begun together: one session is stored, and the other start is refused as a second start that day.
- A man whose signed-out profile holds a day and a plan he set answers Yes: after sync that plan is his account's plan on every phone. A signed-out profile that holds a day and a plan the app made answers Yes into an account whose file on this phone already holds a plan: the account's plan is kept, and nothing is sent for the other. The same into an account whose file is new on this phone: the profile's plan comes across as one the app made, and at the first sync the account's plan replaces it if the server holds one, or it creates the account's plan if not.
- A man signs in to an account that already has days, answers Yes for the phone's days: both sets are held, each box follows R2, and he is asked about no box.
- A man signs out, uses the app signed out, signs in again and answers Yes: the days from the signed-out profile are in his account's file once.
- Two moves to the same account, from two signed-out profiles one after the other, with the second killed before its copy commits: on the next start the second profile's rows are copied. Nothing is lost and nothing is copied twice.
- "No" shows the second step, which says the days stay on this phone only; "Go back" returns to "Are these yours?" with nothing recorded; confirming records the No.
- A box checked in airplane mode is created on the server after reconnect, once.
- A create whose acknowledgement is lost, then replayed and denied: the server read-back finds the same event and the phone marks it uploaded.
- A workout finished in airplane mode: after reconnect its finish event is created first, then its session, exercises and sets in one write, once, and the workout is marked uploaded. Sending it again changes nothing on the server.
- A whole finished workout, its session, exercises and sets in one write, is accepted by the rules, also with the most documents one workout may have. That largest write is run against the rules as built; the limit of 250 documents is proposed until it passes.
- The largest workout in `seed/workouts.json` (8 exercises), with the most sets each exercise may have (12), is 105 documents: it passes the phone's check, and the rules accept it in one write.
- **A limit the rules do not keep** (accepted, K24), written as a test so that it is known: a finished session document sent with fewer exercises or sets than it names is accepted, and those pieces are then refused for good; one sent with more pieces than it names is accepted whole; so is a set whose `exerciseId` names an exercise outside its workout (F20). The phone never sends any of them (the outbox tests below), and a phone that downloads one stores none of it (under "Downloading a workout").
- A workout write that the server applied but whose answer was lost: the phone sends the whole write again, it is denied, the read-back finds every document equal, and the workout is marked uploaded. The server holds it once.
- A workout finished offline after the phone's clock was moved back, so that its finish is earlier than its start, and a workout like it that was finished before the migration: each passes the phone's check, is sent whole with the times the phone stored, and a second device shows it.
- The sync worker is stopped and started again with one finished workout pending and one uploaded, and one event pending and one uploaded: it sends the pending ones and makes no request for the uploaded ones. The same, once with a plan change pending and once with it uploaded: the first is sent, and no request is made for the second.
- A second device signs in and shows the same boxes as the first, and the first device's finished workouts in Train's history and as "last time". Two devices given the same events in different orders show the same boxes.
- A plan change made in airplane mode: after reconnect the server holds it with its change id, once, and a second device shows it in Train and in the rest-day rule for Today's Workout box. A workout already started on the second device keeps what it prescribed.
- Two devices change the plan offline: after both reach the server, and each has synced again, both show the change the server received last.
- A new device signs in to an account that holds a plan: the default Train made there is never sent, and the device shows the account's plan. A device signs in to an account with no plan: its default creates the plan on the server, once.
- A plan change whose acknowledgement is lost: the read-back from the server finds the record of its change id, and the phone marks it uploaded.
- A plan change whose write reaches the server while the app is killed before it records the answer: after a restart its retry is denied, the read-back from the server finds the record of its change id, and the phone marks it uploaded, not refused; a later sync that reads another phone's change then takes it. The same holds when a first read-back finds no record and the first write lands before the retry. This is tested with the emulator, by stopping the phone between the server's commit and the local confirmation.
- Phone A's plan change reaches the server and its acknowledgement is lost; phone B's change then reaches the server; A tries again: A finds the record of its change, does not send it again, and both phones end with B's plan. A change that never reached the server is sent when A is back online, and then is the plan on both.
- A plan change made while the event outbox is empty is sent at once, without waiting for an event.
- An event downloaded before the one it replaces is provisional and does not change the box; when the missing event arrives, the box follows.
- An event of another date or item that names a late arrival: when the event it names is downloaded, it is worked out again and rejected, and the result equals working out every held event from the start.
- An event that becomes visible on the server with a time older than the overlap is still stored: by its id when another event waits for it, and by the full pass when nothing does.
- A downloaded workout for a day that already holds a workout on this phone: both are kept with every set, also after a restart; Train opens the day on the one in progress or else the one finished last, and offers the other; each opens by its id; starting another workout that day is still refused.
- Adoption when the signed-out profile and his account's file each hold a finished workout of the same day, with different ids: after Yes and a restart both workouts and all their sets are in his account's file, both are in the workout outbox, and each is opened by its id on its locked summary. With one of the two in progress, only the finished one is in the workout outbox.
- Adoption when the signed-out profile and his account's file each hold a workout in progress for the same day: after Yes and a restart, Train says the day has more than one workout and opens each by its id. He finishes one and then the other: each is finished with its own sets, both are in the workout outbox, and the Workout box follows R2 from their two finish events.
- After "Sign out of this phone" and signing in again as the same man, his days, his workouts, his plan and his journal are there, and unsent events, workouts and a plan change are sent. The warning before he signed out named the plan change that was not sent.
- After "Sign out and erase this phone" his file and its side files are gone from the phone, he is signed out, and the erase record is gone. Signing in again brings back the days, workouts and plan that had been sent, and not the journal.
- After "Sign out and erase this phone", and after account deletion, the phone still holds the agreement made on it: the signed-out profile opens without the terms page.
- A lost acknowledgement replayed at a later server time: the read-back still finds the same event, because `receivedAt` is not compared.
- After "Sign out everywhere" a second phone's next write is refused at once, although its token has not run out.
- A "Sign out everywhere" call that passed its checks before a deletion's marker was written, its cutoff transaction resumed while the marker is there: it writes nothing (K44). And step 6 does not delete `account/state` while a cutoff call that started before the marker can still write: the test holds such a call and finds step 6 waiting until the call's timeout has passed (K44); then step 6 finishes and the held call ends, and no `account/state` is left (K74).
- A deletion marker written between the sweep's query and its delete of a refusal: the refusal is kept until step 6 (K47).
- A malformed request id (not a lowercase UUID of version 7): refused as malformed, and no decision document is written (K48).
- A refusal for an id too old is stored and its answer lost; a deletion then starts from another phone; the first phone sends the same id again at its next start: the stored refusal comes back with the mark that a deletion is under way, and that phone keeps his file closed and the sync worker stopped (K63). The same with a stored refusal first given for a reason of step 1 (a sign-in too old), handled live and at a start (K63).
- A malformed id, empty or holding a slash: refused as malformed before any decision document is read or written (K48).
- A clock-ahead refusal that is slow, crossing a retry of the same id sent once its time is in range, which starts the deletion: the phone keeps its record after the clock-ahead refusal, and erases on the "recorded" that names the id (K68).
- After account deletion, a walk of every path in the rules table finds no document of his (events, workout sessions, exercises and sets, the plan, agreements), including a nested document seeded under the emulator's smoke path, and after the sweep `account/state` and every decision document are gone too, also when a "Sign out everywhere" time was set in `account/state` before the deletion. Running the deletion twice gives the same result.
- More deletion requests of his have been refused than one document could hold, each in a decision document of its own, which the test writes itself: a valid request is then accepted, and its decision and the marker are written in one step.
- With no deletion under way, a refusal is deleted by the sweep only after two hours after the later of the time it was given and the time its id carries (K33), and a send of its id is then refused as too old, naming the id, with a token that would pass the checks: it is never accepted. An id with no decision, sent just after two hours after it was made: it is refused as too old, naming the id. An id that was accepted, or refused, just before two hours after it was made, sent again just after: it is given the decision it holds, "recorded" or the same refusal. An id refused for a reason of step 1 within the five minutes it may be ahead of the server's time, so that its refusal is stored: sent again while that refusal is kept, it is given that refusal; once the sweep has deleted it, it is refused as too old, never accepted; its refusal is kept until two hours after the later of the time it was given and the time its id carries (K33, K49). An id more than five minutes ahead stores nothing (D9) and is not part of this test. An id more than five minutes ahead whose refusal is lost, sent again once its time is in range: it is decided then, as any new id is (K54, K55). At the very moment two hours after an id's time (K31): an id with no decision is refused as too old; an id with a refusal still kept is given that refusal, with its own reason. Strictly after that refusal's end, the sweep deletes it, and the id sent again is refused as too old, whatever else the request says (K30). An id whose time is five minutes and one second after the server's: refused, with the reason that the phone's clock is ahead, and no decision document is written for it (D9, K45); the same with an id a day ahead. An id five minutes ahead to the second: decided as usual.
- On the phone, a request accepted by the server just before two hours after its id was made, whose answer is lost: the app is restarted after the two hours, sends the same id again, is answered "recorded" for that id, and erases the file. The phone never removes an erase record that waits for the server on its own clock.
- Two workers run over one deletion at once, the marker's and the sweep's: no `account/state` is left, and the recorded progress never moves back (K34).
- The sweep is stopped part way through step 6, with decision documents left and the marker still set: at its next run it deletes the rest and removes the marker last. No decision document is left behind.
- After account deletion on a phone, his file on that phone is gone. If the server refuses the request's id, his file is untouched.
- A deletion request sent twice with the same id: the second is answered "recorded" for that id, and only one marker exists.
- He asks to delete on two phones. The second phone's request, with its own id and no decision yet, arrives after the first is recorded: it is answered "recorded" for its own id, and that phone erases its file. This also pins the accepted limit K12: the second request needs no recent sign-in.
- **The join at the boundary** (the accepted limit K46, D10). While a deletion is under way, a second phone's request with its own id and no decision: sent at the exact moment two hours after its id's time, it is refused as too old, naming the id, and that phone tells him to check the phone's date and time, erases nothing, and keeps his file closed; sent just before that moment, it is answered "recorded" for its own id and that phone erases its file. An id more than five minutes ahead of the server's time is refused with the reason that the phone's clock is ahead and no decision stored, with the same result on the phone.

## Negative tests

Rules, in the emulator. Each must be refused.

**Another signed-in man**

- Reads another man's events, workout sessions, exercises, sets, plan, agreements, account state or deletion decisions.
- Creates an event or a workout document, or creates or replaces a plan, under another man's path, or under his own path with another man's uid in `owner`.
- Runs a collection-group query over events or over any workout collection.

**A signed-out client**

- Reads or writes any path in the rules table.

**Events**

- Creates an event whose document id differs from its `id`, or whose id is not a lowercase UUID (uppercase letters, no hyphens, another length).
- Creates an event with a field that is not allowed (for example a text note), with a wrong type, with a value over its length bound, or with a `receivedAt` that is not the server's time.
- Updates an event. Deletes an event.
- Changes an agreement record, or creates one with a time that is not the server's.
- Writes `account/state`, with any field.
- Reads, creates, changes or deletes a deletion decision document, on his own path or on another man's.

**Workouts**

- Creates a session, exercise or set document whose document id differs from its `id`, or whose id, `sessionId`, `exerciseId` or `finishEventId` is not a lowercase UUID.
- Creates one with a field that is not allowed: a note, journal text, his body weight, a rest timer's running end or paused seconds, or a field only the plan has, such as `liftWeekdays`. The fields a session copies from the plan (`program`, `planDay`, `planWeek`) stay allowed. With a wrong type, or a value outside its bound (a negative weight, reps over the bound, a session that names more exercises or sets than the bounds allow). The extra pieces of a session that holds more than it names are not refused by the rules: that is the accepted limit K24 (K41).
- Creates a session document with no finish time (W1), or one whose counts add up to more documents than one write may hold. A finish earlier than its start is not refused: the positive tests cover it.
- Creates an exercise or a set with no session document in the same write (an orphan piece); in a write whose session document has no finish time, or has another man's uid in `owner`; or for a session that is already on the server.
- Updates or deletes any workout document.
- Writes any path under `users/{uid}` that is not in the rules table, such as a second document under `workoutPlan`.

**The plan**

- Creates or replaces his plan with a field that is not allowed (a goal, a health answer, a note, his body weight), with a wrong type, or with a value outside its bound (a rest weekday of 0 or 8, a lifting day on the rest day, a start day that is not a date), with a `changeId` that is not a lowercase UUID, or with a `receivedAt` that is not the server's time.
- Deletes his plan.
- Writes his plan without creating the record of its `changeId` in the same write. Creates a change record without creating or replacing his plan with the same `changeId` in the same write (a record sent alone, or with a plan of another `changeId`). Writes his plan with a `changeId` whose record is already on the server, with or without a new create of that record. Creates a change record whose id differs from its `changeId`, with a field other than `changeId`, `owner` and `receivedAt`, or under another man's path. Updates or deletes a change record.
- A default plan never lands on a plan that exists, also when a plan reaches the server while the default's transaction runs.

**Anything outside his own path**

- A signed-in man reads or writes `groups/` anything, any other top-level path, or anything in Storage. The emulator's smoke paths are asserted on their own, as the exceptions, and asserted denied in a ruleset without them. In Storage the owner reads only the one object the start-up check asks for (D6): any other object under his prefix is refused, and so are a list, a write and a delete.

**Sessions and deletion**

- (For the deletion Function, a request that reaches step 1; a kept decision and a join are tested apart: K79.) A session that began before "Sign out everywhere" reads or writes his own path, including with a token it refreshed between the cutoff being written and the refresh tokens being revoked. A session that began in the same second as the cutoff.
- "Sign out everywhere" called from a session that began before the cutoff; the deletion Function called so, for a request that reaches step 1. A kept decision and a join, each sent from a session that fails the checks of step 1, are answered by step 0 before those checks (K79).
- Any token of his reads or writes his path while the deletion marker is set. An event or a workout document created during deletion is refused and no document is left afterwards.
- A write with a still-valid token after the data has been deleted and before the marker is removed.
- Deletion interrupted after the tokens are revoked, and again after the Authentication user is deleted: the worker finishes both with no second request from a phone.
- A deletion request that starts a deletion, with a sign-in older than the limit, with a revoked token, or with no sign-in. A request that joins a deletion already under way needs no recent sign-in: that is the accepted limit K12, pinned by its own test (K40).
- The deletion Function called by one man with another man's uid in the request.
- **A retry that reaches the server before the first request** (H2): a second send of the same request id arrives while the first is in flight and is refused for an old sign-in; the first then arrives. Both get the refusal, no marker is written, and the phone, given the refusal of its id, keeps its file. In the other order, the first is recorded and the retry is answered "recorded" for its id (K35).
- A refusal for one request id does not answer a request with another id, and the phone treats an answer naming another id as no answer.
- On the phone: a refusal naming its own id whose answer says no deletion is under way removes the erase record and leaves the file as it is; one whose answer says a deletion is under way goes to the common handler (K62, K63, K66, K69); a clock-ahead refusal keeps the record and sends the id again (K68); "recorded" naming another id leaves the record and the file as they are; only "recorded" naming its own id erases (K35).
- At a start while an erase record waits for the server and its send gets no answer (D10, M3): no query reaches his file, the sync worker is not started (so it sends and downloads nothing), and no screen, the terms page included, is shown before the line that his account is being deleted.
- Eleven requests are refused in a row; then a delayed send of the first id arrives, within two hours, with a token that would pass the checks: it is given the first refusal again, and no marker is written.
- A request is refused on one phone, and the answer is lost; another phone's request is then accepted; the first phone sends its refused id again: it is given the refusal, and the first phone keeps its file.
- During and after the data is deleted in step 4, a send of a refused id still gets the refusal, until the marker and the decisions are removed in step 6.

**The outbox**

- A denied create whose read-back gets no answer from the server: the event stays pending. It is not marked uploaded and not marked refused.
- A read-back answered from a local cache is not accepted as an answer.
- A denied create with no document on the server: the event is marked refused and is not sent again unchanged. Today is unchanged.
- A document with the same id and different fields: marked refused with "id in use" and reported.
- A refused first event followed by a valid tap that replaces it: the second is marked blocked and is never sent. The box on the phone is unchanged, Settings says the other devices will not show it, and the erase warning counts it.
- An event is never sent before the event it replaces is uploaded.
- A workout's documents are never sent before its finish event is uploaded, and never apart: one write holds its session, exercises and sets.
- A finished workout that the rules would refuse (a value outside its bound, or more pieces than one write holds): the phone's check marks it refused before any document of it is sent: no request is made for its session, its exercises or its sets, and Settings and the erase warning name it. Its finish event is sent as events are, so his other phones show the box and not the workout.
- A finished workout with a set whose exercise is not in it, with pieces not as many as its session's counts, with two exercises at one position, or with two sets of one exercise at one position: the phone's check marks it refused, as the downloading phone would refuse it, and sends no document of it (K42). A workout whose different exercises each have a set at position 0 passes the check.
- A workout write that is denied: with the session document on the server and every document equal to the phone's, the workout is marked uploaded; with the session document there and a piece missing or different, refused with "id in use"; with no session document there, refused with the denial; with no answer to the read-back, or one from a cache, still pending.
- A workout in progress is never sent (W1). A rest timer's running end or paused seconds is in no request (W2). The plan is in no request but its own document's, and with only its allowed fields (W3).
- A plan the app made is never sent while the server holds a plan, so a new phone's default never replaces his plan.
- A plan change whose read-back, after no answer or after a denial, gets no answer from the server stays pending; a read-back answered from a cache is not accepted.
- A downloaded plan never replaces a change of his that is not sent yet, nor one that was refused: a refused change and its warning survive a sync that reads a different plan from the server, and a restart.
- He sets a second plan while the first is on its way, and again while a default's create is on its way: the newer change stays pending and is sent, and no result of the older send marks it uploaded.
- The pieces of a workout in progress are never sent: a test of the sync worker. The rules refuse them as well (under Workouts, above), and a downloading phone stores no piece without its finished session document.
- A refused plan change (denied, and the server answers that its record is not there): the plan on the phone stays as he set it, it is not sent again unchanged, and Settings and the erase warning name it.
- A refused workout write: the workout is marked refused, the denied write created or changed no document on the server, and Settings and the erase warning name it.
- A workout whose finish event is refused, and one whose finish event is blocked behind a refused event: each workout is marked blocked, nothing of it is sent, and Settings and the erase warning name it.

**Downloading a workout**

- A session document whose pieces are not all on the server, one with more exercises or sets on the server than it names, or one whose counts do not match: nothing of it is stored, and after a full pass it is reported.
- A set whose `exerciseId` is not one of the session's exercises, or a piece whose `owner` is another uid: nothing of the workout is stored.
- A workout whose ids, links and counts are right, but in which two exercises share a position, or two sets of one exercise do: nothing of it is stored.
- A workout refused on one phone with "id in use", where the server holds a different workout under the same ids that fits: a second phone shows the server's workout, and the first phone keeps its own as refused and never sends it.
- A downloaded workout cannot be changed on the phone that downloaded it.

**Rule R2 on the phone**

- The tests listed under the rule on the [architecture page](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md): a forged chain length, an event that names itself, two events that name each other, a link to another date's or item's event, the D, B, A order.
- Working out only what a download changed never gives a different state from working out every held event (H4).

**A shared phone**

- One man uses the phone signed out and writes days, a journal entry and a workout. Another signs in, taps No and confirms it on the second step: his account's file has none of it, none of it is sent, and nothing of it can be reached while he is signed in. After he signs out, all of it is there, unchanged.
- After that No, he signs out, adds a day of his own while signed out, and signs in again: he is asked nothing, and neither the old data nor the new day is moved or sent. The same for any other account that signs in.
- The question cannot be closed without an answer. The app is killed while it shows, or while the second step shows: nothing is recorded, and it is asked at the next sign-in.
- The app is killed after the rows are copied and before the signed-out profile's file is removed, then a different account signs in: the data is not moved again, and the first account's file holds its rows once.
- One man agrees to the terms on the phone, signed out. Another man signs in on it: the agreement made on the phone is in no request the phone makes, his account's agreement is the one he makes at sign-in, with the server's time, and nothing of the first man's is recorded against it.

**Sign out and erase, cut short**

- The app is killed after the erase record is written; after the sign-out; and after the file is deleted and before the record is removed. In each case the next start ends with no file of his, no session, no record, and nothing downloaded into a new file. With an unsent plan change in the file, that change never reaches the server, and signing in again shows the plan the server held.
- The file cannot be deleted: the record stays, his file is not opened, and he is told.
- Account deletion, the answer is lost after the server recorded the deletion: the record stays, the phone asks again with the same id, is told "recorded" for that id, and the file is erased. The same when the app is killed after the request is sent and started again within the hour.
- Account deletion, the app restarted while the erase record waits for the server: nothing is erased at start, the request is sent again with the same id, and the file is erased only on "recorded" naming that id; given a definite refusal of that id whose answer says no deletion is under way, the record is removed and the file is untouched (one that says a deletion is under way goes to the common handler, K69).
- Account deletion, the app started while the erase record waits for the server and its send gets no answer (D10, M3): his file is not opened, the sync worker does not run, and before every other screen the app shows "Your account is being deleted. This phone is waiting for the server's answer." with "Try again"; on a phone with no agreement to the current terms, that line comes before the terms page. "Try again" answered "recorded" for that id runs the erase; then, on a phone with no agreement to the current terms, the terms page, and once he agrees, the signed-out profile; on a phone with one, the signed-out profile. Answered with a definite refusal of that id whose answer says no deletion is under way, the record is removed and the app opens as usual, with the terms page first if the phone holds no agreement to the current version (K69). Answered with a refusal by the time checks that says a deletion of his account is already under way (the accepted limit K46): the phone signs out of Firebase Authentication, then the record is removed, nothing is erased, he is told to check the phone's date and time, his file stays closed and the sync worker is not started (K66). The phone held a session it could restore before that refusal; the sign-out clears it before the record is removed. A second start after that, with no network, finds his file closed and the worker not started; and a new sign-in as his uid while the deletion's step 5 is held finds his file closed under the deletion mark (K62).
- Account deletion, a definite refusal of the request's id: the record is removed and the file is untouched.
- Account deletion, no definite answer before the phone's sign-in stops working: the record is removed, nothing is erased, the file is left closed, and he is told. This is the limit the maintainer accepted on 2026-11-28 (H1); the test proves the app behaves as stated, not that the case is closed.
- The warnings before "Sign out and erase" and before account deletion say that the phone's own backup may still hold a copy, and name unsent workouts, a plan change not sent and a workout in progress.

**The phone**

- A second account on the same phone sees none of the first account's days, workouts, plan or journal, including after the app is killed and reopened.
- After sign-out nothing of his is returned by any repository, the Firestore SDK holds none of his documents, and the phone holds no rest alert of his.
- The sync worker reads the events table with each event's send state, the three workout tables with the workout outbox, and the plan table with its send state, and no other of his; it also reads and writes its own download record, which holds the download cursor and the time of the last full pass and nothing of his. While his file notes that a terms record is owed, the sync worker sends nothing of his, no event, no finished workout and no plan change; once the record is made, each pending one is sent (K36). A note made while the worker runs, after it checked the gate and before its next send, stops that send and every later one in the same pass, with a pending event, a pending finished workout and a pending plan change (K50, K76); two interleavings: a note written after the worker's check but before the gate admits the send blocks that send; a note written after the gate admitted a send waits for its hand-off, and no later send is admitted (K71). A create refused for good replaces the note with a mark that his account must agree again: nothing is sent while the mark is there, the terms page asks again, also at a restart before he answers, and once he agrees the record is made and the pending ones are sent (K59, K78). If that record is refused for good again, the mark stays and nothing is sent, also after a restart, and the page offers what record `2026-12-11-fns-005-k72-a-second-terms-record-refused` says (its pick: "Sign out of this phone") (K72). A start with the mark and the phone's own agreement already current still shows the page (K78). A journal entry written before sign-in is in no request the phone makes, nor is any setting, nor is a send state.
- A send that fails leaves the event or workout pending; neither a failed nor a refused send changes what Today or Train shows.

## Platform evidence

To record in the pull request that implements each step, with the command and its output:

- Rules tests: `firebase emulators:exec` with the tests under `tooling/firebase/tests/`, as CI's `firebase-rules` job does.
- Function tests in the emulator.
- `flutter analyze`, `flutter test`, and the debug Android build.
- One run on an Android emulator and one on an iPhone simulator of: sign in, check a box offline, finish a workout offline, reconnect, see the event and the workout on the server; sign out; sign in; see the day and the workout. Label whichever was not run NOT VERIFIED.
- One two-device run (two emulators, one account), with a box, a finished workout and a plan change.
- Apple and Google sign-in against real providers: NOT VERIFIED until a cloud project exists.

## Docs that change when this is built

`docs/architecture/SYSTEM.md` (the first server boundary: Authentication, a man's own path, two Functions move from planned to implemented), `docs/knowledge/PROTOTYPE-PARITY.md` (Sign-in, Settings), `docs/architecture/CODE-MAP.md` by its generator, ADR-0005 (the event table's new column, the workout outbox and the first migration), [FNS-004](../workout-logging/feature.md) (a finished workout and his plan now leave his phone, to his own path; the session key changes), this contract's `implementation_paths`, `verified_tests` and `verification`, and the work board.

## Rollback

S4a runs in the emulator only. Rolling back a step is reverting its pull request. The Drift migration adds columns and tables and removes none, apart from the one-session-per-day key, which becomes a check at start; an older build's data is not lost by it. Going back from the new schema to the old one is not supported and is not needed while nothing is released: a file that holds two workouts of one day could not go back to the old key. No cloud data exists to undo.
