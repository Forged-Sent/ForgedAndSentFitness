---
kind: decision
decision_id: 2026-12-05-rally-moderation
title: When a man reports a Rally post or reply, who reviews it, and what happens to it?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012, FNS-006
supersedes: none
atlas_item: c-rally-moderation
code: Rally-Q5
---

## Question

In the prototype, the group owner sees reported posts in his own tools and keeps or removes each one, but nothing in the app sends a report (finding U7), a report has no reason, and the man who reported hears nothing. The review notes that app stores ask for a way to report and block, and a timely response (finding U7, Apple guideline 1.2). What the owner may do in general is parked for S4b (B5). When a man reports a post or a reply, who reviews it, and what happens to it? In every choice the reviewer reads the reported item and the post it answers, and nothing else of the group; keeping or removing acts on the reported item only.

- **A.** The group owner reviews it, keeps it or removes it, and the man who reported is told which.
- **B.** As A, and the maintainer reviews it too when the owner is the one reported or has not acted within three days. Claude's pick.
- **C.** As A, and a post or reply is hidden from the group as soon as three men have reported it, until it is reviewed.

**Why B:** a report about the owner still reaches someone, and a report is not left waiting on one man.

**A in full.** He taps Report, gives a reason, and later sees "kept" or "removed". The owner sees a short queue. It costs report intake on the server, a reason field, the owner queue, and rules tests. Later, a report about the owner reaches only the owner. Privacy: the owner sees who reported. Safety: nothing happens if the owner does not act. No scoring or licence consequence.

**Pros of A:** Simple: one queue for the owner.

**Cons of A:** A report about the owner reaches only the owner · Nothing happens if the owner does not act.

**B in full.** He sees what A shows. The maintainer sees reports the owner cannot or does not handle. It costs A, a role for the maintainer across groups (named in ADR-0008 and not designed) that can read a reported post and nothing else of the group, its screen, and a three-day timer on the server. Later, that role reads posts of any group it reviews, which has to be said in the Terms. Privacy: someone outside the group can read a reported post. Safety: the most robust of the three. No scoring or licence consequence.

**Pros of B:** A report about the owner still reaches someone · No report waits on one man.

**Cons of B:** A cross-group role to design · Someone outside the group can read a reported post.

**C in full.** He sees what A shows, and a post may disappear before anyone reviews it. It costs A and a hidden state with its rules. Later, in a group of a dozen men, three reports can silence a man. Privacy as A. Safety: fast against a harmful post, open to a few men ganging up. No scoring or licence consequence.

**Pros of C:** Fast against a harmful post.

**Cons of C:** Three reports can silence a man in a small group.

## Answer

Not answered yet.

## Consequences

What waits on it: "Report and block that work" on the Rally screen in the Atlas, the owner tools (Atlas item `c-owner`), and the moderation part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED.

This record does not decide the owner role as a whole (S4b, B5), Block (its own record), or the Terms text, and it does not approve FNS-012.

## Source

The prototype v254 (`B.report`, `drawOwner`, `ownerWatch` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review findings U7 and L3; ADR-0008; the S4b stub (FNS-006) for B5. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.
