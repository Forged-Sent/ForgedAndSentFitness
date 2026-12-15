---
kind: decision
decision_id: 2026-12-05-which-doubtful-names-change-their-weight-setting
title: Which doubtful names change their weight setting?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, part 1
affects: FNS-004
supersedes: none
code: Workout-Q6
---

## Question

Whether a set needs a weight is now a field in `seed/movements.json`, `weightByEquipment`, and the app reads it ([FNS-004](../features/workout-logging/feature.md), proposed addition "whether a set needs a weight comes from `seed/`"). Every value is what the old name rule gave, so nothing on screen changed. For 28 names that answer is doubtful: 8 names with a band and 8 cardio machines are asked for a weight in pounds, 10 backpack moves in the Bodyweight Only setup require one, and 2 Jefferson Curl names require one though the movement's instructions say to use no weight. They are listed, each with the value expected and whether a man in the pilot can reach it, on [the doubtful names page](../features/workout-logging/doubtful-weight-names.md). Only one is in front of a pilot man (Forged program, Full Gym): Band Pull-Apart, on 32 plan days from plan day 57, where a set with reps and no weight holds Finish up until he types a number for the band.

- **A.** Change all 28 as the table expects: the band and machine names to `none`, the backpack moves and the Jefferson Curl to `optional`. What a man sees: from plan day 57 a pilot man logs Band Pull-Apart with reps alone and no weight box; men on the other setups see the same for the other names once their setups or the warm-ups are built. Cost: 28 names changed in `seed/`, on 35 movement-and-setup lines, the list of changed values in the test, and a review of each expected value, some of them judgments (whether the load of a backpack is optional). Harder later: nothing much; a name can be changed back. Privacy, safety, scoring, licence: none; the weight logged is the load, never body weight, and no score reads it.
- **B.** Change only the one a pilot man can reach, Band Pull-Apart, to `none` on its three setups, and leave the other 27 as the rule gave them. What a man sees: the same as A for every pilot man; men on other setups are not in the pilot. Cost: three one-line changes and three entries in the list of changed values in the test. Harder later: the other 27 stay doubtful until the setups and warm-ups that show them are built, and need a decision then. Privacy, safety, scoring, licence: none. Why: it removes the one wrong question a pilot man meets, and settles the rest when there is a screen that shows them, with less guessing now. Recommended.
- **C.** Change none for now. What a man sees: from plan day 57 a pilot man is asked for a weight for a band, and cannot finish a set he did until he types a number (0 is accepted). Cost: none now. Harder later: every pilot man who reaches week 9 meets it, and the workout records of the pilot hold made-up band weights. Privacy, safety, scoring, licence: no score reads the weight; a made-up number counts in the pounds moved on the summary.

**Pros of A:** Fixes all 28 at once.

**Cons of A:** 35 lines to change, some by judgment · More review work now.

**Pros of B:** Removes the one wrong question a pilot man meets · Three one-line changes.

**Cons of B:** The other 27 stay doubtful until their screens exist.

**Pros of C:** Costs nothing now.

**Cons of C:** From week 9 every pilot man is asked for a band's weight · Made-up band weights end up in pilot records.

## Answer

Not answered yet.

## Consequences

Until it is answered, `seed/movements.json` keeps every value the old rule gave, and the test `mobile/test/features/workout/weight_by_equipment_test.dart` holds it to them. A change, whichever, is made in `seed/movements.json`, its bundled copy and the copy inside `index.html` (by their scripts), and lists each changed movement and setup in the test, in the same pull request. A workout already started keeps the setting it was started with. This record does not decide whether the prototype reads the field: that is record `2026-12-05-prototype-reads-the-weight-field`.

## Source

Raised in the overnight run of 2026-12-05, part 1, which moved the setting into `seed/` with every value unchanged, on branch `claude/seed-weight-field`. The maintainer's instructions for that run asked for this question as an open record, with these three choices, and for the table it links. The work board row is "Whether a lift needs a weight comes from `seed/`".
