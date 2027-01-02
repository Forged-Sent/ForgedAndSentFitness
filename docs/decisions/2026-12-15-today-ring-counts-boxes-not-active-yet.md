---
kind: decision
decision_id: 2026-12-15-today-ring-counts-boxes-not-active-yet
title: While five of Today's boxes are not active yet, what does the ring count?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-15, branch claude/today-mission-complete, clarified after the 2026-12-26 decision on full days
affects: FNS-002
supersedes: none
atlas_item: today-ring-not-active
---

## Question

Today lists seven program boxes. Two can be checked on a lifting day, the devotional and the workout. The other five say "Not active yet". The ring counts all seven program boxes on a lifting day and leaves out Workout on a rest day.

All examples below assume no named personal habits unless stated otherwise. Under [Today-Q9 A](2026-12-06-today-your-two-habits.md), each named habit adds one to the personal ring total and each checked habit adds one to the completed count. This stays the same in all three choices. Personal habits have no effect on whether the app marks a full day.

On a lifting day without named habits the current maximum is "2/7". Record `2026-12-06-today-mission-complete` (choice A, decided on 2026-12-26) was written as if the ring counted only the boxes that are active, and marks a full day when every active box is checked. Built as it says, Today says "Every box checked today." beside a ring that reads "2/7". While some boxes are not active yet, what does the ring count?

- **A.** Count active program boxes and named habits. Checking both active boxes gives "2/2" without habits. With two named habits the ring reads "2/4" until he also checks them, then "4/4". Claude's pick.
- **B.** Keep all seven program boxes on a lifting day, plus named habits. Mark a full day when every active program box is checked.
- **C.** Keep the same count as B, including named habits. Wait until all seven program boxes are active before marking a day full.

**Why A:** the ring would stop showing five unavailable program boxes as undone. If he has unchecked personal habits, the app could still mark his program day full before the ring fills.

**A in full.** What he sees: "0/2" on a lifting day and "0/1" on a rest day, with Spirit, Body and Brotherhood counted the same way; a group with no active box reads "0 of 0" or is left out. To build: one rule in the counts, their tests, and the golden images of Today remade. Makes harder later: each box that becomes active moves the total, so a man's ring grows over the pilot. It changes the approved Today (FNS-002), which shows seven. No privacy, safety, scoring or licence consequence.

**Pros of A:** He can fill the ring by completing his active program boxes and named habits.

**Cons of A:** Changes the approved ring and its pictures · The total grows as boxes become active.

**B in full.** What he sees: the ring as it is, at most "2/7" on a lifting day without named habits or "4/9" with two, and on a full day "Every box checked today." under the boxes, with the dialog once. To build: nothing more; the app does this now. Makes harder later: nothing. No privacy, safety, scoring or licence consequence.

**Pros of B:** Nothing approved changes · Already built this way.

**Cons of B:** The day is called full beside a ring that is mostly empty.

**C in full.** What he sees: the ring as it is, and nothing marks a full day for now. To build: the rule waits for the last box. Makes harder later: the dialog cannot be seen by anyone in the pilot. No privacy, safety, scoring or licence consequence.

**Pros of C:** The ring and the mark never disagree.

**Cons of C:** No full day until every box is built.

## Answer

Not answered yet.

## Consequences

What waits on it: how the full-day line reads beside the ring, in "A full day" of FNS-002, and the Atlas item `today-ring-not-active`.

A and B keep the existing [full-day decision](2026-12-06-today-mission-complete.md). Choosing C would amend it for the pilot by delaying the full-day treatment until all seven program boxes are active. This question remains open. It does not decide which boxes become active.

## Source

Found on 2026-12-15 while building choice A of record `2026-12-06-today-mission-complete` ahead of its answer: `TodayView.total` in `mobile/lib/src/features/today/presentation/today_view_model.dart` counts every box on the list, and FNS-002 was approved with that ring.
