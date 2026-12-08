---
kind: decision
decision_id: 2026-12-08-d2-s4a-slices-may-be-built-before-fns-005-is-approved
title: For the overnight run of 2026-12-08 only, the slices of P19 may be built before FNS-005 is approved, as draft pull requests that are never marked ready
status: decided
decided_on: 2026-12-08
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-08
affects: FNS-005, process
supersedes: none
updated: docs/knowledge/WORK.md
---

## Question

Prompt [P19](../reviews/2026-11-10-prototype-to-flutter/prompts/P19-build-s4a.md) builds S4a from the approved contract [FNS-005](../features/sign-in-own-data-sync/requirements.md), and stops at its first step while that contract reads proposed. `AGENTS.md` says high-risk work needs the maintainer's approved contract. May the slices be built before the contract is approved?

## Answer

> D2. For this run only: the slices of P19 may be built before FNS-005 is approved, on part 1's branch, as draft pull requests that are never marked ready. They merge only after I approve FNS-005. If my approval changes what a slice rests on, that slice is redone. This changes no rule for any other work.

## Consequences

In the overnight run of 2026-12-08, P19's check that FNS-005 reads approved is replaced by this decision. The slices are built in P19's order, each on its own branch, stacked on the branch that fixes the known problems (`claude/s4a-known-problems`). Each pull request is a draft whose title starts "NOT APPROVED YET:" and whose first line says it was built before approval and must be checked against the approved contract before it is marked ready. No agent marks one ready.

P19 itself is not changed by this: its "Before you paste" list and its step 0 still say that the contract must read approved, for every later run. Nothing here approves FNS-005, and nothing here lets any other work start before its contract is approved.

## Source

The maintainer's written instructions for the overnight run of 2026-12-08, under "My decisions of 2026-12-08", where this is D2. Recorded by the pull request that fixes FNS-005's known problems, branch `claude/s4a-known-problems`. His merge of that pull request is the approval.
