---
kind: decision
decision_id: 2026-12-05-rest-day-activity
title: What can he do and log on a rest day, and does it check a box on Today?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item rest-day-activity
affects: FNS-004, FNS-002, FNS-007
supersedes: none
atlas_item: rest-day-activity
---

## Question

The maintainer asked on 2026-11-21 that on a rest day a man can do and log something anyway: an optional workout or another activity. Today a rest day (the weekly rest day, or the optional fourth day while it is off) has nothing to start or log, and Today's Workout box reads "Rest day" and is not a to-do, so it does not keep the day from being complete (his decision of 2026-11-21). What is a rest-day activity, and does it check a box?

- **A.** On the optional fourth day while it is off he can still start that day's workout, and on any rest day he can log his own activity in a few words ("walk, stretch"); neither checks the Workout box, which stays "Rest day". Claude's pick.
- **B.** The same two things, and either one checks the Workout box, as the prototype's optional day does.
- **C.** Only the plan's optional fourth day: he turns it on in plan setup and it is a workout day like any other; nothing new on a rest day.

**Why A:** it gives him both things he asked for and keeps his rule that a rest day is not a to-do, so nobody is pushed to train on a rest day.

**A in full.** He sees a quiet "Do something anyway" on a rest day: the fourth day's workout when the plan has one, or a few words of his own. Today's box still reads "Rest day". It costs a medium change: an activity note stored with its day, the workout on a day that has none in the plan (the store allows one session a day, which holds), and tests. Later, if S4a syncs his days, whether an activity note travels is a question of its own. Privacy: the note is his, on the phone only. Scoring: nothing is counted, so no point is earned for a rest day.

**B in full.** He sees the same, and doing either checks the Workout box. It costs what A costs and a change to Today's rules and their tests. Later, the box on a rest day becomes something to do, which goes against his rule of 2026-11-21, and "on his honor" notes would check a box the group may one day see. The prototype also gave the optional workout a bonus point; the scoring rules are S4b's and say nothing yet. Privacy as A.

**C in full.** He sees nothing new until plan setup (FNS-007, proposed in pull request #109) lets him turn the fourth day on; then that day is a workout day. It costs nothing beyond FNS-007. Later, a man with the fourth day off, and everyone on the weekly rest day, still has nothing to log, which is what he asked to change. No privacy, safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the work-board row "An optional or extra activity on a rest day" (no prompt yet) and the Atlas item `rest-day-activity`. Choice B is close to the prototype's optional day (`openOptDay` in v254: "Do the optional workout", "I did my own recovery", "Full rest today", any of which checks the Workout box); that is the prototype's behavior, not a decided rule.

This record does not decide the weekly rest day's Sabbath text, plan setup itself (FNS-007), or anything about points, which wait on S4b.

## Source

The work-board row "An optional or extra activity on a rest day", which carries the maintainer's ask of 2026-11-21 and the two questions; FNS-004's rest-day rules and the decision of 2026-11-21 that a rest day's box is not a to-do; FNS-002's Today boxes; FNS-007 in pull request #109 ("three training days or three plus an optional fourth"); the prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`). Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `rest-day-activity`.
