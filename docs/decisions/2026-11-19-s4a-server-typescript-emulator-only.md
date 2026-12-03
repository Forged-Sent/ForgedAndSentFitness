---
kind: decision
decision_id: 2026-11-19-s4a-server-typescript-emulator-only
title: Server code is TypeScript on the Node version CI uses, in the emulator only
status: decided
decided_on: 2026-11-19
decided_by: maintainer
recorded_from: conversation of 2026-11-19
affects: FNS-005
supersedes: none
---

## Question

Server language and cloud project (was B19).

## Answer

"TypeScript on the Node version CI already uses, in the emulator only. No cloud project"

## Consequences

The two Functions of S4a are written in TypeScript and run in the Firebase emulator. No cloud project is made.

## Source

The table "Decisions this rests on" in [FNS-005](../features/sign-in-own-data-sync/requirements.md) on `main` (at `d99a473`) marks this answer "Decided 2026-11-19", given in conversation that day. The answer above is copied from that table; nothing is added to it. The table marks it "(the earlier draft's default)".
