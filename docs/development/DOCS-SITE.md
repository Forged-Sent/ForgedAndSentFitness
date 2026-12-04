# Read-only documentation website

The documentation pipeline generates a view of `docs/` on `main` for [forged-sent.github.io/ForgedAndSentFitness](https://forged-sent.github.io/ForgedAndSentFitness/). **Hosted availability is NOT VERIFIED.** Git remains the source of truth. Edit a source document through a pull request; there is no website editor. The maintainer must select **GitHub Actions** under repository **Settings → Pages**, then verify the first deployment.

The maintainer requested this public GitHub Pages view on 2026-11-28 for this public repository. **NOT VERIFIED:** hosted deployment, scheduled execution and the hosted runner matrix. They require merge and Pages configuration. Until Pages is enabled, deployment is expected to fail; a successful local build does not establish a live website.

## Build and trust boundary

[The documentation workflow](../../.github/workflows/docs-site.yml) is separate from the required `ci-gate`. It checks out `main`, records that commit, and uses the same commit for collection, tests and building. Quartz is a separate checkout of `jackyzha0/quartz` **v4.5.2**, pinned to **4923affa7722dfc751f1074348e6dad214fe0c08**. It is never vendored. Configuration and site tooling live under [tooling/site](../../tooling/site/).

Quartz's `--directory` option reads a disposable copy of the docs. `HOME.md` becomes the root index; navigation leads with Needs your attention, Decisions, Architecture, Plan and Feature contracts. The Atlas is generated with the existing `build_explorer.py` and copied as one HTML file to `/atlas/`. It opens on the [app page flow](../architecture/explorer/README.md#app-page-flow-and-delivery), with product and engineering views, traceable delivery checklists and task prompts. Its source index includes repository code as part of that Atlas, not as separately published source files.

The collection job uses the GitHub CLI with only the workflow token. It lists open pull requests, their labels and check results on every build, failing if GitHub cannot be read. It also lists the open answers posted from the Decide page and asks GitHub for each author's role; see [Answers](#answers). It does not run `live_status.py`: that script discovers and can update the maintainer's local checkout. Local branches and uncommitted edits cannot appear in the hosted view.

The publishing workflow has no permissions by default. Only collection reads pull requests. The gate job and collection read issues; no job in this workflow can write one. Only deployment has `pages: write` and `id-token: write`. Dependencies and action references are pinned; no repository settings or secrets are configured by this build. The service boundary and lasting tradeoffs are recorded in [SYSTEM](../architecture/SYSTEM.md#read-only-documentation-publishing) and [ADR-0012](../architecture/ADR-0012-documentation-site.md).

Pushes to `main`, a schedule every fifteen minutes, and manual runs on `main` build and deploy. Same-repository PR opened, synchronized, reopened and closed events build a downloadable `docs-site-preview` artifact and never deploy; fork events skip the jobs. They use `pull_request_target` so the workflow, scripts and configuration come from `main`; no PR executable is checked out. The first publishing workflow therefore cannot run before merge. Title and label edits wait for the scheduled refresh instead of starting extra builds. An answer posted from the Decide page by someone on the team also builds and deploys, through the gate described under [Answers](#answers); it tests on Linux only, like a scheduled run. Scheduled runs still rebuild to refresh GitHub check results and the snapshot timestamp. A preview artifact is a snapshot, not a live deployment. Python 3.13 is explicitly installed. Push, PR and manual publishing runs test on Linux, macOS and Windows; scheduled runs use Linux to avoid repeating the full matrix ninety-six times a day.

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

Without that folder the page says there are no records yet. `decisions/index.md` is reserved for the generated register, not a source record. This site change added no `docs/decisions/` directory or decision records. The folder now exists, with the rules for writing a record in its [README](../decisions/README.md). That `README.md` and the folder's `TEMPLATE.md` are guidance, not records: the generator skips those two names at the top of the folder, on `main` and in pull requests, and reads every other Markdown file under it as a record. Tests use [synthetic fixtures](../../tooling/site/fixtures.json), including a purportedly decided PR record that must remain proposed. For a local fixture screenshot, add `--decision-fixtures tooling/site/fixtures.json` to the build command. That mode labels the register and records as test fixtures and is refused in GitHub Actions. Rebuild without the flag for a real preview.

## Decide page

**Decisions we need to make** (`decide/`) is the first link in the navigation and is linked from the top of the home page. It has one card per open question: every decision record that reads `status: open`, and every decision item in the Atlas inventory that has no record yet. Nothing is copied by hand. [questions.py](../../tooling/decide/questions.py) runs the Atlas's page-flow builder on the checked-out branch, so the page and the Atlas cannot disagree.

| On a card | Where it comes from |
|---|---|
| The question | The record's `title`; for an item with no record, the Atlas's own wording |
| More about this question | Folded. What the record's Question section says besides its lettered lines. On a card with no choices it is shown open |
| What waits on it | The screens, parts of screens and release checks the Atlas ties to it |
| The choices | The lettered lines of the record's Question section, `- **A.** ...`. The one that ends `Claude's pick.` is marked as the recommendation and is not preselected. "None of these" and "I need more information" are always offered |
| No choices yet | A note box and a line saying the choices are not written yet. Writing them is prompt P17, not this page |
| What an answer changes | Folded. The contracts, screens, board rows and task prompts the Atlas ties to the question |

An answer to a lettered choice carries the choice's words as the page showed them, not the letter alone. It counts only while the record still says the same, so rewording choice A while a question is open does not move earlier answers to the new wording: they stop being shown, and the people who gave them answer again.

Each card has its own address, `decide/#user-content-<question id>`; the shorter `#<question id>` opens it too. Cards come in the order the Atlas uses for **Waiting on you**: what holds up the most screens first. A filter shows only the questions nobody has answered yet. A practice record (`practice: yes`) comes last, under its own heading, and is left out of every count on the site and in the Atlas.

The page is written as plain HTML by [decide.py](../../tooling/site/decide.py) and then passes through the same sanitizer as a proposed page, so it reaches the browser with no classes, scripts or forms; the build's canary proves that on a real render and fails the build if it stops being true. [decide.inline.js](../../tooling/site/decide.inline.js), loaded by `Decide.tsx` and inert on every other page, adds the choices, the note box, the **Post my answer** button and the filter in the browser. Without JavaScript the page still reads; it only cannot post. [test_decide_browser.py](../../tooling/site/test_decide_browser.py) runs that script in headless Chrome or Edge, clicks each choice and checks the address **Post my answer** would open against the rules a posted answer is checked by. It opens and sends nothing, and it is skipped where no such browser is installed. The script sends nothing anywhere, and nothing on the site writes to the repository.

For a local look with made-up answers, add `--answer-fixtures tooling/site/answer-fixtures.json` to the build command. The page then carries a TEST FIXTURES banner, and the flag is refused in GitHub Actions.

### Answers

**Post my answer** opens the form [decision-answer.yml](../../.github/ISSUE_TEMPLATE/decision-answer.yml) in a new tab with its three boxes filled in from the card: which question, the choice in the words the card showed, and the note. The colleague presses the form's green button. The form marks the answer with the label `decision-answer` and assigns it to the maintainer, which is how he is told. The site itself sends nothing and writes nothing.

| What happens | Where | What it may do |
|---|---|---|
| A reply on the answer, once: thanks and where to see it, or what is wrong and what to do | [decision-answer.yml](../../.github/workflows/decision-answer.yml), which runs [reply.py](../../tooling/decide/reply.py) | `issues: write` and nothing else. It reads `main` as anyone can read a public repository, with no token and no action. It cannot change a file, a branch, a pull request or the site |
| The gate: may this event build the site? | The `gate` job of [docs-site.yml](../../.github/workflows/docs-site.yml), which runs [gate.py](../../tooling/decide/gate.py) | Read only. Every event passes except an issue. An issue passes only when it carries the label and its author has the Triage role or higher |
| The answers are read for the page | The `collect` job, [collect.py](../../tooling/site/collect.py) | Read only |

**Who is shown.** An answer is shown, counted and listed under "Answers waiting for you" only when its author has the Triage role or higher on this repository. GitHub is asked for the role each time: by the reply, by the gate and at every build. An answer from anyone else gets one polite reply. It is never held by the site, and it starts no build and no deploy: its event runs the gate job, which reads the label and the role and stops there. If GitHub cannot be asked, nobody is treated as off the team by mistake: the reply and the gate fail and say nothing, and the page shows no answers and says they could not be read.

**What is read.** For each open answer: its number, its author's name, when it was made and the three boxes. The question is looked up in the questions of `main`; the choice must still read as the record's choice reads; the note is kept as plain text, at most 2,000 characters, and passes through the sanitizer with the rest of the page. Nothing a person typed is run, used to choose a file, put into a command or put into a workflow expression. The workflows take one thing from the event, the answer's number, which GitHub makes.

**What the page shows.** Under each card: who thinks what, with the note, and a count for each choice. A person's newest answer to a question replaces his older ones. Each answer has a link, "Chad: accept this", that opens that answer on GitHub. The home page's "Needs your attention" gains "Answers waiting for you" with the count and links.

**How long it takes.** A scheduled build of this site takes about a minute and a half from start to deployed (measured on 2026-12-03: collect 15 s, tests 9 s, build 37 s, deploy 12 s, plus waiting for runners). The gate adds one short job in front. So an answer from the team should be on the page two to three minutes after it is posted. If that run is lost, the scheduled build picks the answer up within fifteen minutes. An answer that is closed leaves the page the same way. Removing the label from an answer, or deleting it, waits for the scheduled build. **NOT VERIFIED**: the issue trigger cannot run until this workflow is on `main`.

**Queues.** An issue's run waits only on other runs for the same issue, so an issue from a stranger cannot push a team answer's build out of the queue. Deploys take turns in a queue of their own.

## What is included and omitted

The site omits `docs/knowledge/archive/**`, the handoff template, hidden files including `.obsidian`, and files outside `docs/` except the single-file Atlas. References to excluded documents and repository source lead to GitHub instead. Main and proposed content share URL rewriting for inline and reference-style Markdown links, titled/angle-bracket destinations and HTML `href`/`src` attributes; code examples stay unchanged. The site publishes Markdown and document assets; it does not serve arbitrary source scripts from the docs folder. Main-source `docs/proposed/**`, `docs/atlas/**` and their root Markdown aliases are rejected because those namespaces belong to generated output. `docs/index.md` is reserved for HOME and `docs/decisions/index.md` for the register.

The work board and teaching board render as plain lists with headings. Resume's Dataview and Tasks blocks become a generated table of active handoff notes and a list of unchecked handoff steps. Unknown plugin queries fail main's build or the affected PR preview instead of silently pretending they ran. Obsidian Base files remain downloadable definitions, not interactive Bases. Buttons or instructions in the original documentation may describe local Obsidian behavior; this site is read-only.

Every HTML page, including the Atlas and generated indexes, gets a `robots` **noindex, nofollow** tag. This requests exclusion from search engines; it does not restrict access. There is no analytics configuration. Type uses Saira Condensed and IBM Plex Sans and colors come from the [design system](../design/DESIGN-SYSTEM.md). Fonts are fetched at build time and served with the site.

## Turn it off

The maintainer can disable the Documentation site workflow to stop future builds, and unpublish the site in repository Settings → Pages to remove the existing deployment. To stop answers only: disable the workflow **Answer to a decision** (no more replies), and delete `.github/ISSUE_TEMPLATE/decision-answer.yml` in a pull request (**Post my answer** then opens a blank page on GitHub instead of the form). Answers already posted stay on GitHub; closing one takes it off the page. Disabling the workflow alone leaves the last site available. No source documents need to be deleted. Removing the workflow and `tooling/site/` in a later pull request also leaves the Markdown usable in GitHub and Obsidian.

## Official references

- [Quartz v4.5.2 build flags](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/build.md)
- [Quartz v4.5.2 configuration](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/configuration.md)
- [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

The Quartz documentation homepage now describes version 5; the links above match the pinned version 4 implementation.
