---
kind: decision
decision_id: 2026-12-05-fuel-food-source
title: If Fuel has a food log, where do the numbers for a food come from?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011
supersedes: none
atlas_item: c-fuel-food
code: Fuel-Q4
---

## Question

In the prototype a man searches for a food and gets up to six results with calories and macros, "estimated by Claude": what he types is sent to a model, and the numbers can be wrong. There is no food database and no barcode. He can also type a food in himself ("Quick add"). This matters only if the first release, or a later one, has a food log (record `2026-12-05-fuel-first-release`). Where do a food's numbers come from?

- **A.** Only what he types himself: a name, and the calories and macros he knows. Claude's pick.
- **B.** A licensed food database, searched from the app.
- **C.** An estimate from an outside AI service, as the prototype does.
- **D.** AI suggests foods and servings. He checks them, and a food database supplies the numbers.

**Why A:** nothing he eats leaves his phone, nothing needs a licence or a service, and the numbers are his.

**A in full.** He types "chicken and rice, 650, 45 g protein". It costs the entry form and its tests. Later, a search can be added on top without changing what is stored. Privacy: nothing leaves the phone. No safety, scoring or licence consequence; the numbers are as good as his.

**B in full.** He types "chicken breast" and picks from the database's entries with servings. It costs a service and its licence or fee, a network adapter, what to do offline, and tests; the development rules keep the app off cloud services until decided (ADR-0002). Later, the app depends on that service's terms and price. Privacy: what he searches for leaves the phone. Safety: a database's numbers are usually close, and still estimates for a home-cooked meal. Scoring: none. Licence: the database's terms decide what may be stored and shown.

**C in full.** He types anything and gets an estimate. It costs an outside AI service, its cost per search, text that tells him the numbers are estimates and his words leave the phone, and tests. Later, the app depends on the service and its answers can change. Privacy: what he types leaves the phone. Safety: wrong numbers can mislead a man who is counting carefully. Scoring: none. Licence: the service's terms decide what may be sent, stored and shown, and have to be read before it is chosen.

**D in full.** He could say what he ate, change the matched bread or portion and save. Building this takes a catalogue, a matcher, a correction screen and a snapshot of the selected serving. Later, changing suppliers means mapping food IDs while retaining the values in his earlier entries. A local matcher and bundled catalogue can keep his words on the phone. A hosted matcher receives those words. A mistaken match can misstate a meal, and eating less earns no points. The catalogue must permit the proposed storage, reuse and export. [S003] [S005] [S006] [S012] [S095]

## Answer

Not answered yet.

## Consequences

What waits on it: the food log, the macro bars, copy day and the 7-day chart in the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED; none is built unless the first-release record includes food.

This record does not decide whether there is a food log (record `2026-12-05-fuel-first-release`) or targets (record `2026-12-05-fuel-calorie-targets`), and it does not approve FNS-011.

## Source

The prototype v254 (`B.searchFoods`, `runSearch`, Quick add in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; ADR-0002; `AGENTS.md`. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

### Research

2026-12-07

USDA publishes FoodData Central under CC0 and makes bulk files available. A curated local subset could support offline entry with no search sent to a service. fatsecret documents extracting matched foods and servings from text, but its ordinary storage terms allow only specified identifiers to be kept indefinitely. Approval for a lookup would therefore leave a separate question about keeping the nutrient values needed for diary history and recipes. [S005] [S007] [S012] [S095]

[Fuel report](../research/2026-12-ai-guide-and-fuel/fuel.md#5-what-survives-when-a-food-changes) · [T1 on food data](../research/2026-12-ai-guide-and-fuel/trade-studies/T1-food-data.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
