---
kind: decision
decision_id: 2026-12-05-fuel-water-goal
title: Does the app give him a daily water goal, or does he set his own?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011, FNS-002
supersedes: none
atlas_item: c-fuel-water
code: Fuel-Q6
---

## Question

Every choice for the first release of Fuel has a water total (record `2026-12-05-fuel-first-release`). The prototype gives every man the same goal, 3 L a day (101 oz), and the Hydrate box checks when he reaches it. A number from the app is general health advice. Does the app give him a goal, or does he set his own?

- **A.** He sets his own goal in Settings; until he does, the bar only counts, and Hydrate does not check by itself. Claude's pick.
- **B.** Every man starts at 3 L a day, as the prototype does, and can change it.
- **C.** No goal at all: the bar only counts what he drinks.

**Why A:** the number is his, the app gives no health advice, and Hydrate still checks once he has chosen one.

**A in full.** He sees a water total and, once he sets one, a goal and a bar. It costs a goal field and its tests. Later, a suggested goal can be added. Privacy: the goal stays on the phone. Safety: the app gives no advice. No scoring or licence consequence; whether Hydrate checks is the record `2026-12-05-fuel-today-boxes`.

**B in full.** He sees a 3 L goal from the first day. It costs the same as A. Later, the app owns a number that does not suit every man (body size, heat, health). Privacy as A. Safety: a fixed amount of water is general advice in the app's voice. No scoring or licence consequence.

**C in full.** He sees only what he drank. It costs less than A. Later, Hydrate has nothing to check against, so it can only be a box he taps. Privacy as A. No safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the water bar of the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED, and, through the boxes record, when Hydrate can check. It does not approve FNS-011.

## Source

The prototype v254 (`WATER_GOAL_OZ` and the water section of `drawFuel` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

### Research

2026-12-07

Apple defines a dietary water quantity. Android records the volume and interval of a drink in a hydration record. Neither measurement supplies a daily goal. In the examined Flutter release, the standalone water route supports both stores, while the Android meal writer ignores its water argument. A proposed design could export each drink once as a separate event and leave the choice of daily goal to this record. No phone test established a round trip. [S109] [S115] [S125] [S225]

For a man who has granted access to only some data, a partial total could still undercount his drinks. The display would need to distinguish his logged amount from whether he has set or met a goal. [S102] [S225]

[Fuel report](../research/2026-12-ai-guide-and-fuel/fuel.md#1-health-platforms) · [T5 on health sync](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
