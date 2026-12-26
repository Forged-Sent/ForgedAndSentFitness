---
kind: decision
decision_id: 2026-12-06-keypad-weight-steps
title: Does the keypad offer a weight step smaller than 5 pounds?
status: open
decided_on:
decided_by: maintainer
recorded_from: "the overnight run of 2026-12-06, bringing pull request #109 up to date"
affects: FNS-009
supersedes: none
code: Timer-Q2
---

## Question

The keypad of FNS-009 (set timer and keypad, proposed in pull request #109), approved as a mockup on 2026-11-24, has weight shortcuts of minus 5, plus 5 and plus 10 pounds. FNS-009 leaves open smaller jumps of 2.5 pounds, which a man with small plates or a dumbbell rack that rises by 2.5 would use. The workout already stores a weight in pounds with one decimal place (FNS-004), so 2.5 can be stored either way. Does the keypad offer a smaller step?

- **A.** The approved steps only, minus 5, plus 5 and plus 10; a change of 2.5 is typed on the number keys. Claude's pick.
- **B.** Two more shortcuts, minus 2.5 and plus 2.5, beside the approved ones.
- **C.** He chooses his smallest step once, 2.5 or 5, and the minus and plus keys use it.

**Why A:** the keys stay as he approved them, and any weight, 2.5 included, can already be typed.

**A in full.** He sees the keypad as approved; for 137.5 he types it. It costs nothing beyond FNS-009. Later, adding a key is a small change. No privacy, safety, scoring or licence consequence.

**Pros of A:** Keys stay as approved; 2.5 can be typed.

**Cons of A:** 2.5 changes need typing.

**B in full.** He sees two more keys on the weight page of the keypad. It costs two buttons with labels for screen readers and their tests, and a little less room on a small phone. Later, nothing to keep in step. No privacy, safety, scoring or licence consequence.

**Pros of B:** One-tap 2.5 changes.

**Cons of B:** Less room on a small phone.

**C in full.** He sets his smallest step once, and the minus and plus keys move by it. It costs B's tests plus a setting, where it lives, and its tests. Later, it is one more setting; as proposed it stays on the phone, and whether it travels with his account would be a question of its own (S4a's open question W3 is about his workout plan, not a setting like this). No privacy, safety, scoring or licence consequence while it stays on the phone.

**Pros of C:** Fits how he loads the bar.

**Cons of C:** One more setting to build and test.

## Answer

Not answered yet.

## Consequences

What waits on it: the keys on the weight page of FNS-009's keypad. The keypad's reps keys, the timer and what a set stores do not wait on it.

This record does not approve FNS-009 and does not change the weight limits of FNS-004.

## Source

FNS-009's line "Open, not decided: ... smaller weight jumps (2.5 lb)" (`docs/features/set-timer-and-keypad/feature.md`, pull request #109), from the mockups the maintainer approved on 2026-11-24. Weight in pounds with one decimal place is FNS-004's (`docs/features/workout-logging/feature.md`, number limits). Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/health-contracts-flutter`.
