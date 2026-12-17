---
kind: decision
decision_id: 2026-12-10-d13-fns-005-k44-to-k67-fixed-as-their-picks-say
title: FNS-005's known problems K44, K47 to K57, K59 and K60 to K67 are each fixed as their picks say, K59 beyond its pick (K73)
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-10 on pull request 168
affects: FNS-005
supersedes: none
option: note
updated: FNS-005, P19
---

## Question

After the maintainer's decision D10 of 2026-12-10 (record `2026-12-10-d10-fns-005-k46-a-accepted-limit-and-m3-a`), [FNS-005](../features/sign-in-own-data-sync/requirements.md) still listed known problems K44, K47 to K57 and K59, found by the reviews of the change that fixed K29 to K43 and of applying D9, and K60 to K67, found by the reviews of applying D10. Each has a pick, Claude's proposal. How should they go?

## Answer

> K44, K47 to K57, K59 and K60 to K67: each fixed as its pick says. Where a pick needs a product choice it does not name, write an open record instead. This comment is the decision, recorded as D13.

## Consequences

- Each of K44, K47 to K57, K59 and K60 to K67 is fixed as its pick says, K59 going beyond its pick (below), in FNS-005's three pages, P19 and the records the picks name, in the pull request that adds this record, and moves to the review history. K54's pick named two ways; its first, keep K45's choice A and say so in its record, was taken, since it needs no choice beyond D9's. What the reviews of that change still find is listed on the requirements page with the next K numbers.
- No pick needed a product choice it does not name, so no open record was written for them. K59's fix went beyond its pick (the sync held until he agrees again); that is K73, an open record by the maintainer's decision D14 (`2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`).
- K12, K24 and K46 stay accepted limits. Nothing here approves FNS-005: its `status` and `approved_by` are unchanged.

## Source

The maintainer's comment of 2026-12-10 on pull request 168, quoted whole above. Recorded by that pull request, branch `claude/s4a-known-problems`. His merge of that pull request approves this record; it does not approve FNS-005.
