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
code: Steps-Q2
---

## Question

The app stores nothing about his body (FNS-004, approved); a step count, typed or read, and a check made from it are kept only as an exception to that rule for steps alone, which choosing A, B or C here makes, and FNS-004 is amended to say so after the answer, with prompt P18. Whatever is read or typed (record `2026-12-06-health-what-is-read`), the app has to keep something for the Steps box to stay checked and for Train's steps chart, which in the prototype shows each day of the week against the day's goal and this week against the last. In the prototype the day's step count is written into the day's record, which every member of his group can read. Body data is kept on the phone for the pilot (Q8). The phone's own backup copies the app's database file, as it copies the journal (FNS-003; kept on for the journal by the maintainer on 2026-11-17); Apple's review guidelines limit keeping personal health information in iCloud, as the Codex review of this pull request pointed out (NOT VERIFIED here). The proposed S4a contract (FNS-005) proposes to send completion events for Today's boxes to his account. What does the app keep of his steps, and where?

- **A.** Only whether the Steps box is checked each day, kept on the phone in a store the phone does not back up and that S4a does not send.
- **B.** A count for each day and whether the box is checked, kept on the phone in a store the phone does not back up and that S4a does not send, for the steps chart. Claude's pick.
- **C.** B, and the counts also kept on his account, which needs a change to FNS-005 of its own.

**Why B:** the chart is the only reason to keep a number, and a number a day kept apart from backups and sync is as little as that needs.

**A in full.** He sees the box checked on days he reached his goal, and no chart. It costs a small slice: a small store of its own, outside the main database file, marked so the phone does not back it up (on iOS a flag on the file, on Android the app's backup rules), the box's check kept there and not as one of Today's completion events, and tests that the S4a outbox never holds it. Later, a chart needs B. When he turns reading off or takes the permission back, nothing read is kept beyond the checks, and he can erase those with his data. Privacy: a check a day, on this phone only, not in its backup; erased with his data. No safety, scoring or licence consequence.

**Pros of A:** Keeps the least: one check a day · Not backed up, not sent, erased with his data · Small slice.

**Cons of A:** No steps chart.

**B in full.** He sees the box and, on Train, a chart of his steps this week against his goal and last week. It costs A and one number per date in the same store, with its source (typed or read). Later, the counts are in an export only if an export record says so (the journal export record, `2026-12-06-journal-export`, in pull request #134, leaves them out in its pick), they are erased with his data, and a new phone starts with no step history, since nothing was backed up. Typed and read counts are kept apart, so erasing one never loses the other. "Erase steps read from the phone", on the steps page and beside the Settings switch, works on both platforms; when he turns reading off in the app he is offered it. On Android, Health Connect tells the app when the permission was taken back, and the page offers it then too; on iOS the app cannot tell a refusal from a day with no steps, so nothing is erased or asked by itself, and the page says how to erase. Typed counts stay until he erases his data. Privacy: on this phone only, not in its backup, never in a group read, a log line, a score or what S4a sends. No safety, scoring or licence consequence.

**Pros of B:** Gives him the steps chart · Still kept apart from backups and sync.

**Cons of B:** Keeps a daily count on the phone · A new phone starts with no step history.

**C in full.** He sees B, and on a second phone the same chart. It costs B, an explicit exception to Q8 from the maintainer, and an approved change to FNS-005, which as proposed sends completion events and not day records: a private place on the server for a daily count, its owner, its rules, how long it is kept, how it is deleted, and how two phones agree. Later, health data on the project's servers is data to secure, keep and delete on request. Privacy: a daily step count leaves the phone, against Q8's rule that body data stays on the phone for the pilot, which taking C would change. No safety or scoring consequence. Licence: the stores' rules on keeping health data on a server apply.

**Pros of C:** The chart follows him to a second phone.

**Cons of C:** Health data leaves the phone, against Q8 · Needs a change to FNS-005 and server storage to secure and delete · Store rules on health data apply.

Open note, 2026-12-26: sfcsmithc-afk answered "None of these" in [answer 318](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/318), and the maintainer accepted that. Nothing is decided. The choices above need another look.

What sfcsmithc-afk wrote, as typed:

```
> We want to pull steps from Apple Health and whatever the health app is on Android. Keep the daily count on his phone for the chart, and send it to the server for scoring once he agrees.
```

## Answer

Not answered yet.

## Consequences

What waits on it: the store and the steps chart in the proposed contract FNS-021 (`docs/features/steps-health/requirements.md`), which marks this BLOCKED, Train's steps chart, and the Atlas item `c-steps-kept`.

This record does not decide what is read, who sees it, or scoring (their own records), and it does not approve FNS-021.

## Source

Q8 on the Decisions page; FNS-005 (`docs/features/sign-in-own-data-sync/requirements.md`); the prototype v254 (`openSteps` writes `r.steps` into the day's record; `drawStepsChart` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-steps`.
