---
kind: decision
decision_id: 2026-12-05-workout-never-finished
title: How long may a started workout stay open, and what happens to it then?
status: decided
decided_on: 2026-12-12
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item never-finished
affects: FNS-004, FNS-005, FNS-002
supersedes: none
atlas_item: never-finished
code: Workout-Q7
option: A
updated: FNS-004, FNS-005, FNS-002, P07, docs/knowledge/WORK.md
proposed_by: Chadillac12
answer_number: 194
---

## Question

A workout he starts belongs to the day he started it and stays open past midnight, so he can finish it later (decision Q9 and FNS-004). It has no time limit, and finishing it is the only way to close it: one he never finishes stays on Train as "Workout in progress, you started this on <date> and have not finished it" for good, and on a workout day Today's Workout box is checked by finishing a workout and by nothing else (what a rest-day activity does is the open record `2026-12-05-rest-day-activity`). How long may it stay open, and what happens to it then?

- **A.** He ends it himself: the "Workout in progress" card gets two buttons, "Finish now", which finishes it as today and counts it on the day he started, and "Discard", which deletes it with its sets after he confirms. Claude's pick.
- **B.** It closes by itself at the end of the day after the one he started it on; what he logged is kept in his history marked "not finished", and nothing is checked.
- **C.** No limit, as today: it stays open until he finishes it.

**Why A:** it gives him a way to clear the card himself, he decides what happens to his own sets, and nothing is counted that he did not finish.

**A in full.** He sees the same card with two buttons, and a confirmation before anything is deleted. If he taps neither, the card stays, as today. It costs a small to medium change: a delete in the store, the buttons, and tests for both, including close and reopen. Later, a discarded workout and its sets are gone from the phone. Whether an unfinished workout could ever have left the phone depends on how S4a is decided (open record `2026-11-30-s4a-w1-two-phones-change-one-workout`; its pick sends a workout only once it is finished). Scoring: "Finish now" checks a past day's box, as finishing late does today. Privacy: Discard deletes his own data at his request. No safety or licence consequence.

**Pros of A:** He can clear the card himself · He decides what happens to his own sets · Nothing he did not finish is counted.

**Cons of A:** Small to medium change · A discarded workout is gone from the phone.

**B in full.** He sees the card go by itself, and his history shows the sets of a workout he did not finish, marked so. It costs more: a "not finished" state in the database (a schema change and its migration), what the history and the summary show for it, and tests. Later, every feature that reads workouts has to know a third state, and so does S4a if it ever sends them. Scoring: nothing is checked for an unfinished workout, as today. No privacy, safety or licence consequence.

**Pros of B:** The card clears itself; his sets are kept.

**Cons of B:** Database change and migration · Every feature must handle a third, unfinished state.

**C in full.** He sees what he sees today. It costs nothing. Later, a card he never wants to finish never goes, and a workout finished days later checks the box of the day it was started. No privacy, safety or licence consequence.

**Pros of C:** Costs nothing.

**Cons of C:** A card he never finishes never goes · A workout finished days later checks the day it started.

## Answer

**A.** He ends it himself: the "Workout in progress" card gets two buttons, "Finish now", which finishes it as today and counts it on the day he started, and "Discard", which deletes it with its sets after he confirms.

The maintainer's own answer, [answer 194](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/194), given on 2026-12-12.

His note, as typed:

```
> Add a push if workout has been online for a given time without any updates; let a man update the workout time length if necessary (apply logical restriction eg can't do 10 sets in under x min)
```

## Consequences

What waits on it: the work-board row "A workout that is never finished" (no prompt yet), FNS-004's known gap, and the Atlas item `never-finished`. The prototype is no guide here: it makes an unfinished workout read-only after midnight, which the review found to be a fault (U2) and Q9 changed for the app.

This record does not decide what syncs (S4a's open record W1), and it does not change what starts or ends a rest.

## Source

The work-board row "A workout that is never finished"; FNS-004 (`docs/features/workout-logging/feature.md`), its session rules and known gaps; decision Q9 on the Decisions page; the Train page's "Workout in progress" card on `main` (`train_page.dart`, `watchOpenSession` in `drift_workout_repository.dart`). Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `never-finished`.

Recorded on 2026-12-12 by the workflow `decision-record.yml` from [answer 194](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/194), which the maintainer posted himself. It is decided only once the pull request that carries this change is merged.
