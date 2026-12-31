---
kind: decision
decision_id: 2026-12-06-workout-swaps
title: When he swaps a lift on the workout page, what can he pick from, and for how long does the swap hold?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the workout page as a proposed section of FNS-004
affects: FNS-004, FNS-007, FNS-008
supersedes: none
atlas_item: c-workout-swaps
code: Workout-Q18
option: A
proposed_by: sfcsmithc-afk
answer_number: 251
updated: FNS-004, FNS-007, FNS-008, P07, docs/knowledge/WORK.md
---

## Question

The workout page shows the plan's lifts and he cannot change one. `seed/alternates.json` lists alternates for each of the 218 movements, grouped by a reason: no barbell, no bench, no pull-up bar, no cable or machine, five body areas (knee, hip, low back, shoulder, elbow or wrist), low impact and any discomfort. In the prototype an "Alt" button on a lift opens that list by reason; he can make the swap hold for every later workout ("always"), and lifts are also swapped by themselves from the body areas he gave in setup. Swaps for a body area at plan setup are part of FNS-007, and Stop · Pain on a lift offers only "skip this lift" or "end the workout", never another lift (FNS-008); both are proposed in pull request #109. On 2026-11-28 the maintainer kept a question about where it hurts out of the pain screens (record `2026-11-28-fns-008-item-7-one-emergency-line`). The app stores nothing about his body (FNS-004, approved). When he swaps a lift on the workout page, what can he pick from?

- **A.** For this session only, he picks from the alternates the seed lists for missing equipment or low impact; alternates for a body area come only through plan setup. Claude's pick.
- **B.** For this session only, he picks from every reason the seed lists, the five body areas and any discomfort included, as the prototype does.
- **C.** No swap on the workout page; a lift changes only through plan setup, as FNS-007 proposes.

**Why A:** it gets him round a missing bar or a bad knee for jumping today without the workout page asking where it hurts, which the maintainer has kept out of the pain screens, and leaves body areas to the screened plan.

**A in full.** He sees "Alt" on a lift that has alternates for equipment or low impact, the list under those reasons, and once he picks one, the new lift in its place with "Swapped from Back Squat". On a lift where he tapped Stop · Pain (FNS-008, if built) no Alt is offered: its two outcomes stand. It costs a medium slice: the list, one more field on a session's exercise row for the planned movement (a schema change with its migration), the summary, and tests including close and reopen. "Last time" follows the lift he actually did (U3). Later, any feature that reads sessions has to read the swap. Privacy: no reason is stored. The planned movement and the fact of a swap stay on the phone: a workout that is sent (FNS-005) or shared carries only the movement he did, like any other exercise. Safety: the list carries the seed's own line that the swaps are general guidance, not medical advice, and an alternate is not checked against his plan setup's restrictions (FNS-007 leaves that to a feature of its own), which the list says. No scoring or licence consequence.

**Pros of A:** Gets him round missing equipment or a bad knee for jumping · The workout page never asks where it hurts.

**Cons of A:** Medium slice with a schema change.

**B in full.** He sees A, and the body areas and "Any discomfort" among the reasons. B changes two contracts, so choosing it is also a decision to change them after the answer, with prompt P18: FNS-004 as approved asks nothing about his body, and FNS-008 (proposed) gives a man in pain only "skip this lift" or "end the workout". Under B a swap picked by a body area is kept out of anything sent, shared or scored, like every swap. It costs the same as A, and those two changes. Later, the workout page holds a list by body area beside FNS-008's Stop · Pain, and the two have to agree: B offers another lift for a sore knee, which Stop · Pain does not. Privacy: as A; no reason is stored, but a man who picks "Knee" has told the app where it hurts for that moment. Safety: a man in pain is offered a loaded lift with no one to check it. No scoring or licence consequence.

**Pros of B:** Every prototype reason, body areas included.

**Cons of B:** Changes two contracts (FNS-004, FNS-008) · The workout page asks about his body.

**C in full.** He sees the plan as it is, and changes a lift only by changing his answers in plan setup. It costs nothing here. Later, a man without a bar on one day has no way round it but to skip the lift. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing here.

**Cons of C:** A man without a bar on one day can only skip the lift.

A lasting swap ("always swap this lift", as the prototype offers) is plan data and is left to plan setup (FNS-007) in every choice.

## Answer

**A.** For this session only, he picks from the alternates the seed lists for missing equipment or low impact; alternates for a body area come only through plan setup.

Proposed by sfcsmithc-afk in [answer 251](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/251). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Swaps" item of the workout page in the proposed section "the rest of the workout page" of FNS-004 (`docs/features/workout-logging/feature.md`), which marks it BLOCKED, and the Atlas item `c-workout-swaps`. Automatic swaps from body areas, and lasting swaps, are FNS-007's in every choice.

This record does not decide plan setup (FNS-007), which alternates the seed lists, or anything about points, and it does not approve the section.

## Source

`seed/alternates.json`; the prototype v254 (`openSwap`, `drawSwap`, `effSwap` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; FNS-004's rules U3 and "Nothing about the body"; FNS-007 and FNS-008 in pull request #109; the record `2026-11-28-fns-008-item-7-one-emergency-line`. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-workout-area`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 251](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/251), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
