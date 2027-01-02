---
kind: feature-spec
feature_id: FNS-011
status: proposed
risk: high
owner: maintainer
source_ref: claude/contract-fuel
source_sha: 4f26f6e301be26dc37a7162fbe8d34181a47e719
approved_by: none
test_plan: water total kept across close and reopen on a real SQLite file, water changes never leave the phone, fasting today kept and private, Hydrate box rules on Today, nothing from Fuel in any shared or logged output, export includes Fuel data, erasing the phone's data removes it while an ordinary sign-out keeps it, text scale 1.3 and 390 by 844 golden images in dark and light; food log and targets tests only if their records choose them
verified_tests: none
implementation_paths: none
verification: none
---

# Fuel: water, fasting and food, kept private

**Proposed, not approved, and not built.** Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-fuel`: the Fuel tab (today a titled placeholder), and Today's Hydrate and Calories boxes, which read "Not active yet".

## What is already decided

- **Q3** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): fasting is private by default, with an explicit "ask the brothers to pray" action, and earns no points. Where the ask goes is parked for S4b (question B8 of [FNS-006](../groups-teams-board/requirements.md)).
- **`AGENTS.md`**: nutrition must not appear in group queries, and there are no points for eating less.
- **Q5**: point values are hidden until S4. **Q6**: the streak counts days with the devotional done.
- **Q8**: journal and body data are kept on the phone for the pilot, with a manual export, designed so that sync and encryption can come later without a rework. This contract proposes the same for Fuel; that is a proposal, not Q8's answer for Fuel.
- **What the first release holds** ([`2026-12-05-fuel-first-release`](../../decisions/2026-12-05-fuel-first-release.md), D, decided 2026-12-26): water, a private "Fasting today" switch, a private food log with daily totals, and macro bars, copy day and a 7-day chart. Where a food's numbers come from waits on record `2026-12-05-fuel-food-source`.
- **Water goal** ([`2026-12-05-fuel-water-goal`](../../decisions/2026-12-05-fuel-water-goal.md), B, decided 2026-12-26) starts at 3 L a day. He can change it on his phone.
- **Calorie targets** ([`2026-12-05-fuel-calorie-targets`](../../decisions/2026-12-05-fuel-calorie-targets.md), B, decided 2026-12-26): the app works out a daily target from his age, height, weight and activity, as the prototype does, with a floor and a line to talk to his doctor. The note with the answer asks that it say plainly that it is a calculated recommendation, and that talking to a clinician, dietitian or doctor is always appropriate. His age, height and weight are body data and stay on the phone (Q8's pattern).
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract.

Proposed elsewhere and not decided: the S4a contract (FNS-005) proposes that nutrition and fasting are not stored on his account and do not sync.

## Approved user outcome and scope

None yet. Proposed: a man keeps track of what he drinks, notes a fast for himself, and what he eats, seen by nobody else. The first release holds water, fasting, the food log, macro bars, copy day and the 7-day chart ([`2026-12-05-fuel-first-release`](../../decisions/2026-12-05-fuel-first-release.md), D).

Proposed acceptance:

1. **Water.** He adds a glass with one tap, takes one back, or types an amount. Today's total and his goal show as a bar. The prototype's +8 oz and -8 oz buttons are a starting proposal here. His goal starts at 3 L a day and he can change it ([record](../../decisions/2026-12-05-fuel-water-goal.md), B). The total belongs to the local date (Q9) and is kept across closing and reopening the app. Whether Hydrate checks remains with the boxes record.
2. **Fasting today.** One switch, "Fasting today", kept for that date. It earns nothing (Q3). Whether a fast changes any box on Today is **BLOCKED** on record `2026-12-05-fuel-today-boxes`. The "ask the brothers to pray" action waits on S4b.
3. **Today's boxes.** Whether and how Hydrate and Calories check is open: **BLOCKED** on record `2026-12-05-fuel-today-boxes`.
4. **Food.** A private food log with daily totals, macro bars against his targets, a way to copy an earlier day, and a chart of the last seven days ([`2026-12-05-fuel-first-release`](../../decisions/2026-12-05-fuel-first-release.md), D). Where a food's numbers come from is open: **BLOCKED** on record `2026-12-05-fuel-food-source`. **Targets:** the app works out a daily calorie target and macros from his age, height, weight and activity, with a floor, and says beside it that it is a calculated recommendation and that talking to his doctor, a dietitian or a clinician is always appropriate ([`2026-12-05-fuel-calorie-targets`](../../decisions/2026-12-05-fuel-calorie-targets.md), B). He enters those body numbers in Fuel's settings; nothing scores eating less, and the chart shows his intake, never a reward for being under.
5. **Not in the first release, whatever is chosen:** meal ideas shared with the group, photos of meals, voice entry and planned fast days. They are in the finished app's inventory (the maintainer's decision of 2026-11-30), and each is written as an open record before it is built (sharing and moderation for meal ideas also wait on S4b and on Rally's report and block). **Never in scope:** anything that places a fast, a food total or a water total where anyone but he can see it.
6. **No food modes** (record [`2026-12-05-fuel-food-mode`](../../decisions/2026-12-05-fuel-food-mode.md), A, decided 2026-12-26): the food log is there to use or to leave, and nothing on Today depends on it. Settings has no food mode.

## Authorization, privacy and data ownership

- **Actor and resource:** the man, his own Fuel data on his own phone. No other actor reads or writes it.
- **Private fields:** water totals, fasting days, food entries, targets, and the age, height, weight and activity level the target is worked out from (body data, kept on the phone as Q8 keeps body data). All are nutrition. None is ever in a group document, a group query, a log line, a crash report, an analytics event or a notification (`AGENTS.md`). The same holds for anything Today derives from them, such as a box's state or the ring's count: a change to Fuel alone changes nothing a group can read or any score.
- **Where it is kept:** on the phone, as proposed. Whether nutrition and fasting ever sync is decided with the S4a contract's data table (FNS-005, which proposes that they do not), not here.
- **Server:** none, as proposed. Nothing in this contract is sent anywhere, unless record `2026-12-05-fuel-food-source` chooses a food database or an outside estimate; then this section, the offline rules and the negative tests are amended for what is sent, in a change the maintainer approves, before that part is built. A later sync would be its own decision (Q8, S4a).
- **Scoring:** none. No box from Fuel earns a point; no rule rewards eating less. A box's check counts toward Today's ring and nothing else, and only if the boxes record chooses it.
- **Export and erase:** Fuel data is in the manual export (Q8's pattern) and is erased with his other data when he erases the phone's data (S4a's erase, proposed).
- **Negative tests:** nothing from Fuel, or derived from it on Today, in any group document, group query or score, unconditionally; nothing from Fuel in any outgoing message unless an approved amendment names it; nothing from Fuel in the app's logs; a second profile on the same phone does not see the first one's Fuel data.

## Failure, offline and migration behavior

- Fuel works offline: as proposed there is nothing online in it.
- A water change is saved with its date before it is shown as saved; a save that fails says so and keeps the number he had.
- Adding Fuel's tables is a database schema change, with a migration tested from every earlier version, as S2 and S3 did.
- Accessibility: each control has a label read by a screen reader; the bar's value is read as numbers; nothing overflows at text scale 1.3.
- Undecided items are BLOCKED above, each with its record.

## Evidence and traceability

- The Atlas: screen `fuel` and the items blocked by `c-fuel` (Today's Hydrate and Calories boxes, Settings' food mode) in `docs/architecture/explorer/page-flow.json`.
- The parity row "Fuel" in `docs/knowledge/PROTOTYPE-PARITY.md`; `docs/reviews/2026-11-10-prototype-to-flutter/06-SCREENS-AND-UI.md` (acceptance "Water total survives restart; nothing private appears in any shared read").
- The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`): `drawFuel`, `drawFast`, `derive`, `CAL_WINDOWS`, `B.searchFoods`, `calcPlan`, `drawIdeas`. Described, not decided; see the design page for what not to copy.
- NOT VERIFIED: nothing here is built or run.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| Do Hydrate and Calories check, and how? | `2026-12-05-fuel-today-boxes` | Today's two boxes |
| Where do a food's numbers come from? | `2026-12-05-fuel-food-source` | The food log's entry, and so the food log, macro bars, copy day and the 7-day chart |

The decisions applied above include [`2026-12-05-fuel-first-release`](../../decisions/2026-12-05-fuel-first-release.md) (D), [`2026-12-05-fuel-calorie-targets`](../../decisions/2026-12-05-fuel-calorie-targets.md) (B), [`2026-12-05-fuel-food-mode`](../../decisions/2026-12-05-fuel-food-mode.md) (A), and [`2026-12-05-fuel-water-goal`](../../decisions/2026-12-05-fuel-water-goal.md) (B), all on 2026-12-26. The food source record comes next, since the food log waits on it.
