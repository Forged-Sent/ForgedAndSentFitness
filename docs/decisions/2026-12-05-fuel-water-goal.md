---
kind: decision
decision_id: 2026-12-05-fuel-water-goal
title: Does the app give him a daily water goal, or does he set his own?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011, FNS-002
supersedes: none
atlas_item: c-fuel-water
code: Fuel-Q6
option: B
proposed_by: sfcsmithc-afk
answer_number: 227
updated: FNS-011, FNS-002, P05
---

## Question

Every choice for the first release of Fuel has a water total (record `2026-12-05-fuel-first-release`). The prototype gives every man the same goal, 3 L a day (101 oz), and the Hydrate box checks when he reaches it. A number from the app is general health advice. Does the app give him a goal, or does he set his own?

- **A.** He sets his own goal in Settings; until he does, the bar only counts, and Hydrate does not check by itself. Claude's pick.
- **B.** Every man starts at 3 L a day, as the prototype does, and can change it.
- **C.** No goal at all: the bar only counts what he drinks.

**Why A:** the number is his, the app gives no health advice, and Hydrate still checks once he has chosen one.

**A in full.** He sees a water total and, once he sets one, a goal and a bar. It costs a goal field and its tests. Later, a suggested goal can be added. Privacy: the goal stays on the phone. Safety: the app gives no advice. No scoring or licence consequence; whether Hydrate checks is the record `2026-12-05-fuel-today-boxes`.

**Pros of A:** The number is his; the app gives no health advice · Hydrate can still check once he sets one · A suggested goal can be added later.

**Cons of A:** Until he sets a goal, Hydrate does not check by itself.

**B in full.** He sees a 3 L goal from the first day. It costs the same as A. Later, the app owns a number that does not suit every man (body size, heat, health). Privacy as A. Safety: a fixed amount of water is general advice in the app's voice. No scoring or licence consequence.

**Pros of B:** Works from the first day with no setup.

**Cons of B:** A fixed amount is general health advice in the app's voice · 3 L does not suit every man.

**C in full.** He sees only what he drank. It costs less than A. Later, Hydrate has nothing to check against, so it can only be a box he taps. Privacy as A. No safety, scoring or licence consequence.

**Pros of C:** Cheapest.

**Cons of C:** Hydrate has nothing to check against, so it can only be a tapped box.

## Answer

**B.** Every man starts at 3 L a day, as the prototype does, and can change it.

Proposed by sfcsmithc-afk in [answer 227](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/227). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the water bar of the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED, and, through the boxes record, when Hydrate can check. It does not approve FNS-011.

## Source

The prototype v254 (`WATER_GOAL_OZ` and the water section of `drawFuel` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 227](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/227), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
