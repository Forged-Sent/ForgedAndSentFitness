---
kind: decision
decision_id: 2026-12-10-d9-fns-005-k45-a-and-open-records-for-k46-and-m3
title: FNS-005's K45 is answered with choice A; K46 and M3 are to be written as open records
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-10 on pull request 168
affects: FNS-005
supersedes: none
option: note
updated: FNS-005
---

## Question

The fresh review of the change that fixed K29 to K43 of [FNS-005](../features/sign-in-own-data-sync/requirements.md) (pull request 168) listed K44 to K53. K45 was an open record, `2026-12-10-fns-005-k30-refusal-of-an-id-ahead`: how long the server keeps its refusal of a deletion request id whose time is ahead of the server's. K46, the time checks of step 0 coming before a join, narrows what the maintainer's decision D5 says of K12, and a review asked for it to be an open record. M3 is a finding of the Mac session's review of the same pull request.

## Answer

> K45: A, refuse an id more than five minutes ahead without storing a decision. K46 and M3: write each as an open record in this pull request. This comment is the decision, recorded as D9.

## Consequences

- **K45**: choice A of its record. An id more than five minutes ahead is refused without storing a decision. FNS-005's design, tasks and P19 say so in the pull request that adds this record; K45 moves to the review history.
- **K46 and M3** are each to be written as an open record in that pull request, for the maintainer to answer (M3's in a later commit than K46's, K57): K46's is `2026-12-10-fns-005-k46-time-checks-before-a-join`. M3's is `2026-12-10-fns-005-m3-a-deletion-waiting-at-the-start`.
- Nothing here approves FNS-005: its `status` and `approved_by` are unchanged.

## Source

The maintainer's comment of 2026-12-10 on pull request 168, a reply in its review thread about K46, which he resolved. Recorded by that pull request, branch `claude/s4a-known-problems`. His merge of that pull request approves this record; it does not approve FNS-005.
