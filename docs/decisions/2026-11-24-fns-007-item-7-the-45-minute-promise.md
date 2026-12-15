---
kind: decision
decision_id: 2026-11-24-fns-007-item-7-the-45-minute-promise
title: What does a 45-minute session commit the app to?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q4
---

## Question

Item 7 of [FNS-007](../features/plan-setup-and-screening/requirements.md): step 2 of setup offers 30 minutes, 45 minutes, or longer is fine. What does choosing 45 minutes commit the app to? A ceiling with an elective arm finisher is the maintainer's lean, not a decision. The programs are written to fit: every training day is budgeted at 45 minutes or less with a 7-minute warm-up and a 4-minute cool-down, and the arm superset that ends the strength days adds about 4 to 6 minutes inside that budget (`seed/workout-meta.json`). What 30 minutes commits the app to is asked apart, in record `2026-12-06-fns-007-the-30-minute-choice`.

- **A.** A ceiling: no session he is given is planned past 45 minutes with warm-up and cool-down, and the arm superset that ends a strength day is marked optional. This is the lean of the maintainer, not a decision. Claude's pick.
- **B.** A ceiling with nothing optional: every session is planned to fit in 45 minutes as written, the arm superset included.
- **C.** Nothing yet: the answer is saved with his plan and changes no session, and the step says sessions are written for about 45 minutes. This is what the prototype v256 does.

**Why A:** it is the maintainer's lean, and it gives a man who runs long a part he can leave off and still finish the session.

**A in full.** He sees each session's planned time, 45 minutes or less, and the arm superset at the end of a strength day marked optional. He can finish without it. It costs a check that every session he is given, after swaps for his equipment, a body area or Foundation, is planned at 45 minutes or less, with a test for each program, and the optional mark on the superset. Later, every program, swap and routine added has to stay under the ceiling or the promise breaks; and what 30 minutes commits the app to is a question of its own. No privacy, safety, scoring or licence consequence: the Workout box is checked by finishing, and he may finish with sets left empty (FNS-004).

**Pros of A:** The maintainer's lean · A man who runs long has a part he can leave off.

**Cons of A:** Every program must be checked to fit.

**B in full.** He sees each session's planned time, 45 minutes or less, with the arm superset as part of it. It costs the same check as A, without the optional mark. Later, a session that runs long has nothing marked to leave off, though he can still finish with sets left empty (FNS-004); marking the superset optional later is a change to the screen only. No privacy, safety, scoring or licence consequence.

**Pros of B:** Every session fits as written.

**Cons of B:** Nothing marked to leave off when a session runs long.

**C in full.** In step 2 he picks a time, the step tells him sessions are written for about 45 minutes, and his answer is saved with his plan; no session changes for 30 minutes, 45 minutes or longer, as in the prototype v256. It costs nothing beyond storing the answer. Later, the question returns when sessions are fitted to the time he picks, and a man who picked 30 minutes meanwhile is given sessions planned for 45. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing beyond storing the answer.

**Cons of C:** A man who picked 30 minutes still gets longer sessions · The question returns.

## Answer

Not answered yet.

## Consequences

How a plan is fitted to the session time he picks is not built until this is answered.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
