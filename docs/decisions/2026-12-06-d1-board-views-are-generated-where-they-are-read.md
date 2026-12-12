---
kind: decision
decision_id: 2026-12-06-d1-board-views-are-generated-where-they-are-read
title: The board view and HOME's generated block are no longer committed; they are made where they are read, and WORK.md stays the one place a row is edited
status: decided
decided_on: 2026-12-06
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-06
affects: process
supersedes: none
updated: AGENTS.md, docs/knowledge/WORK.md, docs/HOME.md, .agents/skills/knowledge-steward/SKILL.md, .agents/skills/task-coordinator/SKILL.md, .github/pull_request_template.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P15-next-app-screen-task.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md, docs/development/DOCS-SITE.md, docs/development/KNOWLEDGE-WORKSPACE.md, docs/development/OBSIDIAN-101.md, docs/knowledge/OBSIDIAN-SETUP.md
---

## Question

Should the work board's generated views, the board view and the "Do this next" block of HOME, stay committed? Every merge changed them, so every other open pull request needed `main` merged in and CI run again before it could merge. Two clean merges could also leave HOME's count line wrong with no conflict, which then failed `ci-gate` for everyone.

## Answer

> D1. The board view (docs/knowledge/WORK-BOARD-VIEW.md) and the generated block of docs/HOME.md stop being committed. They are made where they are read: in my Obsidian checkout by the step that already writes LIVE.md, and in the docs site build. WORK.md stays the one place a row is edited.

## Consequences

`docs/knowledge/WORK-BOARD-VIEW.md` is removed from Git and ignored. HOME's "Do this next" is a git-ignored note, `docs/knowledge/WORK-FOCUS.md`, which HOME embeds under that heading as it embeds `LIVE.md`. `tooling/knowledge/live_status.py` makes both from the main checkout's `WORK.md` each time it writes `LIVE.md`, and the documentation site's build makes both from `WORK.md` at every build. `python tooling/knowledge/work_board.py --check` checks `WORK.md` only, and `ci-gate` still fails a `WORK.md` it cannot read. `tooling/knowledge/check.py` also fails when either view is in Git or HOME no longer embeds the note.

The rule is written where agents and the maintainer read it: `AGENTS.md`, the work board's own "How to update this page", the `knowledge-steward` and `task-coordinator` skills, the pull request template, prompts P15 and P18, and the site, workspace and Obsidian guides.

This decides nothing about what the board holds, how a row is written or which row comes first.

## Source

The maintainer's written instructions for the overnight run of 2026-12-06, under "My decision of 2026-12-06", where this is D1. Recorded by the pull request that applies it, branch `claude/board-views-not-committed`. His merge of that pull request is the approval.
