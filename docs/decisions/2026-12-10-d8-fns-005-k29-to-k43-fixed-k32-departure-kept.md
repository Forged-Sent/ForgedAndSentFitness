---
kind: decision
decision_id: 2026-12-10-d8-fns-005-k29-to-k43-fixed-k32-departure-kept
title: FNS-005's known problems K29 to K43 are fixed as their picks say; K11's departure that K32 names is kept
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

The change that fixed K8 to K28 of [FNS-005](../features/sign-in-own-data-sync/requirements.md) (pull request 168, branch `claude/s4a-known-problems`) was reviewed on 2026-12-09: K29 came from its first review, and K30 to K43 from the fresh review of its fix round, which had no third round. Each was listed with a pick, Claude's proposal. Two things were for the maintainer:

- Whether each of K29 to K43 is fixed as its pick says.
- K32: the fix round departed from K11's pick. The pick had the phone stop sending a deletion request id two hours after it made the id, and drop its waiting erase record; the first review found that this drops a record the server may have accepted, so the fix round has the phone keep the record until an answer names its id, or its sign-in stops working. Keep that departure, or have the phone stop as the pick said, with what that drops.

## Answer

> K29 to K43: each fixed as its pick says. K32: keep the departure (the phone keeps a waiting erase record until an answer names its id); this comment is the decision, recorded as D8.

## Consequences

- **K29 to K43, apart from K32,** are to be fixed in FNS-005's three pages and in P19, as their picks say; the pull request that adds this record does that work, and its reviews check it. What changed for each is in the review history on the requirements page.
- **K32**: the phone keeps a waiting erase record until the server answers "recorded" or gives a definite refusal, naming its id; it never drops one on its own clock. That it also gives the record up when its sign-in stops working is not part of this answer: it is the case the maintainer accepted on 2026-11-28 (H1, record `2026-11-28-s4a-h1-no-deletion-receipt`), unchanged. K32's pick also asked to say that an id once refused is refused on every later send, and that the reason can change from its first refusal to "too old": the pages say so.
- Nothing here approves FNS-005: its `status` and `approved_by` are unchanged.

## Source

The maintainer's comment of 2026-12-10 on pull request 168, a reply in its review thread about K32, which he resolved. Recorded by that pull request, branch `claude/s4a-known-problems`. His merge of that pull request approves this record; it does not approve FNS-005.
