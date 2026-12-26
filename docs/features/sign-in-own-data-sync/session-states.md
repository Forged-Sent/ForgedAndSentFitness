# S4a: one owner for the session, his file and his agreement

Part of the design for [FNS-005](requirements.md). It says how the app moves between "nobody signed in" and "his account, his file, his agreement", and what happens when a step is refused, fails or never answers. Slice 2 is built on it. It adds no rule to the contract and decides nothing for the maintainer. The one question left open is named at the end; the design fits each answer to it.

Written 2026-12-26, after four rounds of fixes on slice 2 each left 11 or more High findings. The table at the end gives each finding of the last review the rule that answers it.

## Why one owner

The last review was read against the code to test one explanation: that the findings share a cause, because session, file and agreement are moved by several places, each with its own waits. It holds for most of them and not for all.

- **It holds for ten of the 13 High** (1, 2, 4, 5, 6, 8, 9, 11, 12, 13). Eight places move the state today: the app widget's three listeners, the store notifier, the session actions, the agreement notifier, the start-up in `main`, and the router with the overlay above it. A fact known in one (the server refused him; the close failed; the session moved) is not known in the next.
- **It does not hold for three.** Finding 3 is the shape of what is stored: one mark cannot say which agreement may take it away. Finding 7 is a queue in the phone's agreement file. Finding 10 is a workout start that never asked to keep its file open. Each has its own rule below.
- Of the 12 Medium, seven are tests that prove less than they say, two are wrong documents, two are Settings texts written from too little state, and one is a wait without an end.

## The parts

| Part | What it alone does | What it never does |
|---|---|---|
| **`AccountSession`** | Holds the one state below. Listens to the session repository. Opens, shows, takes away and closes files. Runs sign-in, sign-out and everything about his agreement | Draw anything. Name a Firebase type |
| **`OpenFile`** | One opened file: who holds it, whether something asked of it is late, the turns taken on it, whether it is closed | Decide whose file is shown |
| **Session repository** (the Firebase adapter) | Every call to Auth and Firestore, each with its limit. A call gives two things: an answer in time (done, refused, failed, or late), and the end of the call itself, whenever that comes | Judge what the app does with either |
| **Settings repository** (in his file) | What his file holds of his agreement, each change in one transaction | Judge what the app shows |
| **`screenFor`** | A plain function from the state to one screen and its ways out | Hold or change anything |

The store shown, its status, the account's agreement and "may the app go past the terms" are read from the one state. Nothing else can set them. The widget tree listens and draws.

## The state

These facts are always changed together, in one step.

1. **Who**: `unknown` (Auth could not start), `nobody`, or `account(uid)`.
2. **File**: `opening`, `ready`, `not answering`, `failed`, `failed until restart`, or `none for this run`. A ready file also says whether it keeps anything: the web preview's does not.
3. **Terms of the account**, only for an account whose file is ready. Worked out, never set: see [Which terms state it is](#which-terms-state-it-is).
4. **Under way**: nothing, `signing in` or `signing out`; with the last problem told, if there is one.
5. **Not ended**: whether an earlier sign-in or sign-out has passed its limit and has still not ended. It is a fact of its own, because he may go on, and even sign out, meanwhile.
6. **The owner's number.** It goes up each time a file is taken away. The router, the pages and every provider made from a file belong to one number and end with it; so the same man coming back gets new pages. Work that ends under an old number changes nothing shown.

Apart from these the phone has its own agreement: its version, its time, and whether the phone keeps it. It is outside every database file, so it can be kept in a run where no database opens, and not kept in one where it does. Settings' Legal section is written from these, not from the file's state.

### What he sees

The first row that fits is the screen. The terms page comes before every screen (S4a-Q1); the only screen before it is the deletion line of D10, slice 10's.

| # | State | Screen | Ways out |
|---|---|---|---|
| 1 | The phone's agreement is not current, whoever it is | Terms page | See the next table |
| 2 | Who is `unknown` | "Sign-in could not start on this phone" | Try again |
| 3 | `signing out` | "Signing out…" | Ends within its limits |
| 4 | An account, file `none for this run` | Status page: nothing is saved | Sign out of this phone; close the app and open it again |
| 5 | File `opening`, or an account's terms not read yet | "Opening your file on this phone…" | Ends within its limit, in another row |
| 6 | File `failed`, or an account's terms could not be read | "Your file on this phone could not be opened" | Try again; an account: Sign out of this phone |
| 7 | File `failed until restart` | The same, and "Close the app and open it again" | An account: Sign out of this phone |
| 8 | File `not answering` | "Your file on this phone is not answering. What you did last may not be saved yet." His pages stay as they are underneath | Goes by itself when the file answers; close the app and open it again; an account: Sign out of this phone |
| 9 | An account, terms `needed`, `refused` or `refused again` | Terms page | See the next table |
| 10 | Everything else, `signing in` included | The app | |

Nobody signed in with file `none for this run` is row 10: the tabs work and say that nothing is saved (FNS-002). As now, nobody can sign in during such a run, and no file is opened in it, whatever else happens.

**On the terms page**, by state:

| State | "I agree" | Beside it |
|---|---|---|
| Nobody, or `unknown` | Keeps the phone's agreement only | |
| An account, file `opening` or terms not read yet; or `signing out` | Waits, and says what for | |
| An account, file `failed`, `failed until restart`, `not answering` or `none for this run` | Not offered: it needs his file. The page says which of these it is, and whether to close the app | Sign out of this phone (what else is an [open question](#left-open)) |
| An account, terms could not be read, `needed`, `owed`, `agreed` or `refused` | His account first, then the phone | Sign out of this phone |
| An account, `refused again` | Not offered (K72) | Sign out of this phone |

The page's words come from the state. That the server refused him is said whenever the state says so; a save that failed as well is said beside it, never in its place.

### Which terms state it is

One function works it out from what his file says and what this run knows of him. The first that fits:

1. This run knows that the server refused him a second time: `refused again`.
2. This run knows of a refusal his file has not taken yet: `refused`.
3. His file has not been read, or could not be: `not read yet`, `could not be read`.
4. The mark is in his file. If he has agreed again in this run and that record is still to be made: `owed`. Otherwise `refused`, so every start asks him (K78).
5. The current version is owed: `owed`.
6. The current version is recorded: `agreed`. If an older version is still owed, that is said with it.
7. `needed`.

The gate for sending is open only for `agreed` with nothing older owed. No row of a table below sets a terms state: it changes the file or what the run knows, and this list is asked again.

### Who may move it

| What happens | What it does |
|---|---|
| The start hands over a store, the session and the phone's agreement | The store is shown if it is the session's; if the session has moved, it is taken away and the right one opened, as at any change |
| The session changed (Firebase's stream) | **Follow** |
| He signs in, signs out, agrees, or taps "Try again" | The sequence below. It ends in one **follow** |
| The app comes back to the front, or a planned try is due | **Follow**, then **settle** |

**Follow** takes no argument. It asks the repository who is signed in at that moment.

- If the man of the moment is the one already shown, opening or failed, it does nothing. So notifications can come as often as they like, and only "Try again" repeats an open that failed.
- If the file shown is not his, it is taken away in the same step, before any wait.
- Then his is opened. The repository is asked again directly before the file is opened, after every wait there was (his earlier file still closing, an open already under way), and once more before it is shown. A file that is no longer the man's of the moment is not opened, or is closed and never shown.
- **During `signing in` and `signing out` follow does nothing.** The sequence under way owns the state and ends in a follow of its own. Settle, the gate and a file that finishes opening hold back in the same way.
- In a run with no file it opens none.

**Settle** makes the records his file says are owed, in that file's turn: one he agreed to again after a refusal first, then the oldest first. It stops at the first that the server does not answer.

## Every call that leaves the app

Every wait has one holder: the adapter for each server call, `AccountSession` for each file and for the start. No other code adds a wait. A call that passes its limit is not taken for one that failed: it may still end, and "a late end" is what is done then.

### Signing in and out

One call that changes the session runs at a time. While one has not ended, no sign-in is started, so a late answer can never replace a later man. A sign-out can be asked for again at any time: two of them want the same.

| Call | Limit | Done | Refused or failed | No answer in time | A late end |
|---|---|---|---|---|---|
| **Sign in, create the account** | 30 s, counted only while the app is in front: Apple's or Google's own page is his to finish or close. The name and the verification email after a new account: 10 s each; neither can fail it | If the session is the uid the call returned: his file is opened, his tick is written there as an owed note before the file is shown, then settle. If the note does not save, the terms page asks him. Otherwise nothing of the tick is used | He is told why. The tick is dropped. Follow: if the session is his all the same, his file decides, and the terms page asks him if it shows no agreement | "The server has not answered yet. If it does, you will be signed in. To try again, close the app and open it again." Follow. The sign-in buttons say the same until the call ends. The rest of the app works | Done, and the session is still that uid: the tick is that account's own agreement, so it is written as an owed note, unless his file shows one already; then follow. Any other end: the buttons work again |
| **Forgot password** | 15 s | He is told | He is told why; whether an account exists is not told | "The server could not be reached"; the page works again | Nothing |
| **Sign out**, the Auth step | 10 s | Follow: the signed-out profile | Follow. If he is still signed in, his file opens again, and the screen he is then on says that signing out did not work and offers it again | The same. A second tap makes a call of its own | Follow. A sign-in waits for it, so it can end nobody else's session |
| **Start Auth** | 15 s a step | Follow | Who is `unknown` | The same | Each try has a number. Only the newest try's repository is used and listened to; an older one that comes late is closed |
| **Check the emulators** | 45 s | | Told on the status page; session and file are as they were | The same | Nothing |

**Sign-out, in the contract's order** ("stop the sync worker and cancel every listener; close his database file; throw away every provider that held his data (architecture 5.7); sign out of Firebase Authentication"). From the slice that has an outbox, he is first told how many days, workouts and plan changes are not sent, and can go back; this holds for every sign-out there is, also the one offered on the terms page and beside a file that failed. Slice 2 sends nothing yet, so it has nothing to count.

1. The state is `signing out`. The gate closes, the worker stops, the pages leave the screen and with them every listener; the phone's rest alerts of his are taken back.
2. His file closes, once nothing holds it. What was already being saved is waited for. If one of these fails, signing out stops here: his pages come back and he is told where he always is. If the file has not closed after 10 s, signing out stops too: "Your file on this phone is still busy. Close the app and open it again, then sign out." He is still signed in, and a start frees the file whatever held it.
3. Every provider made from it is thrown away; the owner's number goes up.
4. If the session is still his, asked in the same step, Auth signs out. If it has moved, it is left alone.
5. Follow.

- A close that ends with an error counts as closed here: nothing holds the file and nothing can use it any more. It is only not opened again in this run.
- For a file that never opened there is nothing to close, so steps 1, 3, 4 and 5 are the whole of it. An open still under way is closed when it ends and never shown.
- An app killed before step 4 starts signed in, with nothing lost.
- A session that ends from outside cannot be put in this order. His file is taken away in the step in which the app hears of it, and closes once nothing holds it.

### His file

| Call | Limit | Done | Failed | No answer in time | A late end |
|---|---|---|---|---|---|
| **Open** | 30 s | Shown, if he is the man of the moment. If not, closed | The opener says whether it closed what it had opened. If it did: `failed`. If it is not sure: as a close that failed | `failed`. The open goes on, and "Try again" shares it: a second handle is never opened beside it | Shown if he is the man of the moment, otherwise closed |
| **Close** | 10 s where sign-out waits for it | The file may be opened again | It is not opened again in this run: `failed until restart` for him, and only for him | The app goes on; for him it is as failed until it ends | Done: if he is waiting for it, it opens |
| **Anything asked of an open file**: his agreement, a set, a check, a journal entry | 10 s, then the file is `not answering` | | He is told "That did not save", as each page does today | Row 8. Nothing is told as failed, because it may still be stored. Nothing new is asked of the file | The file is `ready` again, his pages are as he left them, and each piece of work tells its own result |

What his agreement needs of the file, one by one:

| | Done | Failed |
|---|---|---|
| **Read** what it says | The terms state follows | `could not be read`. If he is past the terms in this run he stays where he is, nothing is sent, and it is read again at the next settle |
| **Write the note** (he agreed) | It is sent | "That did not save." Nothing is sent, and the phone's agreement is not kept either |
| **Write that it is recorded** | `agreed` | The note stands, so it is still `owed` and nothing is sent. The next settle asks the server, finds the record there, and writes it then |
| **Write the refusal** | `refused` or `refused again` | See [a refusal for good](#a-refusal-for-good) |

### His agreement on the server

| Limit | Done | Refused for good | Failed | No answer in time | A late end |
|---|---|---|---|---|---|
| 10 s to write, 10 s to read back from the server | The file is told that it is recorded | See below | The note stands: `owed`. He goes on, nothing is sent, and it is tried again after 15 s and then at growing waits up to 5 minutes, at each return to the app and each start | As failed | Done or refused: the same as in time, for the man and the version it was asked for, whoever is signed in then. Failed: nothing |

- Firestore keeps one ordered queue of writes. A write that is still in it is not made a second time: the second would only wait behind the first. Instead each later try reads the record from the server. There: recorded. Not there: the note stands. A write that never ends is given up by a restart, which finds the note.
- A read-back decides only together with a write the server has refused. Alone it can say "recorded" and never "refused".
- A late refusal that comes after a later try found the record is not a refusal: the record is there.

### The phone's own agreement

| | |
|---|---|
| **Read at the start** | 10 s. Failed or late: the run keeps nothing (FNS-002) |
| **Kept** | 10 s. Done: the app opens. Failed: "That did not save. Try again." No answer: "The phone did not answer. Try again, or close the app and open it again." |

Each save is a new file with the next number, made complete under another name first. The highest number that can be read is the agreement; older files are removed after a later one is in place, and at the start. So a save that hangs holds up no other, and one that lands late, even in its last step, has a lower number and changes nothing. The file of today's builds counts as number 0. When the current version is already recorded for his account and no mark is there, "I agree" only keeps the phone's agreement and asks the server nothing.

### Sending, from slice 6 on

A send takes the file's turn, like the note. In that turn: what the file says is read; then, in one step with no wait in it, the terms state, the session, the file shown and the owner's number are looked at once more and the send is handed over. So no send is admitted between a note being written and being seen. A file that cannot be read, or is not answering, sends nothing. A send that is not answered holds no turn and no file.

## What is stored, and what a crash leaves

In his file, under three keys that exist and one that is new. It is a row in the settings table, so the database version does not change.

| Key | Holds |
|---|---|
| `agreement_owed` | The versions he agreed to whose record is not made |
| `agreement_recorded` | The current version, once recorded |
| `agreement_agree_again` | The mark: the server refused a record for good |
| `agreement_agreed_after` (new) | The version he agreed to after the mark was written. Only its record takes the mark away |

Three changes, each one transaction:

- **He agreed to v.** v joins the owed. If the mark is there, `agreed_after` is v, and the answer says so: this agreement is a renewal.
- **v is recorded.** v leaves the owed. If v is the current version, it is `recorded`. If v is `agreed_after`, the mark and `agreed_after` go.
- **v is refused for good.** v leaves the owed, and only v: each other version keeps its record to be made. The mark is there. `agreed_after` goes, whichever version it named: he agreed to that before this refusal, so it can not take this mark away.

| The app dies after | When he signs in with the box ticked, the phone's agreement being current | When he agrees on the terms page |
|---|---|---|
| Auth signed him in | His file shows no agreement: the terms page asks him | |
| His file is made | The same | |
| The note | The start makes the record. He is not asked | He is asked again: the phone's agreement is still old. Meanwhile the start makes the record |
| The server made the record | The start finds it there. Made once | The same, and he is asked again |
| The file says so | Done | He is asked again. "I agree" keeps the phone's agreement and asks the server nothing |
| The phone's agreement is kept | | Done |
| The server refused it, and the file has not taken that yet | The note is still there. The start asks the server again. Refused again: the mark is written. If the server now takes it, the record is made, and it is one he agreed to | The same, and he is asked again |
| The mark took the note's place | The terms page asks at every start (K78) | The same |

The last row but one is a limit of any design that keeps this in his file: when the file does not take the refusal and the app is then killed, nothing on the phone knows of it. Nothing is sent before the server has answered again.

### A refusal for good

What the server said is a fact from the moment it is heard, whatever his file does next.

- **Second or not** is settled before the request is made: the note's transaction says whether this agreement is a renewal, and the request carries that. So a refused renewal is `refused again` also when the file then takes nothing (K72).
- **Kept until written.** `AccountSession` keeps the refusal for that uid until his file has it, also through a switch of account. While it is kept, nothing of his is sent.
- **Written first.** A settle or an "I agree" that finds one unwritten writes it before anything else is asked. If that fails, nothing is sent, no note is written, and the state stays as it is. So a server that is out of reach afterwards cannot turn it into `owed`.
- **Two facts, two ends.** The refusal still to be written ends when it is written. `refused again` ends when he has signed out. If he signs in again in the same run, a refusal not yet written is written first; then his new tick is a renewal, and its record takes the mark away (K92). If it still cannot be written, he is `refused` and the terms page asks him.
- The next start finds the mark and asks once more (K72).

## Switching accounts, and work in progress

- **Work belongs to the file it began on.** Work that writes takes the open file once, at the tap, and holds it until it ends. It never asks again for "the store shown". A file is closed only when nothing holds it.
- **Starting a workout** holds his file from the tap: through reading the programme and his plan, to the stored session. The reading is waited for 10 s; if it passes that, nothing has been written, nothing will be, and he is told "That did not save". Once the session is being written, the rule for an open file holds: it is told as saved or not when that is known. If the owner changes meanwhile, the workout is in the file of the man who tapped, and nowhere else, and is there when he comes back.
- The same holds for each set, a finish, a check on Today, a journal entry and his plan.
- **What did not save is not lost silently.** At a sign-out he is told before he is signed out (step 2). If his session ended from outside, `AccountSession` keeps for his uid that something did not save, and says so once when his file is next shown in this run. The next man is told nothing of it.
- **Words he has typed and not saved** are on no file. They go with the pages, as when he closes the app.
- **Rest alerts are of one owner.** Taking a file away takes back the alerts the phone holds for his rests. Requests to the phone's alerts run one behind the other across owners; an owner's request is dropped if his number has passed when its turn comes. The next owner's first look at the alerts takes back any that is not his, so one that could not be taken back goes then, or at the next start.
- **A to B to A:** his file is opened again only once its first handle is closed. If it never closes he sees row 6, then his file when it does, or row 7 if the close failed. B is not affected.
- **Nothing of one man's is known of the next.** Terms, the box on the sign-in screen, pages and their stacks are of one owner's number. Kept by uid are only a refusal not yet written and that something did not save.
- **The signed-out profile**, when a sign-in ends late, is one he may have gone on using. It follows the same rule: what he was saving is saved there. "Are these yours?" is slice 5's, and it looks at the profile once nothing holds it.

## The tests

Written before the code. The clock is controlled in all but the emulator's: a limit is passed, not waited for.

1. **The table.** For each call, each outcome in time and each late end, with the session unchanged, moved to another man and back: the state, the screen and its buttons, the gate, and the exact calls made. The repository is one the test controls; it can hold back its answer for longer than every limit of the app and then refuse, which must be taken.
2. **Sequences**, each step checked: a refusal the file does not take, then a settle out of reach, a settle in reach, an agreement and a second refusal, with both gates looked at each time; two versions owed, one refused, a third agreed, in both orders; A to B to A with a close that hangs, fails and ends; a session that moves while a file closes for sign-out; a second tap on everything that has one.
3. **Kills.** After each stored step the database file is closed and opened from the disk and the app started on it. The offline case: opened again still offline, the note is there; the server back, one request, the note gone; opened once more, no request.
4. **The whole app**, with its router and pages: a call held open while a second sign-in button is tapped, with uid, page and calls looked at; tabs and an open editor through a change of owner and back in one frame; a start with a delay at each of its steps, and a second try after each.
5. **Work in progress**, through the view model the page uses: the programme's reading held back, then the plan's, then the write, with a change of owner in each; both men's files opened again and read.
6. **The adapter**: its limits; what it does with a late end; and every request it makes for an agreement, with its path and fields, refused ones too. On the emulator the record is read back: three fields and the server's time.
7. **The phone's agreement**: two saves with different times ending in both orders, with the first held in its last step; a kill after each step; opened again from the disk.

## The findings, and the rule that answers each

The last review had 13 High, 12 Medium and one Low. The Low is not about failure: a comment in the adapter says a question about Apple's sign-in is open, and it is decided. The comment is put right in the same change.

| # | Finding, in short | Rule |
|---|---|---|
| H1 | A refusal whose mark was not written is forgotten at the next try | A refusal for good: kept until written, written first |
| H2 | Then a second refusal counts as the first | Second or not is settled before the request |
| H3 | One refusal deletes the other versions still owed | Only the refused version leaves; `agreed_after` says what takes the mark away; one transaction |
| H4 | The terms page hides the refusal behind "did not save" | The page's words come from the state; a failed save is said beside it |
| H5 | No limit on sign-in and create | 30 s; one at a time; what its late end does; a restart is the way on |
| H6 | No limit on sign-out | 10 s for the file, 10 s for Auth; what he sees after each |
| H7 | A hung save blocks every later save of the phone's agreement | Each save is its own numbered file |
| H8 | The app acts for a session it was told of earlier | Follow takes no argument and asks directly before opening and before showing |
| H9 | A failed close is taken for a closed file | Not opened again in this run, for that man only; the opener's own clean-up counts too |
| H10 | Starting a workout does not hold his file | Work belongs to the file it began on |
| H11 | "Sign-in could not start" comes before the terms | Row 1 is before row 2. `unknown` is a state of the one app, not another app |
| H12 | "Your file could not be opened" comes before the terms | Row 1 is before rows 5 to 8; the terms page has its own ways out |
| H13 | Auth is signed out before his file is closed | Sign-out, in the contract's order |
| M1 | Settings says "kept on this phone" when nothing is kept | Written from whether the file keeps anything, and Legal from whether the phone keeps the agreement |
| M2 | Settings takes an older version still owed for the current one | `agreed` with an older one owed is told apart, with its own sentence |
| M3 | Forgot password has no limit | 15 s |
| M4 | The workout test does not drive the real start | Tests, 5 |
| M5 | The failed-mark test stops at the first state | Tests, 2 |
| M6 | The sign-in coordination test leaves the app out | Tests, 4 |
| M7 | The start-up test never starts the app | Tests, 4 |
| M8 | The shared-phone test cannot see what is sent | Tests, 6 |
| M9 | The offline restart test reuses memory | Tests, 3 |
| M10 | "No deadline of its own" is tested with 50 ms | Tests, 1 |
| M11 | tasks.md ticks K100 and K101 as settled | The line now says what D15 settled; K100 and K101 have a line of their own |
| M12 | requirements.md calls the terms unapproved and unbuilt | The section now says what is decided, what slice 2 builds and what is a proposal |

## Left open

What the terms page offers when his own file cannot be opened: record [`2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened`](../../decisions/2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened.md). Built for now: choice A, "Sign out of this phone". What each other choice would change here:

- **B, "Try again" in its place.** Row 3 of the terms table, and rows 6 and 7 of the screens, lose "Sign out". For `failed`, "Try again" is the open that exists. For `failed until restart`, `not answering` and `none for this run` a try in the same run is not safe or not possible, so the words are "Close the app and open it again".
- **C, both.** The same "Try again" for `failed`, beside "Sign out".
