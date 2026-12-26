---
kind: decision
decision_id: 2026-12-06-health-scoring
title: May his steps, or anything read from his health data, count toward a score?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-006
supersedes: none
atlas_item: c-steps-score
code: Steps-Q1
option: C
proposed_by: sfcsmithc-afk
answer_number: 314
updated: FNS-021, FNS-006, docs/decisions/2026-10-27-private-data-is-never-a-scoring-input-by-default.md
---

## Question

The app computes no score yet; scores will come only from the server (ADR-0007), with S4b's rule set (FNS-006), and point values stay hidden until then (Q5). The maintainer decided on 2026-10-27 that private data never becomes a scoring input by default (record [`2026-10-27-private-data-is-never-a-scoring-input-by-default`](2026-10-27-private-data-is-never-a-scoring-input-by-default.md)). In the prototype the Steps box is worth a point at 10,000 steps (7,000 on his Sabbath), and a step bonus adds a point for each 1,000 steps from 10,000 to 15,000 and half a point for each 1,000 after, with no ceiling and with a typed number accepted; the 2026-11-10 review (R6) recommended a cap and health-sourced counts. May his steps, or anything read from his health data, count toward a score?

- **A.** No: no step count, step goal or anything read from the health store counts toward any score or points; the Steps box counts toward his own ring only. Claude's pick.
- **B.** Once S4b has server scoring, the checked Steps box may count like any other box, from his check alone and never from the number.
- **C.** The box and a step bonus, adapted from the prototype: worked out on the server from the daily count, with a cap S4b sets.

**Why A:** it is the maintainer's own default, and a score from steps would rank men by their bodies and their health on any given week.

**A in full.** He sees the box check and his ring fill; nothing else. It costs nothing more: tests that nothing from FNS-021 reaches the scoring ledger or any server function. Later, S4b's rule set leaves steps out unless a record of its own says otherwise. Privacy: nothing of his health data leaves him for scoring. Safety: nothing pushes a man in pain or ill to walk for points. No licence consequence.

**Pros of A:** The maintainer's own default · Never ranks men by their bodies or health.

**Cons of A:** Walking earns no points.

**B in full.** He sees what A shows; once scoring exists the box earns what S4b's rule set gives a box. It costs S4b a rule for the box and a way to send the check (not the count) to the server. Later, a check is a health-derived fact on the server. Privacy: whether he reached his goal leaves the phone for scoring, an exception to the 2026-10-27 default that this choice would make. A score his group sees shows whether he walked, so B can be built only if record `2026-12-06-health-who-sees` allows at least the check (its B); with its A, B is not built. Safety: a point for walking, which a sick man misses. Scoring: from his own word, as the box is his tap or his phone's count; it cannot be checked. Licence and store review: a check made from a count read from the health store may be used for a score others see only if the store's rules allow it, which the pull request that builds it checks.

**Pros of B:** The box counts like any other, from the check alone.

**Cons of B:** A health-derived fact goes to the server, against the 2026-10-27 default.

**C in full.** He sees points for steps and a bonus that grows with every thousand. It is an adaptation, not the prototype: the prototype works the bonus out on the phone and has no ceiling (R6); here the server works it out, with a cap S4b sets. It costs B and a daily count on the server, a cap, and rules for a typed number. It can be built only if record `2026-12-06-health-who-sees` allows the count (its C), since standings can show it, and only with a goal that is a number (record `2026-12-06-steps-goal`, A or B): with a tap and no number there is nothing to score. The server receives the count and the check as two fields, and works out nothing about him that the visibility record does not allow. Later, the board rewards the men who walk most, and a typed number can be anything up to the cap. Privacy: his daily step count leaves the phone, an exception to Q8's rule for body data and to the 2026-10-27 default, and standings can show it. Safety: as B, and stronger. Scoring: a typed count makes it a matter of honesty. Licence and store review: as B, and stricter, since the count itself is used.

**Pros of C:** Rewards walking more, as the prototype does.

**Cons of C:** Ranks men by health · Needs a daily count on the server and a cap.

## Answer

**C.** The box and a step bonus, adapted from the prototype: worked out on the server from the daily count, with a cap S4b sets.

Proposed by sfcsmithc-afk in [answer 314](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/314). Accepted by the maintainer on 2026-12-26.

The note sfcsmithc-afk wrote with it, as typed:

```
> I can understand the "injury" issue but those are exceptions not the norm. We have to hold a standard without allowing for excuses to get in the way and to keep men accountable. If we don't then they will never improve and it will continue a cycle of excuses.
```

## Consequences

What waits on it: the scoring rules of the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED; S4b's rule set (FNS-006, B2); and the Atlas item `c-steps-score`.

This record does not decide anything about scoring other boxes, which S4b does, and it does not approve FNS-021.

## Source

The maintainer's decision of 2026-10-27, record `2026-10-27-private-data-is-never-a-scoring-input-by-default`; ADR-0007 (server scoring ledger); Q5 and Q8 on the Decisions page; review finding R6 (`docs/reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md`); the prototype v254 (`STEPS_GOAL`, `stepBonus`, `openSteps` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 314](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/314), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
