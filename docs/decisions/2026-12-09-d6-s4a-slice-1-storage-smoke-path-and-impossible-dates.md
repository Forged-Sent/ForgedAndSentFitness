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
- **The Storage smoke path.** Slice 1's `storage.rules` lets a signed-in owner read only the one object the app's start-up health check asks for, with the same two conditions as every "Own" row (his session began after the last "Sign out everywhere", and his account is not being deleted). Every other object under his prefix is refused, with a test. Nobody stores, lists or deletes anything in Storage.
- **Impossible dates.** Slice 1's rules refuse a `startDay` or a `localDate` that is not a day of the calendar, such as `2026-02-31`, or 29 February outside a leap year, with a test for each month length and for a leap year.

These are applied by pull request 171, not by the pull request that adds this record. FNS-005's text is not changed by this record: its rules table already refuses "a start day that is not a date", and its row for "all of Storage" is read with the emulator's Storage smoke path as the one exception slice 1 keeps, as the table already keeps one for Firestore's; both smoke paths are removed before any ruleset is used with a cloud project. This record does not approve FNS-005 or slice 1.

## Source

The maintainer's comment of 2026-12-09 on pull request 171, branch `claude/s4a-slice-01-rules`; his instructions for the overnight run of that night name it D6. Recorded by the pull request that fixes FNS-005's known problems, branch `claude/s4a-known-problems`. His merge of that pull request is the approval.
