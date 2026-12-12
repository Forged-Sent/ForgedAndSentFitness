---
kind: decision
decision_id: 2026-11-30-s4a-w2-rest-timer-state-sync
title: Does a workout's rest-timer state sync to his other phones?
status: decided
decided_on: 2026-12-07
decided_by: maintainer
recorded_from: S4a contract revision of 2026-11-30
affects: FNS-005, FNS-004, ADR-0011
supersedes: none
option: A
proposed_by: Chadillac12
answer_number: 146
updated: FNS-004, FNS-005, docs/knowledge/WORK.md
---

## Question

Each exercise row stores when its running rest timer reaches zero and the seconds left on a paused one. The rest alert keeper merged with pull request #106 sets a phone alert for every running rest it finds in the store, for every unfinished workout of the owner. If synced workout logs carried a running rest to his other phone, that phone could alert him as well. Does rest-timer state sync at all?

The options, with what each costs, are on the [S4a requirements page](../features/sign-in-own-data-sync/requirements.md#w2-does-rest-timer-state-sync-at-all):

- **A.** It never leaves the phone. A phone alerts only for a rest started on it. Claude's pick.
- **B.** It syncs, and only the phone that started the rest alerts.
- **C.** It syncs, and every phone that holds it alerts.

## Answer

**A.** It never leaves the phone. A phone alerts only for a rest started on it.

The maintainer's own answer, [answer 146](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/146), given on 2026-12-07.

His note, as typed:

```
> Seems unnecessary to try and sync between two phones (or an iphoe & iPad) would need to create a heartbeat between the two at a minimum, small reward for substantial work
```

## Consequences

Until it is answered, the S4a contract is written for option A: the rules refuse a rest timer's running end and paused seconds in any workout document. With record `2026-11-30-s4a-w1-two-phones-change-one-workout` answered as option A, no running rest can travel anyway, because finishing a workout clears it. This record does not decide anything about ADR-0011, its "Your call" items or the alert section of FNS-004, which stay proposed.

## Source

Raised in the revision of the S4a contract (FNS-005) on 2026-11-30, branch `claude/s4a-contract-revision`. The maintainer's instructions for that revision asked whether rest-timer state syncs, for options and a pick, and for an open record. The keeper is `mobile/lib/src/features/workout/application/rest_alert_keeper.dart` on `main` at `d99a473`.

Recorded on 2026-12-07 by the workflow `decision-record.yml` from [answer 146](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/146), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
