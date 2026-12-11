---
kind: decision
decision_id: 2026-11-24-fns-007-item-6-foundation-easier-movements
title: Which three easier movements does Foundation use?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007
supersedes: none
code: Plan-Q3
---

## Question

Item 6 of [FNS-007](../features/plan-setup-and-screening/requirements.md): Foundation is level modifiers on his program for four weeks, mandatory for a beginner and a choice for others (record `2026-11-28-fns-007-items-1-to-5-prototype-answers-hold`); the modifiers the maintainer named on 2026-11-24 are one fewer set, effort 5 to 7 and low impact, and his prompt's Foundation has no singles. Which three easier movements does Foundation swap in? The first draft names hands-elevated push-up, band-assisted pull-up and knee plank as candidates. None of the three is in the movement library (`seed/movements.json`) today, and a movement is offered only when he has ticked everything it needs (FNS-007's design).

- **A.** The three the draft names: a hands-elevated push-up, a band-assisted pull-up and a knee plank, in place of the full movement for his four weeks. Claude's pick.
- **B.** Two of them, the hands-elevated push-up and the knee plank; the pull-up stays the one his program and equipment give him, at Foundation sets and effort.
- **C.** None: Foundation changes sets, effort, impact and singles, and swaps in no easier movement. This is what the prototype v256 does.

**Why A:** they are the candidates already named, and an easier form lets a man who cannot yet do the full movement still do the work of the day.

**A in full.** For his four weeks of Foundation, where his program has a push-up, a pull-up or a plank, he sees the easier form with its own how-to; from week 5 the full movements return. The band-assisted pull-up needs a pull-up bar and a band, so under the matching rule it is offered only when he ticked both; the build has to say what he gets without them. In the programs the plank is on recovery days only (`seed/workouts.json`), so the knee plank changes a recovery day, not a lifting day. It costs three movement entries in the library, each with a how-to, the swap rule with a test for each, and the case with no band. Later, which push-up forms the easier one replaces has to be written down (the programs also have diamond and pike push-ups), and what he logged on the easier form is not his last time for the full movement in week 5. Safety: in his first four weeks a beginner meets a form of each he can do, in line with the rule that the app takes the easier option. No privacy, scoring or licence consequence: the Workout box is checked by finishing, whatever the movement (FNS-004).

**Pros of A:** A beginner can still do the day's work · The candidates are already named.

**Cons of A:** The band pull-up needs a bar and a band; the build must say what he gets without them.

**B in full.** The push-up and the plank as in A. Where his program has a pull-up, he gets the pull-up his equipment gives him, with Foundation's fewer sets and lower effort. It costs two movement entries instead of three, and no rule for a band. Later, an easier pull-up added after the pilot starts is a question of its own. Safety: a beginner may meet a pull-up he cannot yet do; he can leave its sets empty and still finish (FNS-004). No privacy, scoring or licence consequence.

**Pros of B:** Two entries, no band rule.

**Cons of B:** A beginner may meet a pull-up he cannot yet do.

**C in full.** Foundation is its level modifiers only. He sees the movements his program and equipment give him, with one fewer set, effort 5 to 7, low impact and no heavy single, as the prototype v256 builds it. It costs nothing beyond the modifiers. Later, easier movements can be added once the library's coaching files land (FNS-007 says they land on another branch), as a change to Foundation with its own question. Safety: a beginner meets full push-ups, pull-ups and planks from his first week, at fewer sets and lower effort. No privacy, scoring or licence consequence.

**Pros of C:** Costs nothing beyond the modifiers; as the prototype.

**Cons of C:** No easier forms for beginners.

## Answer

Not answered yet.

## Consequences

Foundation's movement swaps are not built until this is answered. The rest of Foundation (four weeks, mandatory for a beginner, a choice for others) is decided.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
