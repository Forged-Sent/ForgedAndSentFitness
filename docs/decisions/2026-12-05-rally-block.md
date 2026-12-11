---
kind: decision
decision_id: 2026-12-05-rally-block
title: When a man blocks a brother in Rally, what changes?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012
supersedes: none
atlas_item: c-rally-block
code: Rally-Q1
---

## Question

In the prototype a blocked man's posts and replies would be hidden from the man who blocked him, by a setting on his own phone, but nothing in the app can set it (finding U7). In a group of about a dozen men who meet in person, a block is a serious step. When a man blocks a brother, what changes?

- **A.** He no longer sees the posts and replies of the blocked man, on any of his phones; the blocked man sees no change.
- **B.** Neither sees the posts and replies of the other, and the server enforces it. Claude's pick.
- **C.** As B, and the group owner is told who blocked whom.

**Why B:** a block that the server keeps is what a block is meant to be, and it does not depend on the phone he uses.

**A in full.** He sees a quieter room; the other man sees nothing different. It costs a block list on his account and filtering in his reads. Later, the blocked man can still read and answer the blocker's posts. Privacy: nobody else knows. Safety: protects his view, not his words. No scoring or licence consequence.

**Pros of A:** Nobody else knows · Cheaper.

**Cons of A:** The blocked man can still read and answer his posts.

**B in full.** Neither sees the other in Rally. It costs a block list the rules or queries read, tests that each side sees nothing of the other, and care for replies in a thread they share. Later, a group can split in two rooms without anyone knowing, and the owner may need to know (choice C). Privacy: nobody else is told. Safety: the strongest protection of the three. No scoring or licence consequence.

**Pros of B:** The strongest protection; kept by the server · Works on every phone.

**Cons of B:** Shared threads need care · A group can quietly split into two rooms.

**C in full.** As B, and the owner gets a note. It costs B and the note. Later, a man may not block for fear the owner will ask why. Privacy: the owner learns something between two men. Safety: the owner can step in. No scoring or licence consequence.

**Pros of C:** The owner can step in.

**Cons of C:** A man may not block for fear of being asked why · The owner learns something between two men.

## Answer

Not answered yet.

## Consequences

What waits on it: "Report and block that work" on the Rally screen in the Atlas and the block part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED. It does not decide what a block does outside Rally (the board, team chat), and it does not approve FNS-012.

## Source

The prototype v254 (the blocked list read in `drawFeedInner` and Settings, with no setter, in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review findings U7 and L3. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.
