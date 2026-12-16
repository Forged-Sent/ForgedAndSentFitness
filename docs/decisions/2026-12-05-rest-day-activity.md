---
kind: decision
decision_id: 2026-12-05-rest-day-activity
title: What can he do and log on a rest day, and does it check a box on Today?
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item rest-day-activity
affects: FNS-004, FNS-002, FNS-007, FNS-005
supersedes: none
atlas_item: rest-day-activity
code: Workout-Q5
option: A
proposed_by: Chadillac12
answer_number: 190
updated: FNS-004, FNS-002, FNS-007, docs/knowledge/WORK.md, P07
---

## Question

The maintainer asked on 2026-11-21 that on a rest day a man can do and log something anyway: an optional workout or another activity. Today a rest day (the weekly rest day, or the optional fourth day while it is off) has nothing to start or log, and Today's Workout box reads "Rest day" and is not a to-do, so it does not keep the day from being complete (his decision of 2026-11-21). What is a rest-day activity, and does it check a box?

- **A.** On the optional fourth day while it is off he can still start the workout of that day, and on any rest day he can log his own activity in a few words ("walk, stretch"); neither checks the Workout box, which stays "Rest day". Claude's pick.
- **B.** The same two things, and doing either one checks the Workout box; neither is needed for the day to be complete, which the other boxes decide as today.
- **C.** Only the optional fourth day of his plan: he turns it on in plan setup and it is a workout day like any other; nothing new on a rest day.

**Why A:** it gives him both things he asked for and keeps his rule that a rest day is not a to-do.

**A in full.** On the fourth day while it is off he sees a quiet way to start that day's workout; on any rest day, including the weekly one, a quiet way to write a few words of his own. Today's box still reads "Rest day". It costs a medium change: an activity note stored with its day, a workout on a day the plan marks as rest (the plan has no other session that day, so the store's one session a day holds), and tests. The cost assumes the note stays on the phone, since whether it ever syncs is S4a's question (FNS-005). Privacy: on that assumption only he sees the note, on his phone. Scoring: Today's box is unchanged; points are S4b's and nothing here decides them.

**Pros of A:** Gives him both things he asked for · Keeps his rule that a rest day is not a to-do.

**Cons of A:** Medium change · Whether the note syncs waits on S4a.

**B in full.** He sees the same, and doing either checks the Workout box, which on a rest day is otherwise left out of the day's count. It costs what A costs and a change to Today's rules and their tests. Later, if the boxes are ever shared with the group, which S4b decides, a checked box on a rest day becomes something a man can be seen to have or not have, which pulls against his rule of 2026-11-21. This choice changes Today's box only; the prototype's bonus point for the optional workout is not part of it, and points stay S4b's. Privacy as A.

**Pros of B:** Doing something on a rest day shows on Today.

**Cons of B:** Costs A plus changes to Today's rules · If boxes are ever shared, a rest-day box pulls against his rule of 2026-11-21.

**C in full.** He sees nothing new until plan setup (FNS-007, proposed in pull request #109) lets him turn the fourth day on; then that day's Workout box is a to-do and checks when he finishes, as on any workout day. It costs nothing beyond FNS-007. Later, a man with the fourth day off, and everyone on the weekly rest day, still has nothing to log, which is what he asked to change. Points are S4b's. No privacy, safety or licence consequence.

**Pros of C:** Costs nothing beyond FNS-007.

**Cons of C:** Nothing to log on the weekly rest day, which is what he asked to change · Waits on plan setup being built.

## Answer

**A.** On the optional fourth day while it is off he can still start the workout of that day, and on any rest day he can log his own activity in a few words ("walk, stretch"); neither checks the Workout box, which stays "Rest day".

The maintainer's own answer, [answer 190](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/190), given on 2026-12-12.

## Consequences

What waits on it: the work-board row "An optional or extra activity on a rest day" (no prompt yet) and the Atlas item `rest-day-activity`. Choice B is close to the prototype's optional day (`openOptDay` in v254: "Do the optional workout", "I did my own recovery", "Full rest today", any of which checks the Workout box); that is the prototype's behavior, not a decided rule.

This record does not decide the weekly rest day's Sabbath text, plan setup itself (FNS-007), whether an activity note syncs (FNS-005), or anything about points, which wait on S4b.

## Source

The work-board row "An optional or extra activity on a rest day", which carries the maintainer's ask of 2026-11-21 and the two questions; FNS-004's rest-day rules and the decision of 2026-11-21 that a rest day's box is not a to-do; FNS-002's Today boxes; FNS-007 in pull request #109 ("three training days or three plus an optional fourth"); the prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`). Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `rest-day-activity`.

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 190](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/190), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
