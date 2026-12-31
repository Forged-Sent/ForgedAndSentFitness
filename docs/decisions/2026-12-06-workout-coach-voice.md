---
kind: decision
decision_id: 2026-12-06-workout-coach-voice
title: Does the program's guidance speak as a named coach?
status: decided
decided_on: 2026-12-16
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout area as proposed sections of FNS-004 and the proposed contract FNS-020
affects: FNS-004, FNS-020
supersedes: none
atlas_item: c-workout-coach
code: Workout-Q13
option: B
proposed_by: Chadillac12
answer_number: 205
updated: FNS-004, FNS-020, P07
---

## Question

The program carries written guidance in `seed/`: for each day's theme a brief, a purpose, notes (among them a beginner's guide that opens "New to the gym? Here is how to read your workout.", which the prototype shows under the label "New to the gym? Start here"), a warm-up text and a cool-down text; for each movement a cue and a how-to. The app shows the prescriptions and none of this yet. In the prototype all of it speaks as "Coach Gideon", a named coach with a badge and a verse under it (Judges 6:12, in the prototype's own wording), who also gives weight advice (the open record `2026-12-06-workout-weight-advice`). FNS-007 (proposed in pull request #109) is written on the rule that there is no coach or clinician inside the app. Does the program's guidance speak as a named coach?

- **A.** The guidance is shown as the program text, under plain headings such as "Today" and "How to do it", with no named coach. Claude's pick.
- **B.** As the prototype: Coach Gideon, with his badge and his verse, on the workout page, the exercise page and "New to the gym".
- **C.** No guidance in the first release: the workout page shows the exercises and prescriptions only.

**Why A:** the guidance is worth showing, and showing it as the program's own words promises no person watching his training when there is none.

**A in full.** He sees the day's guidance above the exercises, the warm-up and cool-down, "New to the gym" on Train and the cue and how-to on each exercise page, as text under plain headings. It costs a small slice per page: the cues, the how-tos and each day's warm-up list are already in the app's bundled copies of `seed/`, and the themes' text would be copied in the same way (L11). Later, a coach persona can still be added over the same text. Safety: no voice suggests supervision. No privacy, scoring or licence consequence.

**Pros of A:** Shows the program's safety guidance where he trains · Small slices; the text is already bundled · Promises no coach watching him · A coach can still be added later.

**Cons of A:** Less personality than the prototype.

**B in full.** He sees the same text spoken by Coach Gideon, with a badge and Judges 6:12. It costs A, the badge as an image (its origin and licence recorded first, as for the hero photograph), and the verse under Q7 as a whole: bundled in BSB, which is the default, with ESV only as the alternate within Q7's limits and conditions and with Crossway's notice. Later, every new piece of guidance has to be written in his voice. Safety: a named coach reads as someone who knows him; the app has none (FNS-007). No privacy or scoring consequence.

**Pros of B:** Matches the prototype's character.

**Cons of B:** A named coach reads as someone who knows him, which the app is not · Needs the badge's licence and the verse handled under Q7 · All future guidance must be written in his voice.

**C in full.** He sees what he sees today. It costs nothing. Later, the warm-up and the how-to, which the program wrote to keep him safe, are not on the page where he trains. No privacy, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** The warm-up and how-to written to keep him safe are not on the page.

## Answer

**B.** As the prototype: Coach Gideon, with his badge and his verse, on the workout page, the exercise page and "New to the gym".

The maintainer's own answer, [answer 205](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/205), given on 2026-12-16.

## Consequences

What waits on it: the "Coach's guidance" and "Warm-up and cool-down" items of the workout page and "New to the gym" on Train, in the proposed sections of FNS-004 (`docs/features/workout-logging/feature.md`), and the coach tab of the exercise page in the proposed contract FNS-020 (`docs/features/exercise-detail/feature.md`), which mark them BLOCKED; and the Atlas item `c-workout-coach`.

This record does not decide weight advice (record `2026-12-06-workout-weight-advice`), scripture licensing (Q7), or which guidance text the program has (the seed), and it does not approve the sections or FNS-020.

## Source

`seed/workout-themes.json` (`brief`, `purpose`, `notes`, `warmup`, `finisher`) and `seed/movements.json` (`cue`, `howTo`); Q7 on the Decisions page; FNS-007 in pull request #109; the work-board row "Hero photograph's origin and licence"; the prototype v254 (`COACH_LABEL`, `coachBrief`, `coachSection`, `openGymBasics`, `drawVideoPage` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-16 by the workflow `decision-record.yml` from [answer 205](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/205), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
