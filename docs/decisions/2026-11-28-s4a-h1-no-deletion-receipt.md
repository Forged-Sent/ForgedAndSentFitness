---
kind: decision
decision_id: 2026-11-28-s4a-h1-no-deletion-receipt
title: S4a keeps no deletion receipt on the server; the rare case is accepted
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Known problem H1 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): if the server records an account deletion, the answer is lost, and the phone's sign-in has stopped working by the time it asks again, the phone cannot tell, and leaves his file closed instead of erasing it. Accept that rare case, or add a receipt on the server that can be read without a sign-in?

## Answer

"H1: accept the rare case. No server receipt. Revisit before any cloud project."

## Consequences

H1 becomes an accepted limit of S4a, not an open problem. No document outlives the account and nothing is read without a sign-in. It is to be looked at again before any cloud project. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
