# Plan setup and health screening: design (proposed)

Canonical metadata: [requirements](requirements.md) (FNS-007). Not approved; nothing is built.

## Data

Two records, kept apart so the sensitive one can be handled on its own.

| Record | Holds | Sensitivity |
|---|---|---|
| Plan settings | goal, history, consistency, level, days, session time, rest day, lifting days, equipment inventory, impact choice, program, Foundation choice, plan start | Plan data; private to him, not health data |
| Screening | each red-flag answer, the body areas to work around, whether plan building is stopped, when he last answered | Health-related; device only, never shared, scored, logged or synced |

Field names for equipment and body areas come from `seed/` once the library branch lands. They are not invented here.

In the Flutter app the plan settings extend the plan row that S3 stores today (program, equipment, rest day, lifting days, the fourth day, the start day; [FNS-004](../workout-logging/feature.md)). The screening record is a table of its own in his database file, so that a later sync can leave it out by table.

## Rules

- **Level suggestion.** From history and consistency. When the answers disagree or are missing, the lower level is suggested.
- **Red flag.** Any yes to one of the four questions stops the build. There is no weighting and no partial plan. "Recent surgery" has no time limit (decided 2026-11-28).
- **Matching.** A movement is offered only when every item it needs is ticked and no selected body area excludes it. When no movement fits a pattern, the pattern is reported as missing; the app does not substitute a different pattern silently.
- **Beginner.** No prescription with a single above RPE 7 reaches a beginner, whatever the program. Heavy singles are blocked for beginners only (decided 2026-11-28).
- **Foundation.** Level modifiers on the chosen program for four weeks, mandatory for a beginner and a choice for others (decided 2026-11-28). The modifiers his answers of 2026-11-24 named for the prototype: one fewer set, effort 5 to 7, low impact. The easier movements it swaps in are BLOCKED (item 6, record `2026-11-24-fns-007-item-6-foundation-easier-movements`).

All five are pure functions of the answers and the seed, so they can be tested without a screen.

## Trust boundaries

Everything is on the device. Nothing here is read by another member, a leader or a server. A later sync (decision Q8 asks that one stay possible) must leave the screening record out unless the maintainer decides otherwise. The proposed S4a contract (FNS-005) sends finished workouts and no screening answer; whether it sends plan settings is its open question W3.

## Options still open

The three that the first draft listed here are decided (2026-11-28): Foundation as level modifiers, the four health questions, heavy singles blocked for beginners only. What is still open is in the requirements: items 6, 7, 8, 9 and 12, and three questions under failure behavior. The data shape above is the draft's and can change with two of them: item 8 (record `2026-11-24-fns-007-item-8-back-after-a-red-flag`) may add a cleared mark and its date, and item 12 (record `2026-11-24-fns-007-item-12-backups-sign-out-export`) may move the answers into a file of their own. The schema and its migration follow those answers.

## Targets

**One build, in the Flutter app**, which is the pilot app (decided 2026-11-28: "Item 10: Flutter is the pilot app."; "The men's first pilot runs on the Flutter app, not the HTML prototype."). It is built as a Flutter vertical slice under `mobile/lib/src/features/`, taking its rules from this page.

**The prototype's v256 build is a reference**: it shows the screens and the maintainer's answers of 2026-11-24 working. It is not a target and not a source of rules. Where the prototype keeps these answers (the browser's storage) no longer blocks anything.
