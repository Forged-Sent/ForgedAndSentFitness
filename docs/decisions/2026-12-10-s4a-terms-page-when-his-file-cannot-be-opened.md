---
kind: decision
decision_id: 2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened
title: What the terms page offers when a restored session's own file cannot be opened
status: open
decided_on:
decided_by: maintainer
recorded_from: the fourth fix round of S4a slice 2 (pull request 172), finding H4, 2026-12-10
affects: FNS-005
supersedes: none
---

## Question

The phone restored his session, but his own file could not be opened at start, and the phone holds no agreement to the current terms, so the first-launch terms page comes first (S4a-Q1, record `2026-12-06-terms-before-sign-in`). Agreeing while signed in records his account's agreement in his own file, which cannot be opened, so before this fix he could not get past the page (H4 of pull request 172). Nothing decided says what the page offers him then. Found by the fresh review of slice 2's third fix round; the fourth fix round (D11) builds A, the choice that never opens or shows his file without his agreement.

- **A.** The page offers "Sign out of this phone" whenever he is signed in and his own file is not open; signed out, he agrees for the phone, and the app goes on as it does when no file can be opened (the status page). His file stays on the phone, closed. Claude's pick.
- **B.** The page offers "Try again", which tries to open his file again, and nothing else; he stays on the page until his file opens.
- **C.** Both: "Try again" and "Sign out of this phone".

**Why A:** it is the one way out that always works and never needs his file, and signing out is something he can undo by signing in again.

**A in full.** What he sees: the terms page with "Sign out of this phone" under "I agree"; after he signs out, agreeing opens the app signed out (the status page while no file can be opened). Cost: built in the fourth fix round, with a widget test. Harder later: nothing; a "Try again" can be added beside it. Privacy: his file is never opened or shown without his agreement.

**Pros of A:** Always works and never needs his file · He can undo it by signing in again.

**Cons of A:** He cannot try his file again from that page.

**B in full.** What he sees: "Try again" only; if his file can never be opened (a broken file), he cannot use the app at all until he removes it. Cost: a retry path at start, which the app does not have when no file could be opened. Harder later: a broken file locks him out. Privacy: as A.

**Pros of B:** He stays signed in while he tries again.

**Cons of B:** A file that never opens locks him out of the app · Needs a retry path at start that the app does not have.

**C in full.** What he sees: both buttons. Cost: A's, plus B's retry path. Harder later: nothing. Privacy: as A.

**Pros of C:** He has both ways on.

**Cons of C:** Costs A's work and B's retry path.

## Answer

Not answered yet.

## Consequences

Waits on it: what the terms page offers in this case in S4a slice 2 (pull request 172); until it is answered, the slice builds A. Nothing else of S4a waits on it. Since 2026-12-16 the screen that says his file could not be opened, shown when that happens after the start, has "Sign out of this phone" beside the "Try again" it already had, for the same reason: without it a broken file left him no way on. If the answer is B, that button goes too.

## Source

Finding H4 of the fresh review of S4a slice 2's third fix round (`9de24c8`), fixed in its fourth fix round under the maintainer's decision D11 of 2026-12-10; branch `claude/s4a-slice-02-session` (pull request 172).
