---
kind: decision
decision_id: 2026-12-06-train-move-day
title: Can he move a day's workout to another day of the week?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of Train as a proposed section of FNS-004
affects: FNS-004, FNS-002, FNS-007
supersedes: none
atlas_item: c-train-move
code: Workout-Q8
option: A
proposed_by: sfcsmithc-afk
answer_number: 244
---

## Question

Train shows this week of his plan: each lifting, recovery and rest day falls where his stored plan puts it, and only today's session can be started (FNS-004, approved). In the prototype "Move" on a day trades its session with another day of the same week that is not past, not logged and not his Sabbath, and "Reset week" puts the plan's days back. Choosing his lifting days and rest day for good is plan setup, FNS-007 (proposed in pull request #109). Whether a plan syncs is the S4a open record `2026-11-30-s4a-w3-workout-plan-sync`. Can he move a day's workout to another day of the week?

- **A.** He can trade the sessions of two days of this week, both today or later and with nothing logged, never his weekly rest day; it holds for this week only, and "Reset week" puts the plan back. Claude's pick.
- **B.** No moving: he changes his lifting days in plan setup (FNS-007), and they hold from then on.
- **C.** As A, and he can also move a session into next week.

**Why A:** a man whose Wednesday falls apart can still train this week without touching his plan, and his rest day stays where he put it.

**A in full.** He sees "Move" on a day of this week, a list of the days he can trade with, and "Reset week". It costs a medium slice: a stored list of this week's trades read by the plan schedule, Train, the workout page and Today's Workout box, and tests including close and reopen and the turn of the week. "Reset week" puts back only trades whose two days are both still to come with nothing started on them; a day that is past, started or finished stays as it is, and a change of plan in plan setup clears the trades not yet started, with tests for each. Later, when a trade makes today a rest day, Today's box reads "Rest day" by the rule approved on 2026-11-21, and the day his workout moves to becomes a workout day; FNS-007's plan changes have to clear or keep a trade. Privacy: none; a trade is plan data and follows W3. No scoring or licence consequence; points are S4b's.

**Pros of A:** A missed day can still be trained this week without touching his plan · His rest day stays put.

**Cons of A:** Medium slice read by four places in the app.

**B in full.** He sees no "Move"; a change of days is a change of plan. It costs nothing here. Later, a man who misses one day has no way to make it up that week except to change his plan and change it back. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs nothing here.

**Cons of B:** A missed day can only be made up by changing the plan and back.

**C in full.** He sees A, and next week's days in the list. It costs A and more: a trade across a week means one week has two sessions of one plan day and the other none, which the plan schedule, the program's week numbers and the week strip all have to show. Later, the plan's week can drift from the calendar's. No privacy, safety, scoring or licence consequence.

**Pros of C:** Most flexible.

**Cons of C:** Costs more · The plan's week can drift from the calendar.

## Answer

**A.** He can trade the sessions of two days of this week, both today or later and with nothing logged, never his weekly rest day; it holds for this week only, and "Reset week" puts the plan back.

Proposed by sfcsmithc-afk in [answer 244](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/244). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Move day and reset week" item of Train, in the proposed section "the rest of Train" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-train-move`.

Under A or C, FNS-002's Today follows the traded day for its Workout box (the rest-day rule of 2026-11-21 reads the week as traded), and FNS-007's plan changes clear the trades not yet started; both contracts are brought into line after the answer, with prompt P18.

This record does not decide plan setup (FNS-007), whether a plan syncs (W3), or what a rest day may hold (record `2026-12-05-rest-day-activity`), and it does not approve the section.

## Source

FNS-004 (the plan schedule, "Only today can be started", the rest-day rule of 2026-11-21); FNS-007 in pull request #109; the S4a open record W3; the prototype v254 (`openMoveDay`, `moveDays` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 244](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/244), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
