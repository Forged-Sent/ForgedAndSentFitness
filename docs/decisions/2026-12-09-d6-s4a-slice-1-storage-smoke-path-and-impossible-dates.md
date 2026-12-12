---
kind: decision
decision_id: 2026-12-09-d6-s4a-slice-1-storage-smoke-path-and-impossible-dates
title: In S4a's slice 1, K24 is an accepted limit; the Storage smoke path allows only the one path the start-up health check asks; impossible dates are refused
status: decided
decided_on: 2026-12-09
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-09 on pull request 171
affects: FNS-005
supersedes: none
option: note
updated: FNS-005
---

## Question

Slice 1 of S4a, the Firestore and Storage rules of a man's own data and their tests (pull request 171, branch `claude/s4a-slice-01-rules`, a draft built before [FNS-005](../features/sign-in-own-data-sync/requirements.md) is approved), left three things for the maintainer after its fresh review:

- How to read the rule that stops the stack for K24, which that review still rated High: a fault that stops later slices, or a known problem they are built around.
- The Storage smoke path, which the slice's fix round left open to its owner for any object under his own prefix, without the two conditions every "Own" row carries.
- A day that does not exist, such as `2026-02-31`, which the rules accepted as `startDay` or `localDate` because they check the form and the ranges, not the length of the month (F14 in the slice's "What building found").

## Answer

> K24 is accepted as a known limit (see my answer on #168); no trusted endpoint. Fix the Storage smoke path to the one path the health check asks, and refuse impossible dates (F14).

## Consequences

- **K24** is an accepted limit, as the decision D5 of the same day (record `2026-12-09-d5-fns-005-k8-to-k28-fixed-k12-and-k24-accepted`) records it. A review finding that is K24, or the limit K23 names, or F20, does not stop the stack of S4a's slices. The tests that pin it stay.
- **The Storage smoke path** is the one path the app's start-up health check asks for, `developer_smoke/{uid}/__healthcheck_missing__.txt`. FNS-005's rules table gains a row for it in the pull request that adds this record, beside the Firestore smoke path's row; until then its "all of Storage" row denied it.
- **Impossible dates** are refused. FNS-005's negative tests already refuse "a start day that is not a date" (tasks page, under The plan); this answer says a date that does not exist is one. The rules table does not yet say so in its bounds: that is known problem K38.

How slice 1 applies them is not part of the answer. The maintainer's instructions for the overnight run of 2026-12-09 say how, for pull request 171: "the Storage smoke path allows only the one path the start-up health check asks, with the same two conditions as the rest; a test that another object under his prefix is refused. Impossible dates (such as 2026-02-31, and 29 February outside a leap year) are refused for startDay and localDate, with tests for each month length and a leap year." Pull request 171 applies them, and says so. This record does not approve FNS-005 or slice 1.

## Source

The maintainer's comment of 2026-12-09 on pull request 171, branch `claude/s4a-slice-01-rules`; his instructions for the overnight run of that night name it D6. Recorded by the pull request that fixes FNS-005's known problems, branch `claude/s4a-known-problems`. His merge of that pull request approves this record; it does not approve FNS-005 or slice 1.
