---
kind: decision
decision_id: 2026-12-10-d10-fns-005-k46-a-accepted-limit-and-m3-a
title: FNS-005's K46 is answered A and kept as an accepted limit; M3 is answered A
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-10 on pull request 168
affects: FNS-005
supersedes: none
option: note
updated: FNS-005, P19
---

## Question

Two open records of [FNS-005](../features/sign-in-own-data-sync/requirements.md), written on the maintainer's decision D9 of 2026-12-10 (record `2026-12-10-d9-fns-005-k45-a-and-open-records-for-k46-and-m3`), waited on him. K46's, `2026-12-10-fns-005-k46-time-checks-before-a-join`: whether a second phone's deletion request that joins a deletion under way must pass step 0's time checks first. M3's, `2026-12-10-fns-005-m3-a-deletion-waiting-at-the-start` (known problem K58): what the phone does at a start while its account deletion is still waiting for the server's answer.

## Answer

> K46: A, kept as an accepted limit. The time checks come first, and a second phone that is refused tells him to check the phone's date and time and keeps his file closed. M3: A, as the record says. This comment is the decision, recorded as D10.

## Consequences

- **K46**: choice A of its record, kept as an accepted limit. Step 0 runs the time checks before the join, so a second phone whose id holds no decision and is out of its time window is refused even while a deletion is under way (K64); it tells him to check the phone's date and time, erases nothing and keeps his file closed. K46 moves from Known problems to Accepted limits on the requirements page, with what it allows, why (this decision) and the test that pins it (task 10's join test at the boundary); K12's entry there names it.
- **M3**: choice A of its record. At a start with a waiting erase record and no answer, his file stays closed and the sync worker does not run; before every other screen, the terms page included, the app shows "Your account is being deleted. This phone is waiting for the server's answer." with "Try again"; "recorded" naming the id runs the erase; a definite refusal removes the record and the app opens as usual, unless its answer says a deletion is under way (K46, K63, K84). The design's start steps, "The page", the sync worker's start, the tests on the tasks page and P19's slice 10 say so; K58 moves to the review history as fixed.
- Nothing here approves FNS-005: its `status` and `approved_by` are unchanged. The other known problems still listed are not touched by this decision.

## Source

The maintainer's comment of 2026-12-10 on pull request 168, quoted whole above. Recorded by that pull request, branch `claude/s4a-known-problems`. His merge of that pull request approves this record; it does not approve FNS-005.
