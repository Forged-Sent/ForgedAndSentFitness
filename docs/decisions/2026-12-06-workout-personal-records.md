---
kind: decision
decision_id: 2026-12-06-workout-personal-records
title: Does a finished workout tell him when he set a personal record, and what counts as one?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004
supersedes: none
atlas_item: c-workout-prs
code: Workout-Q16
option: B
proposed_by: sfcsmithc-afk
answer_number: 250
---

## Question

The finished workout's summary counts pounds moved and sets logged and names no personal record: FNS-004 says PRs are a later step. In the prototype, finishing a workout names each lift with a weight PR (a heavier working set than on any earlier day) or a volume PR (more pounds moved on that lift in one day than ever), and awards 25 points per lift, while its own help text says "+2 / +1". Points are hidden until server scoring exists (Q5), PR points are part of S4b's rule set (FNS-006, B2), and the 2026-11-10 review (R5) found that a volume PR can be made with "Add set". Does a finished workout tell him when he set a personal record, and what counts as one?

- **A.** The summary marks each lift where his heaviest working set beats every earlier day, worked out on his phone from his own workouts, with no points. Claude's pick.
- **B.** As A, and also a volume PR: more pounds moved on that lift in one day than on any earlier day, as the prototype does.
- **C.** No PRs until S4b decides PR points.

**Why A:** a heavier lift is the record a man means, it cannot be made by adding sets, and it needs no scoring decision to show him his own progress.

**A in full.** He sees "PR" beside a lift in the summary, with the old and new weight. It costs a small slice: a rule over his finished workouts by movement (warm-up sets, timed sets and sets not counted left out), the summary line and tests. Later, if S4b gives PRs points or shows them to his group, that is decided there, on the server, from the same rule or another. Privacy: it reads only his own workouts on his phone. Scoring: none; Q5 holds. No safety or licence consequence.

**Pros of A:** Shows his real progress with no scoring decision · Cannot be made by adding sets · Small slice.

**Cons of A:** No volume mark.

**B in full.** He sees A, and "Volume PR" beside a lift. It costs A and a second rule. Later, a volume PR rewards more sets and more reps, which a man can add on any day; if it ever earns points, R5 has to be answered first. Privacy as A. Scoring: none now. Safety: a mark for more total work can push a man to add sets he was not given. No licence consequence.

**Pros of B:** Also marks volume, as the prototype does.

**Cons of B:** Rewards adding sets and reps · Can push a man to do sets he was not given.

**C in full.** He sees the summary as it is today. It costs nothing. Later, PRs come with S4b's scoring and the Profile's lift records, which are other contracts. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** No PRs until S4b.

## Answer

**B.** As A, and also a volume PR: more pounds moved on that lift in one day than on any earlier day, as the prototype does.

Proposed by sfcsmithc-afk in [answer 250](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/250). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "PR points" item of the workout page, which this record splits into the PR itself (here) and its points (S4b), in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-workout-prs`.

This record does not decide points for a PR or who else sees one (S4b, FNS-006; the Profile's lift records are another contract), and it does not approve the section.

## Source

FNS-004 ("The summary counts sets logged and has no PR count; PRs are a later step"); Q5 on the Decisions page; review finding R5 (`docs/reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md`); the prototype v254 (`liftStatsOf`, `awardPRs`, `PR_PTS` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 250](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/250), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
