---
kind: decision
decision_id: 2026-12-06-workout-swaps
title: When he swaps a lift on the workout page, what can he pick from, and for how long does the swap hold?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-007
supersedes: none
atlas_item: c-workout-swaps
---

## Question

The workout page shows the plan's lifts and he cannot change one. `seed/alternates.json` lists alternates for each of the 218 movements, grouped by a reason: no barbell, no bench, no pull-up bar, no cable or machine, five body areas (knee, hip, low back, shoulder, elbow or wrist), low impact and any discomfort. In the prototype an "Alt" button on a lift opens that list by reason; he can make the swap hold for every later workout ("always"), and the lifts are also swapped by themselves from the body areas he gave in setup. Swaps for a body area at plan setup are part of FNS-007 (proposed in pull request #109), and the app stores nothing about his body (FNS-004, approved). When he swaps a lift on the workout page, what can he pick from, and for how long does the swap hold?

- **A.** He picks from the alternates for that lift, by reason, and the swap holds for this session only; the reason he picked by is not stored. Claude's pick.
- **B.** As A, and he may also tick that the swap holds for this lift in every later workout, kept in his settings, as the prototype does.
- **C.** No swap on the workout page; a lift changes only through plan setup, as FNS-007 proposes.

**Why A:** it gives him a way round a missing bar or a sore knee today without the app keeping anything about his body or changing his plan behind his back.

**A in full.** He sees "Alt" on a lift that has alternates, a list by reason, and once he picks one, the new lift in its place with "Swapped from Back Squat". The session stores the movement he did, with the planned one beside it, so "last time" follows the lift he actually did (U3). It costs a medium slice: a list, one more field on the exercise row of a session (a schema change with its migration), the summary, and tests including close and reopen. Later, any feature that reads sessions has to read the swap. Privacy: a body area is used to show the list and is never stored, so nothing about his body enters the store or a later sync. Safety: the list carries the seed's own line that the swaps are general guidance, not medical advice. No scoring or licence consequence.

**B in full.** He sees what A shows, and a switch "Always swap this lift". It costs A and a settings row per lift, and a rule for which wins when the plan changes (FNS-007). Later, a standing swap is plan data, so it follows whatever S4a decides for plans (open record `2026-11-30-s4a-w3-workout-plan-sync`). Privacy: a standing swap picked for "Knee" says something about his body if the reason is kept; under B only the lift is kept, but a lift swapped for good can still hint at it. No scoring or licence consequence.

**C in full.** He sees the plan as it is, and changes a lift by changing his answers in plan setup. It costs nothing here. Later, a man without a bar on one day has no way round it but to skip the lift. No privacy, safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Swaps" item of the workout page in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED, and the Atlas item `c-workout-swaps`. Automatic swaps from body areas are FNS-007's in every choice.

This record does not decide plan setup (FNS-007), which alternates the seed lists, or anything about points, and it does not approve the section.

## Source

`seed/alternates.json`; the prototype v254 (`openSwap`, `drawSwap`, `effSwap` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; FNS-004's rules U3 and "Nothing about the body"; FNS-007 in pull request #109. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.
