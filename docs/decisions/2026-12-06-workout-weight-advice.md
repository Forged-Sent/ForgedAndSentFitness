---
kind: decision
decision_id: 2026-12-06-workout-weight-advice
title: Does the workout page suggest what weight to lift today?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-008
supersedes: none
atlas_item: c-workout-advice
code: Workout-Q20
option: A
proposed_by: sfcsmithc-afk
answer_number: 253
---

## Question

Beside each set the workout page shows what he lifted the last time, found by the movement (U3), and makes no suggestion. In the prototype a coach's line under "Last time" says what to lift today: "You hit all 5 reps. Try 145 lb today (+10)", "Stay at 135 lb", or "Deload week". It works from his last working set, his answer to "On your last set, how many more could you have done?", and his after-workout answers about form and pain. The app stores and asks for nothing about his body (FNS-004, approved), and there is no coach or clinician inside the app (FNS-007, proposed in pull request #109, which leaves progression from the log to a feature of its own). Does the workout page suggest what weight to lift today?

- **A.** No suggestion: last time stands beside each set, as built; progression waits for a contract of its own. Claude's pick.
- **B.** A plain rule from his log: all the reps last time gives 5 lb more on an upper-body lift and 10 lb more on a lower-body lift; fewer reps gives the same weight; a deload week says so.
- **C.** B, and one question after his last set of each lift, how many more reps he could have done, which moves the suggestion up or holds it.

**Why A:** advice on load with no coach to watch is the part most likely to hurt a man, and the maintainer's response to the fitness review of 2026-11-24 already names progression as a feature of its own (feature 5, as FNS-007 and FNS-008 cite it).

B and C are built only with that progression feature's own contract, and if FNS-008's lighter session (proposed) is approved, it always wins over a suggestion to add weight.

**A in full.** He sees last time beside each set and decides the weight himself. It costs nothing. Later, progression is designed once, with the check-in of FNS-008, not twice. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · Avoids load advice with no coach watching · Progression is designed once, with FNS-008.

**Cons of A:** He decides the weight himself.

**B in full.** He sees one line under last time with a weight to try. It costs a small slice: a rule by movement over his own finished workouts, which lifts are lower-body (a field the seed does not have yet), the line and tests. Later, FNS-008's lighter session (proposed) has to agree with it, and a missed set has to be told apart from a set he left empty. Safety: the app tells a man to add weight with nobody watching his form; a jump of 10 lb is large on a light lift. Privacy: it reads his own workouts only. No scoring or licence consequence.

**Pros of B:** A clear weight to try, from his own log.

**Cons of B:** The app tells him to add weight with nobody watching his form · Must agree with FNS-008's lighter session.

**C in full.** He sees B, and one row of answers after the last set of a lift. It costs B and the answer stored with the set. Later, every lift has one more question to answer. The prototype also used his after-workout answers about form and pain; they are in no choice here: FNS-004 as approved stores nothing about his body, FNS-008 (proposed) leaves the after-workout check out, and using them would be a question of its own. Safety as B. Privacy: an effort answer is about the lift, not his body; it stays on the phone, and whether it ever travels with a sent workout is FNS-005's question, not settled here. No scoring or licence consequence.

**Pros of C:** The suggestion follows how hard it felt.

**Cons of C:** Costs B plus a question after every lift · Same safety concern as B.

## Answer

**A.** No suggestion: last time stands beside each set, as built; progression waits for a contract of its own.

Proposed by sfcsmithc-afk in [answer 253](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/253). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Weight advice" item of the workout page, in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED; and the Atlas item `c-workout-advice`.

This record does not decide FNS-008's check-in or lighter session, the after-workout questions (which stay out as FNS-004 was approved), or a progression feature, and it does not approve the section.

## Source

FNS-004's rule U3 and "Nothing about the body"; FNS-007 and FNS-008 in pull request #109 (each lists progression from the log as out of scope); the prototype v254 (`lastTimeEl`, the reps-left question and the after-workout card in `drawWorkoutPageNow`, in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 253](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/253), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
