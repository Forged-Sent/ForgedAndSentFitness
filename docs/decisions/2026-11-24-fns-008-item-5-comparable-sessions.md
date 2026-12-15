---
kind: decision
decision_id: 2026-11-24-fns-008-item-5-comparable-sessions
title: What makes two sessions comparable for the drop in reps?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008
supersedes: none
code: Check-in-Q2
---

## Question

Item 5 of [FNS-008](../features/session-check-in-and-pain/requirements.md): a drop in reps across two sessions triggers the lighter suggestion, as do two of three poor signals, for three sessions, as pilot defaults (record `2026-11-28-fns-008-items-1-to-4-pilot-defaults`). Which two sessions count as comparable for that check? The log it reads is FNS-004's, which finds "last time" by the movement, on the most recent earlier day he logged reps for it. The Forged program writes fewer reps for the same lift from week to week inside each four-week block, on purpose (Dumbbell Bench Press: 3 x 6-8, then 3 x 6, then 3 x 5, then a deload of 2 x 6; `seed/workouts.json`), and changes its lifts every block.

- **A.** The same lift, with the same number of sets and the same or a lower weight: when his reps on it fell in each of his last two sessions of that lift, the line names it. This is what the prototype (v256) does.
- **B.** The same lift, each session measured against the reps written for it that day: when he fell further short of them in each of his last two sessions of that lift, the line names it. Claude's pick.
- **C.** The same lift written the same way: only sessions where the plan gave it the same sets and reps are compared, at the same or a lower weight.

**Why B:** the program lowers the reps it writes for a lift from week to week, and B is the only choice that does not read that planned fall as his own drop while still comparing him every week.

**A in full.** He sees one line in the check, in the prototype's words "From your log: Dumbbell Bench Press reps dropped in your last two sessions.", and the lighter suggestion. The prototype looks at the first four lifts of the day, leaves out timed lifts, and needs three sessions of the lift with the same number of sets, fewer reps each time, and the heaviest weight not raised. A lighter session cuts sets, so this rule leaves most lighter sessions out. It costs little: it reads the sets FNS-004 already keeps, found by the movement as "last time" is. Later, a man who keeps the same weight through a block, as a man with one pair of dumbbells at home may, can be shown the planned fall as his own drop on the deload day, and offered a lighter session for it; a line that is often wrong teaches him to pass over it. Safety: a wrong line errs toward the easier session, which FNS-008's governing rule allows. No privacy consequence: it reads his own log on the phone and shows only him. No scoring or licence consequence.

**Pros of A:** Cheap; the prototype's rule.

**Cons of A:** Reads the program's planned drop in reps as his own decline.

**B in full.** He sees the same line, but only when, in each of his last two sessions of that lift, he fell further short of the reps the plan wrote that day than the time before. The planned fall from 3 x 6-8 to 3 x 5 is not his drop; a weight he raised and could not lift for the reps written is. It costs more than A: FNS-004 already reads "3 x 5" as three rows aiming for 5, but a range such as 6-8 needs a rule, for example its lowest number, with tests for every prescription shape in the seed, supersets and "1 x 5, 1 x 3, 1 x 1" included. Lighter sessions are left out, since they ask for three or more reps left in each set, and so is a lift he stopped through Stop Pain. Later, a lift written for time or with no number of reps is not compared, and a program written another way has to give each set a target. Safety: fewer wrong lines, so the suggestion means more when it comes; a real drop is still caught when he misses the reps written. Privacy as A; the check also reads his own Stop Pain records, on the phone. No scoring or licence consequence.

**Pros of B:** The only choice that does not mistake the planned fall for his drop.

**Cons of B:** Costs more: rep ranges must be read.

**C in full.** He sees the line only when the plan wrote the lift the same way in the sessions compared (3 x 5 against 3 x 5) and his reps fell at the same or a lower weight. It costs little, as A does. Later, the Forged program writes a lift differently every week and changes its lifts every four weeks (Back Squat: 3 x 5, 3 x 3, then 1 x 5, 1 x 3, 1 x 1, then a deload; Pause Squat from week 5), so sessions written the same way are weeks apart at best, and the line would seldom show: the drop in reps, a trigger the maintainer kept, would do little in the pilot. Safety: the three answers and the pain question work as before; a real drop is caught less often. No privacy, scoring or licence consequence.

**Pros of C:** Costs little.

**Cons of C:** The program writes lifts differently most weeks, so it rarely compares anything.

## Answer

Not answered yet.

## Consequences

The performance line and the drop in reps are not built until this is answered. The other check-in signals do not depend on it.

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
