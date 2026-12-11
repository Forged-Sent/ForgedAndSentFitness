---
kind: decision
decision_id: 2026-11-24-fns-007-program-change-and-day-count
title: Does changing his program restart the plan's day count?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q8
---

## Question

From the failure section of [FNS-007](../features/plan-setup-and-screening/requirements.md): when he changes an answer later (a new restriction, new equipment, a new red flag), the plan is rebuilt from the answers. If the program itself changes, does the plan's day count start again? Each program runs 365 days in 13 blocks of four weeks, with a peak in week 3 and a lighter week 4, and circuits that progress block by block (`seed/workouts.json`, `seed/workout-meta.json`). Train gives each date the plan day that his plan start puts there (FNS-004). The Flutter app bundles only the Forged program today (FNS-004), so this applies once a second program is bundled.

- **A.** The new program starts at day 1, from the day after his rest day, and Foundation, if he takes it, starts with it. This is what the prototype v256 does. Claude's pick.
- **B.** The day count carries on: he joins the new program at the day he had reached, so week 9 of Forged is followed by week 9 of the new program.
- **C.** He chooses when he changes: start the new program at day 1, or carry on at the day he had reached, with day 1 chosen unless he changes it.

**Why A:** a man who joins a program partway meets its later blocks without the weeks that lead up to them, and starting at day 1 is the easier option the contract asks for when in doubt.

**A in full.** When he confirms a new program, his plan starts again at day 1 on the day after his rest day, and Train shows the new start date. His finished workouts stay in his history. If he takes Foundation, its four weeks start with the new program. It costs a new start day written with the plan, and a test that a changed program restarts and an unchanged one keeps its start. Later, a man who changes programs often never reaches the later blocks of any; the prototype also restarts when only the rest day changes, which this record does not ask. Safety: he starts every new program at its first block. No privacy, scoring or licence consequence: the day count is not a score.

**Pros of A:** He never meets later blocks without the weeks that lead to them · As the prototype.

**Cons of A:** He restarts from day 1.

**B in full.** When he confirms a new program, the day number carries on from where he was. His finished workouts stay in his history. It costs keeping the start day, and a test that the day number carries over. Later, a Foundation already under way keeps its own dates, and switching back and forth lands him at any week of any program. Safety: he meets the new program at its week 9 without the eight weeks that build up to it. No privacy, scoring or licence consequence.

**Pros of B:** Keeps his place in the calendar.

**Cons of B:** He meets week 9 of a new program without its build-up · Switching back and forth lands him anywhere.

**C in full.** When he changes program, the plan step asks whether to start at day 1 or carry on at the day he had reached; day 1 is chosen unless he changes it. It costs one more question on the plan step, and both of A's and B's paths with their tests. Later, two paths to keep working in every change to the plan. Safety: as A, unless he chooses to carry on, then as B. No privacy, scoring or licence consequence.

**Pros of C:** He chooses, with day 1 as the safe default.

**Cons of C:** One more question; both paths to maintain.

## Answer

Not answered yet.

## Consequences

Changing answers later (task 5 of FNS-007) is not built until this is answered.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
