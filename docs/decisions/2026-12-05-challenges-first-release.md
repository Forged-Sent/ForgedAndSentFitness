---
kind: decision
decision_id: 2026-12-05-challenges-first-release
title: Which weekly challenges does the first challenge release have?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-013 (weekly challenges)
affects: FNS-013, FNS-006
supersedes: none
atlas_item: c-challenges-scope
code: Challenges-Q3
option: A
proposed_by: sfcsmithc-afk
answer_number: 223
updated: FNS-013, FNS-006
---

## Question

`seed/` holds three challenge slots a week for 52 weeks (L11): Family (done or not, not ranked), Iron and Endure (ranked against the group). The prototype adds two more slots in its code, Protector and Bold Step; Bold Step is left out until scoring is decided (Q1), and no record covers Protector. Ranking needs S4b's rule set (B2) and the Board. Which challenges does the first challenge release have?

- **A.** Family, Iron and Endure, as `seed/` holds them; until S4b scores, he sees only his own results, and standings appear once it does.
- **B.** Family first, done or not and not ranked; Iron and Endure in a later release, once scoring and proof are in place. Claude's pick.
- **C.** All three, and the results of his group listed, not ranked, until scoring from S4b exists.
- **D.** As B, with Protector written into `seed/` as a fourth slot, done or not and not ranked.

**Why B:** a man can take part from the first release, and nothing ranked ships before the rules that make a ranking fair.

**A in full.** He sees three challenges each week on Train, two of them ranked. It costs the page, attempts, the server deadline, proof as its record says, and standings once S4b scores. Later, everything ranked waits on S4b anyway, so the ranked two may sit with no standings. Privacy: results are seen by his group. Scoring: server only, after S4b. No safety or licence consequence beyond the content's own "scale or skip" line.

**Pros of A:** All three challenges from the start.

**Cons of A:** The two ranked ones may sit with no standings until S4b · Needs proof and the server deadline now.

**B in full.** He sees the week's Family challenge and marks it done. It costs the page and attempts, without proof or standings. Later, Iron and Endure are added with their proof and scoring. Privacy: whether he did it is seen by his group, if S4b shows it. Scoring: Family's points are S4b's (B13 asks whether they are faith points). No safety or licence consequence.

**Pros of B:** Men take part from the first release · Nothing ranked ships before fair scoring rules exist · Cheaper: no proof or standings yet.

**Cons of B:** Only one challenge at first.

**C in full.** He sees three challenges each week, sends results, and sees his group's results listed without a ranking. It costs the page, attempts, the server deadline and proof as its record says, without standings. Later, ranking is switched on when S4b scores, and men may compare results by eye before then. Privacy: results are seen by his group. Scoring: none until S4b. No licence consequence.

**Pros of C:** All three, with his group's results listed.

**Cons of C:** Men compare unranked results by eye before scoring is fair · Needs proof and the server deadline now.

**D in full.** He sees B, and a fourth challenge, Protector ("Stand in the Gap" in the prototype), to mark done. It costs B and writing Protector into `seed/` for every week, which `seed/` does not hold today. Later, a fourth slot in every week to keep. Privacy as B. Safety: its content is new and has to be read for safety like the others. Scoring: none until S4b. Bold Step stays out in every choice (Q1).

**Pros of D:** As B, plus a fourth challenge to mark done.

**Cons of D:** Protector has to be written into seed/ for every week · New content has to be read for safety.

## Answer

**A.** Family, Iron and Endure, as seed/ holds them; until S4b scores, he sees only his own results, and standings appear once it does.

Proposed by sfcsmithc-afk in [answer 223](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/223). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: Train's weekly challenge buttons and the scope of the proposed contract FNS-013 (`docs/features/weekly-challenges/requirements.md`), which marks this BLOCKED. It does not decide points (S4b, B2 and B13) or Bold Step (Q1), and does not approve FNS-013.

## Source

`seed/weekly-challenges.json` on `main` (slots and the scoring marked proposed); Q1, Q2 and L11 on the Decisions page; the prototype v254 (the Protector and Bold Step slots in code, `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; the S4b stub (FNS-006). Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-challenges`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 223](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/223), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
