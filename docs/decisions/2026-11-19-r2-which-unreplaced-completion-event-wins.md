---
kind: decision
decision_id: 2026-11-19-r2-which-unreplaced-completion-event-wins
title: Rule R2 decides which unreplaced completion event wins
status: decided
decided_on: 2026-11-19
decided_by: maintainer
recorded_from: conversation of 2026-11-19
affects: FNS-005
supersedes: none
---

## Question

Which unreplaced completion event wins (was B1)?

## Answer

"Rule R2: longest chain, then event id"

## Consequences

The rule is written out in the [architecture page](../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md), journey J1. Nothing of it is built.

## Source

The table "Decisions this rests on" in [FNS-005](../features/sign-in-own-data-sync/requirements.md) on `main` (at `d99a473`) marks this answer "Decided 2026-11-19", given in conversation that day. The answer above is copied from that table; nothing is added to it. The table adds: "The rule is written out in Architecture, journey J1".
