---
kind: decision
decision_id: 2026-12-06-fns-007-the-30-minute-choice
title: What does choosing 30 minutes in setup commit the app to?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-007
supersedes: none
code: Plan-Q9
---

## Question

Step 2 of plan setup in FNS-007 (proposed in pull request #109) asks for time per session: 30 minutes, 45 minutes, or longer is fine. What 45 minutes commits the app to is open in record `2026-11-24-fns-007-item-7-the-45-minute-promise`. The programs in `seed/` are built so that every training day takes 45 minutes or less with a 7-minute warm-up and a 4-minute cool-down, and recovery days 30 minutes or less (`seed/workout-meta.json`, timeDesign); no training day is written to fit 30. What does choosing 30 minutes commit the app to?

- **A.** A ceiling of 30 minutes: on a training day the app leaves exercises off from the end, the arm superset first, until the day fits 30 minutes by the time model of the seed, and shows which were left off. Claude's pick.
- **B.** Nothing yet: his answer is kept, and the step says the sessions are written for about 45 minutes.
- **C.** Not offered in the first release: step 2 offers 45 minutes and longer only.

**Why A:** it keeps the promise the step makes, using the time model the programs were already built with.

**A in full.** A man who chose 30 minutes sees a shorter training day, with a line saying which exercises were left off for time; recovery days are unchanged. It costs a rule over the seed's time model (about 35 seconds a working set, 30 seconds between exercises, the rest written in each prescription), the order in which exercises are left off, and tests over every training day of every program. Later, a change to a program has to keep its days trimmable, and a man may miss main lifts on the longest days. Safety: the warm-up and cool-down are kept in the 30 minutes. No privacy, scoring or licence consequence.

**Pros of A:** Keeps the promise the step makes · Uses the programs' own time model.

**Cons of A:** A rule and tests over every training day.

**B in full.** He chooses 30 minutes and gets the 45-minute day, with the step telling him so. It costs the sentence. Later, the answer has to be acted on, or the choice removed. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs only a sentence.

**Cons of B:** He picks 30 minutes and gets 45.

**C in full.** He sees 45 minutes and "longer is fine" in step 2. It costs a change to the drafted step. Later, offering 30 minutes again needs A's rule then. No privacy, safety, scoring or licence consequence.

**Pros of C:** No promise the app does not keep.

**Cons of C:** A man with 30 minutes has no option · Offering it later needs A's rule then.

## Answer

Not answered yet.

## Consequences

What waits on it: what step 2's 30-minute choice does, in FNS-007. The 45-minute choice is asked apart (item 7).

This record does not approve FNS-007 and does not decide the 45-minute promise.

## Source

FNS-007's requirements, step 2 (`docs/features/plan-setup-and-screening/requirements.md`), and `seed/workout-meta.json` (sessionDesign, timeDesign). Found by the focused review of the update of pull request #109 on 2026-12-06, after record item 7 left the 30-minute choice aside. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
