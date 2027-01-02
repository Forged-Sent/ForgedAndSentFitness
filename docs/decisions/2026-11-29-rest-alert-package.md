---
kind: decision
decision_id: 2026-11-29-rest-alert-package
title: The rest alert uses flutter_local_notifications 22.3.3 with timezone 0.11.2
status: superseded
decided_on: 2026-11-29
decided_by: maintainer
recorded_from: conversation of 2026-11-29
affects: FNS-004, ADR-0011
supersedes: none
---

## Question

Which package does the rest timer's alert use? (The decision of 2026-11-28 accepted one new dependency and left the package to be proposed.)

## Answer

"The rest alert uses the package flutter_local_notifications 22.3.3, with timezone 0.11.2."

## Consequences

The two packages are pinned at those versions in `mobile/pubspec.yaml`. Not decided by this record: the seven "Your call" items in #106, the acceptance of [ADR-0011](../architecture/ADR-0011-rest-alert-notifications.md), which is proposed, and the proposed section of [FNS-004](../features/workout-logging/feature.md) that describes the alert.

## Source

The maintainer's answer in conversation on 2026-11-29, with the session that built [pull request #106](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/106). That pull request's description records it. Quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
