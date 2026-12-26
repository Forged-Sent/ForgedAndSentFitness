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

**Pros of A:** Turns on Hydrate with no rule about eating · Small change; nothing leaves the phone.

**Cons of A:** Calories stays faded all first release · Calories needs its own answer later.

**B in full.** He sees two boxes he can tap, like the devotional's, with nothing measured. It costs a small change to Today and its tests, and no Fuel data at all for the boxes. Later, if Fuel measures water or food, the two ways of checking have to be reconciled. Privacy: nothing is measured, and the boxes are never in a group read. Scoring: none; each check counts toward Today's ring. No safety or licence consequence.

**Pros of B:** Small change; no Fuel data needed · Nothing is measured.

**Cons of B:** If Fuel measures later, two ways of checking must be reconciled.

**C in full.** He sees both boxes check by themselves from his numbers. It costs a food log and targets first, then Today's rules. Later, the Calories box rewards eating within a band below his target, and a fast checks it: close to the points for eating less that `AGENTS.md` rules out. Each check counts toward Today's ring and earns no points. Privacy: the box's state is derived from private food totals and a private fast, so it is never in a group read or a score, whatever S4b decides. Safety: a box that rewards eating less may harm a man for whom counting has been unhealthy; the prototype itself offers him a way to stop counting. No licence consequence.

**Pros of C:** Both boxes check themselves, as in the prototype.

**Cons of C:** Needs a food log and targets first · Rewards eating less, close to what AGENTS.md rules out · May harm a man for whom counting has been unhealthy.

Open note, 2026-12-26: sfcsmithc-afk answered "None of these" in [answer 238](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/238), and the maintainer accepted that. Nothing is decided. The choices above need another look.

What sfcsmithc-afk wrote, as typed:

```
> Hydrate checks itself when he reaches his water goal. Calories is a box he checks himself to say whether he met his calorie goal. The Fuel food log stays optional for tracking what he ate.
```

## Answer

Not answered yet.

## Consequences

What waits on it: Today's Hydrate and Calories boxes, and the boxes part of the proposed contract FNS-011 (`docs/features/fuel/requirements.md`), which marks this BLOCKED. A change to Today's rules is a change to FNS-002 too, made after the answer with prompt P18.

This record does not decide whether boxes are ever shared with the group (S4b), the water goal's number, or points, and it does not approve FNS-011.

## Source

FNS-002 (`docs/features/today-devotional/feature.md`) for Today's boxes; Q3 and Q5 on the Decisions page; `AGENTS.md`; the prototype v254 (`derive` and `CAL_WINDOWS` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-fuel`.
