---
kind: decision
decision_id: 2026-12-06-exercise-muscle-figure
title: Does the exercise page show a drawn figure of the muscles a movement works?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-020 (exercise detail), from the hosted Codex review of pull request 132
affects: FNS-020
supersedes: none
atlas_item: c-exercise-figure
code: Exercise-Q2
---

## Question

`seed/movements.json` names the muscles each movement works, as text ("Quads, glutes"). In the prototype the exercise page, and a small picture beside each lift on the workout page, show a front-and-back outline of a man with the worked muscles filled in. The prototype draws those outlines in its own code; where they came from, and whether the project may use them in the app, is not recorded anywhere. The 2026-11-10 review's acceptance for the page is that the muscle map and the cues show with no network. Does the exercise page show a drawn figure of the muscles a movement works?

- **A.** Not in the first release: the muscles show as text from the seed. Claude's pick.
- **B.** The prototype figure, once the maintainer has recorded where its outlines came from and that the project may use them.
- **C.** A figure drawn or licensed for the app, with its source and licence recorded before it ships.

**Why A:** the text already says what a man needs to know, and a picture whose origin is unknown should not ship in an app.

**A in full.** He sees "Quads, glutes" under the movement's name, on the exercise page and nowhere else. It costs nothing beyond the page. Later, a figure can be added by B or C without changing anything else. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing; the text says what he needs · No picture of unknown origin ships.

**Cons of A:** No visual figure.

**B in full.** He sees the prototype's outline with the worked muscles filled in, on the exercise page and as a small picture beside each lift. It costs a small slice: the drawing ported from the prototype's code, the map from the seed's words to the regions it fills, and tests that every movement's words map to at least one region; first, the record of the drawing's origin. Later, the map from words to regions has to be kept in step with the seed. Licence: settled only by what the record of its origin shows; if it was copied from a source that does not allow it, B is not available. No privacy, safety or scoring consequence.

**Pros of B:** Small slice; reuses the prototype figure.

**Cons of B:** Its origin and right to use must be recorded first.

**C in full.** He sees a figure made for the app. It costs more: drawing or licensing a figure, and the same map and tests as B. Later, the project holds the rights it bought or made. Licence: as the licence says, recorded beside the asset, as the work board asks for the hero photograph. No privacy, safety or scoring consequence.

**Pros of C:** The project owns or licenses the figure.

**Cons of C:** Costs more to draw or license.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Muscles worked" item of the exercise page in the proposed contract FNS-020 (`docs/features/exercise-detail/feature.md`), which marks it BLOCKED, and the Atlas item `c-exercise-figure`.

This record does not decide the video (record `2026-12-06-exercise-video`) or the instructions (record `2026-12-06-exercise-instructions-for-his-setup`), and it does not approve FNS-020.

## Source

`seed/movements.json` (`muscles`); the 2026-11-10 review (`06-SCREENS-AND-UI.md`, Exercise detail); the work-board row "Hero photograph's origin and licence"; the prototype v254 (`MUSCLE_MAP`, `muscleDiagram`, the thumbnail in `drawWorkoutPageNow` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the hosted Codex review of pull request 132 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.
