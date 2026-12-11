---
kind: decision
decision_id: 2026-12-08-d1-fns-005-known-problems-fixed-as-their-picks-say
title: Each known problem K1 to K7 of FNS-005 is fixed as its Pick says; where a pick offers two ways, the one that keeps the check in one place
status: decided
decided_on: 2026-12-08
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-08
affects: FNS-005
supersedes: none
updated: FNS-005, P19, docs/knowledge/WORK.md
---

## Question

[FNS-005](../features/sign-in-own-data-sync/requirements.md), the S4a contract, listed seven known problems, K1 to K7, from its sixth review and from the review of 2026-12-07. Each had a "Pick", Claude's proposed fix, and the page said the contract should not be approved until each was fixed or set aside by the maintainer. How is each of them settled?

## Answer

> D1. Each of K1 to K7 is fixed as its "Pick" says on FNS-005's requirements page. Where a pick offers two ways, take the one that keeps the check in one place, and say which and why.

## Consequences

The three pages of FNS-005 and prompt P19 are changed by the pull request that adds this record, so that each of K1 to K7 is fixed as its pick says, in every place that stated the old behaviour. Each fixed problem moves from "Known problems in this draft" into the review-history table of the requirements page, with what changed.

Two picks offered two ways:

- **K4** offered taking the finish-after-start check out of the rules, or letting the phone send what it stored and record that the clock moved. The first was taken: the rules no longer compare a workout's finish with its start, and the phone checks the whole workout once, before anything is sent. The second would have kept the time check in the rules and added a mark for a moved clock that the phone sets and the rules must trust, so the check would be in two places.
- **K5** offered moving the change of the one-session-per-day key into task 4 or into a task before it. A task before it was taken: the check that refuses a second start on a day then stays in one place, where a workout is started, and is built and tested once before anything can add a second workout to a day. It is the same step as slice 4 of prompt P19.

This record does not approve FNS-005: only the maintainer does that, on the requirements page. A problem found outside K1 to K7 is not fixed by it; it is listed under "Known problems in this draft" with the next number. Where a pick could not be applied without a product choice it does not name, the choice is an open record and that problem stays listed.

## Source

The maintainer's written instructions for the overnight run of 2026-12-08, under "My decisions of 2026-12-08", where this is D1. Recorded by the pull request that applies it, branch `claude/s4a-known-problems`. His merge of that pull request is the approval.
