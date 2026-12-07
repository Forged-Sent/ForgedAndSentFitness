---
kind: decision
decision_id: 2026-12-07-fuel-barcode
title: When he scans a package, where should Fuel look for the food?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-011
supersedes: none
---

## Question

Would scanning a package make his first-release diary easier, and what should happen when the product is missing? The merged note makes a scanner conditional on the research. The code can identify a package, but he still needs to check the product and tell Fuel how much he ate. [S001] [S006] [S023]

- **A.** Leave the scanner out and offer name search and label entry.
- **B.** Scan on the phone and search a bundled catalogue. On a miss, offer search or label entry. Claude's pick.
- **C.** On a local miss, offer to send the code to an online food catalogue.
- **D.** Let him make a private label library from packages he actually uses.

**Why B:** If the [food-source record](2026-12-05-fuel-food-source.md) permits a bundled catalogue, a local match can save typing without disclosing the code.

**A in full.** He types the food or takes the numbers from the package. This avoids the camera integration and its permission prompt. Packaged foods may take longer to enter. Adding a scanner later would require a product identifier and a serving editor in the catalogue. [S006] [S023] [S024]

**B in full.** He sees the matching brand and serving or an explicit miss. Build a local index, keep leading zeros and test focus and camera permission. Choosing a bundled decoder on Android avoids a first-use download. With manual labels only, D would reuse his own labels instead. His product lookup stays local, although ML Kit documents usage metrics. USDA permits a local subset. Coverage in his pantry is NOT VERIFIED. [S005] [S006] [S007] [S023] [S024] [S026]

**C in full.** He sees the destination and can decline or try manual entry. Build both paths, handle timeouts, and retain only data the licence allows. A remote lookup discloses the product searched. Open Food Facts has attribution and share-alike conditions. Commercial barcode and durable storage rights depend on plan and agreement. Later, a provider change may strand saved matches. [S008] [S009] [S011] [S012]

**D in full.** The first scan opens a blank label when the code is unknown. He enters the brand, amount and nutrients once. Later scans reuse his own saved label. Build edit, export and erase for a code-to-label table. A misread label can recur until corrected, so show its origin and portion each time. This option would need no remote product lookup, but asks more of him on his first scan. [S006] [S024] [S026] [S027]

## Answer

Not answered yet.

## Consequences

The first-release scanner waits on this answer and usable catalogue rights. Before promising that it saves time, compare the correct matches, misses and correction effort against label entry on representative packages. Other entry methods can proceed independently. A scan grants no permission to publish a meal and earns no points. [S001] [S003] [S005] [S012]

## Source

[Fuel barcode capture and lookup](../research/2026-12-ai-guide-and-fuel/fuel.md#barcode-capture-and-lookup) · [T1 · food data](../research/2026-12-ai-guide-and-fuel/trade-studies/T1-food-data.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
