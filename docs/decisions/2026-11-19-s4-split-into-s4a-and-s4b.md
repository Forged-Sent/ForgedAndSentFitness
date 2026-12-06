---
kind: decision
decision_id: 2026-11-19-s4-split-into-s4a-and-s4b
title: S4 is split into S4a and S4b
status: decided
decided_on: 2026-11-19
decided_by: maintainer
recorded_from: conversation of 2026-11-19
affects: FNS-005, FNS-006
supersedes: none
---

## Question

Build step S4: one step, or two?

## Answer

"As above"

## Consequences

S4a is [FNS-005](../features/sign-in-own-data-sync/requirements.md). S4b is [FNS-006](../features/groups-teams-board/requirements.md), a stub until S4a is merged.

## Source

The table "Decisions this rests on" in [FNS-005](../features/sign-in-own-data-sync/requirements.md) on `main` (at `d99a473`) marks this answer "Decided 2026-11-19", given in conversation that day. The answer above is copied from that table; nothing is added to it. "Above" is that page's section "Why there are two halves": "S4a (this contract): sign-in, his own data kept on his account, sign-out, account deletion" and "S4b: groups, teams, scoring, the board".
