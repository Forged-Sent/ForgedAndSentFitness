# S4a: one owner for the session, his file and his agreement

Part of the design for [FNS-005](requirements.md). It says how the app moves between "nobody signed in" and "his account, his file, his agreement", and what happens when a step is refused, fails or never answers. It decides nothing for the maintainer. The questions left open are named at the end; the design fits each answer to them.

**Not built, and not passed by a review.** Three reviews on 2026-12-26 left 28, 16 and 16 High. This is the version the third one read, made smaller on purpose. What it found is under [What the third review left](#what-the-third-review-left), and nothing on this page is built until a review leaves no High. The code of slice 2 is still the old one.

## Four rules

Everything below follows from these.

1. **One owner.** `AccountSession` holds the one state and is the only thing that moves it. It opens and closes files, runs sign-in and sign-out, and does everything about his agreement. The rest of the app reads the state and draws it.
2. **One file at a time.** His file or the signed-out profile's, never both. The next one is opened only when the one before is closed.
3. **No answer ends the run.** If the phone's own storage or Firebase Authentication does not answer in time, nobody can know what it will still do. So the app does nothing more in this run and asks him to close it and open it again. A stopped run ignores every answer that comes later. The start is the one place that recovers, from what is stored and from who is signed in. The server's silence about his agreement is not this: that is being offline, which is ordinary.
4. **What is shown is worked out, never set.** The screen and what his agreement allows are each one function of the state, asked again after every change.

An answer that says "failed" is another matter: the call has ended, so it can be tried again in the same run.

### Why one owner

The last review of slice 2 was read against the code to test one explanation: its findings share a cause, because session, file and agreement are moved by eight places, each with its own waits. It holds for ten of the 13 High (1, 2, 4, 5, 6, 8, 9, 11, 12, 13). It does not hold for three: finding 3 is the shape of what is stored, finding 7 is a queue in the phone's agreement file, and finding 10 is a workout start that never asked to keep its file open. Of the 12 Medium, seven are tests that prove less than they say, two are wrong documents, two are Settings texts written from too little state, and one is a wait without an end.

## The state

| Fact | Values |
|---|---|
| **Who** | `unknown` (Authentication could not start), `nobody`, `account(uid)`. Always what the session repository says |
| **File** | `none for this run`, `opening`, `ready`, `failed` |
| **Under way** | nothing, `signing in`, `signing out` |
| **Stopped** | yes or no. Never from yes to no |
| **The phone's agreement** | version, time, and whether the phone keeps it. It is outside every database file |
| **The owner's number** | Goes up each time a file is taken away. Pages, their stacks, and every provider made from a file belong to one number and end with it. Work that ends under an old number changes nothing shown |

### What he sees

The first row that fits. The terms page comes before every screen (S4a-Q1); the only screen before it is the deletion line of D10, slice 10's.

| # | State | Screen | Ways out |
|---|---|---|---|
| 1 | The phone's agreement is not current | Terms page | The next table |
| 2 | Stopped | "This is taking too long. Close the app and open it again. What you did last may not be saved." | Closing the app |
| 3 | Who is `unknown` | "Sign-in could not start on this phone" | Try again |
| 4 | `signing out` | "Signing out…" | Ends in time or stops |
| 5 | An account, file `none for this run` | Status page: nothing is saved | Sign out of this phone; close the app and open it again |
| 6 | File `opening` | "Opening your file on this phone…" | Ends in time or stops |
| 7 | File `failed` | "Your file on this phone could not be opened" | Try again; an account: Sign out of this phone |
| 8 | An account whose agreement asks him (next section) | Terms page | The next table |
| 9 | Everything else | The app | |

`none for this run` is how a start ends that could open no file (FNS-002). No file is opened in that run and nobody can sign in, as today. With nobody signed in it is row 9: the tabs work and say that nothing is saved.

**On the terms page:**

| State | "I agree" | Beside it |
|---|---|---|
| Stopped | In its place, the words of row 2 | |
| Nobody, or `unknown` | Keeps the phone's agreement | |
| An account, file `opening`; `signing out` | Waits, and says what for | |
| An account, file `failed` or `none for this run` | Not offered: it needs his file, and the page says so | Sign out of this phone (what else is an [open question](#left-open)) |
| An account, file `ready` | His account first, then the phone. After a second refusal it is not offered (K72) | Sign out of this phone |

That the server refused him is said whenever that is so. A save that failed as well is said beside it, never in its place.

### What his agreement allows

Asked only for an account whose file is ready. The first that fits:

1. The server refused him a second time in this run: the terms page, without "I agree".
2. The refusal is in his file or known in this run: the terms page. But if he has agreed again since, in this run, and that is still to be recorded: he goes on, and nothing is sent.
3. The current version is owed: he goes on, and nothing is sent.
4. The current version is recorded: he goes on. Sending is allowed if no older version is owed.
5. Otherwise the terms page.

His file is read once, when it is opened; after that only `AccountSession` writes these facts, and it changes its copy when a write has succeeded. So this never waits and never fails later.

## How it moves

**Follow** is the only way the file shown changes. It takes no argument.

1. It asks who is signed in now. If the file shown, or the one that failed, is already his, it is done.
2. The file shown is taken away in this same step: the number goes up, his pages and their listeners are gone.
3. That file closes, once nothing holds it.
4. It asks who is signed in now, and opens his file. If it is no longer his when it is open, back to 3.
5. It is shown.

It runs when the session changes, when the app comes back to the front, and at the end of a sign-in, a sign-out or "Try again" (which first forgets that the open failed). It runs one at a time; asked again while it runs, it starts over at 1 when it gets there. It does not run in a stopped run or in one without a file, nor while he is signing in or out: those end with it.

**Signing in.** The button is his only way in, one at a time.

1. The state is `signing in`. The app stays as it is.
2. The call ends. **The session decides, not the call:** if it now names a man, he is signed in, whatever the call said. If it names nobody, he is told why it failed, and nothing was opened, asked or moved.
3. Follow, with his tick for that uid. When his file is open and before it is shown: if nothing in it speaks of an agreement to the current version, or it holds a refusal, his tick is written as "he agreed".
4. He is shown the app, or the terms page if that did not save.

**Signing out**, in the contract's order: "stop the sync worker and cancel every listener; close his database file; throw away every provider that held his data (architecture 5.7); sign out of Firebase Authentication".

1. From the slice that has an outbox: he is told what is unsent, and can go back. This is so wherever "Sign out of this phone" stands.
2. The state is `signing out`. The worker stops, sending is closed, his pages leave the screen and their listeners with them. The phone's rest alerts of his are taken back.
3. What was already being saved is waited for. If one of these fails, signing out ends here: his pages come back and he is told there. From the outbox slice on, a count that has changed is told him again.
4. His file closes.
5. Every provider made from it is thrown away; the number goes up.
6. Authentication signs out. If it says it failed, he is told on the screen he is then on, and can try again.
7. Follow.

With no file open (rows 5 and 7) there is nothing to close: 1, 2, 5, 6, 7. An open that did not end at the start may still be waiting then; nothing ever read from it or will, and it is closed if it ends.

**A session that ends from outside** cannot be put in that order. His file is taken away in the step in which the app hears of it. If something he had changed then fails to save, the screen says that something changed just before did not save; it does not say what or whose.

Only this app's own sign-in puts a man in the session; from outside it can only end. The adapter's tests hold that.

**A start** reads the phone's agreement, starts Authentication, and opens the file of whoever is signed in. It shows nothing before it knows all three, or knows which failed.

## Every call that leaves the app

The adapter holds the limit of each server call and always answers. `AccountSession` holds the limits on the phone. No other code adds a wait.

| Call | Limit | Failed | No answer in time |
|---|---|---|---|
| Start Authentication | 15 s a step | Who is `unknown`; Try again | Stopped |
| Sign in, create the account | 60 s, longer than Firebase's own limits, and counted only while the app is in front: Apple's and Google's page is his to finish or close. The name and the verification email after a new account: 10 s each, and neither can fail it | He is told why | Stopped. The next start shows whether he is signed in |
| Forgot password | 15 s | He is told why; not whether an account exists | "The server could not be reached". A late answer changes nothing |
| Sign out | 10 s | See above | Stopped. The next start shows whether he is signed out |
| Open a file | 30 s | `failed`, if the opener has closed what it opened; if it is not sure, stopped. At the start: `none for this run` | Stopped. At the start: `none for this run` |
| Close a file, with what is still being saved | 30 s | Stopped | Stopped |
| Read or write his agreement in his file | 30 s | See the next section | Stopped |
| Keep the phone's agreement | 10 s | "That did not save. Try again." | Stopped |
| Read the phone's agreement at the start | 10 s | `none for this run` | The same |
| Check the emulators | 45 s | Told on the status page; nothing else changes | The same |
| Take back his rest alerts | 5 s | Signing out goes on. The next look at the alerts, the next owner's or the next start's, takes back any that is not his | The same |
| Record his agreement on the server | 10 s to write, 10 s to read back | See the next section | He is offline; see the next section |

What he saves himself (a set, a check, a journal entry) has no limit of its own, as today: the page says it is saved when it is. It matters here only because his file waits for it before it closes.

A stopped run cannot come back on the next start by itself: a start has its own answers for a file that does not open and for a session that does not start, and each has a way out.

## His agreement

In his file, one row, written whole, so each change is one step:

| Field | Holds |
|---|---|
| `owed` | The versions he agreed to whose record is not made |
| `recorded` | The current version, once recorded |
| `refused` | The server refused a record for good |
| `renewed` | The version he agreed to after that refusal. Only its record takes the refusal away |

It is a row of the settings table; the database version does not change.

- **He agreed to v.** v is owed. If `refused`, v is `renewed`.
- **v is recorded.** v is no longer owed; the current one is `recorded`. If v is `renewed`, `refused` and `renewed` go.
- **v is refused for good.** Only v is no longer owed. `refused` is set. `renewed` goes, whatever it named: he agreed to that before this refusal.

**On the terms page** the order is: "he agreed" in his file; the server; the phone's agreement last. If the first does not save, he is told and nothing else is done. If he has the current version recorded and no refusal, only the phone's agreement is kept.

**Asking the server** is done one record at a time, `renewed` first and then the oldest. It starts when he agreed, when his file opens, when the app comes to the front, and after a try that did not succeed: 15 s later, then at growing waits up to 5 minutes. It stops at the first that does not succeed.

| The server | What is done |
|---|---|
| Has it, or finds it when read back | "v is recorded" is written. If that does not save, v is still owed and the next try finds it there |
| Denied it, and the read-back from the server says it is not there | Refused for good |
| Denied it, and the read-back does not answer or fails | The next try begins with the read-back, not with a new write |
| Does not answer, or fails | Still owed. A write that has not ended is not made twice in a run: Firestore sends its writes in order, so a second would only wait behind it. The next tries read from the server whether it is there |

If the write ends later, its answer is used as if it had come in time. If he has gone by then, "recorded" is dropped (his note stays, and the next time his file is open the record is found), and a refusal is kept as below.

**A refusal for good** is a fact from the moment it is heard. `AccountSession` remembers it for that uid until his file has it, and while it remembers, nothing is asked of the server for him. It is written as soon as his file is open, before anything else, and tried again as above. It is a **second** refusal if v was `renewed` in this run. That is known before the server is asked, so it needs nothing from the file afterwards. It ends when he has signed out; the next start asks him again (K72, K78). A new sign-in's tick is a new agreement, so it is `renewed` and its record takes the refusal away (K92). It is written after the refusal, in the same way.

**Sending** (from slice 6) asks, in the file's own turn and in one step with the handing over: not stopped, nothing under way, the file shown is his, and what his agreement allows. "He agreed" takes the same turn, so no send is let through after it is written.

### If the app is killed

| After | At a sign-in, the phone's agreement being current | On the terms page |
|---|---|---|
| Authentication signed him in; his file was made | The terms page asks him | |
| "He agreed" is in his file | The record is made. He is not asked | The record is made. He is asked again: the phone's agreement is old |
| The server has the record | It is found there. Made once | The same |
| His file says "recorded" | | He is asked again; only the phone's agreement is kept |
| The phone's agreement is kept | | Done |
| The server refused, and his file has not taken it | The server is asked again ([open question](#left-open)) | The same |
| His file has the refusal | The terms page asks at every start (K78) | The same |
| In the middle of signing out | He is still signed in, or signed out. Nothing is lost | |

The phone's agreement is one small file, made under another name and then put in place. Only one save runs in a run: one that does not answer stops it, and closing the app ends it.

## Work in progress and the next man

- **Work belongs to the file it began on.** It takes the open file once, at the tap, and holds it until it ends. It never asks again for "the store shown". Starting a workout holds it from the tap: through reading the programme and his plan, to the stored session. The same goes for a set, a finish, a check, a journal entry and his plan. So whatever happens to the session meanwhile, it is stored in his file or told as not saved, and never in another man's.
- **Nothing of one man's is known of the next.** Pages, their stacks, the box on the sign-in screen and his agreement end with his number. Only a refusal not yet written is kept, by uid.
- **A to B to A** is two follows. Each file is closed before the next is opened, so none is open twice.
- **Words he typed and did not save** are in no file. They go with the page, as when he closes the app.
- **Rest alerts.** Requests to the phone's alerts run one after the other. One whose owner's number has passed is dropped, and one on its way when he signs out is followed by the taking back.

## What Settings says

- "Kept on this phone" only if the file is ready and is one that keeps (the web preview's does not). The Legal card goes by whether the phone keeps the agreement.
- The current version owed, and only an older one owed, have a sentence each.
- If a write to the server has not ended after three tries that found nothing, the sentence adds: "Close the app and open it again."

## The tests

Written before the code. Except on the emulator the clock is controlled.

1. **The table**: each call done, failed and without an answer, in each state it can be made in: the state, the screen and its buttons, whether sending is allowed, and the exact calls made. After "stopped", every late answer changes nothing. The repository is one the test controls; it can hold back longer than every limit of the app and then refuse, which must be taken.
2. **Sequences**: a refusal the file does not take, then out of reach, in reach, agreed and refused again; two versions owed, one refused, a third agreed, in both orders; a denied write whose read-back comes late; A to B to A; a session that ends in each step of a sign-out; a second tap on each button.
3. **Kills**: after each stored step the file is closed, opened from the disk and the app started on it. Offline: opened again still offline, it is owed; the server back, one request; opened once more, none.
4. **The whole app**, with router, pages and listeners: a session published before its call fails and before it succeeds; a refusal the file does not take, with the words on the page; tabs and an open editor through a change of owner and back; each step of the start slow, failed and without an answer.
5. **Work in progress**, through the view model the page uses: the programme held back, then the plan, then the write, with the session ending in each; both files opened again and read.
6. **The adapter**: its limits; that only its own sign-in signs anyone in; and in the shared-phone case every request that leaves the app, refused ones too: none holds the phone's agreement, and those for an agreement have exactly their path and fields. On the emulator the record is read back.

## The findings, and what answers each

The last review of slice 2 had 13 High, 12 Medium and one Low. The Low is a comment in the adapter that calls Apple's sign-in undecided; it is put right in the same change.

| # | Finding, in short | Answer |
|---|---|---|
| H1 | A refusal that was not written is forgotten at the next try | A refusal for good: remembered until written, and nothing asked before |
| H2 | Then a second refusal counts as the first | Second or not is known before the server is asked |
| H3 | One refusal deletes the other versions owed | Only v is no longer owed; `renewed`; one row |
| H4 | The terms page hides the refusal | It is said whenever it is so; a failed save beside it |
| H5, H6 | No limit on sign-in, create and sign-out | Rule 3 |
| H7 | A hung save blocks every later one | Rule 3 |
| H8 | The app acts for a session it was told of earlier | Follow asks for itself, before opening and before showing |
| H9 | A failed close is taken for a closed file | Rules 2 and 3 |
| H10 | Starting a workout does not hold his file | Work belongs to the file it began on |
| H11, H12 | Two failure screens come before the terms | Rows 3 and 5 to 7 are after row 1; the terms page has its own ways out |
| H13 | Authentication is signed out before his file is closed | Signing out, in the contract's order |
| M1, M2 | Settings says "kept" when nothing is; takes an older version for the current | What Settings says |
| M3 | Forgot password has no limit | 15 s |
| M4 | The workout test does not drive the real start | Tests, 5 |
| M5 | The failed-refusal test stops at the first state | Tests, 2 |
| M6, M7 | The sign-in and start-up tests leave the app out | Tests, 4 |
| M8 | The shared-phone test cannot see what is sent | Tests, 6 |
| M9 | The offline restart test reuses memory | Tests, 3 |
| M10 | "No deadline of its own" is tested with 50 ms | Tests, 1 |
| M11, M12 | Two lines in tasks.md and requirements.md say what is not so | Both corrected on 2026-12-26 |

**The 16 High of this page's second review, by cause.** Nine came from handling late answers (a sign-in, a sign-out, a close, an open, an alert, a save): a stopped run ignores them. Two came from a denied write that was not settled before the next: the read-back comes first. Three came from facts told in two places (which screen, which refusal is the second, what a refusal ends): each is said once now. One, the unsent count, is step 1 and 3 of signing out and an open question. One, a refusal lost when the app is killed, is an open question.

## Left open

- **What the terms page offers when his own file cannot be opened**: record [`2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened`](../../decisions/2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened.md). For now: choice A. B and C need a "Try again". For `failed` that is follow. For `none for this run` it needs a start that can be run again, the cost the record names.
- **A refusal the phone could not store before it was closed**: record [`2026-12-26-s4a-a-refusal-the-phone-could-not-store`](../../decisions/2026-12-26-s4a-a-refusal-the-phone-could-not-store.md). For now: choice A, the server is asked again. B adds one small file.
- **Signing out when what is unsent cannot be counted**: record [`2026-12-26-s4a-signing-out-when-unsent-cannot-be-counted`](../../decisions/2026-12-26-s4a-signing-out-when-unsent-cannot-be-counted.md). It waits for the slice with the outbox (6); slice 2 sends nothing.

## What the third review left

Sixteen High and eight Medium. The reviewer marked every High as breaking a sentence of the approved contract, or leaving him stuck. None is answered above yet; they are listed by cause, with the direction an answer would take.

**A. A refusal the phone has not stored when the app is closed (2).** The next start asks the server with the old agreement, and that may now succeed. The contract says sync stays held until he agrees again. The same goes for a denied record whose read-back never came. The open record on this is the maintainer's: choice A breaks that sentence as it stands, so A needs the sentence changed, and otherwise the attempt must be noted in his file before the server is asked.

**B. The rules for his agreement say too little (5).** Each has its answer in the contract; the page has to say it:

- The server denies the read-back as well, because the session is no longer accepted. That needs its own outcome: he signs in again.
- A refusal is the second one if the record that was refused is his renewed agreement, also when he gave that in an earlier run.
- A remembered refusal is written before any new agreement of his, one given on the terms page too.
- An older version that is recorded only takes its own note away. It does not make the current one recorded.
- A record asked for before a refusal, which succeeds after he agreed again, must not count as the new one.

**C. Signing out (5).**

- An open that never ended may still hold his file when Authentication signs him out. The contract closes the file first.
- The session can end from outside while a save is waited for. His pages must then not come back.
- A count of unsent work that has changed must be told him again with the way back, not only told.
- The phone's alert for a rest cannot be taken back in time. The contract says a signed-out phone does not alert him.
- Authentication says "signed out" before it reports nobody. Until it does, his file must not be opened again.

**D. The start (3).**

- A phone that is slow at every start stops every time. Rule 3 needs another way out there.
- A phone that cannot keep the first agreement at all never gets past the terms page. FNS-002 wants the tabs to work in such a run.
- The deletion check of D10 comes before any file is opened, not only before the screens.

**E. "Are these yours?" (1)** has no place in signing in. It belongs to the adoption slice, but its place has to be kept.

The Medium: a failed first read of his agreement; signing in while someone is signed in; the state between a closed file and the next; time that passes while the app is in the background; "only one save in a run"; the values slice 2 already stores; bringing the worker and the alerts back when signing out is given up; and one test that asks for two different things.

**What this says about the design.** Three whole-page reviews each found about as many High as the one before, in new places. The page tries to settle the start, the sign-in, the sign-out and the agreement at once. The proposal for the next step is to split it: his agreement (A and B), signing out (C), and the start (D), each with its own table, its own review and its own pull request, in that order.
