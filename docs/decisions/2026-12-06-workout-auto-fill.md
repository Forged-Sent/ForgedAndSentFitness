---
kind: decision
decision_id: 2026-12-06-workout-auto-fill
title: When he types a weight or reps into a set, are the empty sets after it filled in for him?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004, from the Codex review of pull request 132
affects: FNS-004, FNS-009
supersedes: none
atlas_item: c-workout-autofill
code: Workout-Q11
option: A
proposed_by: sfcsmithc-afk
answer_number: 246
---

## Question

Each set's boxes start empty and are filled only by what he types (FNS-004, approved). FNS-009 (proposed in pull request #109) gives the workout an in-app keypad whose "Log set" opens the next set with the weight carried over. In the prototype two switches under Settings, Workouts, fill the weight, the reps or both into every empty working set after the one he typed in. Settings is a contract of its own. When he types a weight or reps into a set, are the empty sets after it filled in for him?

- **A.** No separate setting: FNS-009, if approved, carries the weight to the next set when he taps Log set; with the phone keyboard nothing is filled for him. Claude's pick.
- **B.** Two switches in Settings, off at first, that fill the weight, the reps or both into the empty working sets after the one he typed in, as the prototype does.
- **C.** B, with both switches on at first.

**Why A:** it gives him the one fill that saves typing on every set without a setting that can quietly write numbers he did not lift.

**A in full.** He sees nothing new unless FNS-009 is built, and then the weight carried to the next set when he logs one. It costs nothing beyond FNS-009. Later, a man who wants every set filled at once has no way to. No privacy, safety, scoring or licence consequence.

**Pros of A:** Saves typing on each set via FNS-009 · Never quietly writes numbers he did not lift.

**Cons of A:** No way to fill every set at once · Nothing happens unless FNS-009 is built.

**B in full.** He sees two switches in Settings and, with one on, the empty sets below fill as he types. It costs a small slice: two settings, the fill on each change, and tests that a filled value is stored like a typed one and that a set he cleared is not filled again. A filled value is a logged value, not a suggestion: it is stored and counted like one he typed. If FNS-009 is built too, the fill happens as he types, and Log set carries nothing more. Later, a filled set he did not do looks logged; with decision 6 a weight with no reps is not counted, but filled reps are. Settings' own contract has to carry the two switches. Scoring: none now; whether a filled set may count toward anything scored is S4b's. No privacy, safety or licence consequence.

**Pros of B:** Fills sets as he types, off by default.

**Cons of B:** A filled set he did not do looks logged.

**C in full.** He sees B with both switches on. It costs B. Later, every man's empty sets fill by default, and a set he skipped can be finished as done unless he clears it. Scoring: none now; S4b's, as B. No privacy, safety or licence consequence.

**Pros of C:** Fastest logging.

**Cons of C:** Every man's empty sets fill by default · A skipped set can be finished as done unless he clears it.

## Answer

**A.** No separate setting: FNS-009, if approved, carries the weight to the next set when he taps Log set; with the phone keyboard nothing is filled for him.

Proposed by sfcsmithc-afk in [answer 246](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/246). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Auto-fill" item of the workout page in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED, and the Atlas item `c-workout-autofill`. B and C also add two switches to Settings, whose contract is written separately.

This record does not decide FNS-009's keypad, and it does not approve the section.

## Source

FNS-004 (decision 6, the set boxes); FNS-009 in pull request #109; the prototype v254 (`afPrefs` and the auto-fill in `drawWorkoutPageNow`, in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request #132 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 246](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/246), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
