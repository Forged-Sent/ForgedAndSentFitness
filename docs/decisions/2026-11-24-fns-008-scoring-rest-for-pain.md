---
kind: decision
decision_id: 2026-11-24-fns-008-scoring-rest-for-pain
title: Does a rest day for pain, or a workout ended by Stop Pain, count for or against anything scored?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008, FNS-006
supersedes: none
code: Check-in-Q5
---

## Question

From the privacy section of [FNS-008](../features/session-check-in-and-pain/requirements.md): does a day marked as rest for pain, or a workout ended by Stop Pain, count for or against anything scored? In the Flutter app this includes whether ending a workout by Stop Pain finishes it and checks the Workout box. Nothing is assumed. The lighter suggestion offers a rest day too (FNS-008, rule 2); it is the same kind of day, so what is said below of a rest day for pain is asked of that rest day as well. Decided around it: points stay hidden until server scoring exists (Q5); the official rule set, which boxes score and how many points, is the parked question B2 of S4b ([FNS-006](../features/groups-teams-board/requirements.md)); there is no scoring of spiritual quality and no points for eating less (`AGENTS.md`); pain reports never appear in group queries or scoreboards (the maintainer's privacy rule, quoted in FNS-008); on a workout day the Workout box is checked by finishing a workout and by nothing else, and on a day his plan gives to rest it reads "Rest day", is not a to-do and is left out of the day's count (FNS-004; the maintainer, 2026-11-21).

- **A.** Neither counts against him: ending through Stop Pain finishes the workout and checks the Workout box, as any finish does, and a day marked rest for pain shows the box as Rest day, not a to-do. Claude's pick.
- **B.** Ending through Stop Pain finishes the workout and checks the box; a day marked rest for pain leaves the box unchecked, as a day he did not train. This is what the prototype (v256) does.
- **C.** Neither checks the box: ending through Stop Pain ends the workout without checking it, and a day marked rest for pain is a day he did not train.

**Why A:** stopping or resting for pain never costs him the day, so nothing in the app rewards training on pain.

**A in full.** After "End the workout here" he sees the summary and the Workout box checked, as after any finish; the lifts he did not do are not counted, as empty sets are not counted today. After "Mark today as rest" Today's box reads "Rest day", drawn faded and left out of the day's count, as on a day his plan gives to rest. No points are shown (Q5). It costs nothing for the end, which is FNS-004's finish, and a small to medium change for the rest day: Today reads a rest marked on the phone for that date, with tests, and FNS-004's rule that only a finished workout settles the box on a workout day is amended. Later, for the official rule set (B2): the server is never told why a day was rest, so a rest he marks himself would count as a rest day whatever its cause, and B2 would have to say whether, or how often, a man may mark a workout day as rest; a workout ended through Stop Pain is a finished workout like any other. Safety: no path in the app rewards starting or carrying on a workout in pain. Privacy: to anyone else the day looks like any rest day and the workout like any finished one; nothing about pain leaves the phone. No licence consequence.

**Pros of A:** Stopping or resting for pain never costs him the day · Nothing rewards training on pain.

**Cons of A:** A day ended early looks complete.

**B in full.** After "End the workout here" he sees what A gives him. After "Mark today as rest" the screen says today is marked as rest, and Today's Workout box stays an open, unchecked to-do, so the day is not complete. This is the prototype's behaviour (v256: "Today is marked as rest on this phone. Nothing is logged."). It costs the least: no change to Today or to FNS-004. Later, for B2: a rest day for pain is a workout day with no workout, the same as a day he skipped. Safety: a man in pain keeps the box only by training: he can change his answer, start the workout and end it through Stop Pain to have the box checked, so the app rewards starting on pain, which the rest screen tells him not to do. Privacy as A. No licence consequence.

**Pros of B:** Costs the least; as the prototype.

**Cons of B:** Resting for pain leaves his day incomplete, a quiet push to train.

**C in full.** After "End the workout here" the workout closes and is kept, but the box stays unchecked; after "Mark today as rest" it stays unchecked too. It costs more: an end that is not a finish, which FNS-004 does not have (its finish checks the box in the same step), and what Train, the summary and the history show for it. Later, for B2: both are days not trained; and a workout ended this way must still carry no mark of pain if workouts are ever sent (FNS-005), so it would be held back or sent as unfinished, like any unfinished workout. Safety: stopping for pain costs him the day, which rewards pushing through pain, against the Stop screen's own words. Privacy as A, provided no mark is sent. No licence consequence.

**Pros of C:** Both are plainly days not trained.

**Cons of C:** Costs more: an end that is not a finish · Penalizes stopping for pain.

## Answer

Not answered yet.

## Consequences

How the rest screen's "mark today as rest" and Stop Pain's "end the workout here" touch the day's boxes is not built until this is answered. Scoring itself belongs to S4b (FNS-006).

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
