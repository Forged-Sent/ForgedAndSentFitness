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
| `←` / `→`, or `p` / `n` | Previous or next screen in the app page flow, in journey order |
| `+` / `-` | Zoom architecture map |
| `0` | Reset map zoom |
| `Enter` / `Space` | Activate focused graph node or button |
| `Esc` | Close detail drawer, shortcuts or a picture opened larger |

Keyboard shortcuts do not intercept text typed into an input or dropdown. While a picture is open larger, only `Esc` and the picture's own buttons work.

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

The page flow is the whole app on one page: every screen from app start to the last planned page, the paths between them, what is built, what is in the way, and who moves next. Its source is [page-flow.json](page-flow.json).

### Reading the page

| Part | What it tells you |
|---|---|
| Four numbers | **Built**, **Tested**, **Verified** and **Release**, for the whole app |
| Next up | Work with nothing in its way, built screens first. **Copy task brief** puts the prompt and everything the Atlas knows about that screen or release item on the clipboard |
| Waiting on you | One line per answer, approval, licence or phone run the maintainer owes, with what it holds up. **Copy decision brief** does the same for [P17](../../reviews/2026-11-10-prototype-to-flutter/prompts/P17-record-a-decision.md) |
| Decided, still to apply | Decisions that are recorded while a contract, a work-board row or a task prompt still says what it said before, with those files. **Copy apply brief** puts [P18](../../reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md) and the decision on the clipboard for an agent. Folded and empty most of the time |
| The journey | Screens in lanes by tab. Solid arrows work today, dashed ones are planned in a record, dotted ones no record decides. Select a screen to light up the paths in and out |
| Prototype pictures | One line under the screen count: how many screens show the prototype, and each screen that does not, by name and reason |
| Selected screen | Its **Prototype** picture beside the app's golden image, then where it stands, its next action, what is in its way, how he gets here and where it leads, every scope item, its contracts and acceptance, where it has run, and its prompts. **Previous** and **Next** step through every screen in journey order, and the address changes with the screen. **Engineering view** opens the files, routes, tests and records |
| Release checklist | Items the app needs before the pilot build or the public release, apart from any screen. Each open item has a brief for whoever moves next: a task brief for an agent, a decision or verification brief for the maintainer |
| Is everything here? | How much of the prototype, the parity page, the contracts, the work board and the open decision records this inventory accounts for, and what it does not |

Cards do not launch the app, and no button runs an agent.

### Prototype pictures

Every screen's panel has a **Prototype** section under its title. It shows one of three things:

- **A picture of the prototype**, labelled "Prototype v254", with a caption that gives the version, the day the picture shows and what it is a picture of. Where the screen is built and has a golden image, that is beside it, labelled "App (golden image)". Select either to see both larger; where there are light pictures, the larger view switches between dark and light. Other views and states of the same screen are smaller pictures underneath, and a state in "What he moves through on this screen" shows its own picture where it has one. On the docs site, each of them also has an **Open in prototype** button: see [Open in prototype](#open-in-prototype).
- **A reason**, where the prototype has no such screen: it is new in the Flutter app, it comes from a contract, or a recipe cannot reach it.
- **"No prototype picture is recorded for this screen yet"**, where nobody has written either. That is reported in the coverage line and fails nothing.

The pictures are of `versions/app-v254.html`, the layout and navigation baseline of decision Q1. That file lives on branch `app/v241-bold`, not on `main`. It is **pinned by full commit** in one place, the `source` of [prototype-recipes.json](prototype-recipes.json), and everything reads it from there with `git show`. Nothing reads the branch name.

#### Recipes

A **recipe** says how to reach one screen, or one state or view of it, in the prototype: the tab, then what to press and type, then where to scroll. Recipes are data, all in `prototype-recipes.json`, and one list serves three readers, so a picture and a link cannot show different things:

| Reader | What it does with a recipe |
|---|---|
| `dev/capture_prototype_reference.py` | Takes the picture |
| `tooling/architecture/page_flow.py` | Shows the picture on its screen in the Atlas |
| `tooling/prototype/preview.py` and `tooling/prototype/driver.js` | Run the steps in a live copy of the prototype |

| Field | Meaning |
|---|---|
| `id` | The recipe's own name |
| `screen` | The Atlas screen id. A screen's first recipe in the list is the screen as it opens |
| `state` or `view` | A state id of that screen in `page-flow.json`, or a name for another view of it. Not both |
| `label` | What the picture shows, in a few words |
| `firstRun` | `skip` (the default) agrees to the terms and skips setup; `agree` stops at the setup wizard; `none` leaves the agreement showing |
| `date` | A day to show, where the screen needs one. It uses the prototype's own test date, so the prototype shows its orange "Test mode" strip |
| `tab` | The tab to press first |
| `steps` | In order: `click` a CSS selector, `type` a `value` into one, `scroll`, or `wait`. `text` picks the match that says it, and is a JavaScript regular expression with case ignored; `nth` picks by position |
| `scroll` | Where to end: `top`, `end`, or a CSS selector to bring to the top |
| `expect` | What must be showing when the recipe is done: the `page`, or something to `see`. A capture that does not get there keeps no picture |
| `pictures` | The picture files, `dark` and where the folder has them `light`, under `docs/design/reference/<area>/` |
| `golden` | The app's golden image of the same thing, under `mobile/test/.../goldens/` |
| `shown` | The day the picture shows |
| `differs` | Where the picture and the live prototype differ, and why |

The `without` list gives each screen that has no recipe its reason. **A recipe only presses, types and scrolls.** It never calls a function of the prototype and never changes what the prototype does. A screen that cannot be reached that way gets a reason, not a picture.

#### Adding a picture

1. Find the screen's id in `page-flow.json`. For a state, give the state an `id` there.
2. Add a recipe to `prototype-recipes.json`. Name its picture file under `docs/design/reference/<area>/`: the step's own folder where there is one, otherwise `atlas-screens/`. Dark only, unless the folder already has light pictures.
3. `python3 dev/capture_prototype_reference.py --recipes <id>`. It needs Chrome or Edge and a network connection for the prototype's web fonts. Look at the picture.
4. Add the file to the table in that folder's `README.md`.
5. `python3 -m unittest discover -s tooling/prototype -p "test_*.py"` and `python3 tooling/architecture/build_explorer.py --check --strict`.

`python3 dev/capture_prototype_reference.py --recipes all --out build/prototype-check` takes every picture again into another folder. Use it to check that every recipe still lands, without changing a picture in the repository. `--out` is for a scratch folder: the capture stops before it starts the browser when `--out` would put a picture over a recipe's own file, as `--out docs/design/reference` would. It also stops when a recipe is named twice, or when two pictures of one run would be written to the same file.

Taking a picture again in place is safe to stop or to fail. A recipe's pictures are taken into a scratch folder and put in place together, only when every one landed, so a miss leaves the old pictures as they were. While they are put in place, the picture that was there waits beside it as `<name>.old`; if it cannot be put back, it is left under that name and the next capture of that picture stops and names it. The recipe file is written beside itself and moved into place, so a failed write leaves the file that was there. The day a recipe's pictures show is saved to the recipe file while the old pictures still wait beside the new ones: if that save fails, the old pictures are put back and the run stops, so the pictures and their `shown` never disagree. A recipe with no `date` shows the day it is captured, so its dark and light pictures are always taken together, also when you ask for one theme, and its `shown` is set to that day. `--list` also names any picture under `docs/design/reference/` that no recipe names.

#### Where the pictures are, and what each copy of the Atlas shows

The pictures stay where they are in the repository. The Atlas build copies the ones the page flow names, and nothing else, to `assets/` beside the page: tracked PNG files under `docs/design/reference/` and in golden-image folders under `mobile/test/`.

| Copy of the Atlas | What a reader sees | Open in prototype |
|---|---|---|
| The docs site, `/ForgedAndSentFitness/atlas/` | The pictures | Yes, where the site build published the preview |
| `build/architecture-explorer/index.html` or `Architecture-Atlas.html`, opened from that folder | The pictures | No. One sentence says the live prototype is not beside this copy |
| The `forged-sent-architecture-atlas` artifact from CI, unpacked | The pictures | No, the same sentence |
| `Architecture-Atlas.html` moved or sent on its own | In place of each picture: "This picture is not in this copy of the Atlas", with a link to the file on GitHub | No, the same sentence |
| The loopback preview server (`tooling/preview/serve_project.py`) | The same note. Its allowlist serves the Atlas page and not the pictures | No, the same sentence |

#### Open in prototype

On the docs site, every screen, state and view that has a recipe has an **Open in prototype** button. It opens a new tab on the live prototype, at that screen, by running the same recipe that took the picture, in the theme of the picture it sits under. (Left to itself the prototype follows the reader's own system theme, and two reviewers would see two things from one link.) The docs site build makes that page from the pinned prototype file and publishes it under `/prototype/`; [the site guide](../../development/DOCS-SITE.md#the-prototype-preview) says what is in it, where it comes from and how to turn it off.

| Address | Opens |
|---|---|
| `/prototype/#screen=<atlas id>` | The screen as it opens: the screen's first recipe |
| `/prototype/#screen=<atlas id>&state=<state id>` | That state of the screen |
| `/prototype/#screen=<atlas id>&view=<view name>` | That other view of the screen |
| `/prototype/#recipe=<recipe id>` | One recipe by its own name |
| any of these, then `&theme=light` or `&theme=dark` | The same, in that theme |
| `/prototype/`, `#today`, `#fuel`, `#train`, `#board`, `#checkin` | The prototype's own addresses, as the prototype handles them. No recipe runs |
| an address that names no screen, state, view or recipe | Today, and the strip says "No screen is called ..." |

A strip stays at the top of the page. It says this is the prototype, with made-up data, and that it is not the app. It then says where the link opened ("Opened at: Meal ideas."), the day shown where the recipe sets one, or, where a recipe did not get there, what it was for and where it stopped. Its last sentence, "Nothing typed here is saved or sent.", is written only after the prototype's page has reported that it holds its storage in memory. In a browser where that cannot be done, the prototype is not started: its page stops before any other script runs, the frame is taken away, and the page says "The prototype is not shown in this browser." in its place.

Changing the address in the open tab starts the prototype again at the new address. The buttons go stale in the same way the pictures do: a recipe renamed or removed in `prototype-recipes.json` takes its button with it, and the build faults on a recipe that names a screen or state that does not exist.

To check every button after a change to a recipe, the driver or the preview, build and serve the site as [the site guide](../../development/DOCS-SITE.md#workstation-build) says, then:

```sh
node tooling/prototype/check_preview.mjs --site http://127.0.0.1:43118/ForgedAndSentFitness/ --out build/prototype-links
```

It opens every screen's panel in the built Atlas, takes every button as the page wrote it, opens each in headless Chrome and takes a picture of where it lands, named `<recipe id>-<theme>.png`. It writes `report.md`: the table of landings, every network request the prototype's pages made, what the browser's own storage held in each tab before it was closed, the cookies the browser holds for the site (asked of the browser, so a cookie for one page's path or one no script can read is counted), and whether any text a recipe typed was in a request. It also opens one link in a browser made to refuse to have its storage replaced, and checks that the prototype did not start. It exits 1 on a link that did not land or opened in the wrong theme, a request to anywhere but the site and Google Fonts, a request that sends anything, anything left in storage or in a cookie, anything the content policy stopped, or a prototype that started without its storage in memory. Before it judges storage it writes a key of its own and reads it back, so a check that cannot see a write stops instead of passing. It needs Node 22 and Chrome or Edge. It is not run in CI; how it judges what it saw is tested in `dev/test_prototype_preview_check.cjs`.

### Open questions and the Decide page

Every decision the app still needs is a question: each decision record under `docs/decisions/` that reads `status: open`, and each decision item in `page-flow.json` that has no record yet. The builder lists them in `questions`, with the screens, parts of screens and release checks each one holds up, in the order of **Waiting on you**. The documentation site shows them on its [Decide page](../../development/DOCS-SITE.md#decide-page), one card each, and a selected screen lists **Questions that hold this up** with a link to each card.

A record written for an item that had none says so in an optional `atlas_item` field holding the item's id. That ties the two with no edit to `page-flow.json`: the item then opens and closes with the record. An `atlas_item` that matches no decision item is ignored. One live record holds an item. Two live records that claim the same item fail the build and the fault names both. A superseded record keeps its field and holds nothing, and the live record has to name it in its `supersedes` field, itself or through the records between them; a record that only names the same item fails the build too. A record with `practice: yes` is a practice question: it is shown last on the Decide page and counted nowhere, here or there.

### What a decision changes, and what still has to follow it

All of this is worked out at build time from the decision records. No file is edited by it.

- **What an answer changes.** For each open question the builder lists the files tied to it: the contracts it affects (its `affects` field, and the contracts of what it holds up), the work board when it holds up a row, and the task prompts written for one slice (kinds `original` and `blocked`). General prompts such as P15 and P17 are templates and are never listed. The Decide page shows the list on the card, folded.
- **Task briefs read decided records.** Once a record reads `status: decided`, every brief copied for a screen or release item that waited on it carries one line under "Decided, and to be followed": the question, the date, the answer in the record's words, and the record's path. Text a person typed that is quoted in the record is left out of the line and replaced by a pointer to the record. A superseded record gives a brief nothing; the record that replaced it does.
- **Needs update.** A decided record names what has been brought into line with it in its optional `updated` field: feature ids, ADR numbers, prompt ids or paths. Any file on the derived list that the record does not name is marked **Needs update: <the question>**: on that contract, prompt or work-board row in a selected screen, in the brief (so an agent knows the file is behind the decision), in the **Decided, still to apply** block near the top of the page flow (with a copy button for prompt P18, which applies one decision), on the Decide page under the same heading, and on the site's home page under "Needs your attention". The mark clears when the record names the file. File dates are never compared.
- **Only from 2026-12-02.** A record decided before that date is never marked, whatever it names. The 33 records recorded before the mark existed would otherwise all have listed themselves. A practice record is never marked either.
- **It is drift, not a failure.** "Needs update" never turns `ci-gate` red for a pull request that did not touch it, with or without `--strict`. What does fail the build, in every mode, is a record whose `updated` field names something that does not exist: an unknown feature id, ADR, prompt or path. `affects` is older and looser: records on `main` name contracts that are still proposals, so an id there with no contract on this branch is not a fault. It is shown on the card under "Named by the record, with nothing written here for it yet" and no file is listed for it.

The page prints these; it works none of them out. `tooling/decide/effects.py` builds the list, the marks and each brief's line, and its tests cover every kind of reference. `page-flow.js` has no automated test of its own for this: it was checked in a browser on a trial copy.

### What the numbers count

- **Built:** scope items that exist in the Flutter app, out of every item listed for the finished app.
- **Tested:** built items that name a test of their own: a test file in the `verified_tests` frontmatter of a contract linked to the screen or to the item, and a quoted line of that file (the test's name, or the comment at its assertion). A screen having tests earns its items nothing. This is a record that a test of that behavior exists and was run once; nothing is re-run, and nobody has judged how well the test covers the behavior.
- **Verified:** tested items on a screen with a recorded passing run on a real Android phone **and** a real iPhone. Emulator and simulator runs are shown and earn nothing.
- **Release:** release checklist items closed. The headline counts the pilot build, which needs every item except those marked public release only.

Every item counts the same. Nothing is weighted by effort or time, so 26% built does not mean a quarter of the work is done. Unbuilt work stays in the count; an item leaves it only when the maintainer archives it, and archived items are listed with the reason. The numbers are counts of recorded facts at one revision. They are not an estimate and not permission to release.

### Where each fact comes from

The inventory holds only what no other file says. The rest is read at build time:

| Fact | Read from |
|---|---|
| A contract's status, approval and verified tests | The frontmatter of `docs/features/*/requirements.md` or `feature.md` |
| Whether a blocker is still open | The contract's status (`approved` closes it), its decision record under `docs/decisions/` (anything but `status: open` closes it), or its work-board row (`Done` closes it). A blocker with none of these stays open until it is removed from the inventory |
| A task's state | [WORK](../../knowledge/WORK.md) |
| What is unaccounted for | `index.html` (functions named `draw…` and `open…`, matched by name), the [parity page](../../knowledge/PROTOTYPE-PARITY.md), the contracts, WORK, and decision records that read `status: open` with no blocker naming them |
| Next up, Waiting on you, journey order | Worked out from the items, blockers and paths |

So approving a contract, or answering a question in its decision record, moves what it held up out of **Waiting on you** with no edit to `page-flow.json`; a screen with nothing left in its way goes to **Next up**. Once everything a screen or release item waited on has closed, its request to the maintainer is spent: its next action becomes its `then` text, or a default that says to prepare the first task.

Contracts that exist only in an open pull request are listed under `proposals` with the pull request number. Their screens show the contract as proposed, and a planned path may cite the proposal in place of a file.

### Keeping it true

When a pull request builds or changes a screen, update that screen in `page-flow.json` in the same pull request:

- move the item from `remaining` to `built`. Give it a `source` file when one file shows it; without one it rests on the screen's first part, and loses its credit if that file goes;
- give the item its `tests`: for each, the test file's path and a `contains` quote of the test's name, once the file is in the contract's `verified_tests`. An item with no test of its own stays built and not tested. If the test belongs to another contract's record, name that contract in the item's `requirements`;
- add or change the screen's `states` (loading, failed, empty and so on), each with a quote of the line that shows it;
- add the route with quoted path literals that cover it, and the path that reaches it with a quote from the router;
- after a run on a device, add a `deviceRuns` entry that quotes the record of it.

Then run `python3 tooling/architecture/build_explorer.py --check --strict`.

The validator rejects, in both modes, a fault in the inventory itself: a missing field, an unknown id, a path that leaves the repository, a built item on an unbuilt screen, a test named by an item that is not built, a decision record named by a blocker that is not a decision, a hand-written percentage, a route its quotes do not cover, a built path into an unbuilt screen, a planned path with no record, a device run on an unbuilt screen, and a screen that no path from app start reaches. A path nobody has decided is entered as `undecided` with a note; it is drawn dotted and counted in the summary.

An evidence quote must be unique in its file. Where the same text appears more than once, add `after` with a nearby line that is unique (for example `"after": "return SettingsPage("`); the quote is then the first match after that anchor, so a line added elsewhere cannot move it. Counting matches (`occurrence`) is not supported.

### When evidence goes stale

The inventory quotes lines from the router, the contracts and the work board, and those files change in pull requests that have nothing to do with the Atlas. A reworded line, a renamed file, a quote that now appears twice, a closed work-board row or a test removed from `verified_tests` is **drift**. Drift does not fail `ci-gate`:

- the affected item earns no credit: a built item whose file is gone counts as not built, an item whose test was renamed or left the record counts as not tested, a device run or closed release item whose record changed counts for nothing. A state whose quoted line moved is marked and costs nothing;
- it is listed in the **Needs attention** panel at the top of the page flow, with every place it shows;
- `build_explorer.py` prints each one, and in GitHub Actions raises it as a warning on `page-flow.json`.

A prototype picture or a golden image that was renamed or deleted is drift too. The picture is left out, the screen is marked, and the missing file is listed under **Needs attention**. A screen with no picture left stops counting in the coverage line. What fails the build, in both modes, is a mistake in the recipe file itself: a recipe that names a screen or a state the inventory does not have, a picture path outside the two picture folders, or a prototype that is not pinned by a full commit.

Drift can only lower a number, never raise one. To clear an item, update the quote, anchor, path or title in `page-flow.json` in a pull request, after checking the claim is still true. `--strict` fails on any drift, so a new entry cannot go in already stale.

### Limits

- The paths are curated and checked against quoted lines. Nothing parses Dart or proves a route works.
- Prototype coverage is matched by function name from `index.html` on this branch. It is not a trace of behavior, and it does not see v254, which lives on another branch.
- The prototype pictures are of v254 at one pinned commit, with the made-up data of `dev/mock-claude.js`. They show layout, type and color. They are not evidence of data access, sharing, identity or saving, and a picture paired with a golden image has not been compared with it line by line.
- Nothing takes the pictures again in CI. A recipe is known to land on the day its picture was taken; whether it still lands is found by running the capture.
- Nothing follows the **Open in prototype** buttons in CI either. The unit tests check the addresses, the driver and the published page's parts; whether every button lands is found by running `tooling/prototype/check_preview.mjs` against a built site. It has been run in headless Chrome only.
- The live prototype is the same file with the same made-up data. Opening it at a screen is not evidence of data access, sharing, identity or saving. It remembers nothing between visits, so a theme, a folded section or a test date chosen there is gone when the page is loaded again.
- Scope items for screens that are not built come from the parity page and the 2026-11-10 review. They are what the prototype does, not an approved requirement: each such screen is blocked on a contract.
- Release items marked **Proposed** were suggested by a review and are not a recorded requirement until the maintainer confirms them.
- **Tested** says a named test exists in a contract's record. The pairing of a test with an item is curated: it is checked for the file and the quoted name, not for what the test asserts.
- The app shell, app start and Build status have no contract of their own. An item of theirs counts as tested only where an approved contract states the behaviour and the item names that contract in its `requirements`: opening on Today, and on Build status with its explanation when storage cannot be opened, are FNS-002's; each tab keeping its own pages, and the pen on Today, are FNS-003's. The brand bar, the hero header, light and dark following the phone, the profile button and the practice-Firebase check are in no contract, so they cannot be tested by this rule even where a test exercises them.
