---
kind: decision
decision_id: 2026-12-06-today-first-orders
title: Does a new man see a list of first steps on Today, and what is on it?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002, from the Codex review of pull request 136
affects: FNS-002
supersedes: none
atlas_item: c-today-orders
code: Today-Q2
option: A
proposed_by: sfcsmithc-afk
answer_number: 235
updated: FNS-002, P05, docs/knowledge/WORK.md
---

## Question

A new man opens the app on Today with nothing to guide him but the boxes (FNS-002, approved). In the prototype, once setup is done, Today shows "First orders" until every step is done: read today's devotional, introduce yourself in Rally, log your first workout or steps, and on his first Sabbath the weigh-in and photos. Plan setup and its health check, which can stop a plan at a red flag, are FNS-007; a day of rest for pain looks like any other day (FNS-008); both are proposed in pull request #109. Rally, steps and the weigh-in each wait on their own records. Does a new man see a list of first steps, and what is on it?

- **A.** From his first day, a short list of first steps that exist in the build (today the devotional and his first workout, shown only when Today would let him start one), each checking itself when done; he can close it. Claude's pick.
- **B.** As the prototype: the devotional, an introduction in Rally, a first workout or steps, and the first Sabbath weigh-in and photos, each added once it exists.
- **C.** No list of first steps.

**Why A:** it points a new man at the two things the app can do for him today, and nothing on it asks him to share or to weigh himself.

**A in full.** He sees "First orders" above Today's boxes with two steps, "Read today's devotional" and "Log your first workout", each opening its place and checking itself. The workout step follows the same rule as Today's Workout box and Train: it is shown only when he could start a workout today, so it is left off on a rest day, while plan setup's health check has stopped his plan (FNS-007, if built) and on a day he marked as rest for pain (FNS-008, if built), with no reason shown in any of these. The list goes when every step it shows is done, or when he closes it. It costs a small slice: the list, its rules, one mark on the phone that it is done or closed, and tests. Later, a step for Rally, steps or a weigh-in joins only by a record of its own. Privacy: nothing kept but the mark; nothing sent. No safety, scoring or licence consequence.

**Pros of A:** Points a new man to what the app can do today · Never asks him to share or weigh himself.

**Cons of A:** Shorter than the prototype's list.

**B in full.** He sees A, with the workout step done by a first workout or a first day of steps, as in the prototype; a step to introduce himself in Rally; and on his first Sabbath a step done by a weigh-in or by photos, either one, as the prototype has it (the prototype also counts photos taken earlier). Each step appears once its part exists. It costs A and a rule per step, each waiting on its own part. Later, the list asks a new man to post to his group and to record his body in his first week. Privacy: the Rally step asks him to share; the weigh-in and photos steps ask for body data, which stays on the phone under Q8. Safety: a body measurement asked of every new man. No scoring or licence consequence.

**Pros of B:** The full prototype welcome.

**Cons of B:** Asks a new man to post to his group and record his body in week one · A rule per step, each waiting on its own part.

**C in full.** He sees what he sees today. It costs nothing. Later, a list added after the first men have joined helps only those who join after it. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** A list added later only helps men who join after it.

## Answer

**A.** From his first day, a short list of first steps that exist in the build (today the devotional and his first workout, shown only when Today would let him start one), each checking itself when done; he can close it.

Proposed by sfcsmithc-afk in [answer 235](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/235). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "First orders" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-orders`.

This record does not decide setup itself (FNS-007), Rally (FNS-012), steps (the steps and health data contract) or the weigh-in (record `2026-12-06-today-weigh-in`), and it does not approve the section.

## Source

FNS-002; FNS-007 and FNS-008 in pull request #109; the prototype v254 (`firstOrders`, `drawFirstOrders` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request 136 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 235](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/235), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
