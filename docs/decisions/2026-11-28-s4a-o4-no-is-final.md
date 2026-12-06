---
kind: decision
decision_id: 2026-11-28-s4a-o4-no-is-final
title: A No to Are these yours is final, guarded by the second tap
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Open item O4 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): a "No" cannot be taken back. What if he tapped it by mistake?

## Answer

"O4: a "No" is final, with the second tap from H3 as the guard."

## Consequences

No screen undoes a "No". The second tap of record `2026-11-28-s4a-h3-second-tap-on-no` is the guard against a mistaken tap. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
