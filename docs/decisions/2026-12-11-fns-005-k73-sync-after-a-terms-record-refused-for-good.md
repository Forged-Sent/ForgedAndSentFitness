---
kind: decision
decision_id: 2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good
title: Whether sync stays held after his account's terms record is refused for good, until he agrees again
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the maintainer's decision D14 of 2026-12-11 on pull request 168, which asks for this record (known problem K73)
affects: FNS-005
supersedes: none
option: A
proposed_by: Chadillac12
answer_number: 186
---

## Question

When he agrees to a version of the terms while signed in and the server cannot be reached, his account's own file notes that the record is owed, and the sync worker sends nothing of his until the record is made ([FNS-005](../features/sign-in-own-data-sync/design.md), K36). K59 asked what happens when the server refuses that record for good, for any reason but "already there". Its pick was that the refusal takes the note away and the terms page asks him again, so the worker is held only while the server cannot be reached. The change that applied it (the maintainer's decision D13) went further: the refusal puts a mark in his file that his account must agree again, and sync stays held until he does. That is known problem K73. Which should it be?

- **A.** Sync stays held until he agrees again: nothing of his is sent while his account has no recorded agreement, the terms page asks at every start, and his agreement makes the record anew; a second refusal for good keeps the mark and offers "Sign out of this phone". As the pages say now. Claude's pick.
- **B.** K59's pick as written: the refusal takes the note away, the terms page asks him again, and sync is held only while the server cannot be reached, so what he logged is sent though his account's agreement is not recorded.

**Why A:** nothing of his reaches his account while the server holds no agreement from that account, which is what the agreement record is for.

**A in full.** What he sees: after such a refusal, the terms page again at every start until he agrees; his days and workouts wait on the phone meanwhile. Cost: the mark, the held gate and their tests in slice 2, and the gate in slices 6 and 7. Harder later: nothing. Privacy: nothing is sent without his account's agreement on record.

**Pros of A:** Nothing reaches his account without his recorded agreement · Matches what the pages say now.

**Cons of A:** His days and workouts wait on the phone until he agrees again · More to build: the mark, the held gate and their tests.

**B in full.** What he sees: the terms page asks again, but his days and workouts are sent meanwhile. Cost: less: no mark. Harder later: the server can hold his data with no agreement on record for his account. Privacy: data sent before his account's agreement is recorded.

**Pros of B:** Less to build: no mark · His data keeps syncing.

**Cons of B:** The server can hold his data with no agreement on record.

## Answer

**A.** Sync stays held until he agrees again: nothing of his is sent while his account has no recorded agreement, the terms page asks at every start, and his agreement makes the record anew; a second refusal for good keeps the mark and offers "Sign out of this phone". As the pages say now.

The maintainer's own answer, [answer 186](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/186), given on 2026-12-12.

## Consequences

Waits on it: the sync worker's hold after a refused terms record in FNS-005's design, its tests on the tasks page, and P19's slices 2, 6 and 7. Until it is answered the pages describe A, marked proposed, and K73 stays listed under Known problems.

What the page offers after a second refusal is K72's question, answered in its own record (`2026-12-11-fns-005-k72-a-second-terms-record-refused`) the same day; this record settles only that sync stays held (K93). Applied with S4a's slice 2 on 2026-12-16.

## Source

Known problem K73 of FNS-005, found by the fresh review of the change that applied D13, 2026-12-10; asked for as an open record by the maintainer's decision D14 of 2026-12-11; branch `claude/s4a-known-problems` (pull request 168).

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 186](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/186), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
