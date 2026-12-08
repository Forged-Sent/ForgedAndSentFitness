---
kind: decision
decision_id: 2026-11-30-s4a-w1-two-phones-change-one-workout
title: What happens when two of his phones change the same workout session without seeing each other?
status: decided
decided_on: 2026-12-06
decided_by: maintainer
recorded_from: S4a contract revision of 2026-11-30
affects: FNS-005, FNS-004
supersedes: none
option: A
proposed_by: Chadillac12
answer_number: 143
updated: FNS-004, FNS-005, docs/knowledge/WORK.md
---

## Question

Workout logs sync in S4a (the maintainer's answer of 2026-11-28, record `2026-11-28-s4a-o2-workout-logs-sync`). What happens when two of his phones change the same workout session without seeing each other's changes? Rule R2 is written for completion events, which state a target and name what they replace. A workout's rows are changed in place while it is in progress, and fixed for good once it is finished ([FNS-004](../features/workout-logging/feature.md)).

The options, with what each costs, are on the [S4a requirements page](../features/sign-in-own-data-sync/requirements.md#w1-two-of-his-phones-change-the-same-workout-session-without-seeing-each-other):

- **A.** A workout travels once, when it is finished. Nothing in progress leaves the phone, so no two phones can change one workout. Two workouts of one day, from two phones, are both kept. Claude's pick.
- **B.** One phone owns a workout; the others see it as it goes, read-only.
- **C.** Every change is an event, settled by a rule like R2.

## Answer

**A.** A workout travels once, when it is finished. Nothing in progress leaves the phone, so no two phones can change one workout. Two workouts of one day, from two phones, are both kept.

The maintainer's own answer, [answer 143](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/143), given on 2026-12-06.

## Consequences

Until it is answered, the S4a contract is written for option A and marks every part that depends on it BLOCKED. Its tasks 6 and 7 (workouts on his account, and download) wait on this answer. Option B or C would also need an answer to record `2026-11-30-s4a-w2-rest-timer-state-sync`, because a running rest timer would then travel.

## Source

Raised in the revision of the S4a contract (FNS-005) on 2026-11-30, branch `claude/s4a-contract-revision`. The maintainer's instructions for that revision said this is not decided and asked for options, a pick, and an open record.

Recorded on 2026-12-06 by the workflow `decision-record.yml` from [answer 143](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/143), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
