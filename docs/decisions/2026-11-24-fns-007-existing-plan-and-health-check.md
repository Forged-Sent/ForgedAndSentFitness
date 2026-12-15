---
kind: decision
decision_id: 2026-11-24-fns-007-existing-plan-and-health-check
title: Is a man who already has a plan asked the health check before his next workout?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q1
---

## Question

From the failure section of [FNS-007](../features/plan-setup-and-screening/requirements.md): today every member in Flutter gets the Forged program, a full gym and rest on Sunday, without a health check. When plan setup arrives, is a man who already has a plan asked the health check before his next workout? Already decided: the health check is the four questions of the maintainer's prompt, with no time limit on "recent surgery"; Foundation is mandatory for a beginner and a choice for others; heavy singles are blocked for beginners only (record `2026-11-28-fns-007-items-1-to-5-prototype-answers-hold`). A red-flag answer stops plan building, and his devotional, journal and brothers stay open to him (FNS-007). The default plan has heavy singles: Forged day 15 ends its back squat with a single at RPE 9 (`seed/workouts.json`).

- **A.** Before his next workout he answers the health check, the four questions and the body areas; his plan stays as it is, with swaps for any area he names, unless a red flag puts it on hold.
- **B.** Before his next workout he goes through the five steps of setup, with his program, rest day and lifting days filled in, and trains on the plan he confirms. Claude's pick.
- **C.** He is not asked: his plan carries on, and Train offers plan setup with the health check for when he chooses. This is what the prototype v256 does.

**Why B:** the default plan has heavy singles at RPE 9, and only the full setup learns whether he is a beginner, so only B meets the maintainer's acceptance that no beginner is placed on a single above RPE 7.

**A in full.** Before his next workout a screen asks the four red-flag questions and the body areas to work around. If he answers none, his plan goes on as it was, with swaps for a body area he names. A red flag puts his plan on hold with "Talk with your clinician first". A workout he has already started is not interrupted. It costs the health-check step of setup shown on its own, and a check before Start with its tests. Later, his goal, level and equipment are still the defaults he was given, so the plan is fitted to him only when he runs setup himself. Safety: every man training on a plan has answered the four questions; but his level is not asked, so a beginner on the default plan keeps Forged's heavy singles and gets no Foundation. Privacy: his answers are kept on the phone only, as every screening answer is (FNS-007). Scoring: none of its own; as for any red flag, a plan on hold has no workout to finish, and only a finished workout checks the Workout box (FNS-004). No licence consequence.

**Pros of A:** Asks the red-flag questions before his next workout · His plan stays as it is.

**Cons of A:** A beginner on the default plan keeps its heavy singles.

**B in full.** Before his next workout he goes through the five steps. His program, rest day, lifting days and fourth day are filled in from his plan; he answers his goal, level, equipment and the health check. A beginner starts Foundation for four weeks and gets no heavy single; a red flag puts his plan on hold. A workout he has already started is not interrupted. It costs setup itself, which FNS-007 builds anyway, plus the same check before Start as A. Later, if he picks another program, whether his day count starts again is record `2026-11-24-fns-007-program-change-and-day-count`; and a man in the pilot meets five steps before a workout he expected to start. Safety: every man training on a plan has answered the four questions, and the beginner rules reach men who were given the default plan. Privacy and scoring: as A. No licence consequence.

**Pros of B:** The only choice that learns whether he is a beginner · Meets the maintainer's acceptance for the default plan's heavy singles.

**Cons of B:** He must go through all five setup steps · Costs setup itself first.

**C in full.** Nothing stops him. Train shows a way into plan setup and the health check, and he goes through it when he chooses, as in the prototype v256. It costs nothing beyond setup. Later, a check added after men have trained for weeks raises this question again. Safety: a man may go on training without ever answering the four questions, and a beginner on the default plan keeps Forged's heavy singles until he runs setup. No privacy, scoring or licence consequence: nothing is asked until he chooses.

**Pros of C:** Nothing stops him; as the prototype.

**Cons of C:** He may train without ever answering the four questions · The question returns later.

## Answer

Not answered yet.

## Consequences

What an existing member sees when plan setup arrives is not built until this is answered.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
