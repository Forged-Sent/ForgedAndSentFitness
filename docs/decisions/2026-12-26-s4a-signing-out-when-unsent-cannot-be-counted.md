---
kind: decision
decision_id: 2026-12-26-s4a-signing-out-when-unsent-cannot-be-counted
title: What he is told at sign-out when the phone cannot tell what is unsent
status: open
decided_on:
decided_by: maintainer
recorded_from: the second review of slice 2's failure design (pull request 172), 2026-12-26
affects: FNS-005
supersedes: none
---

## Question

When he signs out with days, workouts or a plan change not yet sent, he is told how many and can go back (FNS-005; decided 2026-11-28, O3, for his days). If his file on the phone cannot be opened or does not answer, the phone cannot count them. "Sign out of this phone" is then often the only way on. What is he told?

- **A.** "This phone cannot tell whether everything was sent. What was not stays on this phone and is sent when you sign in here again." He can sign out or go back. Claude's pick.
- **B.** He cannot sign out until his file can be read again.

**Why A:** he is told the truth and is never shut in, and signing out removes nothing.

**A in full.** What he sees: that line in place of the numbers, with "Sign out" and "Go back". Cost: one sentence and its test, in the slice that builds the outbox. Harder later: nothing. Privacy: none; his file stays closed. If the file is damaged, days that were not sent may be lost, and the line does not promise they can be read.

**Pros of A:** He always has a way on · He is told that something may be unsent.

**Cons of A:** No number, so he cannot judge what is at stake.

**B in full.** What he sees: sign-out is not there, and the reason. Cost: nothing more. Harder later: a man whose file is broken cannot leave the phone or give it to someone else. Privacy: on a shared phone he stays signed in.

**Pros of B:** He never signs out without knowing what is unsent.

**Cons of B:** A broken file shuts him in · On a shared phone he cannot sign out.

## Answer

Not answered yet.

## Consequences

Waits on it: the words at sign-out in S4a slice 6, the first with an outbox. Slice 2 sends nothing and does not wait on it.

## Source

The second Codex review of [session-states.md](../features/sign-in-own-data-sync/session-states.md), written 2026-12-26 on branch `claude/s4a-slice-02-session` (pull request 172).
