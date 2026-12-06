---
kind: decision
decision_id: 2026-12-06-health-what-is-kept
title: What does the app keep of his steps, and where?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the proposed contract FNS-021 (steps and health data)
affects: FNS-021, FNS-005
supersedes: none
atlas_item: c-steps-kept
---

## Question

Whatever is read or typed (record `2026-12-06-health-what-is-read`), the app has to keep something for the Steps box to stay checked and for Train's steps chart, which in the prototype shows each day of the week against the day's goal and this week against the last. In the prototype the day's step count is written into the day's record, which every member of his group can read. Body data is kept on the phone for the pilot (Q8); the proposed S4a contract (FNS-005) sends his days to his own account, and what a day carries is its question. What does the app keep of his steps, and where?

- **A.** Only whether the Steps box is checked each day, as for any box; the count itself is read again when needed and never stored.
- **B.** The count for each day, kept on his phone only, for the steps chart; the box check as for any box. Claude's pick.
- **C.** B, and the counts also go to his account with his days if S4a sends them.

**Why B:** the chart is the only reason to keep a number, and a number a day on his own phone is as little as that needs.

**A in full.** He sees the box checked on days he reached his goal, and no chart. It costs the least: nothing new in the store. Later, a chart needs B. Privacy: nothing is kept but a check. No safety, scoring or licence consequence.

**B in full.** He sees the box and, on Train, a chart of his steps this week against his goal and last week. It costs a small slice: one number per date in his database file, a migration, the chart (proposed in FNS-004's section on Train) and tests. Later, the counts are in an export only if the journal export record (`2026-12-06-journal-export`, pull request #134) or a later one says so, and they are erased with his data. Privacy: on the phone only; never in a group read, a log line or a score; left out of what S4a sends. No safety, scoring or licence consequence.

**C in full.** He sees B, and on a second phone the same chart. It costs B and a field in S4a's day record (FNS-005), with its server rules. Later, health data on the project's servers is data to secure, keep and delete on request. Privacy: a daily step count leaves the phone, against Q8's rule that body data stays on the phone for the pilot, which taking C would change. No safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the store and the steps chart in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED, Train's steps chart, and the Atlas item `c-steps-kept`.

This record does not decide what is read, who sees it, or scoring (their own records), and it does not approve FNS-021.

## Source

Q8 on the Decisions page; FNS-005 (`docs/features/sign-in-own-data-sync/requirements.md`); the prototype v254 (`openSteps` writes `r.steps` into the day's record; `drawStepsChart` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.
