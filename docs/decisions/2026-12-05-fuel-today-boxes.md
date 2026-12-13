---
kind: decision
decision_id: 2026-12-05-fuel-today-boxes
title: Do Today's Hydrate and Calories boxes become boxes he checks, and how?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-011 (Fuel)
affects: FNS-011, FNS-002
supersedes: none
atlas_item: c-fuel-boxes
code: Fuel-Q5
---

## Question

Today shows seven boxes. Hydrate and Calories are drawn faded and read "Not active yet" (FNS-002). In the prototype, Hydrate checks itself when his water reaches his goal, Calories checks itself when his day's calories land in a window around his target (for losing fat, 15% under to 10% over), and a fast day checks Calories by itself. Points are hidden until S4 (Q5), no point may come from eating less (`AGENTS.md`), and fasting earns nothing (Q3). Do the two boxes become boxes he checks, and how?

- **A.** Hydrate checks itself when his water reaches his goal; Calories stays "Not active yet" for the whole first release, and what it does once there is a food log is the record `2026-12-05-fuel-food-mode`; a fast changes no box. Claude's pick.
- **B.** Both become boxes he checks himself with one tap, on his honor, with no numbers behind them; a fast changes no box.
- **C.** As the prototype does: Hydrate from his water, Calories from landing in his calorie window, and a fast day checks Calories.

**Why A:** it turns on the box Fuel can stand behind with no rule about eating, and keeps Calories off until a rule for it is decided.

**A in full.** He sees Hydrate check when his water bar fills, and Calories still faded. It costs a small change to Today's rules, its tests and golden images. Later, Calories needs its own answer once food is logged. Privacy: the check is on his phone, like Today's other boxes; nothing of the total leaves, and the box is never in a group read. Scoring: none; a check counts toward Today's ring as other boxes do. No safety or licence consequence.

**B in full.** He sees two boxes he can tap, like the devotional's, with nothing measured. It costs a small change to Today and its tests, and no Fuel data at all for the boxes. Later, if Fuel measures water or food, the two ways of checking have to be reconciled. Privacy: nothing is measured, and the boxes are never in a group read. Scoring: none; each check counts toward Today's ring. No safety or licence consequence.

**C in full.** He sees both boxes check by themselves from his numbers. It costs a food log and targets first, then Today's rules. Later, the Calories box rewards eating within a band below his target, and a fast checks it: close to the points for eating less that `AGENTS.md` rules out. Each check counts toward Today's ring and earns no points. Privacy: the box's state is derived from private food totals and a private fast, so it is never in a group read or a score, whatever S4b decides. Safety: a box that rewards eating less may harm a man for whom counting has been unhealthy; the prototype itself offers him a way to stop counting. No licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: Today's Hydrate and Calories boxes, and the boxes part of the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. A change to Today's rules is a change to FNS-002 too, made after the answer with prompt P18.

This record does not decide whether boxes are ever shared with the group (S4b), the water goal's number, or points, and it does not approve FNS-011.

## Source

FNS-002 (`docs/features/today-devotional/feature.md`) for Today's boxes; Q3 and Q5 on the Decisions page; `AGENTS.md`; the prototype v254 (`derive` and `CAL_WINDOWS` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.

### Research

2026-12-07

Apple deliberately makes a denied read indistinguishable from a lack of matching samples. On Android an imported entry can also change or be deleted by its source. An empty or stale total is therefore insufficient evidence for a Calories or Hydrate box to say he missed a goal. A manually checked box, a locally derived box and a hidden box would each need different behavior on a day with incomplete records. [S099] [S102] [S226]

If he selects a numbers-hidden diary, this record still governs whether Today asks him about food. A box derived from a fast or a food total carries private information. The existing limits on fasting, group reads and scoring also apply to that derived signal. [S003] [S197] [S224] [S226]

[Fuel report](../research/2026-12-ai-guide-and-fuel/fuel.md#1-health-platforms) · [T5 on incomplete and duplicate health data](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
