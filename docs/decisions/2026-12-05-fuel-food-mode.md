---
kind: decision
decision_id: 2026-12-05-fuel-food-mode
title: If Fuel has a food log, may he choose not to count calories, and what does Today show then?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011, FNS-002
supersedes: none
atlas_item: c-fuel-mode
code: Fuel-Q3
---

## Question

The prototype offers three ways to track food: in the app, somewhere else (another app), or not at all ("I don't count calories", which renames the Calories box "Fueled on purpose" and says "If counting has been unhealthy for you before, this is the right call"). This matters only if Fuel has a food log (record `2026-12-05-fuel-first-release`, choices C and D). May he choose not to count, and what does Today show then?

- **A.** No modes: the food log is there to use or to leave, and nothing on Today depends on it. Claude's pick.
- **B.** The three ways of the prototype, chosen in Settings, each changing what the Calories box asks.
- **C.** Two ways: count in the app, or do not count at all, with the Calories box hidden for a man who does not count.
- **D.** He may keep a food diary with portions and meal names while hiding calorie totals, targets and calorie prompts throughout the app.

**Why A:** a man who does not want to count simply does not, and no box asks him to.

**A in full.** He sees the food log as one more part of Fuel, never a requirement. It costs nothing beyond the food log. Later, a mode can be added if Today ever asks about food. Privacy: none beyond the food log's. Safety: nothing nudges him to count. No scoring or licence consequence.

**B in full.** He picks how he tracks, and the Calories box and its words follow. It costs a setting, three behaviors for one box and their tests. Later, every rule about the Calories box has three cases. Privacy: "somewhere else" means he reports a result from another app; nothing is fetched from it. Safety: the prototype words it with care for a man for whom counting has harmed him. No scoring consequence while boxes earn no points.

**C in full.** He chooses to count or not; not counting hides the Calories box. It costs a setting and Today's rules for a hidden box. Later, two cases for every Calories rule. Privacy as A. Safety as B. No scoring or licence consequence.

**D in full.** He can save his usual breakfast and see what he ate without opening a calorie chart. This would add a display preference and tests for the diary, Today, charts and guide responses. Any later summary would also need to honor the preference. Numbers already recorded stay private and available in his own export. Health exchange would need its own permission. Seeing fewer numbers is a preference, with no claim of clinical benefit or effect on scoring. Existing food-data licence conditions still apply. [S003] [S012] [S102] [S169] [S224]

## Answer

Not answered yet.

## Consequences

What waits on it: Settings' food mode and the Calories box, once a food log exists, in the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. It does not approve FNS-011 and does not decide the food log itself.

## Source

The prototype v254 (`FOOD_MODES`, `openFoodModePicker` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

### Research

2026-12-07

Cronometer Pro lets a practitioner hide a client’s diary energy summary and control the targets shown. This is evidence for a display option in a particular product and plan. Its benefit for an individual is NOT VERIFIED. A Fuel setting could govern what he sees independently of whether he records foods. Choosing to track elsewhere would still leave platform read permission to him. [S102] [S169] [S224]

[Fuel report](../research/2026-12-ai-guide-and-fuel/fuel.md#4-how-other-trackers-handle-the-same-meal) · [T5 on health permissions](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
