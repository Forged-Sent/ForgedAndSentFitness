---
kind: decision
decision_id: 2026-12-12-change-a-workouts-length
title: May he change how long a workout lasted, when, and within what limits?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-12, from the maintainer's note on his answer to record 2026-12-05-workout-never-finished
affects: FNS-004, FNS-005
supersedes: none
atlas_item: workout-length
option: A
proposed_by: sfcsmithc-afk
answer_number: 258
---

## Question

A workout lasts from Amen to Finish: the clock at the top of the workout page counts from the stored start, and the locked summary says when it was finished (FNS-004). From 2026-12-12 he can finish a workout he left open with "Finish now" on Train's "Workout in progress" card (record `2026-12-05-workout-never-finished`, A), so one started at 6 in the evening and finished from the card the next morning lasts about fifteen hours. A finished workout is locked, on the screen and in the store (FNS-004); whether he may change one after it is finished is the open record `2026-12-06-workout-change-a-finished-workout`. Once S4a is built a workout travels once, when it is finished, as documents that cannot be changed (decided 2026-12-06, W1). With his answer of 2026-12-12 the maintainer asked also that a man may change how long a workout lasted, with limits that make sense, for example that ten sets cannot be done in under some minutes; answer A does not cover it. May he, when, and within what limits?

- **A.** No: a workout lasts from Amen to Finish, as today.
- **B.** Before it is locked: Finish, on the page or from "Finish now", shows how long the workout has lasted, and he may make it shorter, never less than one minute for each set he logged. Claude's pick.
- **C.** At any time, on the locked summary, within the same limits.

**Why B:** it puts the length right where it is most often wrong, a workout finished late, before the workout is locked and sent, so it changes neither the rule that a finished workout is locked nor what S4a sends.

**A in full.** He sees what he sees today: a workout finished the next morning says it lasted all night. It costs nothing. Later, any feature that reads how long his workouts took (none does today) reads lengths that may be hours too long. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · One rule: Amen to Finish.

**Cons of A:** A workout finished late reads hours too long.

**B in full.** When he taps Finish, or "Finish now" on Train, the check before finishing also shows how long the workout has lasted, from Amen to now, and he may make it shorter. The shortest he may choose is one minute for each set he logged (a set with reps or seconds), and at least one minute; the longest is the time from Amen to the tap. The day it counts on does not change: it is still the day he started. What is stored is the moment it ended, the start plus the length he chose, in the column that holds the finish time today, so there is no schema change; the completion event keeps the moment he tapped. The summary then says when it ended. One minute a set is a number in the code; the maintainer may name another. It costs a step in the check before finishing on the workout page, used by "Finish now" too, the store taking a finish time earlier than the tap within those limits, and tests, including close and reopen. Later, the finish time of a workout no longer always says when he tapped Finish, and S4a sends the length he chose. Scoring: nothing counts a workout's length today; if a score ever does, the length is his own entry, within the limits. No privacy, safety or licence consequence.

**Pros of B:** Fixes the length before it is locked and sent · No schema change · Limits keep it believable.

**Cons of B:** One more step when finishing · The finish time is no longer always the tap.

**C in full.** He sees a way to change the length on the locked summary of any finished workout, within B's limits. It costs what B costs, and more: the store must allow one change to a workout it locks today, which waits on the open record `2026-12-06-workout-change-a-finished-workout`, and once S4a is built a workout already sent cannot be changed, so FNS-005's rules and what is sent would have to change for it (W1 decided create-only documents). Later, every reader of a finished workout must allow its length to change after it was read. Scoring as B. No privacy, safety or licence consequence.

**Pros of C:** He can put it right at any time.

**Cons of C:** Changes the rule that a finished workout is locked · Conflicts with what S4a sends once · Waits on another open record.

## Answer

**A.** No: a workout lasts from Amen to Finish, as today.

Proposed by sfcsmithc-afk in [answer 258](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/258). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: any way to change a workout's length, and the step it would add to the check before finishing on the workout page and to "Finish now" on Train. Nothing is built until it is answered; "Finish now" is built without it and finishes a workout at the moment of the tap, as Finish on the workout page does.

It does not decide whether anything else of a finished workout may change (record `2026-12-06-workout-change-a-finished-workout`), or whether he is reminded of a workout left open (record `2026-12-12-reminder-for-a-workout-left-open`).

## Source

The maintainer's note on his answer to record `2026-12-05-workout-never-finished` ([answer 194](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/194)), quoted in that record. Written as an open record by the overnight run of 2026-12-12, branch `claude/workout-finish-or-discard`, which builds answer A. FNS-004, its rules on the clock, Finish and the locked summary; FNS-005 and record `2026-11-30-s4a-w1-two-phones-change-one-workout` on what is sent once a workout is finished.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 258](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/258), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
