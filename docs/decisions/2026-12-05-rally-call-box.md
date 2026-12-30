---
kind: decision
decision_id: 2026-12-05-rally-call-box
title: Does posting in Rally check Today's Rally Call box, and which posts count?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012, FNS-002, FNS-006
supersedes: none
atlas_item: c-rally-box
code: Rally-Q2
option: A
proposed_by: sfcsmithc-afk
answer_number: 228
---

## Question

Today has a Rally Call box ("Post in the thread today"), not active yet. In the prototype, the app checks it after any post, including a shared workout, a shared challenge and the "Own it" post after a missed day, and deleting the post does not uncheck it. The 2026-11-10 review proposes that the server work out the credit from the post (journey J5). Points are hidden until server scoring (Q5) and are S4b's (B2). Does posting check the box, and which posts count?

- **A.** Yes, once a day, for any post or reply he writes, confirmed by the server from the post; deleting the post later does not uncheck it. Claude's pick.
- **B.** No: the Rally Call box is a box he checks himself, and posting is separate.
- **C.** Yes, once a day, but only for a post of his own words; shared workout and challenge cards do not count.

**Why A:** it keeps the box tied to what it asks for, and the server, not the phone, decides it.

**A in full.** He posts or replies, and the box checks once the server has the post. It costs a server function that marks the day for him when his first post of the day arrives, rules that let only it write the mark, and tests including a deleted post. Later, a post removed by review leaves the box checked too, unless that is changed. Privacy: the mark is on his own Today; whether any box is ever seen by his group is S4b's. Scoring: the box counts toward his Today ring; whether the server mark ever feeds a score is S4b's to decide. No safety or licence consequence.

**Pros of A:** The box matches what it asks for · The server decides, not the phone.

**Cons of A:** Needs a server function, rules and tests · A post later removed by review leaves the box checked.

**B in full.** He taps the box himself, like the devotional's. It costs a small change to Today. Later, the box no longer reflects the room. Privacy: none. Scoring: his own tap changes his Today ring only; nothing passes to any score unless S4b decides it. No safety or licence consequence.

**Pros of B:** Small change to Today.

**Cons of B:** The box no longer reflects the room.

**C in full.** He sees the box check only when he writes something himself. It costs A and a server check of the post's kind. Later, every new kind of post needs a rule for whether it counts; whether shared challenge cards or the "Own it" post exist at all is for their own areas. Privacy and scoring as A. No safety or licence consequence; the rule looks at the kind of post, never at the quality of the words (`AGENTS.md`).

**Pros of C:** Only his own words count.

**Cons of C:** Costs A plus a check of the post's kind · Every new kind of post needs a rule.

## Answer

**A.** Yes, once a day, for any post or reply he writes, confirmed by the server from the post; deleting the post later does not uncheck it.

Proposed by sfcsmithc-afk in [answer 228](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/228). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: "Whether posting checks the Rally Call box" on the Rally screen and the Rally Call box on Today in the Atlas, and the box part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED. A change to Today's boxes is a change to FNS-002 too, made after the answer with prompt P18. It does not decide points (S4b, B2) and does not approve FNS-012.

## Source

The prototype v254 (`submitPost`, the share and "Own it" posts, `seed/tasks.json` `t_comms` on `main`), described here and not decided; review journey J5 in `07-ARCHITECTURE.md`; Q5; the S4b stub (FNS-006) for B2. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 228](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/228), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
