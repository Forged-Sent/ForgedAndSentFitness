---
kind: decision
decision_id: 2026-12-06-today-first-orders
title: Does a new man see a list of first steps on Today, and what is on it?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002, from the Codex review of pull request 136
affects: FNS-002
supersedes: none
atlas_item: c-today-orders
---

## Question

A new man opens the app on Today with nothing to guide him but the boxes (FNS-002, approved). In the prototype, once setup is done, Today shows "First orders" until every step is done: read today's devotional, introduce yourself in Rally, log your first workout or steps, and on his first Sabbath the weigh-in and photos. Plan setup and its health check, which can stop a plan at a red flag, are FNS-007; a day of rest for pain looks like any other day (FNS-008); both are proposed in pull request #109. Rally, steps and the weigh-in each wait on their own records. Does a new man see a list of first steps, and what is on it?

- **A.** From his first day, a short list of first steps that exist in the build (today the devotional and, while his plan is not stopped, his first workout), each checking itself when done; he can close it. Claude's pick.
- **B.** As the prototype: the devotional, an introduction in Rally, a first workout or steps, and the first Sabbath weigh-in and photos, each added once it exists.
- **C.** No list of first steps.

**Why A:** it points a new man at the two things the app can do for him today, and nothing on it asks him to share or to weigh himself.

**A in full.** He sees "First orders" above Today's boxes with two steps, "Read today's devotional" and "Log your first workout", each opening its place and checking itself; the workout step is left off while his plan is stopped by the health check (FNS-007, if built), and a rest day for pain changes nothing on the list. The list goes when both are done or when he closes it. It costs a small slice: the list, its rules, one mark on the phone that it is done or closed, and tests. Later, a step for Rally, steps or a weigh-in joins only by a record of its own. Privacy: nothing kept but the mark; nothing sent. No safety, scoring or licence consequence.

**B in full.** He sees A, and steps to introduce himself in Rally and to weigh in and take photos on his first Sabbath, as each part exists. It costs A and a rule per step, each waiting on its own part. Later, the list asks a new man to post to his group and to record his body in his first week. Privacy: the Rally step asks him to share; the weigh-in and photos steps ask for body data, which stays on the phone under Q8. Safety: a body measurement asked of every new man. No scoring or licence consequence.

**C in full.** He sees what he sees today. It costs nothing. Later, a list can be added. No privacy, safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the "First orders" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-orders`.

This record does not decide setup itself (FNS-007), Rally (FNS-012), steps (the steps and health data contract) or the weigh-in (record `2026-12-06-today-weigh-in`), and it does not approve the section.

## Source

FNS-002; FNS-007 and FNS-008 in pull request #109; the prototype v254 (`firstOrders`, `drawFirstOrders` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request 136 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.
