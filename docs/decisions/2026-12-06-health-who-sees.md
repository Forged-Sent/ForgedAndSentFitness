---
kind: decision
decision_id: 2026-12-06-health-who-sees
title: Can anyone else see his steps or his Steps box?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-006
supersedes: none
atlas_item: c-steps-seen
code: Steps-Q4
option: C
proposed_by: sfcsmithc-afk
answer_number: 316
updated: FNS-021, FNS-006
---

## Question

Nothing on Today is seen by anyone else yet; what a group can see of a man's boxes is S4b's (FNS-006), which waits for S4a. Injuries, symptoms, pain reports, body measurements and screening answers stay on the device unless the maintainer decides otherwise (his rule, as FNS-007 and FNS-008 quote it, proposed in pull request #109). In the prototype the Settings page says "The group sees your checked boxes, never the numbers", but the day's step count is written where every member can read it. Can anyone else see his steps or his Steps box?

- **A.** No one: neither the count nor the Steps box, until a record of its own, after S4b, says otherwise. Claude's pick.
- **B.** Once groups exist, his group may see that his Steps box is checked, never the count.
- **C.** Once groups exist, his group may see his daily step count.

**Why A:** a step count comes from his health data, and nothing about his body should reach his brothers by default; the box can be shared later by a decision made with S4b's.

**A in full.** He sees his box and his chart; nobody else sees either. It costs nothing more: tests that nothing from FNS-021 is in any group read. Later, S4b decides what of Today a group sees; the Steps box needs its own answer then. Privacy: nothing leaves him. No safety, scoring or licence consequence.

**Pros of A:** Nothing about his body reaches his brothers by default.

**Cons of A:** Brothers cannot cheer his walking.

**B in full.** He sees what A shows; his brothers see a checked Steps box beside his name. It costs server rules in S4b that carry the check and never the count, a consent he gives first, and tests. Later, a check says he walked his goal, which says a little about his health on a day he did not. Privacy: a box derived from health data is seen by his group; the check leaves the phone only for that, and nothing else does (not the goal, the source or the permission state). Licence and store review: a check made from a count read from the health store may be shown to other people only if the store's rules allow it, which the pull request that builds it checks; a check from a typed count needs only his consent. No safety consequence; scoring is the scoring record's.

**Pros of B:** Brothers see the box, never the number · Only after he consents.

**Cons of B:** A missed box says a little about his health that day.

**C in full.** He sees what A shows; his brothers see his number. It costs server rules, a consent he gives first, and the count in a group document. Later, every day's number is group data to keep and delete. Privacy: health data, a number a day, read by his group; a man who is ill or injured shows it. Safety: comparison of numbers between men with different bodies. Licence and store review: as B, and stricter, since a count read from the health store is the store's data itself. Scoring is the scoring record's.

**Pros of C:** Brothers see his number.

**Cons of C:** Health data read by his group every day · Invites comparison between different bodies.

## Answer

**C.** Once groups exist, his group may see his daily step count.

Proposed by sfcsmithc-afk in [answer 316](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/316). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the visibility rules of the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED, and the Atlas item `c-steps-seen`. B and C also wait on S4b (FNS-006).

This record does not decide what is read or kept, or scoring (their own records), and it does not approve FNS-021.

## Source

FNS-006 (`docs/features/groups-teams-board/requirements.md`, the S4b stub); `AGENTS.md`; the maintainer's rule on body data as FNS-007 and FNS-008 quote it (pull request #109); the prototype v254 (the health note in Settings; `openSteps` and the day's record in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 316](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/316), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
