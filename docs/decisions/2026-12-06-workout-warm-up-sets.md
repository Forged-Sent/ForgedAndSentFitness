---
kind: decision
decision_id: 2026-12-06-workout-warm-up-sets
title: Can he log warm-up sets on a lift, and do they count?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004, from the Codex review of pull request 132
affects: FNS-004
supersedes: none
atlas_item: c-workout-warmup-sets
code: Workout-Q19
option: C
proposed_by: sfcsmithc-afk
answer_number: 252
---

## Question

An exercise's rows are the plan's sets and any he added, up to twelve, and every one of them counts toward pounds moved, sets logged and "last time" by its place (FNS-004, approved, and its proposed addition "add or remove a set"). The program's own warm-up text tells him to do two or three ramp-up sets of his first main lift. In the prototype "+ Warm-up set" puts rows marked "W1", "W2" above the working sets; they are left out of PRs and of "last time", which lines up working sets only. Can he log warm-up sets on a lift, and do they count?

- **A.** Yes, as rows marked W1, W2 above the working sets, at most four, kept apart: they never count toward pounds moved, sets logged, a PR or last time. Claude's pick.
- **B.** No warm-up rows: the warm-up stays text to read, and a ramp-up set he wants to log is an added set like any other.
- **C.** Yes, as rows above the working sets, counted like any other set toward pounds moved and sets logged, and never toward a PR or last time.

**Why A:** he can log what the program tells him to do without his light sets swelling his totals or pushing his working sets out of line for next time.

**A in full.** He sees "Add warm-up set" on a lift, rows W1 to W4 above Set 1, and a summary that lists them apart. It costs a medium slice: a kind for each set row (a schema change with its migration), the rules that keep warm-ups out of every total and of last time, the summary, and tests in both stores including close and reopen. Later, every feature that reads sets has to know the kind. Whether the kind travels with a workout that is sent is FNS-005's payload, which does not have it; until FNS-005 says so it stays on the phone, and a warm-up row is not sent. The limit of four is a proposal, not the prototype's. A warm-up row is removed while it is empty, like a row he added; one entered halfway is listed as not counted, by decision 6. No privacy, safety, scoring or licence consequence.

**Pros of A:** He can log what the program tells him to · Light sets never swell totals or skew last time.

**Cons of A:** Medium slice with a schema change · Every feature that reads sets must know the kind.

**B in full.** He sees what he sees today. It costs nothing. Later, a ramp-up set logged as an added set counts toward pounds moved and sits in last time's line, so the next workout shows his light set as a working set. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs nothing.

**Cons of B:** A ramp-up logged as an added set counts in totals and shows as a working set next time.

**C in full.** He sees warm-up rows, and totals that include them, on the summary and on Train's volume chart alike. It costs A, less the rules for totals. Later, pounds moved rise with every warm-up; a PR, of weight or of volume, never counts a warm-up row. Scoring: none now. No privacy, safety or licence consequence.

**Pros of C:** Warm-ups logged, and never in a PR or last time.

**Cons of C:** Pounds moved rise with every warm-up.

## Answer

**C.** Yes, as rows above the working sets, counted like any other set toward pounds moved and sets logged, and never toward a PR or last time.

Proposed by sfcsmithc-afk in [answer 252](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/252). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Warm-up sets" item of the workout page in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED, and the Atlas item `c-workout-warmup-sets`. A and C change how FNS-004 as approved counts sets; that change is made after the answer, with prompt P18.

This record does not decide the warm-up text or a timer for warm-up holds (FNS-009's open item), or the add-a-set addition (record `2026-12-05-fns-004-add-a-set-and-supersets`), and it does not approve the section.

## Source

FNS-004 (rule U3, decision 6, the summary) and its proposed addition "add or remove a set"; `seed/workout-themes.json` (`warmup`); the prototype v254 (`+ Warm-up set` in `drawWorkoutPageNow`, `liftStatsOf`, `liftSessions` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex review of pull request #132 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 252](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/252), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
