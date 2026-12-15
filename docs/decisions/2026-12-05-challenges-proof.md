---
kind: decision
decision_id: 2026-12-05-challenges-proof
title: Is video proof required for a ranked challenge attempt?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-006
supersedes: none
atlas_item: c-challenges-proof
code: Challenges-Q4
---

## Question

The 2026-11-10 review calls video proof in the first challenge release "the approved direction", citing a reconciliation matrix of 2026-10-27 that is not in this repository and was never carried into a record; nothing on `main` decides it. The prototype says the opposite: "Honor system: proof is optional", with up to five photos or videos. Family is done or not and has no proof in `seed/`. Is video proof required for a ranked attempt (Iron and Endure)?

- **A.** Required: a ranked attempt is sent only with a video.
- **B.** Required to be ranked: an attempt without a video is kept and shown, and is not ranked. Claude's pick.
- **C.** Optional, on his honor, as the prototype does: up to five photos or videos.

**Why B:** every ranked result can be looked at, without shutting out a man with no signal or no one to film him; a recording makes a result checkable, not checked.

**A in full.** He records or picks a video before he can send. It costs a recorder hand-off, upload with limits, storage rules, removal with his account, and the viewer record's rules. Later, a gym with no signal or a man training alone cannot take part that week. Privacy: a video of his body and his home is stored. Safety: none beyond the workout's own. Scoring: every ranked result has a video behind it. Licence: his own video is his, though music playing in the room can be someone else's; the upload terms should say so.

**Pros of A:** Every ranked result has a video.

**Cons of A:** A man with no signal or training alone cannot take part · Stores videos of his body and home.

**B in full.** He can send with or without a video; with one he is ranked. It costs what A costs, and a state for an attempt shown but not ranked. Later, two kinds of result in every standing. Privacy as A, for the men who send one. Scoring: only attempts with proof are ranked; what an unranked attempt earns is S4b's. Safety: filming while lifting means setting up a phone or a partner; nobody should film at the cost of safe form. Licence as A.

**Pros of B:** Every ranked result can be checked · No one is shut out: unfilmed attempts still show.

**Cons of B:** Same storage work as A · Two kinds of result in every standing.

**C in full.** He sends a result, and a video if he likes. It costs the least: proof is optional, and the storage work is the same if any video is allowed. Later, rankings rest on trust alone, as the review warns. Privacy as A, for those who send one. Scoring: every result ranked. Safety and licence as B, for the men who send photos or videos.

**Pros of C:** Costs the least · No one is forced to film.

**Cons of C:** Rankings rest on trust alone.

## Answer

Not answered yet.

## Consequences

What waits on it: "Video proof" on the challenges screen in the Atlas, the storage rules, the ranked standings, and the proof part of the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. Who may watch the video is the record `2026-12-05-challenges-proof-viewers`. It does not decide points (S4b) and does not approve FNS-013.

## Source

`docs/reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md` and `02-BUILD-PLAN.md` for the review's direction; `01-DECISIONS.md` for the matrix of 2026-10-27; `seed/weekly-challenges.json` (`"proofRequired": false`); the prototype v254 (`openChalProof`, the proof section of `drawChallengePage`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.
