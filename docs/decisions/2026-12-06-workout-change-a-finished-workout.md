---
kind: decision
decision_id: 2026-12-06-workout-change-a-finished-workout
title: Can he change a workout after he has finished it?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-005
supersedes: none
atlas_item: c-workout-unlock
code: Workout-Q12
option: A
proposed_by: sfcsmithc-afk
answer_number: 247
---

## Question

Finishing locks a workout into a summary, and nothing in a finished workout can be changed, on the screen or in the store (FNS-004, approved). In the prototype the summary has "Unlock to edit": he confirms, changes his sets, and taps "Lock" again, and PRs and points are worked out again when he locks it. The proposed S4a contract (FNS-005) sends a finished workout to his own account, and what happens when two versions of a workout meet is its open record `2026-11-30-s4a-w1-two-phones-change-one-workout`. Can he change a workout after he has finished it?

- **A.** No: a finished workout stays locked, as FNS-004 was approved. Claude's pick.
- **B.** He can unlock it and fix a set until midnight of the day he finished it; after that it is locked for good.
- **C.** As the prototype: he can unlock it on any later day, change it, and lock it again.

**Why A:** a finished workout is what S4a sends and what any later PR or score is worked out from, and a typo in one set is a small price for one version of it.

**A in full.** He sees the summary with no button, as today; a wrong set stays as he logged it. It costs nothing. Later, nothing that reads finished workouts has to handle a second version. No privacy, safety, scoring or licence consequence.

**Pros of A:** One version of each workout for S4a and any score · Costs nothing.

**Cons of A:** A typo in a set stays.

**B in full.** He sees "Fix a set" on the summary on the day he finished, and the summary as it is from midnight on. It costs a medium slice: unlocking in the store (against the approved rule, which changes), locking again, PRs worked out again, and tests including close and reopen and midnight. Later, if S4a has already sent the workout, the fixed one is a second version that its record W1 has to cover, and anything scored from it on the server has to be scored again. No privacy or licence consequence.

**Pros of B:** He can fix a typo the same day.

**Cons of B:** Medium slice against the approved rule · A synced workout gets a second version S4a must handle.

**C in full.** He sees "Unlock to edit" on every finished workout. It costs B and more, since a change can come weeks later. Later, a PR or a score worked out long ago can change, and S4a meets old versions arriving late. Scoring: once points exist, unlocking a past workout is a way to change them, so the server must score what it holds, not what the phone says. No privacy or licence consequence.

**Pros of C:** Edit any time, as the prototype does.

**Cons of C:** Old PRs and scores can change · Unlocking becomes a way to change points.

## Answer

**A.** No: a finished workout stays locked, as FNS-004 was approved.

Proposed by sfcsmithc-afk in [answer 247](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/247). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Unlock to edit" item of the workout page, in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-workout-unlock`. B and C change an approved rule of FNS-004; that change is made after the answer, with prompt P18.

This record does not decide what S4a sends or how two versions meet (FNS-005, W1), or points (S4b), and it does not approve the section.

## Source

FNS-004 ("Nothing in a finished workout can be changed, on the screen or in the store"); FNS-005 and its open record W1; the prototype v254 (the Unlock button in `drawLockedSummary`, `lockWorkout` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 247](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/247), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
