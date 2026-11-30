---
kind: decision
decision_id: 2026-11-28-s4a-o2-workout-logs-sync
title: Workout logs sync in S4a
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005, FNS-004
supersedes: none
---

## Question

Open item O2 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): do workout logs sync in S4a? The draft's default was no: completion events only, with workout logs in a later step.

## Answer

"O2: CHANGED FROM THE DEFAULT. Workout logs sync in S4a."

## Consequences

S4a sends his workout logs to his own path and brings them to his other phones, as it does his completion events. What two phones do when both change the same workout session, and whether rest-timer state travels with a log, are not decided by this record. Nothing about his body syncs. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
