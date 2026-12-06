# ADR-0012: Read-only documentation site with isolated proposals

Status: Implementation requested by the maintainer; hosted deployment NOT VERIFIED.
Date: 2026-11-28.

## Context

The maintainer requested a public read-only GitHub Pages view of this public repository's documentation, Architecture Atlas, open documentation proposals and decision register. Git and the existing Markdown/Obsidian workflow remain authoritative. The maintainer's follow-up on PR #105 requests candidate merge test coverage and isolation of invalid proposals so they cannot freeze trusted main's site.

## Decision

Use Quartz 4.5.2 in a separate checkout pinned to `4923affa7722dfc751f1074348e6dad214fe0c08`, with repository configuration and Python generators under `tooling/site/`. Keep the website workflow separate from the required `ci-gate`. The publisher always executes code from a recorded main SHA, including on `pull_request_target`. It treats same-repository PR Markdown as untrusted data fetched at a captured head SHA, excludes forks, strips PR frontmatter from configuration, sanitizes proposed HTML and keeps proposed diagrams as code. Mandatory banners and search labels identify proposals; their tags never enter main's tag listings.

Use the default pull-request merge checkout so branches predating the tooling still test the candidate result with main. Run proposed tooling's Python tests and the full offline site build for every PR into main, without a path filter because the Atlas indexes repository-wide sources, in a separate, unprivileged `pull_request` workflow with read-only contents permission and no secrets, shared caches, publishing artifacts or deployment authority. This includes the JavaScript sanitizer tests, actual Quartz security canaries and the Atlas. This workflow cannot feed the publisher. Fetch proposal text in bounded GraphQL batches and omit a whole PR preview when its input, rendered internal links or page-attributed security checks are invalid, reporting the error in the proposal index, LIVE and build report. Broken links from generated shared indexes are attributed by their proposal destination. Rebuild after each newly excluded PR, bounded by the number of proposals plus one render. Main-source validation, security canaries and renderer/tooling failures continue to fail closed.

Only the Pages deployment job receives `pages: write` and `id-token: write`. Main pushes, the fifteen-minute schedule and manual main runs may deploy; PR events may only build preview artifacts. The maintainer must enable Pages and verify the first deployment. This change does not enable Pages, change protections, configure secrets or merge itself.

## Consequences and limits

The site adds pinned Node dependencies and build-time font downloads, plus GitHub API and Actions usage. Batched reads avoid one request per Markdown file; metadata-only PR events wait for the schedule. Scheduled runs still rebuild to refresh check status and timestamps, and GitHub may delay them. Proposed external links and permitted remote images remain external content. Noindex is not privacy or access control. The site holds no app accounts or private member data.

An invalid proposal remains visible as an error and a GitHub link, but none of its rendered pages enter the output. A failed main build leaves the last successful deployment in place. The maintainer can stop builds by disabling the workflow and remove hosted content through Pages settings; the Markdown remains usable independently.

**Added by the maintainer's decision of 2026-12-02** (record `2026-12-02-docs-site-may-publish-the-prototype-preview`): the site may also publish the prototype preview, with made-up data, under `/prototype/`. This changes the rule that the site carries `docs/` and the Atlas only. The preview is built from the one prototype commit the Atlas pins, holds its storage in memory, and can be turned off in a pull request; how is in the [site guide](../development/DOCS-SITE.md#the-prototype-preview).

## References

- [System architecture and permission boundary](SYSTEM.md#read-only-documentation-publishing)
- [Site guide, commands and verification limits](../development/DOCS-SITE.md)
- [Publishing workflow](../../.github/workflows/docs-site.yml)
- [Unprivileged candidate merge tests](../../.github/workflows/docs-site-tests.yml)
