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

**Proposed and not approved. Water and "Fasting today" are built ahead, on choices that are not made** (see "Built ahead of the answers" below); the rest is not built. Drafted by Claude in the overnight run of 2026-12-05 with prompt P08's method, as the maintainer's decision D4 of that day asks: a proposal whose open questions are decision records. Companion pages: [design](design.md) and [tasks](tasks.md). Nothing here is decided until the maintainer approves this contract; each open question is decided only by its record.

This contract covers the Atlas item `c-fuel`: the Fuel tab, and Today's Hydrate and Calories boxes. As approved today, the tab is a titled placeholder and both boxes read "Not active yet"; what is built ahead of the answers, and not approved, is listed below.

## What is already decided

- **Q3** ([Decisions page](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)): fasting is private by default, with an explicit "ask the brothers to pray" action, and earns no points. Where the ask goes is parked for S4b (question B8 of [FNS-006](../groups-teams-board/requirements.md)).
- **`AGENTS.md`**: nutrition must not appear in group queries, and there are no points for eating less.
- **Q5**: point values are hidden until S4. **Q6**: the streak counts days with the devotional done.
- **Q8**: journal and body data are kept on the phone for the pilot, with a manual export, designed so that sync and encryption can come later without a rework. This contract proposes the same for Fuel; that is a proposal, not Q8's answer for Fuel.
- **The maintainer's decision of 2026-11-30 (D3):** the prototype shows what the finished app contains; how it behaves is decided only by a record or an approved contract.

Proposed elsewhere and not decided: the S4a contract (FNS-005) proposes that nutrition and fasting are not stored on his account and do not sync.

## Approved user outcome and scope

None yet. Proposed: a man keeps track of what he drinks, notes a fast for himself, and, if the records choose it, what he eats, seen by nobody else. What the first release holds is open: **BLOCKED** on record `2026-12-05-fuel-first-release`.

Proposed acceptance, for whatever the first release holds:

1. **Water.** He adds a glass with one tap, takes one back, or types an amount. Today's total and his goal show as a bar. The prototype's +8 oz and -8 oz buttons are a starting proposal here. Whether the app gives a goal or he sets his own is **BLOCKED** on record `2026-12-05-fuel-water-goal`. The total belongs to the local date (Q9) and is kept across closing and reopening the app.
2. **Fasting today** (if the first release has it). One switch, "Fasting today", kept for that date. It earns nothing (Q3). Whether a fast changes any box on Today is **BLOCKED** on record `2026-12-05-fuel-today-boxes`. The "ask the brothers to pray" action waits on S4b.
3. **Today's boxes.** Whether and how Hydrate and Calories check is open: **BLOCKED** on record `2026-12-05-fuel-today-boxes`.
4. **Food** (if the first release has a food log). Where its numbers come from is open: **BLOCKED** on record `2026-12-05-fuel-food-source`. Whether the app suggests a calorie target is open: **BLOCKED** on record `2026-12-05-fuel-calorie-targets`.
5. **Not in the first release, whatever is chosen:** meal ideas shared with the group, photos of meals, voice entry and planned fast days. They are in the finished app's inventory (the maintainer's decision of 2026-11-30), and each is written as an open record before it is built (sharing and moderation for meal ideas also wait on S4b and on Rally's report and block). **Never in scope:** anything that places a fast, a food total or a water total where anyone but he can see it.
6. **Food modes** (whether he may choose not to count calories): **BLOCKED** on record `2026-12-05-fuel-food-mode`, which matters only if there is a food log.

## Built ahead of the answers

**None of this is approved.** It is built on Claude's picks of three open records: choice B of `2026-12-05-fuel-first-release`, choice A of `2026-12-05-fuel-water-goal` and choice A of `2026-12-05-fuel-today-boxes`. On the first record the maintainer answered "None of these" on 2026-12-07, and asked in the same note for B to be built as the first slice while the rest is researched. So how far the first release goes is still open, and this is only that first slice. It may be merged only after he says that this slice may go in, and answers the other two records with the same choices.

- **Water.** Today's total in ounces, with "+8 oz", "-8 oz" and an amount he types and adds. From 0 to 999.
- **His goal** is a number he types in Settings, in a card between Points and My journal, which moves the cards below it down. "Set a goal in Settings" on Fuel first shows a journal entry he left on Today while it is being saved, instead of closing it. The app suggests none. Until he sets one, Fuel shows only the total, with no bar to fill.
- **Hydrate** on Today opens Fuel when tapped, and checks itself when the total reaches his goal. If he takes water back, it is unchecked again. Without a goal it is never checked. A goal he changes counts for today at once.
- **Fasting today** is one switch for the day. It checks no box, is never scored, and the app says nothing about how to fast. "Ask the brothers to pray" (Q3) waits on S4b.
- **Calories** still reads "Not active yet".
- **After midnight**, a tap on yesterday's page is saved on neither day. The page moves to the new day and says so, as Amen does. If the day turns while he taps nothing, the page shows the new day without a notice. While the new day is being read, neither Today nor Fuel shows yesterday's numbers.
- **Private** means the app sends it nowhere. The phone's own backup may hold a copy of the app's database, as [FNS-002](../today-devotional/feature.md) says of the whole of it.
- **Stored** in the settings table the phone already has, so the database does not change: one row for a day's water, one for a fast, one for the goal. The tables the design page proposes are not added.
- **Hydrate records no completion event.** Completion events are what S4a sends to his account, and Hydrate comes from private totals. So Today works it out from Fuel each time, and an earlier day's Hydrate is shown nowhere.
- **Today's contract.** FNS-002 as approved says Hydrate is not active yet. If the boxes record is answered with A, that line changes with it, before this is merged.
- **A stored row that holds something the app could not have written** counts as nothing, and the next change writes over it. He is not told. If the day's water or his goal cannot be read at all, Hydrate on Today and Fuel say so; Settings says so for the goal, which is all it shows. The rest of Today does not wait for Fuel.
- **Not built:** the manual export, which does not exist yet for any data.

**Tests:** `mobile/test/features/fuel/`: both stores by one contract, close and reopen on a real SQLite file, the page, Settings' goal, Today's box, privacy, a screen reader, and 1.3 and 3.12 times the text size. Golden images of Fuel, **not approved**, are in its `goldens/` folder.

**Not verified:** any device or emulator, iOS, and a screen reader on a device.

## Authorization, privacy and data ownership

- **Actor and resource:** the man, his own Fuel data on his own phone. No other actor reads or writes it.
- **Private fields:** water totals, fasting days, food entries, targets. All are nutrition. None is ever in a group document, a group query, a log line, a crash report, an analytics event or a notification (`AGENTS.md`). The same holds for anything Today derives from them, such as a box's state or the ring's count: a change to Fuel alone changes nothing a group can read or any score.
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
- NOT VERIFIED: nothing here has run on a device or an emulator.

## Open questions

| Question | Record | What waits on it |
|---|---|---|
| What does the Fuel tab hold in the first release? | `2026-12-05-fuel-first-release` | The whole tab and the size of the first slice |
| Do Hydrate and Calories check, and how? | `2026-12-05-fuel-today-boxes` | Today's two boxes |
| If food is logged, where do its numbers come from? | `2026-12-05-fuel-food-source` | Where the food log's numbers come from; the food log, macro bars, copy day and the 7-day chart ship only if the first-release record chooses C or D |
| Does the app suggest a calorie target? | `2026-12-05-fuel-calorie-targets` | Targets in Settings and the macro bars |
| Does the app give a water goal, or does he set his own? | `2026-12-05-fuel-water-goal` | The water bar, and when Hydrate can check |
| If there is a food log, may he choose not to count calories? | `2026-12-05-fuel-food-mode` | Settings' food mode and the Calories box |

Order: the first-release record first. The food source, targets and food mode records matter only if it chooses a food log.
