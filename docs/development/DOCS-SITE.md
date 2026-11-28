# Read-only documentation website

The website at [forged-sent.github.io/ForgedAndSentFitness](https://forged-sent.github.io/ForgedAndSentFitness/) is a generated view of `docs/` on `main`. Git remains the source of truth. Edit a source document through a pull request; there is no website editor. The maintainer must select **GitHub Actions** under repository **Settings → Pages** before deployment can work.

The maintainer requested this public GitHub Pages view on 2026-11-28 for this public repository. **NOT VERIFIED:** hosted deployment, scheduled execution and the hosted runner matrix. They require merge and Pages configuration. Until Pages is enabled, deployment is expected to fail; a successful local build does not establish a live website.

## Build and trust boundary

[The documentation workflow](../../.github/workflows/docs-site.yml) is separate from the required `ci-gate`. It checks out `main`, records that commit, and uses the same commit for collection, tests and building. Quartz is a separate checkout of `jackyzha0/quartz` **v4.5.2**, pinned to **4923affa7722dfc751f1074348e6dad214fe0c08**. It is never vendored. Configuration and site tooling live under [tooling/site](../../tooling/site/).

Quartz's `--directory` option reads a disposable copy of the docs. `HOME.md` becomes the root index; navigation leads with Needs your attention, Decisions, Architecture, Plan and Feature contracts. The Atlas is generated with the existing `build_explorer.py` and copied as one HTML file to `/atlas/`. Its source index includes repository code as part of that Atlas, not as separately published source files.

The collection job uses the GitHub CLI with only the workflow token. It lists open pull requests, their labels and check results on every build, failing if GitHub cannot be read. It does not run `live_status.py`: that script discovers and can update the maintainer's local checkout. Local branches and uncommitted edits cannot appear in the hosted view.

The workflow has no permissions by default. Only collection reads pull requests. Only deployment has `pages: write` and `id-token: write`. Dependencies and action references are pinned; no repository settings or secrets are configured by this build.

Pushes to `main`, a schedule every fifteen minutes, and manual runs on `main` build and deploy. Same-repository pull request events build a downloadable `docs-site-preview` artifact and never deploy; fork events skip the jobs. They use `pull_request_target` so the workflow, scripts and configuration come from `main`; no PR executable is checked out. Consequently the first version of this workflow cannot run before it is merged, and later PR changes to site tooling require local testing before merge. A preview artifact is a snapshot, not a live deployment. Python 3.13 is explicitly installed. Push, PR and manual runs test on Linux, macOS and Windows; scheduled runs use Linux to avoid repeating the full matrix ninety-six times a day.

## Proposed documents

Every open PR whose head repository is exactly this repository and which changes `docs/` appears in `/proposed/`, ordered by creation time newest first. Added, modified, copied and renamed Markdown pages are under `/proposed/pr-<number>/`, with an unremovable layout banner: **Proposed in pull request #&lt;number&gt;. Not approved. Not on main.** Deleted pages and asset-only changes are identified through their PR, not presented as current documents. Fork content is never fetched. Each content fetch uses the captured full head SHA and verifies the changed file's blob SHA; races, API failures, incomplete file lists and pages over 1 MB fail the build.

Links between changed pages stay in their PR namespace. Links to unchanged included docs go to the main site; other references go to GitHub at the captured head. Proposed wikilinks and embeds become ordinary links to avoid mixing documents from different proposals. The original PR frontmatter is shown as code, never interpreted as Quartz configuration or aliases.

The fifteen-minute schedule refreshes the deployed proposal list; normally a PR push appears within fifteen minutes plus build/deploy time (target: under thirty minutes). GitHub can delay scheduled workflows, so this is not a guaranteed deadline. A PR event itself produces only a preview artifact. Closed or merged PRs disappear on the next successful build.

Validation intentionally fails the whole build for malformed decision records, including proposed records, rather than silently leaving them out. Unsupported plugin queries and unsafe or incomplete inputs also fail. This preserves the required validation contract but means one invalid PR can leave the deployed site at its previous successful snapshot until corrected. Check the snapshot timestamp and workflow failure log when the site is stale.

### Known exposure

Quartz normally permits raw HTML. Proposed HTML passes through `rehype-sanitize` 6.0.0 with its default GitHub-style allowlist after all other HTML transformations. Scripts, event handlers, styles, forms, iframes, dangerous URL protocols and DOM-clobbering identifiers cannot pass through unchanged. Proposed Mermaid stays readable code. Tests exercise these restrictions on every build. Ordinary links and permitted remote images can still lead to or contact external sites; proposed prose can be misleading. Noindex is not access control. Main's documents and the Atlas remain trusted repository content, including the Atlas's own JavaScript.

Quartz 4 search inserts titles as HTML, so title extraction omits inline HTML and renders literal angle brackets as text guillemets. Generated metadata uses entities and invisible word joiners to prevent titles or labels becoming Obsidian comments, embeds, tags or autolinks. Every build renders isolated malicious canaries through the actual pinned Quartz pipeline and checks its HTML and search index. Those canaries never enter the published output. The emitted production output is checked too, and broken internal links fail the build after writing its report.

## Workstation build

Use Python 3.11+, Git, Node 22+ and npm 10.9.2+, and the GitHub CLI authenticated for read access. From an isolated checkout:

```sh
git clone --branch v4.5.2 --depth 1 https://github.com/jackyzha0/quartz.git build/site-quartz
git -C build/site-quartz rev-parse HEAD
npm ci --prefix build/site-quartz --no-audit --no-fund
python3 tooling/site/collect.py --output build/docs-site/snapshot.json
python3 tooling/site/build.py --quartz build/site-quartz --snapshot build/docs-site/snapshot.json
python3 -m unittest discover -s tooling/site -p 'test_*.py' -v
python3 tooling/site/serve.py
```

The builder refuses a different Quartz commit. It installs the sanitizer from its separate lockfile, with install scripts disabled, and runs its security tests before rendering. Output, input snapshots, page counts, broken-link reports and timings are under ignored `build/docs-site/`. No generated site or GitHub snapshot is committed. The preview server exposes only generated files at `http://127.0.0.1:43118/ForgedAndSentFitness/`, resolves Quartz's extensionless links, and stops with Ctrl+C. The URL prefix matches the hosted project path. To inspect a downloaded workflow artifact, put its `public/` directory under `build/docs-site/` and run the same preview command.

## Decision register

The Decisions navigation link opens a generated register with **Needs your answer**, **Decided** (newest first), **Superseded**, and **Proposed, waiting for your merge**. A PR record stays in the proposed table regardless of its declared status; merging a record is what places it in main's tables. Every row links to the record and names its `affects` entries. The register also links to the earlier product decision page and architecture records; it does not convert or approve those historical decisions.

The Python generator validates each Markdown record under `docs/decisions/` against the maintainer's one-line scalar format: `kind`, `decision_id`, `title`, `status`, `decided_on`, `decided_by`, `recorded_from`, `affects`, `supersedes`, and Question, Answer, Consequences and Source sections. Status is `open`, `decided` or `superseded`; an open record has an empty `decided_on`, and decided/superseded records have an ISO date. `affects` uses commas. The decision ID is a date followed by a lowercase slug. Duplicate IDs within the same source and malformed records fail with the filename and field. Each PR is also checked against main's records with its edits, removals and renames applied, so a modification is allowed but adding a different file with an existing ID fails before merge.

Without that folder the page says there are no records yet. `decisions/index.md` is reserved for the generated register, not a source record. This site change adds no `docs/decisions/` directory or decision records. Tests use [synthetic fixtures](../../tooling/site/fixtures.json), including a purportedly decided PR record that must remain proposed. For a local fixture screenshot, add `--decision-fixtures tooling/site/fixtures.json` to the build command. That mode labels the register and records as test fixtures and is refused in GitHub Actions. Rebuild without the flag for a real preview.

## What is included and omitted

The site omits `docs/knowledge/archive/**`, the handoff template, hidden files including `.obsidian`, and files outside `docs/` except the single-file Atlas. References to excluded documents and repository source lead to GitHub instead. The site publishes Markdown and document assets; it does not serve arbitrary source scripts from the docs folder.

The work board and teaching board render as plain lists with headings. Resume's Dataview and Tasks blocks become a generated table of active handoff notes and a list of unchecked handoff steps. Unknown plugin queries fail the build instead of silently pretending they ran. Obsidian Base files remain downloadable definitions, not interactive Bases. Buttons or instructions in the original documentation may describe local Obsidian behavior; this site is read-only.

Every HTML page, including the Atlas and generated indexes, gets a `robots` **noindex, nofollow** tag. This requests exclusion from search engines; it does not restrict access. There is no analytics configuration. Type uses Saira Condensed and IBM Plex Sans and colors come from the [design system](../design/DESIGN-SYSTEM.md). Fonts are fetched at build time and served with the site.

## Turn it off

The maintainer can disable the Documentation site workflow to stop future builds, and unpublish the site in repository Settings → Pages to remove the existing deployment. Disabling the workflow alone leaves the last site available. No source documents need to be deleted. Removing the workflow and `tooling/site/` in a later pull request also leaves the Markdown usable in GitHub and Obsidian.

## Official references

- [Quartz v4.5.2 build flags](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/build.md)
- [Quartz v4.5.2 configuration](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/configuration.md)
- [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

The Quartz documentation homepage now describes version 5; the links above match the pinned version 4 implementation.
