---
kind: decision
decision_id: 2026-12-10-d12-s4a-slice-4-on-slice-3-at-version-6-and-every-workout-on-train
title: S4a slice 4 merges after slice 3 at schema version 6, and Train lists every workout of any day by its id
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-10 on pull request 176
affects: FNS-005
supersedes: none
option: note
---

## Question

S4a slices 3 (pull request 175) and 4 (pull request 176) were each cut from slice 1 and each added schema version 5 (finding F38 of pull request 176), so one of them had to renumber. The fresh review of slice 4 also left one High standing (F39): Train listed the workouts of a day with more than one for today only, so a past day's second workout could not be reached from Train.

## Answer

> #175 (slice 3) merges before this one. Renumber this slice's schema to version 6 on top of slice 3, move this pull request's base to slice 3's branch, and fix the High: from Train, every workout of any day, past days included, is listed and opens by its id. Recorded as D12.

## Consequences

- Pull request 176 merges slice 3's branch into slice 4's and is based on it. Slice 3's version 5 stays as it is; slice 4's change becomes the step from 5 to 6. The frozen schemas of versions 5 and 6 are both kept, with migration tests from 4 and from 5 to 6, and of a step cut off before its number was recorded.
- F39 is fixed on that branch: Train's week lists each workout of a day with more than one, past days included, and of a day the plan does not train that holds one, and opens each by its id (`/train/workout/<date>?session=<id>`), as today's card does.
- Nothing here approves FNS-005, and nothing decides how pull requests 175 and 176 are reviewed or merged beyond their order.

## Source

The maintainer's comment of 2026-12-10 on pull request 176, quoted whole above. Recorded by that pull request, branch `claude/s4a-slice-04-local-data-for-sync`. His merge of that pull request approves this record.
