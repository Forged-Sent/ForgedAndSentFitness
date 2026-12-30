---
kind: decision
decision_id: 2026-12-16-fns-005-k100-rules-cannot-read-his-words
title: Whether the server may take the words of a workout as the phone sends them
status: open
decided_on:
decided_by: maintainer
recorded_from: the fresh review of S4a slice 1, 2026-12-16
affects: FNS-005
supersedes: none
---

## Question

A finished workout carries a few words of the program: its title and type, each exercise's name, movement and prescription, each set's target, and the plan's program and equipment. FNS-005 says no note, no health answer and nothing he typed may be among them. The server's rules hold each field to a length and refuse every extra field, as the approved table says. They cannot tell a program's words from any other words. So a faulty or altered phone of his could store private words in those fields, on his own path, where only he can read them. Is that acceptable?

- **A.** Keep the rules as the table says. The app sends only the program's own words, and a test on the phone proves it. Claude's pick.
- **B.** Send only the ids of the program, workout and exercises, and let each phone look the words up.
- **C.** Let the rules accept only the words of the seeded program, from a list kept in the rules.

**Why A:** only his own altered phone could do it, only he could read it, and the app's own test guards the case that matters.

**A in full.** What he sees: nothing. Cost: one test in the slice that sends workouts and the plan (P19, slice 7), for both: what is sent equals the program's words, and nothing from his journal, notes or health answers. Harder later: nothing. Privacy: the promise "no words of his are sent" rests on the app and its test, not on the server.

**Pros of A:** nothing to change · workouts still read right after the program changes

**Cons of A:** the server cannot prove the promise

**B in full.** What he sees: nothing at first. If the program's words change later, an old workout shows the new words, unless every old version is kept in the app. Cost: the table, the rules, the download and the phone's storage change, and the contract is reviewed again. Harder later: an exercise he adds himself has no id to look up. Privacy: the server holds no words at all, if the rules also hold each id to a fixed form; today a movement's id is its name.

**Pros of B:** no words on the server, so none can be private

**Cons of B:** a change to the approved contract · a movement needs an id that is not its name · old workouts depend on old lists

**C in full.** What he sees: nothing, until the program changes before the rules do: then his workouts are refused and stay on the phone. Cost: a generated list in the rules and a check that keeps it equal to the program. Harder later: every program change needs the rules released first. Privacy: as B, for the listed fields.

**Pros of C:** the server enforces the promise

**Cons of C:** a rules release for every program change · a late release stops workouts from being stored

## Answer

Not answered yet.

## Consequences

Waits on it: nothing in slices 1 to 6. Slice 7 of P19, which sends workouts, builds the answer. It is listed as known problem K100 of FNS-005. This record does not change the contract's approval.

## Source

Found by the fresh review of S4a slice 1 (pull request 171) on 2026-12-16, at `firebase/firestore.rules`, `isFinishedSession`, `isExercise`, `isSet` and the plan's check.
