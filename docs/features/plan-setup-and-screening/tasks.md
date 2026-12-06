# Plan setup and health screening: tasks (proposed)

Canonical metadata: [requirements](requirements.md) (FNS-007). Nothing is started. No task begins until the maintainer approves the contract and answers the open records it depends on, listed in task 1.

## Before any build

1. Maintainer answers the BLOCKED items in the requirements: items 6, 7, 8, 9 and 12, and the three under failure behavior (partial answers, a change of program and the day count, a man who already has a plan). Each is an open decision record: `2026-11-24-fns-007-item-6-foundation-easier-movements`, `2026-11-24-fns-007-item-7-the-45-minute-promise`, `2026-11-24-fns-007-item-8-back-after-a-red-flag`, `2026-11-24-fns-007-item-9-clinician-or-doctor`, `2026-11-24-fns-007-item-12-backups-sign-out-export`, `2026-11-24-fns-007-partial-answers`, `2026-11-24-fns-007-program-change-and-day-count` and `2026-11-24-fns-007-existing-plan-and-health-check`, and the one found on 2026-12-06, `2026-12-06-fns-007-the-30-minute-choice`. Items 1 to 5, 10 and 11 are settled (2026-11-28).
2. Library branch lands, or the library thread confirms field names for equipment, body areas, level and the Foundation prescriptions.

## Build, in order (Flutter)

1. Placement rules (level, red flag, matching, beginner, Foundation) with unit tests.
2. Storage for the two records in his Drift file, with a migration tested on a real file and a restart test.
3. The five steps and the stop screen.
4. The plan screen with what was changed and what is missing.
5. Changing answers later.

## Positive tests

- Each level and history combination gives the expected suggestion.
- Each inventory profile gets only movements it can do; a missing pattern is named.
- A beginner on each program has no single above RPE 7; an intermediate or advanced man keeps the program's singles.
- A beginner always starts with Foundation; every other level is offered it and can decline it. Foundation lasts four weeks and applies its level modifiers.

## Negative tests

- Each of the four red-flag answers alone stops the build; no plan row is written. "Recent surgery" stops it whatever its date.
- No screening answer appears in a shared document, a score, a log line, an analytics event or a sync request.
- A failed save starts no plan and loses no answer.

## Evidence to record

Test paths, a run on an Android emulator and on an iPhone simulator, and screenshots at 390x844. Label whichever was not run NOT VERIFIED. Rollback: remove the feature and confirm the earlier fixed plan still opens.
