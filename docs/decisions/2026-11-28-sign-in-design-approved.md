---
kind: decision
decision_id: 2026-11-28-sign-in-design-approved
title: The maintainer approves the sign-in design as written
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Is the [sign-in design](../design/sign-in.md) approved by the maintainer? The page said it was approved by Curtis on 2026-11-01, and the maintainer had said to treat that as not his approval.

## Answer

"Sign-in design (docs/design/sign-in.md): I approve it as written. Apple, Google, or email and password, behind the 18+ terms checkbox. No Face ID or app lock. The security baseline on that page."

## Consequences

The rules FNS-005 takes from the sign-in design are no longer only proposals. His decision of 2026-11-19 on per-device sign-out (record `2026-11-19-s4a-per-device-sign-out-later`) still stands for the Settings screen that page describes. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
