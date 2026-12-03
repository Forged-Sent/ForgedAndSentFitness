---
kind: decision
decision_id: 2026-11-28-s4a-o5-terms-placeholder
title: S4a builds the terms checkbox with placeholder text, in the emulator only
status: decided
decided_on: 2026-11-28
decided_by: maintainer
recorded_from: conversation of 2026-11-28
affects: FNS-005
supersedes: none
---

## Question

Open item O5 of [FNS-005](../features/sign-in-own-data-sync/requirements.md): which terms text and version the 18+ checkbox shows. The text is parked with S4b, and S4a still has to show something.

## Answer

"O5: default accepted (checkbox built, placeholder text, emulator only)."

## Consequences

S4a records a version and the server's time, shows a marked placeholder, and runs in the emulator only, so no real man agrees to a placeholder. S4a cannot go to real users until the text is decided. The contract text is changed to match by the pull request that revises FNS-005 (branch `claude/s4a-contract-revision`).

## Source

The maintainer's answer in conversation on 2026-11-28, quoted from his written instructions of 2026-11-29 for the pull request that adds this record.
