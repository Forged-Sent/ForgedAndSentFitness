---
kind: decision
decision_id: 2026-12-06-fns-008-lighter-outside-table
title: In a lighter session, what happens to an exercise written with two sets, or with no set count?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-008
supersedes: none
code: Check-in-Q7
---

## Question

The lighter session of FNS-008 (check-in and pain, proposed in pull request #109) cuts sets by a table the maintainer decided on 2026-11-28 as pilot defaults: 3 to 2, 4 to 3, 5 to 3, 6 to 4, with three or more reps left in each set, never raised and never below one set. The table names three to six sets only. Counted as the app reads a prescription (FNS-004's `parseSets`, so a ramp such as "1 x 5, 1 x 3, 1 x 1" is three sets), the Forged program in `seed/workouts.json` has 1,138 exercises written with three sets, 585 with two, and 468 with no set count at all (minutes, rounds, a circuit). What does a lighter session do with the two-set ones and the ones with no set count? Which sets of a three-set ramp it keeps is asked apart, in record `2026-12-06-fns-008-lighter-ramps`.

- **A.** Two sets stay two, with three or more reps left in each set; an exercise with no set count stays as written. Claude's pick.
- **B.** Two sets become one, with three or more reps left; an exercise with no set count stays as written.
- **C.** Exercises outside the table are left out of the lighter session, and he sees them marked as skipped for today.

**Why A:** it changes the fewest prescriptions the maintainer has not ruled on, while every set still gets easier through the reps left.

**A in full.** On a lighter day he sees his three-to-six-set lifts cut by the table, and his two-set exercises with the same sets and a note to leave three or more reps; a timed hold, a ride or a circuit is as written. It costs one more rule in the pure functions the design names, and its tests. Later, if the lighter day is felt as too heavy, the table can grow to name two sets. Safety: a man who reported poor signals still does every exercise, each a little easier; pain is handled apart (rule 3) and never reaches a lighter session. No privacy, scoring or licence consequence.

**Pros of A:** Changes the fewest prescriptions · Every set still gets easier through reps left.

**Cons of A:** Two-set lifts keep their sets.

**B in full.** He sees a two-set exercise cut to one set, with three or more reps left; anything with no set count is as written. It costs the same rule as A with a different number, and its tests. Later, a two-set exercise cut in half is a deeper cut than the table makes anywhere else (three to two, six to four). Safety: the lighter day is lighter for more exercises. No privacy, scoring or licence consequence.

**Pros of B:** Lighter for more exercises.

**Cons of B:** A deeper cut than the table makes anywhere else.

**C in full.** He sees only the lifts the table names, and the rest marked as skipped for today. It costs a skipped state on an exercise in a lighter session, which FNS-004 does not have, and its tests. Later, whether a skipped exercise counts against a finished workout has to be answered, and the workout summary has to say what was skipped. Safety: the shortest session. Scoring: a skipped exercise may touch what a finished workout means for anything scored, which is a parked S4b question (B2). No privacy or licence consequence.

**Pros of C:** The shortest session.

**Cons of C:** Needs a skipped state FNS-004 does not have · Raises whether skipped exercises count.

## Answer

Not answered yet.

## Consequences

What waits on it: the lighter session's rules in FNS-008 for any prescription outside the decided table, and so the lighter session's build. The table itself, its three sessions and its reps left are decided (2026-11-28) and do not wait on it.

This record does not change the decided table or approve FNS-008.

## Source

FNS-008's design (`docs/features/session-check-in-and-pain/design.md`, Rules), which said a prescription outside the table "is not settled by the decision". The counts are from `seed/workouts.json`, each exercise row of the Forged program read by the rules of `mobile/lib/src/features/workout/domain/prescription.dart`; an earlier count in this record, which took a ramp for one set, was corrected after review. Found by the focused review of the update of pull request #109 on 2026-12-06. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
