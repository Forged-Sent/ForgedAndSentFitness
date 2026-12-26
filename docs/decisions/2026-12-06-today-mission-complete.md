---
kind: decision
decision_id: 2026-12-06-today-mission-complete
title: When every box is checked, what does Today do, and which boxes count?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting Today's remaining cards and boxes as a proposed section of FNS-002
affects: FNS-002
supersedes: none
atlas_item: c-today-complete
code: Today-Q4
option: A
proposed_by: sfcsmithc-afk
answer_number: 237
updated: FNS-002, P05, docs/knowledge/WORK.md
---

## Question

Today's ring counts the boxes that are active that day: a box drawn as "Not active yet" is not one, and the Workout box on a rest day is left out (FNS-002 and FNS-004, approved). Nothing marks a day where every box is checked. In the prototype a banner says "Every box checked. Mission accomplished." and, once a day, a dialog shows one of eight lines, each with a verse ("Every box checked. You showed up for God, your family and your brothers today. That is what a man does."); the prototype counts every box, his own habits included. The streak counts devotional days (Q6), and review finding R4 found three meanings of a full day in the prototype. When every box is checked, what does Today do, and which boxes count?

- **A.** When every program box active that day is checked, a line on Today and, once that day, a short dialog with a line and a verse; his own habits and the Sabbath weigh-in and photos boxes do not count. Claude's pick.
- **B.** As A, with his own habits counted too, as the prototype counts them; the Sabbath weigh-in and photos still do not count.
- **C.** Only the quiet line on Today, with the boxes of A; no dialog.
- **D.** Nothing marks a full day.

**Why A:** a full day is worth marking once, with scripture, and counting only the program's boxes keeps a man's private habits and his body out of what makes a day complete.

**A in full.** He sees "Every box checked today." under his boxes and, the first time each day the last box is checked, a dialog with a line and its verse and a button to close it. It costs a small slice: the rule (the program's boxes the ring counts, without habits or Sabbath body boxes), the line, the dialog, a mark on the phone that it was shown that day so a restart does not show it again, and tests on a rest day, a day with boxes not yet active, and after a restart; the verses from bundled scripture under Q7 as a whole (BSB by default, the ESV tab within Q7's limits and with its notice), never typed. Later, as boxes become active, a full day asks more of him. Privacy: none; nothing is sent. Scoring: a full day changes no streak and earns nothing. Licence: as Q7.

**Pros of A:** Marks a full day once, with scripture · Keeps private habits and his body out of what makes a day complete.

**Cons of A:** Small slice, plus a daily mark and tests.

**B in full.** He sees A, and an unchecked habit keeps the day from being full. It carries over the prototype's counting of habits and leaves out its Sabbath weigh-in and photos, which the prototype also requires on the Sabbath. It costs A and the habits in the rule, with tests for a day with one habit unchecked and a day with none named. Later, a habit he named privately decides whether Today celebrates. Privacy: none beyond the habits record. Scoring and licence as A.

**Pros of B:** Counts his own habits too, as the prototype does.

**Cons of B:** A private habit decides whether Today celebrates.

**C in full.** He sees the line only. It costs less than A: no dialog, no verses, no daily mark. Later, a dialog can be added. No privacy, safety, scoring or licence consequence.

**Pros of C:** Cheaper: just a line.

**Cons of C:** No celebration moment.

**D in full.** He sees nothing new. It costs nothing. Later, it can be added. No privacy, safety, scoring or licence consequence.

**Pros of D:** Costs nothing.

**Cons of D:** A full day goes unmarked.

## Answer

**A.** When every program box active that day is checked, a line on Today and, once that day, a short dialog with a line and a verse; his own habits and the Sabbath weigh-in and photos boxes do not count.

Proposed by sfcsmithc-afk in [answer 237](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/237). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Mission-complete dialog" item of Today, in the proposed section "Today's remaining cards and boxes" of FNS-002 (`docs/features/today-devotional/feature.md`), which marks it BLOCKED, and the Atlas item `c-today-complete`.

This record does not decide the streak (Q6), which boxes become active (their own records), or points, and it does not approve the section.

## Source

FNS-002 (the ring and its counts); FNS-004's rest-day rule of 2026-11-21; Q6 and Q7 on the Decisions page; review finding R4; the prototype v254 (`MISSION_DONE`, `openMissionDone`, `celebrateSoon` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-today`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 237](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/237), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
