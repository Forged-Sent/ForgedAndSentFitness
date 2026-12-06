---
kind: decision
decision_id: 2026-12-02-atlas-links-each-screen-to-the-prototype
title: Does the Architecture Atlas link each screen to the prototype?
status: decided
decided_on: 2026-12-02
decided_by: maintainer
recorded_from: conversation of 2026-12-02
affects: Architecture Atlas
supersedes: none
---

## Question

The maintainer and a colleague want to do a design review in the Architecture Atlas: pick a screen, see the prototype, see the app, and see the architecture, contract, tests and open work for it. Before this, the Atlas named the prototype's functions for a screen and showed no picture of it and no way to open it. Does the Atlas link each screen to the prototype, and how?

## Answer

> The Atlas links each screen to the prototype: a picture of it, and a way to open the live prototype at that screen.

## Consequences

- Each screen in the Atlas's page flow shows a picture of prototype v254 (decision Q1's baseline), or says why the prototype has no such screen.
- How a screen is reached in the prototype is written down once, as a recipe in `docs/architecture/explorer/prototype-recipes.json`. The picture and the link both come from that recipe.
- The prototype file is pinned by full commit in that same file.
- This decides nothing about what the app does. A prototype picture is not an approved requirement, and a screen that is not built still waits on its contract.
- Publishing the live prototype is a separate decision: record `2026-12-02-docs-site-may-publish-the-prototype-preview`.

## Source

The maintainer's instructions of 2026-12-02 for the branch `claude/atlas-prototype-link`, under "My decisions of 2026-12-02", as D1. The same instructions say that anything not in that list is not decided. His instructions of 2026-12-06 for this pull request repeat the decision word for word, as quoted above, and ask that it be recorded exactly.
