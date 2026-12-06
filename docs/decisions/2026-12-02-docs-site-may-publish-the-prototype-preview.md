---
kind: decision
decision_id: 2026-12-02-docs-site-may-publish-the-prototype-preview
title: May the docs site publish the prototype preview?
status: decided
decided_on: 2026-12-02
decided_by: maintainer
recorded_from: conversation of 2026-12-02
affects: documentation site, Architecture Atlas, ADR-0012
supersedes: none
updated: ADR-0012, docs/development/DOCS-SITE.md, docs/architecture/SYSTEM.md
---

## Question

The docs site carried `docs/` and the Architecture Atlas only ([ADR-0012](../architecture/ADR-0012-documentation-site.md), [the site guide](../development/DOCS-SITE.md)). Opening the live prototype from a screen in the Atlas needs the prototype to be somewhere a browser can reach. May the docs site publish it?

## Answer

> The docs site may publish the prototype preview, with made-up data, under /prototype/. This changes the rule that the site carries docs/ and the Atlas only.

## Consequences

- The site may carry one more thing that is not under `docs/`: the prototype preview, under `/prototype/`.
- The preview runs on made-up data. It is the prototype, not the app.
- This is permission, not an instruction to keep it on. What the site publishes, where its source comes from and how to turn it off are described in [the site guide](../development/DOCS-SITE.md).
- This decides nothing else about the site: no custom domain, no analytics, no sign-in and no way to save review notes.

## Source

The maintainer's instructions of 2026-12-02 for the branch `claude/atlas-prototype-link`, under "My decisions of 2026-12-02", as D2. The same instructions say that anything not in that list is not decided. His instructions of 2026-12-06 for this pull request repeat the decision word for word, as quoted above, and ask that it be recorded exactly.
