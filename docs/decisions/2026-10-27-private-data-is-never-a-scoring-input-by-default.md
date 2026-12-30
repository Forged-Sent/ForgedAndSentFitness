---
kind: decision
decision_id: 2026-10-27-private-data-is-never-a-scoring-input-by-default
title: Private data never becomes a scoring input by default
status: decided
decided_on: 2026-10-27
decided_by: maintainer
recorded_from: conversation of 2026-12-07, confirming the decision of 2026-10-27 as the instructions for the overnight run of 2026-12-06 restate it
affects: FNS-006
supersedes: none
option: note
---

## Question

May a man's private data count toward a score? The proposed steps and health contract (FNS-021, in the batch pull request #153) listed this rule under "What is already decided", as the maintainer's decision of 2026-10-27 that his instructions for the overnight run of 2026-12-06 restate. No record of it was on `main`, so by `AGENTS.md` it did not yet count as decided.

## Answer

> Private data never becomes a scoring input by default.

Asked in conversation on 2026-12-07 whether this was his rule as written, the maintainer answered: "Yes".

## Consequences

- No score, point or bonus is computed from a man's private data. A later decision of his may make an exception for data it names. One has: record [`2026-12-06-health-scoring`](2026-12-06-health-scoring.md) (decided 2026-12-26) lets the server score his daily step count and Steps check, with a cap.
- This record does not say which data is private. `AGENTS.md` names private prayers, reflections, nutrition, injuries and body measurements, and each contract marks what it keeps as his alone.
- It says nothing about whether private data is shown to his group or synced. Those are asked in their own records.
- S4b's rule set (FNS-006) is bound by it. The proposed steps and health contract (FNS-021), its open question on health scoring (`2026-12-06-health-scoring`) and the Atlas cite this record, from the batch pull request #153.

## Source

The maintainer's decision of 2026-10-27, restated in his written instructions for the overnight run of 2026-12-06, and confirmed by him in conversation on 2026-12-07 when the review of #153 asked for its record. Recorded by the pull request that adds this file; his merge of it is the approval.
