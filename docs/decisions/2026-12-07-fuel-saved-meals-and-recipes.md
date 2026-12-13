---
kind: decision
decision_id: 2026-12-07-fuel-saved-meals-and-recipes
title: What can he save to log a usual breakfast or a portion of a recipe again?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-011, FNS-005
supersedes: none
---

## Question

Should he be able to reuse a group of foods, divide a cooked batch into portions, or do both? The merged note requests saved meals and recipes in addition to copy day. A food vendor’s lookup terms may limit which nutrient values Fuel can keep and export. [S001] [S012] [S013]

- **A.** Offer copy day only. Let him edit or remove the copied entries.
- **B.** Let him save a named meal with a usual portion for each food.
- **C.** Let him save a recipe with ingredients, cooked yield and the amount he ate.
- **D.** Offer both a named meal and a portioned recipe, kept in his private diary. Claude's pick.

**Why D:** He can reuse an ordinary breakfast in one step and still record his share of a pot of soup without re-entering its ingredients.

**A in full.** He can repeat yesterday and delete food he did not eat. This needs a copy operation and private dated snapshots suitable for his export. It is the smallest addition but leaves both named favorites and recipe yields for later. A copy should remain editable even if the catalogue changes. [S001] [S005] [S168]

**B in full.** He opens his breakfast, changes today’s toast and saves. The favorite stays available for tomorrow. Build a template editor and copy the selected version into each dated entry. Recipe builders could reuse this editor later, but a mixture without a cooked yield cannot reliably tell him what one bowl contained. Local templates add private rows to export and erase. [S005] [S012] [S179] [S184]

**C in full.** He enters the pot once, then logs a serving or a weighed portion of the batch. Build unit checks, handling for a missing yield and versioned ingredients. This helps with a recurring dish but makes a breakfast of separate foods cumbersome. He can revise next week’s recipe without changing an earlier diary entry. A portion estimate should stay visible as an estimate. [S006] [S133] [S179] [S184]

**D in full.** He can place a portion of his soup recipe in a saved lunch, then change just today’s lunch. Keep the original ingredients, yield, units and version behind each logged portion. Build both editors, prevent circular references and test how a favorite survives editing or deleting a recipe. This adds the most work. A usable release depends on durable storage and export rights for the ingredient data. Sharing recipes or syncing them to a group would need separate authority. [S003] [S005] [S012] [S013] [S179] [S184]

## Answer

Not answered yet.

## Consequences

Reusable meals and recipes in the requested first release wait on this record and the food-source decision. FNS-011 would specify which editors and history are included. FNS-005 would need to account for every selected template and snapshot at export and erasure. No choice grants cloud backup or makes a food or fasting signal available for group scoring. [S001] [S003] [S197] [S198]

## Source

[Fuel entry history and recipe versions](../research/2026-12-ai-guide-and-fuel/fuel.md#5-what-survives-when-a-food-changes) · [T1 · catalogue and storage rights](../research/2026-12-ai-guide-and-fuel/trade-studies/T1-food-data.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
