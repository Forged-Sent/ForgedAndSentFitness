---
kind: decision
decision_id: 2026-12-06-exercise-instructions-for-his-setup
title: When his equipment changes the exercise, which instructions does the exercise page show?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-020 (exercise detail), from the Codex review of pull request 132
affects: FNS-020
supersedes: none
atlas_item: c-exercise-setup
code: Exercise-Q1
---

## Question

`seed/movements.json` has one cue and one how-to for each of its 218 movements, and one video for 217 of them, but a name for each of the four equipment setups, and the app shows a man the name for his setup (FNS-004, approved). Often that name is a different exercise: Back Squat is a Dumbbell Goblet Squat with dumbbells only and a Tempo Bodyweight Squat with no equipment; Pull-Up is a Barbell Underhand Bent-Over Row in a home gym and a Dumbbell Pullover with dumbbells only. The cue and the how-to describe the library's movement, not his version. The prototype shows them anyway, and under the video only it says the video shows the original. When his equipment changes the exercise, which instructions does the exercise page show?

- **A.** The cue and how-to only where the seed marks his version as the same exercise; for another version the page shows its name and muscles and says that steps for it are not written yet. Claude's pick.
- **B.** The cue and how-to of the library movement for every version, with one line saying they describe that movement and his version is different.
- **C.** Steps written for each version in the seed first; the page waits until every version has its own.

**Why A:** a man never gets steps for a lift he is not doing, and the page can ship now for every version the steps already fit.

**A in full.** He sees the steps where they fit his version, and for another version its name, its muscles and one line that the steps are not written yet. It costs a small slice in the app and some content work: a field per setup in `seed/movements.json` that marks whether his version is the same exercise (872 pairs to mark by hand, kept as the seed is, L11), and a test that every pair is marked. Later, steps for each version can be added to the seed one by one, and the page shows them as they come. The video follows the same field: shown only where it fits, or with its own line, as record `2026-12-06-exercise-video` decides. Safety: no wrong instructions. No privacy, scoring or licence consequence.

**Pros of A:** He never gets steps for a lift he is not doing · The page can ship now where steps fit.

**Cons of A:** 872 setup pairs to mark by hand · Some versions show no steps yet.

**B in full.** He sees steps on every page, sometimes for a different lift, with a line saying so. It costs the least: the line and a comparison of names. Later, the line is easy to miss, and a man doing a dumbbell pullover reads how to do a pull-up. Safety: instructions for a different movement, for example where to put a bar he does not have. No privacy, scoring or licence consequence.

**Pros of B:** Costs the least; steps on every page.

**Cons of B:** Steps may describe a different lift, and the warning line is easy to miss · Unsafe instructions for equipment he does not have.

**C in full.** He sees steps for his own version on every page, once they exist. It costs the most: steps and cues written for about 438 different names, then checked, before the page ships. Later, every new version needs its own steps. Safety: the best fit. No privacy, scoring or licence consequence; the content is the project's own.

**Pros of C:** The best fit: steps for his own version.

**Cons of C:** Costs the most: about 438 names written and checked first · The page waits until all exist.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Coach tabs: cues and how-to" item of the exercise page in the proposed contract FNS-020 (`docs/features/exercise-detail/feature.md`), which marks it BLOCKED, and the Atlas item `c-exercise-setup`. A also changes `seed/movements.json`, which only the maintainer's content process edits.

This record does not decide whose voice the steps speak in (record `2026-12-06-workout-coach-voice`), the video (record `2026-12-06-exercise-video`), or the names themselves (the work-board row on "Dumbbells Only" names), and it does not approve FNS-020.

## Source

`seed/movements.json` (`byEquipment`, `cue`, `howTo`, `video`); FNS-004 ("Names by equipment"); the prototype v254 (`drawVideoPage` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request #132 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.
