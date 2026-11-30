---
kind: decision
decision_id: 2026-11-28-s4a-h2-request-id-on-every-deletion-request
title: Every account deletion request carries a request id made on the phone
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Known problem H2 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): a retry of an account deletion can be refused while the first request is still on its way, and the phone drops its erase record on that refusal.

## Answer

"H2: accept the proposed fix (a request id made on the phone on every request, recorded with the marker; a retry is answered by that id; a refusal is final only for the id it was given to)."

## Consequences

The deletion request and its marker gain a request id. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
