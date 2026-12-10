---
kind: decision
decision_id: 2026-12-09-d5-fns-005-k8-to-k28-fixed-k12-and-k24-accepted
title: Each known problem K8 to K28 of FNS-005 is fixed as its pick says, apart from K12 and K24, which are kept as accepted limits
status: decided
decided_on: 2026-12-09
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-09 on pull request 168
affects: FNS-005
supersedes: none
option: A
updated: FNS-005, P19, docs/knowledge/WORK.md
---

## Question

[FNS-005](../features/sign-in-own-data-sync/requirements.md), the S4a contract, listed 21 known problems, K8 to K28, after its known problems K1 to K7 were fixed on 2026-12-08: two found while those were fixed, and nineteen from the two reviews of that change. Each had a "Pick", Claude's proposed fix. The description of the pull request that fixed K1 to K7 (branch `claude/s4a-known-problems`) offered two ways on:

- **A.** Have them fixed, each as its pick says, then approve. For K12, whose pick offered two ways that differ in what a man sees, say which. Claude's pick.
- **B.** Approve the contract now and set them aside.

## Answer

> Way A. Each of K8 to K28 is fixed as its pick says.
> K12: keep it, as an accepted limit.
> K24: keep the rules as the limit the pick names; no trusted endpoint. Slices are built around it as a listed known problem.

## Consequences

The three pages of FNS-005 and prompt P19 are changed by the pull request that adds this record, so that each of K8 to K28 apart from K12 and K24 is fixed as its pick says, in every place that stated the old behaviour. Each fixed problem moves from "Known problems in this draft" into the review-history table of the requirements page, with what changed. None of the nineteen picks applied offered two ways.

K12 and K24 move to a new section of the requirements page, "Accepted limits", each with what it allows, why it is accepted, and the tests that pin it:

- **K12**: while his account is being deleted, a phone of his whose request carries another id is answered "recorded" and erases its file without a recent sign-in. Kept as the pick's first way describes it.
- **K24**: the rules bound the counts a session names, not the pieces a write holds, so a faulty or altered phone of his can store a finished session with fewer or more pieces than it names, or with a set that names an exercise outside its workout (the limit K23's test names, and F20, found while slice 1 of S4a was built). The rules stay as the rules table has them, and no trusted endpoint writes a workout. The phone that downloads a workout checks what the rules cannot, and slices 7 and 8 are built around it.

The answer calls K24 "a listed known problem"; it is listed under "Accepted limits", beside "Known problems in this draft", so that P19's check for known problems not yet fixed does not stop on it, and so that it is not mistaken for solved.

This record does not approve FNS-005: only the maintainer does that, on the requirements page. A problem found after K28 is not decided by it: it is listed under "Known problems in this draft" with the next number, and is fixed only if the change that applies this record caused it.

## Source

The maintainer's comment of 2026-12-09 on pull request 168, branch `claude/s4a-known-problems`, which applies it; his instructions for the overnight run of that night name it D5. His merge of that pull request approves this record and the changes it makes to FNS-005's text; it does not approve FNS-005, whose `status` and `approved_by` only he changes.
