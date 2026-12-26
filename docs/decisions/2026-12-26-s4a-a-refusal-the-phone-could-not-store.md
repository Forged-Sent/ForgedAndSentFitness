---
kind: decision
decision_id: 2026-12-26-s4a-a-refusal-the-phone-could-not-store
title: What happens when the server refused his agreement, the phone could not write that down, and the app was closed
status: open
decided_on:
decided_by: maintainer
recorded_from: the second review of slice 2's failure design (pull request 172), 2026-12-26
affects: FNS-005
supersedes: none
---

## Question

The server refuses, for good, the record that he agreed to the terms. His phone writes that down in his own file, sends nothing more of his, and asks him again (record `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`, choice A: "Sync stays held until he agrees again"). Suppose his file does not take that line, because the phone is full or the file is damaged, and the app is then closed. The next start does not know of the refusal. What should it do?

- **A.** It asks the server again with what he agreed to before. Refused again: he is asked again. Accepted this time: that counts, and his days are sent. Claude's pick.
- **B.** The phone keeps the refusal in a second small file as well, so that the next start knows it and asks him again.

**Why A:** nothing is sent until the server itself has accepted an agreement he really gave, and it needs no second place to keep in step.

**A in full.** What he sees: nothing, unless the server refuses again; then the terms page, as always. It can happen only if the write fails, the app is closed before a later write works, and the server has changed its mind meanwhile. Cost: nothing more. Harder later: nothing. Privacy: his days are sent on an agreement he gave before the refusal and not after it, which is not what the words of K73's answer say.

**Pros of A:** Nothing to add or keep in step · Only an agreement he gave is ever recorded.

**Cons of A:** In a rare case he is not asked again after a refusal.

**B in full.** What he sees: the terms page at the next start. Cost: a small file outside his own, written, read at each start and removed again, with its tests. If the phone is full, that file can fail as well, and then it is as A. Harder later: erasing his data and deleting his account have to remove that file too. Privacy: the file names his account and says that a refusal is waiting.

**Pros of B:** He is asked again in nearly every case, as K73's answer says.

**Cons of B:** One more file to keep in step and to erase · It can fail for the same reason as the first.

## Answer

Not answered yet.

## Consequences

Waits on it: one step of the failure design of S4a slice 2 (pull request 172). Until it is answered the design has A. Nothing else of S4a waits on it.

## Source

The second Codex review of [session-states.md](../features/sign-in-own-data-sync/session-states.md), written 2026-12-26 on branch `claude/s4a-slice-02-session` (pull request 172).
