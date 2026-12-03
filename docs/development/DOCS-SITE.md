# Read-only documentation website

The documentation pipeline generates a view of `docs/` on `main` for [forged-sent.github.io/ForgedAndSentFitness](https://forged-sent.github.io/ForgedAndSentFitness/). **Hosted availability is NOT VERIFIED.** Git remains the source of truth. Edit a source document through a pull request; there is no website editor. The maintainer must select **GitHub Actions** under repository **Settings → Pages**, then verify the first deployment.

The maintainer requested this public GitHub Pages view on 2026-11-28 for this public repository. **NOT VERIFIED:** hosted deployment, scheduled execution and the hosted runner matrix. They require merge and Pages configuration. Until Pages is enabled, deployment is expected to fail; a successful local build does not establish a live website.

## Build and trust boundary

[The documentation workflow](../../.github/workflows/docs-site.yml) is separate from the required `ci-gate`. It checks out `main`, records that commit, and uses the same commit for collection, tests and building. Quartz is a separate checkout of `jackyzha0/quartz` **v4.5.2**, pinned to **4923affa7722dfc751f1074348e6dad214fe0c08**. It is never vendored. Configuration and site tooling live under [tooling/site](../../tooling/site/).

Quartz's `--directory` option reads a disposable copy of the docs. `HOME.md` becomes the root index; navigation leads with Needs your attention, Decisions, Architecture, Plan and Feature contracts. The Atlas is generated with the existing `build_explorer.py` and copied as one HTML file to `/atlas/`, with the pictures its page flow names beside it under `/atlas/assets/`. It opens on the [app page flow](../architecture/explorer/README.md#app-page-flow-and-delivery), with product and engineering views, traceable delivery checklists and task prompts. Its source index includes repository code as part of that Atlas, not as separately published source files.

The collection job uses the GitHub CLI with only the workflow token. It lists open pull requests, their labels and check results on every build, failing if GitHub cannot be read. It does not run `live_status.py`: that script discovers and can update the maintainer's local checkout. Local branches and uncommitted edits cannot appear in the hosted view.

The publishing workflow has no permissions by default. Only collection reads pull requests. Only deployment has `pages: write` and `id-token: write`. Dependencies and action references are pinned; no repository settings or secrets are configured by this build. The service boundary and lasting tradeoffs are recorded in [SYSTEM](../architecture/SYSTEM.md#read-only-documentation-publishing) and [ADR-0012](../architecture/ADR-0012-documentation-site.md).

Pushes to `main`, a schedule every fifteen minutes, and manual runs on `main` build and deploy. Same-repository PR opened, synchronized, reopened and closed events build a downloadable `docs-site-preview` artifact and never deploy; fork events skip the jobs. They use `pull_request_target` so the workflow, scripts and configuration come from `main`; no PR executable is checked out. The first publishing workflow therefore cannot run before merge. Title and label edits wait for the scheduled refresh instead of starting extra builds. Scheduled runs still rebuild to refresh GitHub check results and the snapshot timestamp. A preview artifact is a snapshot, not a live deployment. Python 3.13 is explicitly installed. Push, PR and manual publishing runs test on Linux, macOS and Windows; scheduled runs use Linux to avoid repeating the full matrix ninety-six times a day.

A separate [Documentation tooling tests workflow](../../.github/workflows/docs-site-tests.yml) checks GitHub's candidate merge for every PR into main, without a path filter, because the Atlas also indexes application code and other repository-wide inputs. It runs the Python suite, checks out pinned Quartz, installs its locked dependencies, and runs the same full builder with an explicitly offline GitHub snapshot. That exercises the JavaScript sanitizer tests, real Quartz security canaries, all candidate docs and the Atlas before merge. It uses `pull_request`, only job-scoped `contents: read`, no secrets, no shared cache and no artifact or deployment steps. It is separate from required `ci-gate` and cannot supply inputs to the publisher. Publishing code continues to come from trusted main.

## Proposed documents

Every open PR whose head repository is exactly this repository and which changes `docs/` appears in `/proposed/`, ordered by creation time newest first. Added, modified, copied and renamed Markdown pages are under `/proposed/pr-<number>/`, with an unremovable layout banner: **Proposed in pull request #&lt;number&gt;. Not approved. Not on main.** Search titles start with **Proposed PR #N:** and proposed body tags cannot create or join shared tag listings. Deleted pages and asset-only changes are identified through their PR, not presented as current documents. Fork content is never fetched. Text is fetched in GraphQL batches of at most 25 documents using the captured full head SHA, with each result's blob SHA, size and completeness checked. A 250-page PR needs ten content requests instead of 250, plus the PR list and paginated changed-file metadata.

Links between changed pages stay in their PR namespace. Links to unchanged included docs go to the main site; other references go to GitHub at the captured head. Markdown images use raw-content URLs pinned to that head. Nested list items and continuation paragraphs receive the same rewriting; fenced, indented and inline code examples retain their original text. Backtick spans are paired by run length in linear passes, and protected text is restored without rescanning the document for each span. Proposed wikilinks and embeds become ordinary links to avoid mixing documents from different proposals. The original PR frontmatter is shown as code, never interpreted as Quartz configuration or aliases. Proposed Resume queries read main's handoffs overlaid with that PR's edits, removals and renames, retaining unchanged active tasks. Renaming a document outside the published set, including into the archive, removes its old path from the proposal overlay and decision-ID validation.

The fifteen-minute schedule refreshes the deployed proposal list; normally a PR push appears within fifteen minutes plus build/deploy time (target: under thirty minutes). GitHub can delay scheduled workflows, so this is not a guaranteed deadline. A PR event itself produces only a preview artifact. Closed or merged PRs disappear on the next successful build.

Proposal validation fails explicitly per PR. A malformed decision record or frontmatter, unsupported control character or plugin query, nonportable filename, repository path escape, incomplete GitHub response, oversized page, broken rendered internal link, or page-attributed security error omits that PR's whole preview. Its error appears in `/proposed/`, Needs your attention, the dashboard and the build report; its source remains linked on GitHub. Main and other valid proposals continue to publish. No partial pages from the rejected PR remain in search or the decision register. Proposal paths that differ only by case, or collide as a file and directory, are rejected before any PR pages are written; reserved device names and trailing-dot/space components are also rejected consistently across runners. Colon paths are excluded at collection and staging. Main-source errors, failure to list open PRs, renderer/tooling failures and failed security canaries still stop the build. Check the snapshot timestamp and workflow log if the site is stale.

### Known exposure

Quartz normally permits raw HTML. Proposed HTML passes through `rehype-sanitize` 6.0.0 after all other HTML transformations. Its default GitHub-style allowlist is narrowed to remove form submission attributes, including `action`, `method` and `enctype`, even on non-form elements. Scripts, event handlers, styles, forms, iframes, dangerous URL protocols and DOM-clobbering identifiers cannot pass through unchanged. Proposed Mermaid stays readable code. Tests exercise these restrictions on every build. Ordinary links and permitted remote images can still lead to or contact external sites; proposed prose can be misleading. Noindex is not access control. Main's documents and the Atlas remain trusted repository content, including the Atlas's own JavaScript.

Quartz 4 search inserts titles as HTML, so title extraction omits inline HTML and renders literal angle brackets as text guillemets. Generated metadata uses entities and invisible word joiners to prevent titles or labels becoming Obsidian comments, embeds, tags or autolinks. Every build renders isolated malicious canaries through the actual pinned Quartz pipeline and checks its HTML, proposal search labels, tag isolation, control-character rejection and wikilink heading targets. Those canaries never enter the published output. The emitted production output is checked too. Broken proposal links (including links from generated shared indexes) or page-attributed security errors trigger exclusion and a clean rebuild of all indexes. Each retry must exclude a new PR, so at most one render per PR plus a final render is needed. Errors that cannot be attributed to a new proposal fail the build after writing its report. Canary failures always stop the build.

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

The builder refuses a different Quartz commit. It installs the sanitizer from its separate lockfile, with install scripts disabled, and runs its security tests before rendering. Output, input snapshots, page counts, broken-link reports and timings are under ignored `build/docs-site/`. No generated site or GitHub snapshot is committed. The preview server exposes only generated files at `http://127.0.0.1:43118/ForgedAndSentFitness/`, resolves Quartz's extensionless links, and stops with Ctrl+C. The URL prefix matches the hosted project path. Absolute/UNC paths, drive or alternate-stream syntax, backslashes, hidden/traversal segments and repeated separators are rejected before filesystem probes; resolved paths must also remain inside the generated site. To inspect a downloaded workflow artifact, put its `public/` directory under `build/docs-site/` and run the same preview command.

## Decision register

The Decisions navigation link opens a generated register with **Needs your answer**, **Decided** (newest first), **Superseded**, and **Proposed, waiting for your merge**. A PR record stays in the proposed table regardless of its declared status; merging a record is what places it in main's tables. Every row links to the record and names its `affects` entries. The register also links to the earlier product decision page and architecture records; it does not convert or approve those historical decisions.

The Python generator validates each Markdown record under `docs/decisions/` against the maintainer's one-line scalar format: `kind`, `decision_id`, `title`, `status`, `decided_on`, `decided_by`, `recorded_from`, `affects`, `supersedes`, and Question, Answer, Consequences and Source sections. Status is `open`, `decided` or `superseded`; an open record has an empty `decided_on`, and decided/superseded records have an ISO date. `affects` uses commas. The decision ID is a date followed by a lowercase slug. Duplicate IDs within the same source and malformed records fail with the filename and field. Each PR is also checked against main's records with its edits, removals and renames applied, so a modification is allowed but adding a different file with an existing ID fails before merge.

Quote values containing YAML punctuation, such as `title: "Use X: the plan"` or `title: "A # B"`; unquoted colon/whitespace, comment markers and reserved leading characters are rejected before rendering. Double-quoted values use JSON string escapes; single-quoted values escape an apostrophe by doubling it. This prevents a record accepted by Python from failing or losing text when Quartz reads those values as YAML.

Without that folder the page says there are no records yet. `decisions/index.md` is reserved for the generated register, not a source record. This site change adds no `docs/decisions/` directory or decision records. Tests use [synthetic fixtures](../../tooling/site/fixtures.json), including a purportedly decided PR record that must remain proposed. For a local fixture screenshot, add `--decision-fixtures tooling/site/fixtures.json` to the build command. That mode labels the register and records as test fixtures and is refused in GitHub Actions. Rebuild without the flag for a real preview.

## What is included and omitted

The site omits `docs/knowledge/archive/**`, the handoff template, hidden files including `.obsidian`, and files outside `docs/` except the single-file Atlas, the pictures it shows and [the prototype preview](#the-prototype-preview). Those pictures are tracked PNG files only: the prototype captures under `docs/design/reference/`, and the app's golden images under `mobile/test/**/goldens/` where a prototype recipe names one. The Atlas build copies the files its page flow names and nothing else, and the site build refuses anything in that folder that is not a PNG. References to excluded documents and repository source lead to GitHub instead. Main and proposed content share URL rewriting for inline and reference-style Markdown links, titled/angle-bracket destinations and HTML `href`/`src` attributes; code examples stay unchanged. The site publishes Markdown and document assets; it does not serve arbitrary source scripts from the docs folder. Main-source `docs/proposed/**`, `docs/atlas/**`, `docs/prototype/**` and their root Markdown aliases are rejected because those namespaces belong to generated output. `docs/index.md` is reserved for HOME and `docs/decisions/index.md` for the register.

The work board and teaching board render as plain lists with headings. Resume's Dataview and Tasks blocks become a generated table of active handoff notes and a list of unchecked handoff steps. Unknown plugin queries fail main's build or the affected PR preview instead of silently pretending they ran. Obsidian Base files remain downloadable definitions, not interactive Bases. Buttons or instructions in the original documentation may describe local Obsidian behavior; this site is read-only.

Every HTML page, including the Atlas, both pages of the prototype preview and generated indexes, gets a `robots` **noindex, nofollow** tag. This requests exclusion from search engines; it does not restrict access. There is no analytics configuration. Type uses Saira Condensed and IBM Plex Sans and colors come from the [design system](../design/DESIGN-SYSTEM.md). Fonts are fetched at build time and served with the site, with one exception: the prototype preview loads the prototype's own web fonts from Google when a reader opens it.

### The prototype preview

The site publishes the HTML prototype under `/prototype/`, so that a screen in the Atlas can open the live prototype at that screen ([decision of 2026-12-02](../decisions/2026-12-02-docs-site-may-publish-the-prototype-preview.md)). It is the prototype, with made-up data. It is not the app.

**Where it comes from.** One file: `versions/app-v254.html` at the full commit pinned in the `source` of [prototype-recipes.json](../architecture/explorer/prototype-recipes.json), with its blob id pinned beside it. `tooling/site/build.py` asks `tooling/prototype/preview.py` for it. Where the commit is not in the checkout, that fetches the one commit by its full id from `origin`, read-only, and nothing by branch, tag or pull request. A file whose blob id is not the pinned one stops the build. The build step, the driver and the recipe list are the ones in the checkout that is building: `main` in the publishing workflow. Committed `index.html` and `versions/**` are not read and never edited.

**What is published.** Eight files, and the build refuses any other file in that folder:

| File | What it is |
|---|---|
| `index.html` | The page a reader opens: the strip, and a frame that holds the prototype. Generated. It carries a `generator` tag that names `tooling/prototype/preview.py` |
| `frame.js`, `frame.css` | The strip's script and style, from `tooling/prototype/` |
| `app.html` | The prototype file, byte for byte, with a head in front of it and one line behind it (below) |
| `memory-storage.js` | Holds the prototype's browser storage in memory, from `tooling/prototype/` |
| `recipes.js` | The recipe list as data. Generated from `prototype-recipes.json` |
| `mock-claude.js` | The made-up data and the stand-in for the hosted runtime, copied from `dev/` |
| `driver.js` | Runs one recipe: presses, types and scrolls. Copied from `tooling/prototype/` |

`app.html` differs from the pinned file only by what is put around it. In front, in this order: a `charset` line; a content policy; one line that sends a reader who opened `app.html` by itself to the page with the strip; `memory-storage.js`; `recipes.js`; `mock-claude.js`; `driver.js`; and one line that starts the driver's first-run steps. Behind it: one line that tells the driver the prototype has loaded. The site build then adds the `robots` tag, as it does to every page. Nothing inside the prototype file is changed, and a unit test holds the page to exactly that.

`python3 tooling/prototype/preview.py --published --out <folder>` writes the same eight files by hand. It replaces a folder only when that folder is empty or is a preview it wrote: every file in it is one of the eight, and its `index.html` carries the `generator` tag. It never follows a link to a folder, and it takes `--out` as typed, so a link is still seen to be one. Anything else stops it with the folder as it was.

**Limits.**

- The data is made up and lives in the page. There is no sign-in, no group, no server and no saving. Opening a screen there shows layout and behavior, not data access, identity, sharing or persistence.
- The prototype normally keeps a theme, folded sections, a chart range, its test date and a copy of a proof file in the browser. In the preview those are held in memory and are gone when the page is closed or loaded again, and IndexedDB is not offered to it. That is the one way the preview differs from the prototype run from a file, and it is why the strip can say "Nothing typed here is saved or sent." The strip writes that sentence only after the prototype's page reports that it worked. Where it did not work, in a browser that will not let a page replace its storage, the prototype is not started: `memory-storage.js` stops the page before any other script runs, and the page around it takes the frame away and says "The prototype is not shown in this browser." The preview is shown with its storage in memory or not at all.
- The content policy lets the prototype's page load scripts, styles, pictures and media from the site itself, styles from `fonts.googleapis.com` and fonts from `fonts.gstatic.com`, and nothing else; it may connect only to the site, and may submit no form. Links in the prototype that lead elsewhere (a YouTube video, claude.ai) still open when a reader presses them.
- The prototype's **Share** buttons hand text to the device's share sheet. The frame is not allowed to open it, so in the preview they fall back to **Copy**, as they do in a browser without sharing. Copy puts the text on the reader's own clipboard, when the reader presses it, and nowhere else.
- Pictures and video that the hosted prototype kept in its `/_blob/` store are not there. The mock answers for them as it does in `dev/preview.html`.
- A reader's browser asks Google for the prototype's fonts. That is a request to another host from a page of this site, and it is the only one.
- `node tooling/prototype/check_preview.mjs` measures the requests and the storage in headless Chrome against a built site. It is run by hand, not in CI, and other browsers are **NOT VERIFIED**.

**Turn the preview off.** Set `"publish": false` under `preview` in `prototype-recipes.json`, in a pull request. The next build publishes no `/prototype/` folder, and the Atlas shows no **Open in prototype** buttons and says in one sentence that the live prototype is not beside it. The pictures stay. The same happens by itself, with a warning in the build log and `"published": false` under `prototype` in `build/docs-site/report.json`, when the pinned commit cannot be fetched, for example after its branch is deleted and the commit is collected.

## Turn it off

The maintainer can disable the Documentation site workflow to stop future builds, and unpublish the site in repository Settings → Pages to remove the existing deployment. Disabling the workflow alone leaves the last site available. No source documents need to be deleted. Removing the workflow and `tooling/site/` in a later pull request also leaves the Markdown usable in GitHub and Obsidian. To stop publishing the prototype preview alone, see [Turn the preview off](#the-prototype-preview).

## Official references

- [Quartz v4.5.2 build flags](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/build.md)
- [Quartz v4.5.2 configuration](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/configuration.md)
- [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

The Quartz documentation homepage now describes version 5; the links above match the pinned version 4 implementation.
