---
kind: decision
decision_id: 2026-12-05-d5-weekly-post-on-monday-morning-arizona-time
title: The weekly list of open questions goes out on Monday morning, Arizona time
status: decided
decided_on: 2026-12-05
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-05
affects: process
supersedes: none
updated: .github/workflows/decision-notify.yml
---

## Question

When does the weekly post of what is still open go out?

## Answer

> D5. The weekly post goes out on Monday morning, Arizona time.

## Consequences

The workflow `.github/workflows/decision-notify.yml` is scheduled for 14:00 UTC every Monday, which is 07:00 in Arizona all year, because Arizona keeps UTC-7 and does not change its clocks. GitHub starts scheduled workflows late when it is busy and may drop a run at high load, so the post can come later than 07:00. GitHub also turns off a scheduled workflow in a public repository after 60 days with no activity in it. The hour, 07:00, was chosen by the agent within "Monday morning"; it is not part of the answer.

## Source

The maintainer's written instructions for the overnight run of 2026-12-05, under "My decisions of 2026-12-05", where this is D5. Recorded by the pull request that writes the rule and the notice, branch `claude/decisions-rule-and-notify`. His merge of that pull request is the approval.
