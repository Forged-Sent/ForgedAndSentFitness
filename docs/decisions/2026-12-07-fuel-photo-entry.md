---
kind: decision
decision_id: 2026-12-07-fuel-photo-entry
title: What help should he get when he photographs a meal?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-011
supersedes: none
---

## Question

If he wants to log lunch by photo, what may leave his phone, and what should he have to check before saving? The merged note asks for a correctable estimate. Studies on standardized meals leave accuracy for his own plate, oil and portion size unverified. [S001] [S133] [S134]

- **A.** Defer photo recognition and offer food search, saved meals and manual portions.
- **B.** Let him send one photo to a general model for editable food and portion suggestions. Claude's pick.
- **C.** Let him send a photo to a specialist food service for an editable estimate.
- **D.** Offer a guided depth scan on supported phones, with manual entry elsewhere.

**Why B:** If the [food-source record](2026-12-05-fuel-food-source.md) permits a catalogue, he can correct the matched food and serving separately.

**A in full.** He logs lunch without taking or uploading a picture. This avoids a camera and processor integration but leaves the requested photo estimate for later. Search and reusable meals would still need a catalogue with appropriate storage rights. [S001] [S005] [S012]

**B in full.** Show the recipient before sending. Crop and re-encode the photo, strip location metadata and offer a preview. He adds missing ingredients, checks amounts and confirms a catalogue match before saving. With manual values only, the photo would suggest names and he would supply the nutrients himself. Build image handling, matching and abstention tests. The pictured surroundings can disclose information even after metadata removal. Provider retention depends on the selected service. No image or estimate enters group scoring. [S005] [S116] [S133] [S142] [S144]

**C in full.** He checks the returned dish, portion and nutrients on one card. Build a replacement path for unknown foods and show where the values came from. The subscription and any rights to keep or export historical values affect future switching costs. Passio’s SDK FAQ and platform trust page cover different retention settings. Confirm the actual route, retention and terms before offering it. [S019] [S021] [S135] [S136]

**D in full.** He moves the camera around the plate, waits for a result, then corrects it. Add device checks, progress, cancellation and a fallback for missing depth. This adds work for him at the table and can leave some phones without photo estimation. LogMeal’s feature page and depth instructions differ on eligible plans. Contract pricing, retention and a benefit for pilot meals would need verification. [S137] [S139] [S140] [S141]

## Answer

Not answered yet.

## Consequences

The first-release camera feature waits on this answer and on the record for the source of nutrient values. Every automatic route would need a clear estimate label, a way to decline sending the picture, manual correction and evidence on representative meals before making an accuracy claim. Saving a meal would give neither dietary advice nor permission to share it with the group. [S001] [S003] [S133] [S134]

## Source

[Fuel photo estimates](../research/2026-12-ai-guide-and-fuel/fuel.md#3-photo-entry) · [T2 · photo entry](../research/2026-12-ai-guide-and-fuel/trade-studies/T2-photo.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
