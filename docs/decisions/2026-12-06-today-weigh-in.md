---
kind: decision
decision_id: 2026-12-06-today-weigh-in
title: Does Today have a weekly weigh-in, and where is his body weight kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002, FNS-004, FNS-005
supersedes: none
atlas_item: c-today-weigh
---

## Question

The app stores and asks for nothing about his body (FNS-004, approved), and Today shows no weigh-in. Q8 is decided: "Journal and body data: device-only for the pilot", with a manual export. Body measurements never appear in a group read (`AGENTS.md`). In the prototype, on his Sabbath only, Today shows a Weigh-In box: he types what the scale reads, he is told it is private and seen only by him on a weekly weight chart in Train, and the box checks (worth a point). Does Today have a weekly weigh-in, and where is his body weight kept?

- **A.** On his Sabbath a Weigh-In box: he types his weight, which is kept on his phone only and shown to him on Train as a chart; the box checks like any other. Claude's pick.
- **B.** No weigh-in in the first release: the app keeps nothing about his body, as FNS-004 was approved.
- **C.** As A, and the weight can also be read from the health store of the phone, if the open health-import question allows it and he does.

**Why A:** it is the body data Q8 already placed on his phone for the pilot, once a week, private, with nothing that compares him to anyone.

**A in full.** He sees, on the weekly rest day of his stored plan, a Weigh-In box that opens a page with one box in pounds, the last weigh-in as a hint, and "Save weight"; on Train, a chart of his weigh-ins. It costs a medium slice: a weight per date kept on the phone, the box's rules on Today, the Train chart (the proposed section on Train in pull request #132, Atlas item `c-train`, which waits on this), and tests. It amends FNS-004's rule that the app stores nothing about his body, for this one value, after the answer with prompt P18. Later, the weight is in an export only as an export record decides, and never in what S4a sends (FNS-005): not the weight, not the box's check, not when he weighed in. Privacy: on the phone only, never in a group read, a log line or a score. Safety: a weekly number, with no target, no comparison and no advice; nothing tells him to lose or gain. No licence consequence.

**B in full.** He sees what he sees today, and Train's weight chart stays unbuilt. It costs nothing. Later, a weigh-in is added on its own. No privacy, safety, scoring or licence consequence.

**C in full.** He sees A, and on the Sabbath the box may fill from his phone's health store. It costs A and a health connection for weight, which waits on the open question of what the app reads from the health store (written in the proposed steps and health data contract, in its own pull request): its permission, what happens when he takes it back, and whether a reading checks the box by itself. Later, one more permission and one more source to keep in step with the phone's health app, and a weight read that he did not type. Privacy: a weight read from the health store is kept as in A, and reading it is his choice; it is never sent or shared. Scoring: the box counts toward his ring only and earns nothing. Safety as A. No licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Sabbath-only weigh-in box" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED; Train's weight chart, which waits on this (FNS-004's proposed section on Train); and the Atlas item `c-today-weigh`.

This record does not decide progress photos (record `2026-12-06-today-progress-photos`), the health store (the steps and health data contract), export, or points, and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-004 ("Nothing about the body"); `AGENTS.md`; `seed/tasks.json` (`t_weigh`); the prototype v254 (`openWeigh`, `drawWeightChart`, `isWeighDay` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.
