---
kind: decision
decision_id: 2026-11-28-s4a-h3-second-tap-on-no
title: The rule of 2026-11-20 stays, with a second tap on No
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Known problem H3 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): after a "No" to "Are these yours?", nothing made on that signed-out profile can ever reach an account, his own later days included.

## Answer

"H3: keep my rule of 2026-11-20 as written. Add a second tap on "No" that says the days stay on this phone only."

## Consequences

Record `2026-11-20-s4a-declined-profile-never-offered-again` stands unchanged. A "No" now needs a second tap, on a step that says the days stay on this phone only. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
