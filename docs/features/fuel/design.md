# Fuel design (proposed)

Design page for [FNS-011](requirements.md). **Proposed, not approved, and not built.** Everything here is a proposal for the implementing pull requests to confirm or change in review. The open questions and their records are on the requirements page.

## Shape

- A Fuel page under `mobile/lib/src/features/fuel/`, with a view, a Riverpod view model and a repository (ADR-0005), as the other features.
- Local data in Drift, in the app's one database file: a water entry per change (date, amount, a client-made id), and a fasting row per date if the first release has fasting. A food entry table only if the food records choose a food log.
- Today reads Fuel's totals through the repository, never through a shared document.
- No Firebase, no network client, no outside service in this feature as proposed. A food database or an AI estimate, if record `2026-12-05-fuel-food-source` chooses one, would be a separate data adapter, added with the amendment the requirements page describes.

## Trust boundaries

- Everything stays on the phone. The repository has no method that sends anything.
- The export (Q8's pattern) reads Fuel's tables like the journal's.
- The logging rules of S2 apply: nothing a man enters is printed, logged or reported.

## What the prototype does that the app should not copy

Observations of v254, not decided behavior:

- **A fast day checks the Calories box by itself, and the Board shows a "Fasting" tag by his name.** Q3 makes fasting private and unscored; a tag others see is the opposite.
- **The Calories box checks when he lands in a calorie window**, 15% under to 10% over when losing fat, and a fast day checks it too. That rewards eating less, which `AGENTS.md` rules out for points, and it is close to it for a box.
- **A protein bonus** (+2 points) is worked out on the phone from his private food totals and written to a document the group reads (`pbonus`), with the fasting flag (`fast`): private nutrition leaking into a shared read, and scoring done on the client.
- **Food search is a model's estimate** ("Results are estimated by Claude"): what he types is sent to a service, and the numbers can be wrong. There is no food database, no barcode and no licence text.
- **A calorie calculator** (age, height, weight, activity; a 1,500 kcal floor with "Talk to your doctor") is health advice in the app's voice. The maintainer decided to keep it (record `2026-12-05-fuel-calorie-targets`, B, 2026-12-26), with a floor and a line saying it is a calculated recommendation and that a doctor, dietitian or clinician is always appropriate; the floor's number is not decided by the record and is set when it is built.
- **Meal ideas** are recipes with photos and files shared to the group, with no working report or block (finding U7).
- **Photo logging** is a stub that says "coming soon".

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
