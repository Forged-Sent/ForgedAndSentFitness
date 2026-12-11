---
kind: decision
decision_id: 2026-12-06-keypad-other-boxes
title: Does the app's own keypad open on number boxes outside a workout?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-009
supersedes: none
code: Timer-Q1
---

## Question

FNS-009 (set timer and keypad, proposed in pull request #109) opens the app's own keypad, in place of the phone's, on the reps and weight boxes of a workout. It leaves open whether that keypad opens on other number boxes: a weigh-in, steps, water. None of those boxes is built in Flutter. Water belongs to Fuel (FNS-011, proposed); steps had no contract on `main` when this was written; a weigh-in is a body measurement, which is private and stays out of every group read. Does the keypad reach those boxes?

- **A.** Reps and weight only: every other number box uses the number keyboard of the phone.
- **B.** The same keypad on every number box the app has, each with shortcuts of its own, written into the contract that builds the box.
- **C.** Not decided here: each later contract says whether its own box uses the keypad. Claude's pick.

**Why C:** the other boxes belong to contracts that are not written or not approved, and each of them knows what its own numbers need.

**A in full.** He gets the app's keypad in a workout and the phone's number keyboard everywhere else. It costs nothing beyond FNS-009. Later, a contract that wants the keypad for its box has to reopen this. No privacy, safety, scoring or licence consequence: a keypad changes how a number is typed, not where it is kept.

**Pros of A:** Costs nothing beyond FNS-009.

**Cons of A:** A contract that wants the keypad must reopen this.

**B in full.** Every number he types in the app is typed the same way, with shortcuts that fit the box (a glass of water, a step count). It costs the keypad built as a shared part with a set of shortcuts per box, and tests for each box, in each of those contracts. Later, every new number box needs its shortcuts chosen. No privacy consequence on its own: a weigh-in stays as private as its contract keeps it. No safety, scoring or licence consequence.

**Pros of B:** Every number typed the same way.

**Cons of B:** A shared keypad with shortcuts per box to build and test.

**C in full.** FNS-009 builds the keypad for reps and weight, and the contracts for Fuel, steps and a weigh-in each say whether their box uses it. It costs nothing now. Later, each of those contracts carries one more line. No privacy, safety, scoring or licence consequence.

**Pros of C:** Each contract decides what its own numbers need · Costs nothing now.

**Cons of C:** One more line in each later contract.

## Answer

Not answered yet.

## Consequences

What waits on it: whether FNS-009's keypad is built as a part other screens can use. The keypad on reps and weight does not wait on it.

This record does not approve FNS-009, FNS-011 or any contract for steps or a weigh-in, and does not decide whether the app has a weigh-in.

## Source

FNS-009's line "Open, not decided: ... the keypad on other number boxes (weigh-in, steps, water)" (`docs/features/set-timer-and-keypad/feature.md`, pull request #109), from the mockups the maintainer approved on 2026-11-24. Body measurements stay out of group reads by AGENTS.md. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
