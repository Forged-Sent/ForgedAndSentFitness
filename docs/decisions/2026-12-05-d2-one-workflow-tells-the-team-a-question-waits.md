---
kind: decision
decision_id: 2026-12-05-d2-one-workflow-tells-the-team-a-question-waits
title: One workflow may open the issue "Decisions waiting for the team" and comment on it when a question opens and once a week
status: decided
decided_on: 2026-12-05
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-05
affects: process
supersedes: none
updated: .github/workflows/decision-notify.yml, docs/development/DECIDE-FROM-THE-SITE.md
---

## Question

How are the people asked about a question told that it waits, without the maintainer telling them?

## Answer

> D2. One workflow may open one issue, "Decisions waiting for the team", and comment on it. When a question becomes open on main, it mentions the people asked for that question, with a link to its card. Once a week it posts what is still open. It decides nothing, changes no file, and no AI runs in it.

## Consequences

The workflow is `.github/workflows/decision-notify.yml`, which runs `tooling/decide/notify.py` from `main`. Its one job may write to issues and read the repository's contents, and nothing else; it uses no action and is not part of `ci-gate`. After a push to `main` that changes `docs/decisions/`, it posts one comment for the records that became open in that push. On a schedule (D5) and when started by hand it posts one comment listing every open question. Everything it takes from a record is escaped, so a record's text mentions nobody and links no issue. Who it mentions is D3.

This changes no other workflow and does not change the agent push rule in `AGENTS.md`. It does not decide any question, and nothing posted on that issue is read as an answer: answers go on the Decide page.

## Source

The maintainer's written instructions for the overnight run of 2026-12-05, under "My decisions of 2026-12-05", where this is D2. Recorded by the pull request that writes the rule and the notice, branch `claude/decisions-rule-and-notify`. His merge of that pull request is the approval.
