# Architecture Atlas: interactive, offline system explorer

Open the architecture as a **real webpage**, not a static image. The HTML/CSS/JavaScript lives in this folder; a Python generator builds a catalog from the currently checked-out repository. No CDN, external libraries, network access or login is required to view it.

## One-click entrypoints

For a combined Obsidian/browser preview of the **actual root prototype** and this generated Atlas without copying sources, use [the optional knowledge workspace](../../development/KNOWLEDGE-WORKSPACE.md) and its `launchers/windows/more/Knowledge workspace.cmd` / `launchers/mac/more/Knowledge workspace.command` launchers. The existing offline Atlas entrypoints below remain fully supported.

- **Windows:** double-click `launchers/windows/more/Architecture Atlas.cmd` from the repository root.
- **Mac:** double-click `launchers/mac/more/Architecture Atlas.command` from the repository root.
- **Any OS:** `python3 tooling/architecture/build_explorer.py --write`, then open `build/architecture-explorer/Architecture-Atlas.html` in a browser. This **single HTML file** contains its own styling, JavaScript and generated catalog, so it can be emailed or shared without companion files.
- **GitHub Actions:** each PR run produces a downloadable `forged-sent-architecture-atlas` artifact. Download and extract the entire artifact, then open `Architecture-Atlas.html` locally. It is fully self-contained. The archive also includes `index.html`, `site.css`, `site.js` and generated `data.js` for conventional web hosting.

Use a real Git clone and Python 3.11+ (provided by the current onboarding scripts). The generator reads `git ls-files` and therefore covers **every tracked path** in that revision, including docs, tools, agent skills, tests, seed data and all archived HTML snapshots. It does not include ignored, untracked, secret, or external private files.

## What can I click?

The initial view is **Page flow**. It connects the app's screens to delivery evidence and the next task. The existing system map, source explorer and readers remain available in the sidebar.

1. **System map:** pick Implemented, Planned or Delivery. Click each component to view responsibilities, notes, owned source files, interfaces and linked components. Current and proposed boundaries are explicitly separated.
2. **Source explorer:** search filename, symbol, or description. The default hides archived snapshots to keep the list manageable, but choose **Everything** to reveal all tracked files. File details show detected declarations, excerpts (for reasonably small text files), source-line links, dependencies, reverse references and external imports.
3. **Agent playbook:** open Codex/Claude/Gemini skills and choose who authored the change. The website prepares the appropriate independent review command for copying; it never runs an AI model or spends tokens.
4. **Getting started:** choose Windows or Mac and copy setup, architecture-generation, and review commands.
5. **Documentation Library:** read the complete original tracked Markdown documents in the browser with headings, tables, code blocks, an on-page contents menu, and links back to exact Git source lines. Mermaid diagram sources direct you to the interactive system map.

## Keyboard shortcuts

| Key | Action |
|---|---|
| `/` | Focus file/function search |
| `?` | Show shortcut reference |
| `1` / `g` | System map |
| `2` / `f` | Source explorer |
| `3` / `a` | Agent playbook |
| `4` | Getting started |
| `5` / `d` | Documentation Library | 
| `6` | App page flow and delivery |
| `j` / `k` | Move through filtered source files |
| `+` / `-` | Zoom architecture map |
| `0` | Reset map zoom |
| `Enter` / `Space` | Activate focused graph node or button |
| `Esc` | Close detail drawer or shortcuts |

Keyboard shortcuts do not intercept text typed into an input or dropdown.

## How the source index is built

- **Files:** all entries from `git ls-files`, sorted, classified and made searchable. Archive source remains excluded. The active `index.html` is scanned up to 5 MB for lexical function locations but its full HTML source is never embedded. Symbols are capped at 150 per file and any overflow is displayed.
- **Documentation:** all tracked Markdown files are embedded for safe in-browser reading. The browser renders a restricted subset without executing raw HTML or linked code.
- **Definitions:** Python AST for classes/functions and docstrings; best-effort Dart, active HTML inline JavaScript, JS, PowerShell, shell, YAML CI jobs and Markdown headings; JSON config keys for selected files. Names and source line numbers link to the exact Git revision used by the generator.
- **Dependencies:** explicit Dart/JS imports, best-effort Python local imports, Markdown links and lexical file path mentions. Every edge has a kind and confidence label. The reverse index shows which tracked files refer to a given path.
- **Behaviors:** descriptions in `model.json` are a **human-maintained** glossary for selected key functions and components; a declaration without a vetted description is identified as undocumented, never filled with invented behavior.
- **Planned features:** sourced from `docs/architecture/SYSTEM.md` and maintained in `model.json`. They are not detected as implemented.

### Important limitations

The site is an **explainable source inventory**, not a complete language-server, compiler AST, runtime call graph, dependency injection resolver, or execution tracer. Python functions are AST-based; Dart and shell symbol detection is lexical and can miss constructors, closures, generated symbols and dynamic calls. A line that mentions a path is not necessarily a build/runtime dependency. These are labeled as `mentions path` rather than `import`. No inference is presented as a verified runtime call.

**Never publish credentials or personal records** into repository files or `model.json`. This site and the GitHub Actions artifact are based on the public repository. Code excerpts with recognizable private-key/token markers are suppressed, but this is not a comprehensive secret scanner.

## Keeping the map accurate

- Actual code inventory is regenerated **every CI run**, so no hand editing of generated `data.js` is needed.
- To refresh locally: `python3 tooling/architecture/build_explorer.py --write`.
- To validate model-file references: `python3 tooling/architecture/build_explorer.py --check`.
- When creating a new architectural boundary, update `docs/architecture/SYSTEM.md`, `docs/architecture/explorer/model.json`, and (for lasting decisions) an ADR in the same PR.
- When changing Dart imports or function declarations, also refresh `docs/architecture/CODE-MAP.md` using `python3 tooling/architecture/generate.py --write` as already enforced by CI.
- The `architecture-atlas` CI job builds the site and uploads a preview artifact. Required `ci-gate` fails if generation or validation fails.

## Hosting

The artifact works without a web server when extracted on a computer. Publishing a live URL with GitHub Pages is optional and **not enabled by these files**. If you choose to publish it later, serve the generated `build/architecture-explorer` directory from a separate trusted Pages deployment workflow; do not accidentally replace the existing root `index.html` prototype. Official publishing guidance: https://docs.github.com/en/pages/getting-started-with-github-pages/creating-a-github-pages-site

## App page flow and delivery

Use **Product view** to understand the member outcome, available screens, remaining work and next responsible action. **Engineering view** expands actual route evidence, component links and implementation files. Selecting a screen highlights its outgoing navigation; **View details** opens its outcome, remaining work and destination links. Planned screens are separate because their routes are not yet implemented. The tab shell preserves independent navigation stacks; Walk and the journal reached from Today use the same journal pages.

Each screen shows **delivery checklist completion**, computed as completed checks divided by six:

1. A working Flutter screen and navigation (placeholders receive no credit).
2. Working core behavior for the currently delivered slice.
3. The full agreed feature scope delivered, including remaining product decisions.
4. Meaningful automated verification recorded for the slice.
5. Android and iOS physical-device acceptance recorded.
6. Feature release requirements and all shared release gates closed.

Every check links to evidence. Remaining, blocked and unverified checks earn no credit and remain in the denominator. Equal weights describe milestone coverage, **not effort, time remaining, or percentage of the entire app**. Passing three checks gives 50%; that does not mean the remaining work takes the same time. Device tests on an emulator or simulator are not physical-device acceptance. Shared release gates remain visible even when a local slice works.

Original prompt progress is derived from its named row in [WORK](../../knowledge/WORK.md): 100% means that original task is Done, not that the feature is finished. Reusable prompts have no artificial completion percentage. [P15](../../reviews/2026-11-10-prototype-to-flutter/prompts/P15-next-app-screen-task.md) prepares the next bounded task; [P16](../../reviews/2026-11-10-prototype-to-flutter/prompts/P16-screen-release-verification.md) verifies release evidence. The copy buttons append the selected screen and snapshot revision. They never run an agent. P08/P09 are visibly marked as historical combined S4 scope requiring replacement/decisions.

The source is [page-flow.json](page-flow.json). It is a curated index of the [screen inventory](../../knowledge/PROTOTYPE-PARITY.md), contracts and code, not a second work board. Task states are read from WORK at build time. Update screen scope, navigation evidence and completed-check evidence in the same PR as the corresponding feature. The Python validator rejects malformed fields, paths that leave the repository, unknown components and prompts, duplicate or dangling connections, implemented routes on planned screens, and release credit with any open shared gate. An evidence quote must be unique in its file. Where the same text appears more than once, add `after` with a nearby line that is unique (for example `"after": "return SettingsPage("`); the quote is then the first match after that anchor, so a line added elsewhere in the file cannot move it. Counting matches (`occurrence`) is not supported.

### When evidence goes stale

The inventory quotes lines from the router, the contracts and the work board, and those files change in pull requests that have nothing to do with the Atlas. A reworded line, a renamed file, a quote that now appears twice, a closed work-board row or a removed `verified_tests` entry is **drift**. Drift does not fail `ci-gate`:

- the affected check earns no credit (a completed check is shown as Not verified, with an **Evidence stale** tag);
- the item is listed in the **Needs attention** panel at the top of the page flow, with every place it shows;
- `build_explorer.py` prints each item, and in GitHub Actions raises it as a warning on `page-flow.json`.

Drift can only lower a number, never raise one. To clear an item, update the quote, anchor, path or work-item title in `page-flow.json` in a pull request, after checking that the claim is still true. When you change the inventory itself, run `python3 tooling/architecture/build_explorer.py --check --strict`: it fails on any drift, so a new entry cannot go in already stale. A fault in the inventory itself (the list in the paragraph above) fails the build in both modes.

Each route needs quoted path literals covering its complete path, including parent and child segments for nested routes. Completed automated-verification checks require a tracked test path quoted from the contract's `verified_tests` frontmatter; a `test_plan` entry or a prose mention earns no credit. A completed scope check requires an empty `remaining` list. Keep that check open while any listed work remains. The six checks cannot be removed or duplicated to inflate progress. These checks validate the cited evidence; they do not parse Dart navigation or independently prove that a recorded test ran. An Atlas model without a page-flow inventory opens the system map instead.

The default view covers current pages plus the recorded planned app screens. Deferred or undefined ideas in the larger backlog do not gain approval from being listed. The source SHA in the footer identifies this snapshot; hosted CI and deployment status remain on GitHub.
