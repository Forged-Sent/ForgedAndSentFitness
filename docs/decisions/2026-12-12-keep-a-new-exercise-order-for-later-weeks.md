---
kind: decision
decision_id: 2026-12-12-keep-a-new-exercise-order-for-later-weeks
title: Can he keep a new order of a workout's exercises for the same workout in later weeks, and when?
status: open
decided_on:
decided_by: maintainer
recorded_from: the maintainer's note with answer 192 to record 2026-12-05-reorder-exercises, written as an open record by the overnight run of 2026-12-12
affects: FNS-007, FNS-004, FNS-005
supersedes: none
atlas_item: reorder-later-weeks
---

## Question

When he moves the exercises of a workout into another order, can he keep that order for the same workout in later weeks, and when is that built?

Already decided: a new order holds for that session only, and the two lifts of a superset move together as one block; next week the plan's order comes back (record `2026-12-05-reorder-exercises`, decided 2026-12-12, choice A). With that answer the maintainer wrote a note, kept here as he typed it:

```
> I think adding the option to update the workout for future workouts should be added as well
```

That is what choice C of that record was, and that record did not decide it. Today a plan holds the program, his equipment, his rest day, his lifting days, the fourth day and the start day, and nothing about the order of a day's exercises. The program repeats a lifting day's exercises for the four weeks of its block (the Forged program has 13 blocks), and changes them in the next block. Plan setup, where a lasting change to his plan belongs, is the proposed contract FNS-007, not approved and not built. His plan syncs to his account once S4a is built (record `2026-11-30-s4a-w3-workout-plan-sync`, decided 2026-12-07).

- **A.** After plan setup is built: once he has moved the exercises, he can choose to keep that order, and the same workout opens in his order in later weeks. Until then a new order holds for that session only. Claude's pick.
- **B.** Built now, kept on the phone apart from his plan: he can keep an order before plan setup exists, and it stays on this phone.
- **C.** Never: a new order holds for that session only, for good. The program's order is the coach's order.

**Why A:** it gives him what his note asks for in his plan, where plan setup and the plan's sync will already be, so it needs no second place to keep a plan and no database change of its own.

**A in full.** After he moves the exercises of a workout he is offered "Keep this order for later weeks". If he takes it, each later day that has the same exercises opens in his order, before he starts it and once he has; a day with other exercises, as in the next block, opens in the program's order. A superset still moves as one block. He can put the program's order back. It costs a small part of plan setup's build: his plan keeps an order for each workout he changed, added in the same database change that adds plan setup's other settings, with tests that close and reopen. Because his plan syncs as one document (W3), the kept order travels with it once S4a is built, which adds one field to the plan that FNS-005 sends. It waits on FNS-007's approval and build; until then he gets the session-only order already decided. Later, the program's own order and his differ for good on the days he kept. Safety: a kept order can put a heavy lift last every week, when he is tired, where the program puts it first; a session-only order does that once. No privacy, scoring or licence consequence: the order is plan data, never in a group read.

**Pros of A:** He gets what he asked for · It lives in his plan and syncs with it · No second place to keep a plan.

**Cons of A:** Waits on plan setup (FNS-007) · Adds a field to the plan S4a sends · A heavy lift can stay last every week.

**B in full.** The same offer and the same result on later days, but built before plan setup. It costs more than A now: a new table in his database file, which is a schema change. Main is at schema version 4 and the S4a stack holds versions 5 and 6 on other branches, so where the new version goes has to be settled first. Later, when plan setup is built, the kept orders are a second store of plan settings, to be moved into his plan or kept beside it. Once S4a is built they stay on this phone and do not reach his other phones unless FNS-005's plan document is changed to carry them. The same safety point as A. No privacy, scoring or licence consequence.

**Pros of B:** He gets it sooner, before plan setup.

**Cons of B:** A schema change now, while S4a holds the next versions · A second store of plan settings · Does not follow him to another phone unless S4a changes.

**C in full.** Nothing more is built. Every workout opens in the program's order, and a new order lasts for the day he made it. It costs nothing. Later, nothing to undo; if he still wants it, it can be asked again. No privacy, safety, scoring or licence consequence beyond what is already decided.

**Pros of C:** Costs nothing · The program's order stays the order.

**Cons of C:** He does not get what his note asks for · He moves the same exercises again each week.

## Answer

Not answered yet.

## Consequences

What waits on it: the Atlas item `reorder-later-weeks`, on the workout page. FNS-007 names this record as open. Under A, FNS-007 (plan setup) gains a section for it, and FNS-005 one field in the plan it sends. Under B, FNS-004 (the workout page) gains a section for it, and nothing is sent: the kept orders stay on the phone unless FNS-005's plan document is changed to carry them, which would be a question of its own.

Nothing built waits on it. The session-only order of record `2026-12-05-reorder-exercises` is built on branch `claude/reorder-exercises-this-session`, and is the same under every choice here.

This record does not decide anything about skipping, swapping or adding an exercise, or a plan editor beyond the order of a day's exercises.

## Source

The maintainer's note with answer 192 to record `2026-12-05-reorder-exercises`, given on 2026-12-12 and quoted in that record. Written as an open record (decision D1 of 2026-12-05) by the overnight run of 2026-12-12, on branch `claude/reorder-exercises-this-session`, which applies and builds that record. The program's blocks were counted in `seed/workouts.json` on that branch.
