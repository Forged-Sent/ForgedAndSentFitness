---
kind: decision
decision_id: 2026-12-05-fuel-first-release
title: What does the Fuel tab hold in the first release?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011
supersedes: none
atlas_item: c-fuel-scope
code: Fuel-Q2
option: D
proposed_by: sfcsmithc-afk
answer_number: 269
updated: FNS-011
---

## Question

The Fuel tab is a titled placeholder. The prototype's Fuel has water, a fasting switch with planned fast days, a food log with search, photo and voice, macro bars, a 7-day chart, and meal ideas shared with the group. Fasting is decided as private, with an "ask the brothers to pray" action, and unscored (Q3); nutrition never appears in group queries and earns no points for eating less (`AGENTS.md`). What does the Fuel tab hold in the first release?

- **A.** Water only: a private daily water total against a goal.
- **B.** Water, and a private "Fasting today" switch that gives no advice about fasting. Claude's pick.
- **C.** B, and a private food log with daily totals; where the numbers for a food come from is the record `2026-12-05-fuel-food-source`.
- **D.** C, with macro bars, copy day and a 7-day chart.

**Why B:** it gives him the two things Q3 and the Hydrate box already point at, all on his phone, in one small slice, and leaves food, the most sensitive part, to be decided on its own.

**A in full.** He sees a water bar with +8, -8 and a typed amount, and his total for the day. It costs one small slice: a table, a migration, the page and tests. Later, fasting and food are added to a page that exists. Privacy: water totals are nutrition and stay on the phone. No safety, scoring or licence consequence.

**Pros of A:** One small slice · Stays on the phone.

**Cons of A:** No fasting or food at first.

**B in full.** He sees A, and a switch that marks today as a fast day for himself. It costs A and a little more: one row per date and its tests. Later, the "ask the brothers to pray" action is added when S4b builds groups (FNS-006, B8). Privacy: a fast is private (Q3) and stays on the phone. Scoring: none. No licence consequence. Safety: the switch says nothing about how to fast. Whether Fuel ever shows text about fasting safely is not asked here; if he wants such text, it becomes a record of its own, because it is health advice.

**Pros of B:** What Q3 and the Hydrate box already point to, all on the phone · Small slice · Leaves food, the most sensitive part, for its own decision.

**Cons of B:** No food log at first.

**C in full.** He sees B, and meals he logs with their calories and macros, adding up for the day. It costs a medium slice more: food tables, entry and edit, totals, export, and tests, plus whatever the food-source record chooses. Later, the food-source, targets and food-mode records have to be answered before it is built. Privacy: a food log is private nutrition data; it stays on the phone and in his export unless the food-source record sends searches out. Scoring: none. Safety: totals invite targets; see the targets record. Licence: none if he types the numbers; a food service brings its own terms.

**Pros of C:** Adds a private food log with daily totals.

**Cons of C:** Medium slice more · Needs the food source, targets and mode records answered first.

**D in full.** He sees C, with bars against his targets, a way to copy an earlier day, and a chart of the last seven days. It costs a slice more than C, and the targets record has to be answered for the bars. Later, every view adds private data to what export and erase must cover. Privacy as C. Scoring: none may come from eating less. Safety: a chart of calories against a target invites eating less; how targets are set is the targets record. Licence as C.

**Pros of D:** The fullest Fuel page.

**Cons of D:** More cost than C · A calories-against-target chart invites eating less.

In every choice, meal ideas shared with the group, photos of meals, voice entry and planned fast days are left for later, each with its own record before it is built.

Open note, 2026-12-07: the maintainer answered "None of these" in [answer 154](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/154). Nothing is decided. The choices above need another look.

What the maintainer wrote, as typed:

```
> None of these. Food tracking is a core part of the
> app, and the pilot is meant to be the full app. Fuel
> in the first release should have everything in D,
> plus:
> - saved meals and recipes
> - photo entry that gives a decent estimate he can
>   correct
> - dictated or typed entry ("two eggs and toast")
>   through the app's AI guide, the same way he'll
>   log workouts
> - barcode scan, if the research shows it's worth it
> - sync with Apple Health and Android Health Connect
>   (Samsung Health through it)
>
> Fasting stays as decided: private, unscored, with
> the pray action. Eating less never earns points, and
> nutrition never shows to the group.
>
> This needs research first: food databases, AI photo
> and voice entry, the health platforms, cost
> (including nonprofit pricing), licences, and what
> leaves the phone. A research run is starting tonight
> and will open its own questions. Until it's back,
> build B now as the first slice; nothing in the
> research changes water or the fast switch. The food
> source, targets and food mode questions stay open
> until the research is done.
```

## Answer

**D.** C, with macro bars, copy day and a 7-day chart.

Proposed by sfcsmithc-afk in [answer 269](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/269). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Fuel tab and the first Fuel slice in the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. Choices C and D also wait on the records `2026-12-05-fuel-food-source` and `2026-12-05-fuel-calorie-targets`.

This record does not decide Today's boxes or whether a fast touches one (record `2026-12-05-fuel-today-boxes`), or where the "ask the brothers to pray" action goes (S4b), and it does not approve FNS-011.

## Source

The Atlas screen `fuel` and its items; Q3, Q5 and Q8 on the Decisions page; `AGENTS.md`; the prototype v254 (`drawFuel`, `drawFast`, `openAdd`, `drawIdeas` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 269](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/269), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
