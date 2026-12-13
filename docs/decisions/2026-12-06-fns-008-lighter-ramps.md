---
kind: decision
decision_id: 2026-12-06-fns-008-lighter-ramps
title: In a lighter session, which two sets of a three-set ramp does he do?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-008
supersedes: none
code: Check-in-Q8
---

## Question

The lighter session of FNS-008 (check-in and pain, proposed in pull request #109) cuts three sets to two, with three or more reps left in each set, as pilot defaults the maintainer decided on 2026-11-28. Some lifts are written as a ramp of three different sets, heaviest last, such as "1 x 5, 1 x 3, 1 x 1 (RPE 9, heaviest set last)" in `seed/workouts.json`; the app reads that as three sets, each with its own target (FNS-004). The table says how many sets, not which. Which two sets of a ramp does a lighter session keep?

- **A.** The first two, the lighter sets (here 1 x 5 and 1 x 3), with three or more reps left in each; the heaviest set is left off. Claude's pick.
- **B.** The last two (here 1 x 3 and 1 x 1), with three or more reps left in each.
- **C.** Two sets of the first target (here 2 x 5), with three or more reps left in each.

**Why A:** a lighter day exists to take load off, and the heaviest set of a ramp is the heaviest load in the session.

**A in full.** On a lighter day he sees the ramp as its first two sets, each with a note to leave three or more reps, and no heavy single. It costs a rule that keeps a ramp's first sets, in the pure functions the design names, and a test for each ramp in the seed. Later, a ramp written lightest last would need the rule to keep the lightest sets instead. Safety: the heaviest set, the one a man in poor shape is most likely to grind, is not offered that day. No privacy, scoring or licence consequence.

**Pros of A:** Takes off the heaviest load of the session.

**Cons of A:** A ramp written lightest-last would need a new rule.

**B in full.** He sees the ramp's last two sets, a heavier set and the heaviest single, each with three or more reps left, which at a single means a weight well under his best. It costs the same as A with the other end kept. Later, reps left on a single is hard to judge, and "three or more left" on one rep may read oddly to him. Safety: he still meets the heaviest set of the session on a day his answers said he was worn. No privacy, scoring or licence consequence.

**Pros of B:** Keeps the heavier work.

**Cons of B:** He still meets the heaviest set · Reps left on a single is hard to judge.

**C in full.** He sees two sets of the ramp's first target, as if the lift were written "2 x 5". It costs a rule that rewrites a ramp as plain sets, and its tests. Later, the lighter day no longer looks like the written day, so "what changes on each lift" has more to explain. Safety: the lightest form of the three. No privacy, scoring or licence consequence.

**Pros of C:** The lightest of the three.

**Cons of C:** The day no longer looks like the written day.

## Answer

Not answered yet.

## Consequences

What waits on it: the lighter session's rule for ramps in FNS-008. The table itself is decided (2026-11-28) and does not wait on it.

This record does not approve FNS-008.

## Source

FNS-008's design (`docs/features/session-check-in-and-pain/design.md`, Rules), the ramp prescriptions in `seed/workouts.json`, and how FNS-004 reads them (`mobile/lib/src/features/workout/domain/prescription.dart`). Found by the review of the update of pull request #109 on 2026-12-06. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
