---
kind: decision
decision_id: 2026-12-06-today-weigh-in
title: Does Today have a weekly weigh-in, and where is his body weight kept?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002, FNS-004, FNS-005
supersedes: none
atlas_item: c-today-weigh
code: Today-Q8
option: B
proposed_by: sfcsmithc-afk
answer_number: 242
updated: FNS-002, FNS-004, FNS-005, P05
---

## Question

The app stores and asks for nothing about his body (FNS-004, approved), and Today shows no weigh-in. Q8 is decided: "Journal and body data: device-only for the pilot", with a manual export. Body measurements never appear in a group read (`AGENTS.md`). In the prototype, on his Sabbath only, Today shows a Weigh-In box: he types what the scale reads, he is told it is private and seen only by him on a weekly weight chart in Train, and the box checks (worth a point). Does Today have a weekly weigh-in, and where is his body weight kept?

- **A.** On his Sabbath a weigh-in card, not one of the boxes: he types his weight, which never leaves his phone for any server, is shown to him on Train as a chart, and never counts toward his ring or a full day. Claude's pick.
- **B.** As A, but as a Weigh-In box that counts toward his ring on his Sabbath, as the prototype.
- **C.** No weigh-in in the first release: the app keeps nothing about his body, as FNS-004 was approved.

**Why A:** it is the body data Q8 already placed on his phone for the pilot, once a week, private, and a man who would rather not weigh himself never sees an unfilled box for it.

**A in full.** He sees, on the weekly rest day of his stored plan (on Sunday, the default plan's rest day, if he has no stored plan; a stop by plan setup's health check does not change it), a card above Today's boxes, "Sabbath weigh-in", that opens a page with one box in pounds, the last weigh-in as a hint, and "Save weight"; on Train, a chart of his weigh-ins. Whether that box uses the app's own keypad is FNS-009's open item, in pull request #109. It costs a medium slice: a weight per date in his database file, the card, the Train chart (the proposed section on Train in pull request #132, whose Atlas item waits on Today's weigh-in), and tests. It amends FNS-004's rule that the app stores nothing about his body, for this one value, after the answer with prompt P18. Later, a weight read from the phone's health store is possible only as the open health-import question of the steps and health data contract allows. Privacy: the weight, when he weighed in and the card's state are never sent to the project (not with his days under FNS-005, not in a group read, a log line or a score); in an export only as an export record decides. The phone's own backup copies his database file, as it copies the journal (kept on for the journal by the maintainer on 2026-11-17); whether body data should be kept out of that backup is not decided here. Safety: a weekly number, with no target, no comparison and no advice. No scoring or licence consequence.

**Pros of A:** Private, once a week, on his phone only, as Q8 allows · A man who would rather not weigh himself never sees an unfilled box.

**Cons of A:** Medium slice · Keeps body data on the phone.

**B in full.** He sees A as a Weigh-In box among Today's boxes on his Sabbath, which his ring counts that day. It costs A and the box's rules on Today. Later, a man who skips the weigh-in sees an unfilled ring every Sabbath. Privacy as A: the box's check is never sent either. Scoring: none; the ring is his alone. Safety as A, and a small push to weigh in weekly. No licence consequence.

**Pros of B:** Matches the prototype's Sabbath box.

**Cons of B:** A man who skips it sees an unfilled ring every Sabbath · A small push to weigh in weekly.

**C in full.** He sees what he sees today, and Train's weight chart stays unbuilt. It costs nothing. Later, a weigh-in is added on its own. No privacy, safety, scoring or licence consequence.

**Pros of C:** Costs nothing; the app keeps nothing about his body.

**Cons of C:** No weight chart on Train.

## Answer

**B.** As A, but as a Weigh-In box that counts toward his ring on his Sabbath, as the prototype.

Proposed by sfcsmithc-afk in [answer 242](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/242). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Sabbath-only weigh-in box" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED; Train's weight chart, which waits on this (FNS-004's proposed section on Train); and the Atlas item `c-today-weigh`.

This record does not decide progress photos (record `2026-12-06-today-progress-photos`), the health store (the steps and health data contract), export, or points, and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-004 ("Nothing about the body"); `AGENTS.md`; `seed/tasks.json` (`t_weigh`); the prototype v254 (`openWeigh`, `drawWeightChart`, `isWeighDay` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 242](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/242), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
