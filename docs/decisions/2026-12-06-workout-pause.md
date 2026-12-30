---
kind: decision
decision_id: 2026-12-06-workout-pause
title: Can he pause a workout, and what does a pause stop?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004
supersedes: none
atlas_item: c-workout-pause
code: Workout-Q15
option: A
proposed_by: sfcsmithc-afk
answer_number: 249
---

## Question

The clock at the top of the workout page is the time since Amen, and the summary says how long the workout took (FNS-004, approved). In the prototype a "Pause" button beside the clock stops it and reads "Paused"; while paused, the page cannot be used until he taps "Resume", and the summary's "Finished in" leaves the paused time out. Rest timers each run on their own, and what starts and ends a rest stays as it is (the maintainer's decision of 2026-11-29). Can he pause a workout, and what does a pause stop?

- **A.** No pause: the clock stays the time since Amen, as FNS-004 was approved. Claude's pick.
- **B.** "Pause" stops the workout clock and the summary leaves the paused time out; he can still log sets, and rest timers and their alerts run as before.
- **C.** As the prototype: "Pause" stops the clock and closes the page until he taps "Resume".

**Why A:** the clock only reports, nothing depends on it, and a pause adds a rule to an approved page for little a man gains.

**A in full.** He sees the clock as today. It costs nothing. Later, if a man is called away mid-workout the summary shows the whole time, which he can live with because nothing scores it. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · Nothing depends on the clock.

**Cons of A:** The summary shows the whole time if he was called away.

**B in full.** He sees "Pause" and "Resume" beside the clock and "Paused" while it stops. It costs a small slice: the pause and resume instants stored with the session, so the clock is right after the app is killed, and tests. Later, the time since Amen and "Finished in" are no longer the same number, which the approved clock rule has to say. No privacy, safety, scoring or licence consequence.

**Pros of B:** The summary leaves out paused time · He can still log sets.

**Cons of B:** Small slice · Two times that no longer match; the approved clock rule must say so.

**C in full.** He sees B, and a page he cannot use while paused. It costs B and the closed page, with what a screen reader says. Later, a rest that ends while the page is closed still alerts (ADR-0011, proposed), and he cannot log until he resumes. No privacy, safety, scoring or licence consequence.

**Pros of C:** As the prototype.

**Cons of C:** Costs B and more · He cannot log while paused.

## Answer

**A.** No pause: the clock stays the time since Amen, as FNS-004 was approved.

Proposed by sfcsmithc-afk in [answer 249](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/249). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Pause" item of the workout page, in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-workout-pause`. B and C change the approved clock rule of FNS-004; that change is made after the answer, with prompt P18.

This record does not decide anything about rest timers or the rest alert, and it does not approve the section.

## Source

FNS-004 ("Clock: the time since Amen"; the locked summary); the maintainer's decision of 2026-11-29 on what starts and ends a rest; the prototype v254 (`paintClock`, `wkFoldPause` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 249](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/249), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
