---
kind: decision
decision_id: 2026-11-28-rest-timer-scheduled-local-notification
title: The rest timer alerts with a scheduled local notification
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-004, ADR-0011
supersedes: none
---

## Question

How does the rest timer alert him at zero, also when the phone is locked or the app is in the background? (Board row "The rest timer alerts at zero, also when the phone is locked".)

## Answer

"Rest timer: a scheduled local notification, with a notification permission and one new dependency."

## Consequences

The app asks for one notification permission and takes one new dependency for the alert; [pull request #106](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/106) builds it. This record only records the decision. Not decided by this record: the seven "Your call" items in #106, the acceptance of [ADR-0011](../architecture/ADR-0011-rest-alert-notifications.md), which is proposed, and the proposed section of [FNS-004](../features/workout-logging/feature.md) that describes the alert.

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record. The work itself is [pull request #106](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/106).
