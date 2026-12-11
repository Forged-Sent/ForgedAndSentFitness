---
kind: decision
decision_id: 2026-12-05-prototype-reads-the-weight-field
title: Should the prototype read whether a set needs a weight from seed/, as the app now does?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, part 1
affects: FNS-004
supersedes: none
code: Workout-Q3
---

## Question

The Flutter app now reads whether a set needs a weight from `seed/movements.json` (`weightByEquipment`), and no longer from the movement's name ([FNS-004](../features/workout-logging/feature.md), proposed addition "whether a set needs a weight comes from `seed/`"). The prototype, `index.html`, still decides it from the name, in `needsWeight` and `canAddWeight`. Its embedded copy of `seed/` carries the new field, unread: the instructions for that change said not to change the prototype's code, because Flutter is the pilot app. Today the two give the same answer for every name. They differ as soon as a value in `seed/` is changed, which the open question `2026-12-05-which-doubtful-names-change-their-weight-setting` may do.

- **A.** Leave the prototype as it is. What a man sees: nothing in the app; in the prototype, the weight boxes the name rule gives. Cost: none. Harder later: every value changed in `seed/` shows differently in the prototype, so a colleague comparing the two sees a weight box in one and not the other, and the parity page has to list each. Privacy, safety, scoring, licence: none.
- **B.** The prototype reads the field too: `needsWeight` and `canAddWeight` answer from the embedded copy of `seed/movements.json`, and the name rule leaves the prototype. What a man sees: nothing in the app; in the prototype, the same weight boxes as the app, for every name, also after a value is changed. Cost: a change of a few lines to `index.html`, a new `versions/` file if it is recorded as a milestone, and a prototype review; the prototype has no test that would show the change is faithful, so it is checked in the preview by hand. Harder later: nothing; one source for both, as decision L11 already has for the rest of the workout content. Privacy, safety, scoring, licence: none. Why: it keeps the one source that L11 chose, at the cost of a small prototype change, so the prototype stays a true picture of the app for the colleagues who use it. Recommended.
- **C.** Read the field in the prototype only once a value is changed. What a man sees: the same as A until a value changes, then the same as B. Cost: the same as B, later, and someone has to remember it. Harder later: a value changed without this step leaves the two apart. Privacy, safety, scoring, licence: none.

**Pros of A:** Costs nothing.

**Cons of A:** Each changed seed value shows differently in the prototype · The parity page has to list every difference.

**Pros of B:** One source for both, as decision L11 already has · The prototype stays a true picture of the app.

**Cons of B:** A small prototype change, checked by hand in the preview.

**Pros of C:** No change until it matters.

**Cons of C:** The same cost as B, later · Someone has to remember it.

## Answer

Not answered yet.

## Consequences

Until it is answered, the prototype's code is unchanged and decides from the name, and its embedded copy of `seed/` carries the field unread. `docs/knowledge/PROTOTYPE-PARITY.md` says the two take this from different places. This record does not decide any value of the field: that is record `2026-12-05-which-doubtful-names-change-their-weight-setting`.

## Source

Raised in the overnight run of 2026-12-05, part 1, on branch `claude/seed-weight-field`. The maintainer's instructions for that run said not to change the prototype's code, and that whether the prototype should read the field too is a question for him, as an open record.
