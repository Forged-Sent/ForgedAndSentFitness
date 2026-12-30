---
kind: decision
decision_id: 2026-12-16-fns-005-k102-links-from-before-version-5
title: Whether the update puts right the links between taps made before it
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the fresh review of S4a slice 3, 2026-12-16
affects: FNS-005
supersedes: none
option: A
proposed_by: sfcsmithc-afk
answer_number: 331
updated: FNS-005, docs/reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md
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

**A.** Put the links right: each tap is linked to the one made before it on the same box. Every old box shows what it showed the day before the update.

Proposed by sfcsmithc-afk in [answer 331](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/331) on 2026-12-23. On 2026-12-26 the maintainer was asked, in conversation:

> Do you agree with Curtis's answer A on S4a-Q22? When the app updates, it would repair the links between a man's older check-offs, once per phone, and that can't be undone. I recommend yes.

His answer, as typed (the 2 is this question's number in that message): "2 yes".

## Consequences

Slice 3 (pull request 175) keeps what it built. In the same pull request, the "Migration" line in FNS-005's design now says that each event is linked to the one before it in its box, and so do the [architecture page](../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md)'s paragraph on the migration and the test it lists. It settles known problem K102 of FNS-005. It does not decide what to do with an event that names an id no phone could have made: that is the open record `2026-12-12-r2-an-event-that-names-a-malformed-id`.

## Source

Found by the fresh review of S4a slice 3 (pull request 175) on 2026-12-16, at `mobile/lib/src/storage/app_database.dart`, the step from version 4 to 5. Answered in the project conversation of 2026-12-26 and recorded in pull request 175. It is decided only once that pull request is merged.
