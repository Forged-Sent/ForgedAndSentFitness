---
kind: decision
decision_id: 2026-11-24-fns-007-item-12-backups-sign-out-export
title: What happens to the screening answers in phone backups, at sign-out and in an export?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007, FNS-005
supersedes: none
---

## Question

Item 12 of [FNS-007](../features/plan-setup-and-screening/requirements.md): the screening answers stay on the phone. What happens to them in the phone's own backup, at sign-out, and in an export? The journal's answers (FNS-003) are not assumed to carry over.

## Answer

Not answered yet.

## Consequences

Until it is answered, nothing is assumed: the screening record is not added to any export, and its handling at sign-out follows whatever the sign-in contract (FNS-005, proposed) does with his file.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record.
