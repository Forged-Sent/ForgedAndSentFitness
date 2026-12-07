---
kind: decision
decision_id: 2026-12-07-fuel-health-sync
title: Which meals and drinks should move between Fuel and the phone’s health store?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-011, FNS-005
supersedes: none
---

## Question

If he records breakfast in one place, where else should it appear, and where can he correct it? The merged first-release note requests Apple Health and Health Connect, including Samsung Health through it. The direction is open. Fasting, prayer requests and scores stay outside this exchange. [S001] [S003] [S197]

- **A.** Keep meals and water in Fuel. Offer no health connection in the first release.
- **B.** Let him send confirmed meals or water from Fuel to Health, with a separate switch for each. Claude's pick.
- **C.** Let him bring meals or water from one chosen health source into Fuel.
- **D.** Let him choose import, export or both independently for meals and water.

**Why B:** A man who starts in Fuel can enter breakfast once, and Fuel can keep track of the entries it owns without reading his other health history.

**A in full.** He uses the private diary even if he also uses another tracker. This takes the least integration work and defers the requested exchange. Later he would need to choose whether to export old entries. The app requests no dietary health permissions for this option. [S001] [S102]

**B in full.** He chooses which confirmed totals to send. Correcting or deleting a Fuel entry updates the copy Fuel wrote if he still grants access. Build an outbound queue with durable IDs and test retries after interruption. Warn him when an old copy remains. His platform settings can sync or back up health data. Check redistribution rights for the chosen catalogue before enabling export. [S012] [S099] [S101] [S126] [S127]

**C in full.** He chooses a source and sees its name beside each imported entry. He corrects it in its original app or hides the local copy. This needs read permission, source and revision tracking, and a way to flag potential overlaps with his manual entries. On Apple an empty read is inconclusive. Later, publishing these entries could send someone else’s copy back around the loop. Samsung documents the food-to-Health Connect direction. [S099] [S100] [S102] [S105]

**D in full.** He can start in either app. Fuel writes only its own originals, applies edits from the source to imported copies, and asks about ambiguous duplicates. This takes both integrations plus conflict, revoke and delete tests. A matching time and amount cannot establish that two entries represent the same lunch. A full Samsung round trip on pilot devices is NOT VERIFIED. The additional access increases what can leave or enter the diary. [S099] [S100] [S101] [S105] [S106]

## Answer

Not answered yet.

## Consequences

The first-release health feature waits on this answer. The Android host currently supports API 24. The released CARP plugin requires API 26 and the provider requires API 28. Before including an adapter, verify whether older phones can still install the app and use manual entry. If the integration raises the installation floor, the release scope must name the devices it loses. [S118] [S125] [S227] Manual food and water entry can be designed separately. Record the chosen directions in FNS-011 and distinguish platform copies from account sync and phone erasure in FNS-005. No choice sends nutrition to a group, rewards eating less, or authorizes access to workouts, weight or prayer. [S001] [S003] [S198]

## Source

[Fuel platform comparison](../research/2026-12-ai-guide-and-fuel/fuel.md#1-health-platforms) · [T5 · health sync](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
