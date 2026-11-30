---
kind: decision
decision_id: 2026-11-24-fns-008-scoring-rest-for-pain
title: Does a rest day for pain, or a workout ended by Stop Pain, count for or against anything scored?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008, FNS-006
supersedes: none
---

## Question

From the privacy section of [FNS-008](../features/session-check-in-and-pain/requirements.md): does a day marked as rest for pain, or a workout ended by Stop Pain, count for or against anything scored? In the Flutter app this includes whether ending a workout by Stop Pain finishes it and checks the Workout box. Nothing is assumed.

## Answer

Not answered yet.

## Consequences

How the rest screen's "mark today as rest" and Stop Pain's "end the workout here" touch the day's boxes is not built until this is answered. Scoring itself belongs to S4b (FNS-006).

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record.
