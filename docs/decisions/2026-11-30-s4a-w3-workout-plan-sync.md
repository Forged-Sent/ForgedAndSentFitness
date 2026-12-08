---
kind: decision
decision_id: 2026-11-30-s4a-w3-workout-plan-sync
title: Does his workout plan sync to his other phones in S4a?
status: decided
decided_on: 2026-12-07
decided_by: maintainer
recorded_from: S4a contract revision of 2026-11-30
affects: FNS-005, FNS-004
supersedes: none
option: B
proposed_by: Chadillac12
answer_number: 148
updated: FNS-004, FNS-005, docs/knowledge/WORK.md
---

## Question

The answer of 2026-11-28 says workout logs sync in S4a (record `2026-11-28-s4a-o2-workout-logs-sync`). His workout plan (the program, the equipment, the rest day, the lifting days, the fourth day and the start day) is one row on the phone and is not a log of what he did. Does it sync too? Today Train makes a default plan the first time it opens on a phone, and the rest-day rule for the Workout box on Today reads the stored plan.

The options, with what each costs, are on the [S4a requirements page](../features/sign-in-own-data-sync/requirements.md#w3-does-his-workout-plan-sync):

- **A.** Not in S4a. Each phone keeps its own plan, and he sets it again on a second phone. Claude's pick.
- **B.** It syncs as one document he replaces; the change the server receives last wins.

## Answer

**B.** It syncs as one document he replaces; the change the server receives last wins.

The maintainer's own answer, [answer 148](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/148), given on 2026-12-07.

His note, as typed:

```
> The answer of 2026-11-28 says workout logs sync in S4a (record 2026-11-28-s4a-o2-workout-logs-sync).⁠ His workout plan (the program, the equipment, the rest day, the lifting days, the fourth day and the start day) is one row on the phone and is not a log of what he did.⁠ Does it sync too? Today Train makes a default plan the first time it opens on a phone, and the rest-day rule for the Workout box on Today reads the stored plan.⁠
>
> The options, with what each costs, are on the S4a requirements page:⁠
>
> What waits on it. 1 screen waits on this:⁠ Sign-in and security (all of it)
```

## Consequences

Until it is answered, the S4a contract is written for option A: no plan document exists on the server, and the rules refuse one. Under option A his week, and whether Today's Workout box is a rest day, can differ between his phones until he sets the plan on each.

## Source

Found while revising the S4a contract (FNS-005) on 2026-11-30, branch `claude/s4a-contract-revision`, from what the workout tables on `main` at `d99a473` store. The maintainer's instructions for that revision did not name this question. It is recorded here so that it is asked, not assumed.

Recorded on 2026-12-07 by the workflow `decision-record.yml` from [answer 148](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/148), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
