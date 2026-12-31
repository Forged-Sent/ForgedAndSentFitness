---
kind: decision
decision_id: 2026-12-06-steps-goal
title: What step goal checks his Steps box?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-002
supersedes: none
atlas_item: c-steps-goal
code: Steps-Q5
option: B
proposed_by: sfcsmithc-afk
answer_number: 232
---

## Question

Today's Steps box reads "Not active yet" (FNS-002). In the prototype it checks itself at 10,000 steps, or 7,000 on his Sabbath, the same for every man. The Hydrate box's goal is an open record of the Fuel contract (`2026-12-05-fuel-water-goal`), whose pick is that he sets his own. The health check of plan setup can stop a man's plan at a red flag, and it asks for body areas to work around (FNS-007, proposed in pull request #109). What step goal checks his Steps box?

- **A.** He sets his own daily goal the first time he opens the box, and can change it; the app suggests no number. Claude's pick.
- **B.** 10,000 steps, or 7,000 on his Sabbath, for every man, as the prototype.
- **C.** No goal: he checks the box himself when he has walked as he meant to.

**Why A:** the right number differs from man to man, and the app has no coach to choose it for him.

**A in full.** He sees, the first time, "Your daily step goal" with a box for a number, and then the box checks when his steps reach it. It costs a small slice: one setting on the phone, the first-time page, and tests. Later, a man who sets a low goal checks it easily: under the scoring record's pick nothing is scored and it is his own business, but if that record lets the box count, or record `2026-12-06-health-who-sees` lets his group see it, a goal he sets himself makes the box easy to earn and a poor thing to compare; a changed goal applies from that day on, and each change is kept with its date so past checks and chart lines stay as they were. Privacy: the goal is a setting on his phone and never leaves it. Safety: no number is pushed on a man in pain or with a red flag. Scoring: none under the scoring record's pick. No licence consequence.

**Pros of A:** The right number differs from man to man · Small slice.

**Cons of A:** A low goal makes the box easy to earn and a poor thing to compare if it is ever shared or scored.

**B in full.** He sees the box check at 10,000 (7,000 on his Sabbath). It costs the least. Later, every man has the same goal whatever his body or his week, which is fair to compare if the box is ever shared or scored. Privacy: the goal says nothing about him; the check is as the other records keep it. Safety: 10,000 steps may be too much for a man whose plan stopped at a red flag; the app has no way to know. No licence consequence.

**Pros of B:** Costs the least · The same goal for everyone is fair to compare.

**Cons of B:** 10,000 may be too much for some men, and the app cannot know.

**C in full.** He sees a box he checks himself, like the devotional's, with no number. It costs the least; the box needs no health reading, though a count may still be read or typed for the chart if the other records keep one. Later, the box is his word alone: if record `2026-12-06-health-who-sees` lets his group see it, they see a check he gave himself, and scoring C of record `2026-12-06-health-scoring` cannot be built on it. Privacy: the check is kept as the kept record says. No safety or licence consequence; scoring as those records say.

**Pros of C:** Costs the least; no health reading needed.

**Cons of C:** The box is his word alone · Rules out scoring choice C of the health scoring record.

## Answer

**B.** 10,000 steps, or 7,000 on his Sabbath, for every man, as the prototype.

Proposed by sfcsmithc-afk in [answer 232](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/232). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Steps box in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED, Today's Steps box (FNS-002), and the Atlas item `c-steps-goal`.

This record does not decide what is read, kept or seen, or scoring (their own records), and it does not approve FNS-021.

## Source

FNS-002; the Fuel record `2026-12-05-fuel-water-goal`; FNS-007 in pull request #109; the prototype v254 (`STEPS_GOAL`, `STEPS_GOAL_SABBATH`, `stepGoal` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 232](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/232), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
