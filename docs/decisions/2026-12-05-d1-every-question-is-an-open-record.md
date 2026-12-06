---
kind: decision
decision_id: 2026-12-05-d1-every-question-is-an-open-record
title: Every question only the maintainer can answer is an open record with choices, in the pull request that finds it; every new piece of work is a board row and an Atlas item
status: decided
decided_on: 2026-12-05
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-05
affects: process
supersedes: none
updated: AGENTS.md, CLAUDE.md, docs/decisions/README.md, docs/decisions/TEMPLATE.md, docs/features/TEMPLATE-HIGH-RISK.md, .agents/skills/flutter-vertical-slice/SKILL.md, .agents/skills/knowledge-steward/SKILL.md, .agents/skills/task-coordinator/SKILL.md, .agents/skills/flutter-platform-parity/SKILL.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P08-S4-contract-identity-groups-board.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P15-next-app-screen-task.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P16-screen-release-verification.md, docs/reviews/2026-11-10-prototype-to-flutter/prompts/P17-record-a-decision.md
---

## Question

How is a question that only the maintainer can answer asked, and how is new work made visible, from now on?

## Answer

> D1. Every question only I can answer is written as an open decision record, with choices, in the pull request that finds it. Every new piece of work is a row on the board and an item in the Atlas. Neither lives only in a chat, a pull request description or a BLOCKED line.

## Consequences

The rule is written once where agents read it: `AGENTS.md`, under "Architectural decisions" and "The work board", with a pointer in `CLAUDE.md`. `docs/decisions/README.md` gives the format of an open question: two to four lettered choices, what a man sees with each, what it costs to build, what it makes harder later, any privacy, safety, scoring or licence consequence, and one marked as Claude's pick with one sentence why. The skills that write contracts, board rows or pull requests, and prompts P08, P15, P16 and P17, now write the open record and go on where they used to stop and ask.

A report, `tooling/decide/unrecorded.py`, lists each BLOCKED or "Your call" that a pull request adds to a contract or a prompt with no open record beside it; the site shows the same for every open pull request under "Needs your attention". It never fails a check.

This decides nothing about any product question. A recommendation in a record is a recommendation. Who is told that a question waits is decided by D2, D3 and D5 of the same day.

## Source

The maintainer's written instructions for the overnight run of 2026-12-05, under "My decisions of 2026-12-05", where this is D1. Recorded by the pull request that writes the rule and the notice, branch `claude/decisions-rule-and-notify`. His merge of that pull request is the approval.
