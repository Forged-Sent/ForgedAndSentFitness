# Pre-session check-in and pain flow: tasks (proposed)

Canonical metadata: [requirements](requirements.md) (FNS-008). Nothing is started. No task begins until the maintainer approves the contract and answers the open records it depends on, listed in task 1. Feature 1 ([FNS-007](../plan-setup-and-screening/requirements.md)) is built first: one feature at a time.

## Before any build

1. Maintainer answers the BLOCKED items in the requirements: items 5 and 6, the words of the emergency line, item 10 (amending FNS-004), scoring, and a plain Back on Stop · Pain. Each is an open decision record: `2026-11-24-fns-008-item-5-comparable-sessions`, `2026-11-24-fns-008-item-6-after-stop-pain`, `2026-12-05-emergency-line-words`, `2026-11-24-fns-008-item-10-fns-004-and-body-data`, `2026-11-24-fns-008-scoring-rest-for-pain` and `2026-11-24-fns-008-plain-back-on-stop-pain`, and the three found on 2026-12-06: `2026-12-06-fns-008-lighter-outside-table`, `2026-12-06-fns-008-lighter-ramps` and `2026-12-06-fns-008-phone-backups`. Items 1 to 4, 7 (that the line exists), 8 and 9 are settled (2026-11-28).
2. For Flutter: amend FNS-004 as record `2026-11-24-fns-008-item-10-fns-004-and-body-data` decides, in the pull request that builds FNS-008 or in one of its own before it, whichever the record chooses.

## Build, in order (Flutter)

1. Check-in rules and the lighter-session rule, with unit tests.
2. Storage for the two records in his Drift file, with a migration tested on a real file and a restart test.
3. The check, the lighter suggestion and the rest screen.
4. Stop · Pain on every lift and its screen, with the emergency line.

## Positive tests

- Every combination of answers gives the expected screen: two of three poor signals give the lighter suggestion, one does not.
- A drop across two comparable sessions gives the lighter suggestion.
- The lighter session lasts three sessions, cuts sets by the table and asks for three or more reps left, for every prescription shape in the seed, supersets and rounds included.
- The Stop screen shows exactly one emergency line, with the approved words once they are approved.

## Negative tests

- Pain yes, or a little pain, never shows a workout, whatever the other answers.
- Stop · Pain never offers another loaded lift and never opens alternates.
- No pain wording makes a diagnosis or says core work protects the back. The Stop screen has no list, no question, and stores nothing about the emergency line.
- No check-in answer or stop event appears in a shared document, a score, a log line, an analytics event or a sync request.

## Evidence to record

Test paths, a run on an Android emulator and on an iPhone simulator, and screenshots at 390x844. Label whichever was not run NOT VERIFIED. Rollback: remove the feature and confirm a workout opens as written.
