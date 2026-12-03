---
kind: decision
decision_id: 2026-11-28-s4a-h4-rework-every-event-naming-an-arrival
title: After a download every event that names a newly arrived id is worked out again
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Known problem H4 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): working out states again after a download looks only at the box the new event belongs to, so an event of another box that was waiting for it can be left provisional when it should be rejected.

## Answer

"H4: accept the proposed fix (also work out again every event that names a newly arrived id, whatever box it belongs to)."

## Consequences

Rule R2 on the phone works out again, after each download, every held event that names a newly arrived id, whatever box it belongs to. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
