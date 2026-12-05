---
kind: decision
decision_id: 2026-12-02-d3-one-workflow-may-open-the-record-pull-request
title: One workflow may push a branch named decision/<record id> and open a pull request for it when the maintainer accepts an answer
status: decided
decided_on: 2026-12-02
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-02
affects: process
supersedes: none
---

## Question

May anything other than a person or an agent in a session push a branch and open a pull request in this repository?

## Answer

> D3. One workflow may push a branch named decision/<record id> and open a pull request for it when I accept an answer. It changes only files under docs/decisions/. It never merges, and no AI runs in it.

## Consequences

Only that workflow's one job holds `contents: write` and `pull-requests: write`, and it stops before pushing if anything outside `docs/decisions/` changed. Every other workflow is as it was. This record does not change the agent push rule in `AGENTS.md`. A bullet under "Protected operations" there states this decision; it was added in the same pull request, at the maintainer's instruction of 2026-12-03.

## Source

The maintainer's written instructions for the overnight run of 2026-12-02 into 2026-12-03, under "My decisions of 2026-12-02", where this is D3. Recorded by the pull request that builds the Decide page, branch `claude/decide-from-the-site`. His merge of that pull request is the approval.
