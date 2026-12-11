---
kind: decision
decision_id: 2026-12-07-fuel-device-backup
title: What happens to his private Fuel diary when he replaces his phone?
status: open
decided_on:
decided_by: maintainer
recorded_from: independent review of first-release Fuel research on 2026-12-07
affects: FNS-011, FNS-005
supersedes: none
---

## Question

The app currently allows the phone to back up its per-owner database, including the journal. Putting a food diary in that file could copy meals into a device backup even with Health permissions turned off. Apple bars apps from storing personal health information in iCloud. Its file-exclusion flag provides guidance to the backup system and cannot guarantee exclusion. What recovery experience should Fuel offer? [S103] [S198] [S227] [S228]

- **A.** Keep Fuel out of automatic backup and transfer on both systems. Offer him a manual export. Claude's pick.
- **B.** Offer automatic recovery on Android when he opts in. Keep Fuel out of iCloud backup.
- **C.** Offer a direct move between compatible Android phones under his control. Keep cloud backup off for Fuel on both platforms.
- **D.** Defer the persistent diary until the team can demonstrate a suitable recovery path on both platforms.

**Why A:** A separate Fuel store gives the team a narrow backup boundary to verify while preserving the current journal recovery choice. [S227] [S228] [S229]

**A in full.** He can read his diary on the original phone and save a licensed export before replacing it. Without a saved copy he could lose his food history. Build a separate durable store, include associated database files and temporary exports in the backup design, and test both restore and erase. A readable export would require an additional import design to restore entries into the app. Verify the iOS treatment with the platform before promising exclusion. [S012] [S103] [S198] [S228] [S229]

**B in full.** On Android he could choose restoration from his own device backup after learning which diary fields leave the phone. On iPhone he would need the export. Build separate storage rules, an explanation before inclusion, recovery tests and a way to withdraw future inclusion. An existing backup can outlive an erase on this phone. Check catalogue storage and export rights and Play disclosures. The platform difference adds support work later. [S012] [S103] [S104] [S198] [S228] [S229]

**C in full.** He could bring a compatible old and new Android phone together to move the diary. A lost phone could leave him only a prior export. Android documents distinct cloud and device-transfer rules on newer versions. Build and test version-specific exclusions and restore behavior, and show manual export on unsupported devices. A copy on the receiving phone would need the same owner and erase protections. Pilot transfer behavior is NOT VERIFIED. [S198] [S228] [S229]

**D in full.** He would wait for private saved meals, recipes and diary history. The team would first test backup, restore, device loss and record removal with synthetic data, check provider rights and obtain guidance on iCloud treatment. This reduces initial implementation at the cost of delaying a requested feature. The existing journal backup choice would continue to apply to the journal. [S001] [S012] [S103] [S227] [S228]

## Answer

Not answered yet.

## Consequences

Persistent Fuel history in the requested first release waits on this answer, evidence for the chosen exclusions and an approved storage design. Verify whether a personal export remains readable after a catalogue subscription ends. Device backups, his health store and ministry account sync each require their own explanation. No choice permits group access, health advice or a score for eating less. [S003] [S012] [S103] [S126] [S127] [S198]

## Source

[Fuel history and recovery](../research/2026-12-ai-guide-and-fuel/fuel.md#5-what-survives-when-a-food-changes) · [T5 health exchange](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
