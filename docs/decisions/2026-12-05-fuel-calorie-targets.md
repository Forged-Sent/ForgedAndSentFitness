---
kind: decision
decision_id: 2026-12-05-fuel-calorie-targets
title: Does the app suggest a daily calorie target?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011
supersedes: none
atlas_item: c-fuel-targets
code: Fuel-Q1
---

## Question

In the prototype, Settings works out a daily calorie target from his age, height, weight and activity, with a pace for losing fat of up to 1.5 lb a week, raises anything under 1,500 kcal to 1,500 with "Talk to your doctor before eating lower", and sets protein and fat from it. It also offers a mode for a man who does not count calories: "If counting has been unhealthy for you before, this is the right call". This matters only if Fuel has a food log (record `2026-12-05-fuel-first-release`). Does the app suggest a target?

- **A.** No: he types his own targets, or leaves them blank. Claude's pick.
- **B.** Yes, worked out from his age, height, weight and activity, as the prototype does, with a floor and a line to talk to his doctor.
- **C.** Yes, as in B, but only after its wording and numbers have been read and approved by a clinician.

**Why A:** a number from the app reads as advice, and a man can bring his own from whoever guides him.

**A in full.** He sees empty target boxes he can fill in, and bars against them once he does. It costs the fields and their tests. Later, a calculator can be added. Privacy: targets stay on the phone. Safety: the app gives no advice. No scoring or licence consequence.

**B in full.** He enters his body numbers and sees a target and macros. It costs the calculator, its fields, the floor and warning, and tests. Later, the app owns the advice and has to keep it right. Privacy: age, height and weight are body data and stay on the phone (Q8's pattern). Safety: a pace for losing fat and a floor are health advice in the app's voice, for men some of whom count to their harm. No scoring or licence consequence.

**C in full.** He sees B, with wording a clinician has approved. It costs B, and a clinician's review and sign-off before it ships. Later, each change to the advice goes back to review. Privacy as B. Safety: reviewed advice, still advice. No scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: targets in Settings, the macro bars, and the targets part of the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED.

This record does not decide whether there is a food log, the "I don't count calories" mode, or any body data beyond targets, and it does not approve FNS-011.

## Source

The prototype v254 (`calcPlan`, the targets section of Settings, `FOOD_MODES` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; Q8 on the Decisions page. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

### Research

2026-12-07

A catalogue can supply energy for a selected portion, and a photo can help suggest that portion. In the weighed-food image study, portion and energy estimates varied by model and serving size. The study evaluated what was on the plate. It provides no evidence for how much a particular man should eat. A confirmed meal can therefore be useful under any of the existing target choices, including leaving a target blank. [S006] [S133] [S223]

If a target is used for a bar or a guide response, the open choice determines who supplies or reviews the number. A low total, incomplete diary or estimated meal gives the guide no authority to prescribe a deficit. Nutrition stays private and eating less earns no points. [S003] [S223] [S226]

[Fuel report](../research/2026-12-ai-guide-and-fuel/fuel.md#3-photo-entry) · [T2 on portion estimates](../research/2026-12-ai-guide-and-fuel/trade-studies/T2-photo.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
