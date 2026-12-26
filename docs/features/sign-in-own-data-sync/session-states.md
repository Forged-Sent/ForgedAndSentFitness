# S4a: one owner for the session, his file and his agreement

Part of the design for [FNS-005](requirements.md). It says how the app moves between "nobody signed in" and "his account, his file, his agreement", and what happens when a step is refused, fails or never answers. Slice 2 is built on it. It adds no rule to the contract: where the contract speaks, this page says which sentence it keeps. Two questions it could not settle are open records, named at the end; the design fits every answer to each.

Written 2026-12-26, after four rounds of fixes on slice 2 each left 11 or more High findings. The table at the end gives each of the 25 findings of the last review the rule that answers it.

## Why one owner

The last review was read against the code to test one explanation: that the findings share a cause, because session, file and agreement are moved by several places, each with its own waits. It holds for most of them and not for all.

- **It holds for ten of the 13 High** (1, 2, 4, 5, 6, 8, 9, 11, 12, 13). Eight places move the state today: the app widget's session listener, its store listener and its status listener, the store notifier, the session actions, the agreement notifier, the start-up in `main`, and the router with the overlay above it. A fact known in one (the server refused him; the close failed; the session moved) is not known in the next.
- **It does not hold for three.** Finding 3 is the shape of what is stored: one mark cannot say which agreement may take it away. Finding 7 is a queue in the phone's agreement file. Finding 10 is a workout start that never asked to keep its file open. Each has its own rule below.
- Of the 12 Medium, seven are tests that prove less than they say, two are wrong documents, two are Settings texts written from too little state, and one is a wait without an end.

## The parts

| Part | What it alone does | What it never does |
|---|---|---|
| **`AccountSession`** (`app/account_session.dart`) | Holds the one state below. Listens to the session repository. Opens, shows, takes away and closes files. Runs sign-in, sign-out and everything about his agreement | Draw anything. Name a Firebase type |
| **`OpenFile`** (`app/open_file.dart`) | One opened file: who holds it, whether an operation on it is late, the turns taken on it, whether it is closed | Decide whose file is shown |
| **Session repository** (the Firebase adapter) | Every call to Auth and Firestore, each with its limit. It always answers | Keep any state but who is signed in |
| **Settings repository** (in his file) | What his file holds of his agreement, each change in one transaction | Judge what the app shows |
| **`screenFor`** (`app/account_screen.dart`) | A plain function from the state to one screen and its ways out | Hold or change anything |

`localStoreProvider`, the store's status, the account's agreement and "may the app go past the terms" are read from the one state. Nothing else can set them. The widget tree listens and draws; it moves nothing.

## The state

Four facts, always changed together in one step.

1. **Who**: `unknown` (Auth could not start), `nobody`, or `account(uid)`. It follows the session repository and nothing else.
2. **File**: `none for this run` (no file could be opened at the start, FNS-002), `opening`, `ready`, `failed`, or `failed until restart`.
3. **Terms of the account**, only for an account whose file is ready: `unread`, `unreadable`, `needed`, `owed`, `agreed` (with or without an older version still owed), `refused`, `refused again`.
4. **Under way**: nothing, `signing in`, `signing in, late` (the limit has passed and the call has not ended), or `signing out`; with the last problem told, if there is one.

Apart from these the phone has its own agreement: `current` or `not current`.

### What he sees

The first row that fits is the screen. The order is the contract's: the terms page comes before every screen (S4a-Q1; the only screen before it is the deletion line of D10, slice 10's).

| # | State | Screen | Ways out |
|---|---|---|---|
| 1 | The phone's agreement is not current, whoever it is | Terms page | See the next table |
| 2 | Who is `unknown` | "Sign-in could not start on this phone" | Try again |
| 3 | `signing out` | "Signing out…" | Ends within its limits |
| 4 | An account, file `none for this run` | Status page: nothing is saved | Sign out of this phone; close the app and open it again |
| 5 | File `opening`, or an account's terms `unread` | "Opening your file on this phone…" | Ends within its limit, in row 6, 7, 8 or 9 |
| 6 | File `failed`, or terms `unreadable` | "Your file on this phone could not be opened" | Try again; an account: Sign out of this phone |
| 7 | File `failed until restart` | The same, and "Close the app and open it again" | An account: Sign out of this phone |
| 8 | An account, terms `needed`, `refused` or `refused again` | Terms page | See the next table |
| 9 | Everything else | The app | |

Nobody signed in with file `none for this run` is row 9: the tabs work and say that nothing is saved (FNS-002).

**On the terms page**, by state:

| State | "I agree" | Beside it |
|---|---|---|
| Nobody, or `unknown` | Keeps the phone's agreement only | |
| An account, file `opening` or terms `unread`, or `signing out` | Waits, and says what for | |
| An account, file `failed`, `failed until restart` or `none for this run` | Not offered: it needs his file | Sign out of this phone (what else is open: the first record below) |
| An account, terms `unreadable`, `needed`, `owed`, `agreed` or `refused` | His account first, then the phone | Sign out of this phone |
| An account, `refused again` | Not offered (K72) | Sign out of this phone |

The page's words come from the state. That the server refused him is said whenever the state says so; a save that failed as well is said beside it, never in its place.

### Who may move it

Every change is one of these, and each is a method or a listener of `AccountSession`:

| What happens | What it does |
|---|---|
| The start hands over a store, the session and the phone's agreement | The store is shown if it is the session's; if the session has moved, it is taken away and the right one opened, as at any change |
| The session changed (Firebase's stream, or the end of a call) | **Follow** |
| He asks to sign in, sign out, agree, or try again | The sequence below, then **follow** |
| The app comes back to the front, or a planned try is due | **Follow**, then **settle** |
| A late answer arrives | Its own row in the next section |

**Follow** takes no argument. It asks the repository who is signed in at that moment. If the file shown is not his, the file is taken away in the same step, before any wait. Then his is opened; when the open ends, the repository is asked again, and a file that is not the man's of that moment is closed and never shown. So no old notification, delayed callback or slow open can act for a man the session has left. Two follows at once share one open.

**Settle** makes the records his file says are owed, one file at a time, in that file's turn.

## Every call that leaves the app

Every wait has one holder. The adapter holds the limit of each server call and always answers. `AccountSession` holds the limit of each file. No other code adds a wait.

A call that passes its limit is not taken for one that failed: it may still end. "Late" is what is done then.

| Call | Limit, holder | Done | Refused | Failed | No answer in time | A late answer |
|---|---|---|---|---|---|---|
| **Sign in, create the account** | 30 s, adapter. The name and the verification email after a new account: 10 s each, and neither can fail it | Follow. His tick counts for the account this call returned, and for no other: the note of the current version is written to his file first of all | He is told why. Nothing was opened or stored | The same | "The server has not answered yet." The state is `signing in, late`. No other sign-in starts until the call has ended, so it can never replace a later one. The app goes on as it was. If the session moved to him already, follow, and his file decides: without the note, the terms page asks him | It ends the `late`. If it signed him in, the session says so and follow opens his file; his tick is not used, so the terms page asks him if his file shows no agreement (the second record below) |
| **Forgot password** | 15 s, adapter | He is told | He is told why; whether an account exists is not told | The same | "The server could not be reached"; the page works again | Nothing |
| **Sign out** | His file 10 s, `AccountSession`; then Auth 10 s, adapter | Follow: the signed-out profile | (Auth has none) | He is still signed in: follow opens his file again, and the screen he is then on says that signing out did not work and offers it again | The same | The session says nobody is signed in: follow, as he asked. A second tap shares the call under way |
| **Open a file** | 30 s, `AccountSession` | Shown, if he is the man of that moment. If not, closed | A damaged file: as failed | `failed`; nothing is left open | `failed`. The open goes on, and "Try again" shares it: a second handle is never opened beside it | Shown if he is the man of that moment, otherwise closed |
| **Close a file** | 10 s where something waits for it (sign-out); it starts when nothing holds the file | The file may be opened again | | The handle may still be open. The file is not opened again in this run: `failed until restart` for him, and only for him | The same as failed, until it ends. The app goes on | Closed: he may open it again, and if he is waiting, it opens. Failed: as failed |
| **Read or write his agreement in his file** | 10 s, `AccountSession` | The state follows from what the file says | | Reading: `unreadable`, unless he is past the terms in this run; then he stays where he is and it is tried again. Writing the note: "That did not save", nothing is sent | As failed. The file is set apart: nothing more is asked of it until the late one ends, so nothing is written out of turn | It ends the setting apart. What it wrote is read again at the next settle |
| **Record his agreement on the server** | 10 s to write, 10 s to read back, adapter. A write already on its way is waited for, not made twice | The note goes; `agreed` | See "A refusal for good" | `owed`: he goes on, sync stays held, tried again after 15 s and then at growing waits up to 5 minutes, at each return to the app and each start | As failed | A late write is the same document: the next try finds it there |
| **Keep the phone's agreement** | 10 s, `AccountSession` | The app opens | | "That did not save. Try again." | "The phone did not answer. Try again, or close the app and open it again." The page works. Each try is a save of its own, never behind the one that hangs | It is kept if no later save has been. It names the same version, so it is never wrong |
| **Read the phone's agreement at the start** | 10 s, start-up | | | The run keeps nothing (FNS-002) | As failed | Nothing |
| **Start Auth** | 15 s a step, start-up | | | Who is `unknown` | As failed | Try again starts afresh |
| **Check the emulators** | 45 s, start-up | | | Told on the status page; the session and his file are as they were | As failed | Nothing |
| **Send** (slice 6) | The worker's | The gate lets a send through only for the man signed in, with his own file shown and ready, no owed note, no mark, no refusal known, and the current version recorded. It is asked and handed over in one step | | | A send not answered holds no turn and no file | |

### Sign-out, in the contract's order

"Close his database file; throw away every provider that held his data; sign out of Firebase Authentication."

1. The state is `signing out`. In the same step his file is taken away: every provider made from it is thrown away and every page of his with it.
2. The file closes once nothing holds it. This is waited for 10 s. If it has not closed by then, or its close failed, signing out goes on: he must always be able to leave. The handle is his own; what still holds it can write only to his own file; nothing is sent, because the gate is closed to him; and the file is not opened again beside it.
3. Auth signs out.
4. Follow.

An app killed before step 3 starts signed in, with nothing lost. A session that ends from outside cannot be put in this order: his file is then taken away in the step in which the app hears of it.

## What is stored, and what a crash leaves

In his file, under three keys that exist and one that is new. It is a row in the settings table, so the database version does not change.

| Key | Holds |
|---|---|
| `agreement_owed` | The versions he agreed to whose record is not made |
| `agreement_recorded` | The current version, once recorded |
| `agreement_agree_again` | The mark: the server refused a record for good |
| `agreement_agreed_after` (new) | The version he agreed to after the mark was written. Only its record takes the mark away |

Three changes, each one transaction:

- **He agreed to v.** v joins the owed. If the mark is there, `agreed_after` is v.
- **v is recorded.** v leaves the owed. If v is the current version, it is `recorded`. If v is `agreed_after`, the mark and `agreed_after` go.
- **v is refused for good.** v leaves the owed, and only v. The mark is there. If v was `agreed_after`, that goes, and the answer is "again". Every other owed version stays: each keeps its record to be made, and none can take the mark away, because he agreed to it before the refusal.

| Order | If the app dies after it |
|---|---|
| 1. Auth signs him in | The start opens his file. It shows no agreement: the terms page asks him |
| 2. His file is made and opened | The same |
| 3. The note | The start makes the record. He is not asked |
| 4. The server makes the record | The start tries again and finds it there. Made once |
| 5. The note gives way to `recorded` | On the terms page the phone's copy is still old: he is asked again, and it records nothing twice |
| 6. The phone's agreement is kept (terms page only) | Done |
| 4b. The server refuses it for good | The note is still there: the start sends it, is refused again, and writes the mark. Until the server is reached he is let in as `owed`, and nothing is sent |
| 5b. The mark takes the note's place | The terms page asks at every start (K78) |

### A refusal for good

What the server said is a fact from the moment it is heard, whatever his file does next.

- `AccountSession` keeps it for that uid until the file has it. While it is kept, the state is `refused` or `refused again` and the gate is closed, also after he leaves and comes back in the same run.
- It is written before anything else is asked of that file: a settle or an "I agree" that finds it unwritten writes it first. If that fails, nothing is sent and nothing else changes. So a server that is then out of reach can not turn it into `owed`.
- Whether it is the second is known from the answer of the transaction, or, if the file did not take the first, from the refusal kept. So a second refusal is always the second (K72).
- Within the run, `refused again` stays until he signs out. The next start finds the mark and asks once more (K72). A new sign-in's tick is an agreement made after the mark, so its record takes it away (K92).

## Switching accounts, and work in progress

- **Work belongs to the file it began on.** Work that writes takes the open file once, at the tap, and holds it until it ends. It never asks again for "the store shown". A file is closed only when nothing holds it.
- **Starting a workout** holds his file from the tap: through reading the programme and his plan, waited for 10 s, to the stored session. If the owner changes meanwhile, the workout is in the file of the man who tapped, and nowhere else, and is there when he comes back. If the wait passes, "That did not save", and nothing is stored.
- The same holds for each set he types, a finish, a check on Today and a journal entry.
- **What it shows** is another matter. A piece of work that ends after its owner left changes no state: only the file shown and ready can change what is shown.
- A to B to A: his file is asked for again only once its first handle is closed. If it never closes, he sees row 6, then his file when it closes, or row 7 if the close failed. B is not affected.
- **Nothing of one man's is known of the next.** Terms, the box on the sign-in screen, the pages and their stacks are of one owner and go with him. The one thing kept by uid is an unwritten refusal.

## The tests

The states and outcomes above are one table in `test/app/account_session_test.dart`: for each call, each outcome (done, refused, failed, no answer, a late answer of each kind), the state and the screen that follow. The clock is controlled, so a limit is passed and not waited for. A second group kills the app after each stored step and starts it on the same file. A third drives the whole app, with the calls held open by the test. The view models are driven as the pages drive them, never in their place.

## The 25 findings, and the rule that answers each

| # | Finding, in short | Rule |
|---|---|---|
| H1 | A refusal whose mark was not written is forgotten at the next try | A refusal for good: kept until written, written first |
| H2 | Then a second refusal counts as the first | The same: "again" from the transaction or from the refusal kept |
| H3 | One refusal deletes the other versions still owed | Stored: only the refused version leaves; `agreed_after` says what takes the mark away; one transaction |
| H4 | The terms page hides the refusal behind "did not save" | The page's words come from the state; a failed save is said beside it |
| H5 | No limit on sign-in and create | Calls, row 1: 30 s; one call at a time; what its late answer does |
| H6 | No limit on sign-out | Calls, row 3; sign-out goes on past a file that does not close |
| H7 | A hung save blocks every later save of the phone's agreement | Calls, "Keep the phone's agreement": each try on its own; a late older one never replaces a newer |
| H8 | The app acts for a session it was told of earlier | Follow takes no argument and asks before and after each wait |
| H9 | A failed close is taken for a closed file | Calls, "Close a file": not opened again in this run, for that man only |
| H10 | Starting a workout does not hold his file | Work belongs to the file it began on |
| H11 | "Sign-in could not start" comes before the terms | Row 1 is before row 2. `unknown` is a state of the one app, not another app |
| H12 | "Your file could not be opened" comes before the terms | Row 1 is before rows 5 to 7; the terms page has its own ways out |
| H13 | Auth is signed out before his file is closed | Sign-out, in the contract's order |
| M1 | Settings says "kept on this phone" when nothing is kept | Settings is written from the file state: `none for this run` and the web preview say that nothing is kept, and the Legal card says the agreement lasts until the app closes |
| M2 | Settings takes an older version still owed for the current one | `agreed` with an older one owed is a state of its own, with its own sentence |
| M3 | Forgot password has no limit | Calls, row 2 |
| M4 | The workout test does not drive the real start | The tests: the view model is driven, the file reopened and read |
| M5 | The failed-mark test stops at the first state | The table: a refusal unwritten, then settle out of reach, settle in reach, agree and be refused again |
| M6 | The sign-in coordination test leaves the app out | The third group: the whole app, with the page, the uid and the calls asserted at each step |
| M7 | The start-up test never starts the app | The start-up takes its steps from outside; a stalled one of each is run to the screen it ends in |
| M8 | The shared-phone test cannot see what is sent | The adapter's document is read back from the emulator: exactly three fields and the server's time; the calls are counted |
| M9 | The offline restart test reuses memory | The second group: the file is closed and opened while still offline |
| M10 | "No deadline of its own" is tested with 50 ms | The controlled clock is moved past every limit of the app before the answer |
| M11 | tasks.md ticks K100 and K101 as settled | The line names what D15 settled; K100 and K101 stand on their own with their status |
| M12 | requirements.md calls the terms unapproved and unbuilt | The section says what is approved, what is built, and what is open |

## Left open

- What the terms page offers when his own file cannot be opened: record [`2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened`](../../decisions/2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened.md). The build has choice A. The ways out of the page are one row of `screenFor`, so B or C changes that row; "Try again" is follow, which every other screen has already.
- What happens when a sign-in he was told had not answered goes through after all: record [`2026-12-26-s4a-a-sign-in-that-answers-late`](../../decisions/2026-12-26-s4a-a-sign-in-that-answers-late.md). The build has choice A. The end of a late sign-in is one place, so B is one call to sign-out there.
