---
kind: decision
decision_id: 2026-11-24-fns-007-partial-answers
title: If he leaves plan setup partway, are his answers so far kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q7
---

## Question

From the failure section of [FNS-007](../features/plan-setup-and-screening/requirements.md): nothing is a plan until step 5 is confirmed, and a save that fails keeps his answers on screen and starts no plan. If he leaves setup partway, are the answers he gave so far kept for next time, or dropped? Steps 1 to 3 are plan settings (his goal, his week, what he has); step 4 is the health check, whose answers are health-related and stay on the phone (FNS-007). Under every choice below, a red flag he has already answered still stops plan building; how he gets past it is record `2026-11-24-fns-007-item-8-back-after-a-red-flag`.

- **A.** Kept: next time he opens setup he is back at the step he left, with every answer he gave, the health check included.
- **B.** Kept only while the app stays open: once the app is closed, his answers are gone. This is what the prototype v256 does.
- **C.** Dropped: leaving setup clears every answer, and next time he starts again at step 1.
- **D.** Steps 1 to 3 kept, the health check dropped: next time his goal, week and equipment are filled in, and the four questions and the body areas are asked afresh. Claude's pick.

**Why D:** it saves him answering his week and equipment again, while the health check is always answered at the moment a plan is built and no health answer is stored for a plan never made.

**A in full.** He opens setup and lands on the step he left, with his answers in place, the health check included. It costs the partial answers stored in his file and read back, with a restart test on a real file. Later, health answers stored for a plan never made have to be cleared at some point. Safety: a health check he answered weeks ago may build today's plan without being asked again. Privacy: red-flag answers and body areas are stored for a plan he never confirmed, on the phone only, never in a group read, a board, a log line or a sync. No scoring or licence consequence.

**Pros of A:** He picks up where he left off.

**Cons of A:** An old health check may build today's plan without being asked again · Health answers stored for plans never made.

**B in full.** If he closes setup and opens it again while the app is open, his answers are filled in; once the app is closed, or the phone closes it, they are gone, as in the prototype v256. It costs nothing stored: the answers are held in memory only. Later, phones close apps in the background often, so a man who steps away may find his answers gone, and keeping them after all is a storage change. No privacy, safety, scoring or licence consequence: nothing is stored until he confirms.

**Pros of B:** Nothing stored; as the prototype.

**Cons of B:** Phones close apps often, so answers vanish.

**C in full.** Leaving setup clears what he gave, and next time he starts at step 1. It costs nothing stored. Later, a man who leaves at step 5 answers all five steps again. No privacy, safety, scoring or licence consequence: nothing is stored until he confirms.

**Pros of C:** Nothing stored.

**Cons of C:** Leaving at step 5 means answering all five again.

**D in full.** He opens setup with steps 1 to 3 filled in as he left them, and step 4, the four questions and the body areas, empty. It costs steps 1 to 3 stored as a draft in his file, apart from the screening record, with a restart test. Later, two kinds of answer are handled two ways, and every change to setup has to keep them apart. Privacy: only plan settings are stored partway; no health answer is kept for a plan never made. Safety: the health check is always answered when the plan is built. No scoring or licence consequence.

**Pros of D:** Saves re-entering his week and equipment · The health check is always answered fresh; no health answer stored partway.

**Cons of D:** Two kinds of answer handled two ways.

## Answer

Not answered yet.

## Consequences

Whether partial answers are stored is not built until this is answered.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
