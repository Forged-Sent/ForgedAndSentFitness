---
kind: decision
decision_id: 2026-12-29-overnight-development-and-full-pilot
title: Keep overnight work moving while retaining the full pilot and colleague participation
status: decided
decided_on: 2026-12-29
decided_by: maintainer
recorded_from: written development instructions of 2026-12-29
affects: process
supersedes: none
updated: AGENTS.md, docs/development/OVERNIGHT.md, docs/decisions/README.md
---

## Question

How should the development process balance independent overnight work, colleague participation and pilot scope?

## Answer

> Implement your recommended pipeline and ruleset changes, starting with the highest impact improvements to development speed and efficiency. Preserve the safeguards for privacy, security and data integrity.  I do still want to maintain the decisions in such a way that colleagues can participate but if we can reduce the conflicts or create a separate project that would reduce issues I am all for it.  Can you implement all of these changes?

> I want to make sure we don’t restrict the CI for agent development ** I run a lot of prompts overnight but ideally let’s make sure we can make the most progress as possible without trivial stoppage. Note: The pilot is meant to be a full app; so lets not remove features but prioritize them, the group part is to come with teams and such

## Consequences

The proposed implementation keeps the existing Decide page and one record per consequential question. A reversible detail within approved behavior is explained in the PR. Each branch may queue a row and Atlas update in a separate note. This changes the timing of the shared edits in D1 of 2026-12-05. Every item still belongs on the board and in the Atlas. The review and publication rules in AGENTS.md allow authorized fixes while protecting merge authority and required checks. All pilot features remain in scope.

## Source

The maintainer's written instructions of 2026-12-29. This record and the implementation choices remain proposals until the maintainer merges them.
