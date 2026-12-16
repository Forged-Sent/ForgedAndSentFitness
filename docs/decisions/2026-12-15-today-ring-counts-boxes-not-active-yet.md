---
kind: decision
decision_id: 2026-12-15-today-ring-counts-boxes-not-active-yet
title: While five of Today's boxes are not active yet, what does the ring count?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-15, branch claude/today-mission-complete
affects: FNS-002
supersedes: none
atlas_item: today-ring-not-active
---

## Question

Today lists seven boxes. Two can be checked, the devotional and the workout; the other five say "Not active yet". The ring and the tally count all seven, less the Workout box on a rest day, so the best a man can reach today is "2/7". The open record `2026-12-06-today-mission-complete` was written as if the ring counted only the boxes that are active, and its choice A marks a full day when every active box is checked. Built as that choice says, Today then says the day is full beside a ring that reads "2/7". While some boxes are not active yet, what does the ring count?

- **A.** The ring counts only the boxes he can check that day, so a full day reads "2/2". Claude's pick.
- **B.** The ring goes on counting all seven, and a full day is still marked when every active box is checked.
- **C.** The ring goes on counting all seven, and no day is marked full until all seven are active.

**Why A:** the ring and the words under it then say the same thing, and he is never shown five boxes he cannot do as undone.

**A in full.** What he sees: "0/2" on a lifting day and "0/1" on a rest day, with Spirit, Body and Brotherhood counted the same way; a group with no active box reads "0 of 0" or is left out. To build: one rule in the counts, their tests, and the golden images of Today remade. Makes harder later: each box that becomes active moves the total, so a man's ring grows over the pilot. It changes the approved Today (FNS-002), which shows seven. No privacy, safety, scoring or licence consequence.

**Pros of A:** The ring and the full-day line agree · He can fill the ring.

**Cons of A:** Changes the approved ring and its pictures · The total grows as boxes become active.

**B in full.** What he sees: the ring as it is, at most "2/7", and on a full day "Every box open today is checked." under the boxes, with the dialog once. To build: nothing more than choice A of the other record. Makes harder later: nothing. No privacy, safety, scoring or licence consequence.

**Pros of B:** Nothing approved changes · Already built this way on the branch.

**Cons of B:** The day is called full beside a ring that is mostly empty.

**C in full.** What he sees: the ring as it is, and nothing marks a full day for now. To build: the rule waits for the last box. Makes harder later: the dialog cannot be seen by anyone in the pilot. No privacy, safety, scoring or licence consequence.

**Pros of C:** The ring and the mark never disagree.

**Cons of C:** No full day until every box is built.

## Answer

Not answered yet.

## Consequences

What waits on it: how the full-day line reads beside the ring, in "Built ahead of a decision: a full day" of FNS-002, and the Atlas item `today-ring-not-active`.

This record does not decide whether a full day is marked at all (`2026-12-06-today-mission-complete`, still open) or which boxes become active.

## Source

Found on 2026-12-15 while building choice A of record `2026-12-06-today-mission-complete` ahead of its answer: `TodayView.total` in `mobile/lib/src/features/today/presentation/today_view_model.dart` counts every box on the list, and FNS-002 was approved with that ring.
