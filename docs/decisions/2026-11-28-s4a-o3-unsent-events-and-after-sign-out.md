---
kind: decision
decision_id: 2026-11-28-s4a-o3-unsent-events-and-after-sign-out
title: At sign-out unsent events are kept and sent at the next sign-in
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Open item O3 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): what happens to events not yet sent when he signs out, and what the app shows after sign-out.

## Answer

"O3: default accepted (warn, keep unsent events, send at next sign-in; after sign-out the phone shows the signed-out profile)."

## Consequences

He is warned how many events are unsent; they stay in his file and are sent at his next sign-in. After sign-out the app shows the phone's signed-out profile. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
