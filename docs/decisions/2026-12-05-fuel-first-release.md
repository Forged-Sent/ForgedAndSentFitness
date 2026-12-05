---
kind: decision
decision_id: 2026-12-05-fuel-first-release
title: What does the Fuel tab hold in the first release?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011
supersedes: none
atlas_item: c-fuel-scope
---

## Question

The Fuel tab is a titled placeholder. The prototype's Fuel has water, a fasting switch with planned fast days, a food log with search, photo and voice, macro bars, a 7-day chart, and meal ideas shared with the group. Fasting is decided as private, with an "ask the brothers to pray" action, and unscored (Q3); nutrition never appears in group queries and earns no points for eating less (`AGENTS.md`). What does the Fuel tab hold in the first release?

- **A.** Water only: a private daily water total against a goal.
- **B.** Water, and a private "Fasting today" switch that changes no box. Claude's pick.
- **C.** B, and a private food log he fills in himself (a name and the numbers he knows), with daily totals.
- **D.** The whole Fuel of the prototype: B and C, food found by an outside service, photo and voice entry, macro bars, a 7-day chart and meal ideas shared with the group.

**Why B:** it gives him the two things Q3 and the Hydrate box already point at, all on his phone, in one small slice, and leaves food, the most sensitive part, to be decided on its own.

**A in full.** He sees a water bar with +8, -8 and a typed amount, and his total for the day. It costs one small slice: a table, a migration, the page and tests. Later, fasting and food are added to a page that exists. Privacy: water totals are nutrition and stay on the phone. No safety, scoring or licence consequence.

**B in full.** He sees A, and a switch that marks today as a fast day for himself. It costs A and a little more: one row per date and its tests. Later, the "ask the brothers to pray" action is added when S4b builds groups (FNS-006, B8). Privacy: a fast is private (Q3) and stays on the phone. Scoring: none. Safety: a switch says nothing about how to fast; whether Fuel carries any fasting safety text is not decided here.

**C in full.** He sees B, and meals he types in with their calories and macros, adding up for the day. It costs a medium slice more: food tables, entry and edit, totals, and tests. Later, the food records (where numbers come from, and whether the app suggests a target) have to be answered before it is built. Privacy: a food log is the most private data in the app after the journal; it stays on the phone and in his export. Safety: totals invite targets; see the targets record.

**D in full.** He sees what the prototype shows. It costs several slices more, and needs decisions this record does not make: an outside food service (its cost, licence and what is sent), photo and voice entry, and moderation, storage and report and block for shared meal ideas, which wait on S4b and Rally. Later, every part adds private data to export, erase and any future sync. Privacy: what he types for a food search leaves the phone. Scoring: none may come from eating less.

## Answer

Not answered yet.

## Consequences

What waits on it: the Fuel tab and the first Fuel slice in the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. Choices C and D also wait on the records `2026-12-05-fuel-food-source` and `2026-12-05-fuel-calorie-targets`.

This record does not decide Today's boxes (record `2026-12-05-fuel-today-boxes`), the water goal's number, or where the "ask the brothers to pray" action goes (S4b), and it does not approve FNS-011.

## Source

The Atlas screen `fuel` and its items; Q3, Q5 and Q8 on the Decisions page; `AGENTS.md`; the prototype v254 (`drawFuel`, `drawFast`, `openAdd`, `drawIdeas` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.
