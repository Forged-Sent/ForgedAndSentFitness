---
kind: decision
decision_id: 2026-12-06-steps-typed-and-read
title: When he has typed a step count and the phone has one too, which counts?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data), from the Codex reviews of pull request 139
affects: FNS-021
supersedes: none
atlas_item: c-steps-which
code: Steps-Q6
option: A
proposed_by: sfcsmithc-afk
answer_number: 233
---

## Question

If the app reads his steps from the phone's health store (record `2026-12-06-health-what-is-read`), he may also type a number on the same day: a walk without his phone, a watch the phone does not read, or a mistake. In the prototype the higher of the typed and the read count is kept. Which count stands decides what the box shows, what the chart keeps and, if any other record lets it, what is seen or scored. When he has typed a step count and the phone has one too, which counts?

- **A.** The phone count stands; typing is offered only when reading is off or the phone found no steps that day. Claude's pick.
- **B.** The higher of the two, as the prototype keeps it.
- **C.** His typed count replaces the phone count for that day, until he clears it.

**Why A:** one source a day is easy to trust, and the phone's count cannot be nudged.

**A in full.** He sees the phone's count with "From Apple Health" (or Health Connect); a box to type appears only when the phone has nothing for the day or reading is off. It costs a small slice: the rule, the label, and tests including a refresh after he typed on a day the phone later fills. Later, a man whose steps the phone misses cannot add them that day. No privacy, safety, scoring or licence consequence beyond the other records.

**Pros of A:** One source a day is easy to trust · The phone's count cannot be nudged.

**Cons of A:** Steps the phone misses cannot be added that day.

**B in full.** He sees the higher number and where it came from. It costs the rule and tests, including a refresh that brings a higher phone count. Later, a typed number can only raise a day, never lower it. Scoring: if anything ever counts, the higher of two numbers is the easier to inflate. No privacy, safety or licence consequence.

**Pros of B:** He never loses steps the phone missed.

**Cons of B:** The easiest to inflate if anything ever counts.

**C in full.** He sees his typed number marked as typed, and "Use the phone count" to go back. It costs a small slice: the rule, the label, the way back, and tests that a refresh never overwrites a typed count. Later, the count is his word whenever he chooses. Scoring: as B. No privacy, safety or licence consequence.

**Pros of C:** He can correct a wrong phone count.

**Cons of C:** The count is his word whenever he chooses · As easy to inflate as B.

## Answer

**A.** The phone count stands; typing is offered only when reading is off or the phone found no steps that day.

Proposed by sfcsmithc-afk in [answer 233](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/233). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Steps box in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks it BLOCKED, and the Atlas item `c-steps-which`. It matters only if record `2026-12-06-health-what-is-read` chooses to read steps.

This record does not decide what is read, kept, seen or scored, and it does not approve FNS-021.

## Source

The prototype v254 (`derive` keeps the higher of the stored and the read count; `refreshHealth`, `openSteps`; in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Found by the Codex reviews of pull request 139 and written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 233](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/233), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
