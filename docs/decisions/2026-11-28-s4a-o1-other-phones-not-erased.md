---
kind: decision
decision_id: 2026-11-28-s4a-o1-other-phones-not-erased
title: His files on his other phones are not erased when he deletes his account
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Open item O1 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): when he deletes his account, what happens to his files on his other phones? The default in the draft: they are not erased, they stay closed, and removing the app removes them.

## Answer

"O1: his files on his other phones are not erased. Default accepted."

## Consequences

S4a adds no way to erase a file on a phone he is not holding. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
