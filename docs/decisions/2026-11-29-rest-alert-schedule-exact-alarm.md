---
kind: decision
decision_id: 2026-11-29-rest-alert-schedule-exact-alarm
title: The Android app declares SCHEDULE_EXACT_ALARM so the alert is not late
status: decided
decided_on: 2026-11-29
decided_by: maintainer
recorded_from: conversation of 2026-11-29
affects: FNS-004, ADR-0011
supersedes: none
---

## Question

Without an exact-alarm permission Android delivers the rest alert late (round-2 finding 1 of #106). Does the Android app declare an exact-alarm permission, and which?

## Answer

"The Android app declares SCHEDULE_EXACT_ALARM, so that the alert is not late (round-2 finding 1 of #106)."

## Consequences

The Android manifest declares `SCHEDULE_EXACT_ALARM`. Not decided by this record: the seven "Your call" items in #106, the acceptance of [ADR-0011](../architecture/ADR-0011-rest-alert-notifications.md), which is proposed, and the proposed section of [FNS-004](../features/workout-logging/feature.md) that describes the alert.

## Source

The maintainer's answer in conversation on 2026-11-29, with the session that built [pull request #106](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/106). That pull request's description records it. Quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
