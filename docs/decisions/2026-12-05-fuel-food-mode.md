---
kind: decision
decision_id: 2026-12-05-fuel-food-mode
title: If Fuel has a food log, may he choose not to count calories, and what does Today show then?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011, FNS-002
supersedes: none
atlas_item: c-fuel-mode
code: Fuel-Q3
option: A
proposed_by: sfcsmithc-afk
answer_number: 226
updated: FNS-011, FNS-002, FNS-015, P05
---

## Question

The prototype offers three ways to track food: in the app, somewhere else (another app), or not at all ("I don't count calories", which renames the Calories box "Fueled on purpose" and says "If counting has been unhealthy for you before, this is the right call"). This matters only if Fuel has a food log (record `2026-12-05-fuel-first-release`, choices C and D). May he choose not to count, and what does Today show then?

- **A.** No modes: the food log is there to use or to leave, and nothing on Today depends on it. Claude's pick.
- **B.** The three ways of the prototype, chosen in Settings, each changing what the Calories box asks.
- **C.** Two ways: count in the app, or do not count at all, with the Calories box hidden for a man who does not count.

**Why A:** a man who does not want to count simply does not, and no box asks him to.

**A in full.** He sees the food log as one more part of Fuel, never a requirement. It costs nothing beyond the food log. Later, a mode can be added if Today ever asks about food. Privacy: none beyond the food log's. Safety: nothing nudges him to count. No scoring or licence consequence.

**Pros of A:** Nothing nudges him to count · Costs nothing beyond the food log · A mode can be added later.

**Cons of A:** No way to tell the app how he tracks.

**B in full.** He picks how he tracks, and the Calories box and its words follow. It costs a setting, three behaviors for one box and their tests. Later, every rule about the Calories box has three cases. Privacy: "somewhere else" means he reports a result from another app; nothing is fetched from it. Safety: the prototype words it with care for a man for whom counting has harmed him. No scoring consequence while boxes earn no points.

**Pros of B:** Matches the prototype · Worded with care for a man counting has harmed.

**Cons of B:** Three behaviors for one box, and three cases for every Calories rule.

**C in full.** He chooses to count or not; not counting hides the Calories box. It costs a setting and Today's rules for a hidden box. Later, two cases for every Calories rule. Privacy as A. Safety as B. No scoring or licence consequence.

**Pros of C:** A man who does not count never sees the Calories box.

**Cons of C:** A setting and a hidden-box rule to build · Two cases for every Calories rule.

## Answer

**A.** No modes: the food log is there to use or to leave, and nothing on Today depends on it.

Proposed by sfcsmithc-afk in [answer 226](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/226). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: Settings' food mode and the Calories box, once a food log exists, in the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. It does not approve FNS-011 and does not decide the food log itself.

## Source

The prototype v254 (`FOOD_MODES`, `openFoodModePicker` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 226](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/226), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
