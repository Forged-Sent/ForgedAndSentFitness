---
kind: decision
decision_id: 2026-12-06-train-ready-to-protect
title: Does Train have the five "Ready to protect" standards, and how are they shown?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of Train as a proposed section of FNS-004
affects: FNS-004, FNS-007
supersedes: none
atlas_item: c-train-protect
code: Workout-Q9
option: A
proposed_by: sfcsmithc-afk
answer_number: 245
---

## Question

In the prototype Train has a card "Ready to protect": five physical standards a man marks himself, on his honor, as met, not yet, or, for the four that have one, met in a scaled form ("for age or injury"): a farmer carry of his body weight for 100 feet, a 4-mile ruck with 30 lb in under an hour, standing up from the floor with no hands five times, 100 yards in under 16 seconds, and a first aid and CPR class. Three met is the rank "Of the Thirty" and five is "Of the Three", after David's mighty men in 2 Samuel 23. It says "Private to you. No points." and to check with a doctor first if he has a heart, joint or other health concern. There is no coach or clinician inside the app, and the health check of plan setup stops a man's plan at a red flag (FNS-007, proposed in pull request #109). Does Train have these standards, and how are they shown?

- **A.** The five standards as a private list he marks himself, with the two ranks shown to him only and no points, shown only once the health check of plan setup is built and has not stopped his plan. Claude's pick.
- **B.** As A, without the ranks: the five standards and how many he has met.
- **C.** Not in the first release.

**Why A:** it is a goal a man can train toward on his own terms, it stays his, and the one man it could hurt, the one with a red flag, is not shown it.

**A in full.** He sees a card on Train with how many of five he has met and his rank, and a sheet with the five standards, the four that have one with their scaled form, and "Met", "Met scaled" where there is a scaled form, and "Not yet". It costs a small slice: one row per standard with the date he marked it, kept on the phone, the card, the sheet and tests; it waits for FNS-007's health check, and until that is built the card is not shown. Later, putting a rank anywhere others can see it (a profile, a board) is a question of its own. Privacy: "met scaled" can hint at age or injury, so the marks and the rank stay on the phone: never sent (FNS-005), never in a group read, never scored. Storing that mark is something about his body, which FNS-004 as approved does not store, so A and B amend that rule for this one mark, after the answer, with prompt P18. Safety: a sprint and a loaded ruck tested with nobody watching; the doctor line stays. No scoring. Licence: the standards and the ranks are the prototype's own words, and the rank names a passage without quoting it; the prototype's sheet also quotes Joshua 1:9, which, if kept, follows Q7 as a whole: bundled in BSB, which is the default, with ESV only as the alternate within Q7's limits and conditions.

**Pros of A:** A goal he trains toward on his own terms · Stays private; hidden from a man with a red flag.

**Cons of A:** Waits on FNS-007's health check · Putting a rank where others see it later needs care.

**B in full.** He sees A without a rank. It costs the same as A. Later, ranks can be added. Privacy, safety and scoring as A. No licence consequence.

**Pros of B:** Same goal without ranks.

**Cons of B:** Same cost as A for less.

**C in full.** He sees no card. It costs nothing. Later, the card is added on its own. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** No standards card.

## Answer

**A.** The five standards as a private list he marks himself, with the two ranks shown to him only and no points, shown only once the health check of plan setup is built and has not stopped his plan.

Proposed by sfcsmithc-afk in [answer 245](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/245). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Ready to protect" item of Train, in the proposed section "the rest of Train" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-train-protect`.

This record does not decide the weekly Protector challenge (FNS-013, its first-release record), plan setup or the health check (FNS-007), or anything shown on a profile, and it does not approve the section.

## Source

FNS-004 ("Nothing about the body"); FNS-007 in pull request #109; FNS-013's first-release record; the prototype v254 (`RTP`, `drawRtp`, `openRtp` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 245](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/245), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
