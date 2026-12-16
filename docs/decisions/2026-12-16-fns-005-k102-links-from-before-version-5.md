---
kind: decision
decision_id: 2026-12-16-fns-005-k102-links-from-before-version-5
title: Whether the update puts right the links between taps made before it
status: open
decided_on:
decided_by: maintainer
recorded_from: the fresh review of S4a slice 3, 2026-12-16
affects: FNS-005
supersedes: none
---

## Question

Each tap on a box is stored, with a link to the tap it replaces. From S4a on, those links decide what a box shows. In files from before S4a some links are missing or point too far back: checking a box again could store no link at all. FNS-005's design says the update follows the links as they are. Slice 3 puts them right first. Which should the update do?

- **A.** Put the links right: each tap is linked to the one made before it on the same box. Every old box shows what it showed the day before the update. Claude's pick.
- **B.** Follow the links as they are, as the design says. A box he checked, cleared and checked again can show as not checked after the update.

**Why A:** before S4a every tap was made on this one phone and stored in order, so the right link is known, and his boxes and his streak stay as they are.

**A in full.** What he sees: nothing changes. Cost: nothing more; slice 3 does it and its tests cover it. One sentence of FNS-005's design changes to say so. Harder later: nothing; it runs once, before any tap from another phone can be in the file. Privacy, safety and scoring: nothing.

**Pros of A:** no box changes at the update · streaks stay as they are

**Cons of A:** the stored links of old taps are changed · the design's sentence has to change

**B in full.** What he sees: some old boxes can go from checked to not checked, and a streak can break. Cost: the update and its tests are changed back, and the update also has to work out again what each box shows; without that, his next tap on such a box could be dropped. Harder later: such a box stays wrong until he taps it again. Privacy, safety: nothing. Scoring: nothing now; when points are built later, one he earned could be missing.

**Pros of B:** does what the approved design says · no stored link is changed

**Cons of B:** a box he checked can show as not checked

## Answer

Not answered yet.

## Consequences

Waits on it: whether pull request 175 (slice 3) may merge as it is. With A, the "Migration" line under "Day state" in FNS-005's design is changed to say that each event is linked to the one before it in its box, and so are the [architecture page](../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md)'s paragraph on the migration and the test it lists. It is listed as known problem K102 of FNS-005.

## Source

Found by the fresh review of S4a slice 3 (pull request 175) on 2026-12-16, at `mobile/lib/src/storage/app_database.dart`, the step from version 4 to 5.
