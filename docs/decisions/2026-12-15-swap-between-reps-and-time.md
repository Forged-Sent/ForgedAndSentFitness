---
kind: decision
decision_id: 2026-12-15-swap-between-reps-and-time
title: When he swaps a lift done for reps for one held for time, what do its sets ask for?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-15, branch claude/workout-swap-this-session
affects: FNS-004
supersedes: none
atlas_item: swap-reps-and-time
---

## Question

A lift he swaps in takes the sets of the lift it replaces: "3 x 8" stays "3 x 8". `seed/alternates.json` also lists a few lifts that are held or done for time in place of one done for reps, such as Wall Sit for Leg Press and Plank for Pallof Press, and the other way round. Nothing in `seed/` says whether a movement is done for reps or for time. So today, on the branch that builds choice A of the record `2026-12-06-workout-swaps`, decided on 2026-12-26, a Wall Sit can ask for "8 reps per set". What should its sets ask for?

- **A.** He is not offered a lift that is counted another way than the one it replaces. Claude's pick.
- **B.** He is offered it, and the sets keep the plan's words, as the prototype does.
- **C.** He is offered it, and its sets ask for a time in place of reps, or reps in place of a time, that the program names for it.

**Why A:** a set that asks for eight reps of a hold tells him nothing he can do, and the seed lists other lifts beside it.

**A in full.** What he sees: the list without the few lifts that do not fit. To build: one more field on each movement in `seed/movements.json`, "reps" or "time", for 218 movements, checked by the maintainer, and one rule in the list. Makes harder later: nothing; the field serves any feature that adds a movement. No privacy, safety, scoring or licence consequence.

**Pros of A:** Every set he sees makes sense · A small rule once the field is there.

**Cons of A:** A field to fill in for 218 movements · A few of the seed's alternates are not offered.

**B in full.** What he sees: "Wall Sit" with "Target: 8 reps per set"; he works out for himself what that means. To build: nothing more. Makes harder later: his log holds "8 reps" of a hold, and "last time" shows it the next time. No privacy, scoring or licence consequence. Safety: a hold with no time named can be held too long.

**Pros of B:** Nothing to build · The seed's whole list.

**Cons of B:** Sets that make no sense · A log that says reps where he held.

**C in full.** What he sees: "Wall Sit" with "Target: 30 sec per set". To build: A's field, and a target for each of those lifts, which nobody has written; the session's row changes what it counts, with tests. Makes harder later: two prescriptions for one place in the plan. No privacy, scoring or licence consequence. Safety: the times have to be chosen by someone who knows the lifts.

**Pros of C:** The seed's whole list, with sets that make sense.

**Cons of C:** The most work · New targets to write and check.

## Answer

Not answered yet.

## Consequences

What waits on it: the list of alternates in "Built after the approval: swap a lift for this session" of FNS-004, which keeps the plan's words until this is answered (choice B's behaviour), and the Atlas item `swap-reps-and-time`.

This record does not decide whether he can swap a lift at all (`2026-12-06-workout-swaps`, decided on 2026-12-26) or which lifts the seed lists.

## Source

Found by the Codex review of branch `claude/workout-swap-this-session` on 2026-12-15.
