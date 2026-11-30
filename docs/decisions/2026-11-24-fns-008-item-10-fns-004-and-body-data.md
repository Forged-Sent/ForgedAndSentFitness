---
kind: decision
decision_id: 2026-11-24-fns-008-item-10-fns-004-and-body-data
title: Is FNS-004 amended so the app may store check-in answers and Stop Pain taps?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008, FNS-004
supersedes: none
---

## Question

Item 10 of [FNS-008](../features/session-check-in-and-pain/requirements.md): the approved workout contract, [FNS-004](../features/workout-logging/feature.md), says "The app stores and asks for nothing about his body". The check-in and pain flow stores check-in answers and Stop Pain taps in the same Flutter app, on the phone only. Is FNS-004 amended for them, in the pull request that builds FNS-008?

## Answer

Not answered yet.

## Consequences

FNS-008 cannot be built in Flutter while FNS-004 says the app stores nothing about his body. The amendment is the maintainer's to approve.

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record.
