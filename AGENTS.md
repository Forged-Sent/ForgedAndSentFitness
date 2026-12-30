# Forged & Sent: agent instructions

This file is the shared rule set for every AI agent. Codex loads it directly. Claude Code loads it through the `@AGENTS.md` import in `CLAUDE.md`.

## Product
Forged & Sent is a faith-centered devotional workout and group accountability platform. The current `index.html` is a behavioral prototype, NOT the production mobile client. Preserve the prototype and its seed files unless the assigned task explicitly requires changing them.

## Architectural decisions
- Production mobile: Flutter/Dart for Android and iOS.
- Client stack (ADR-0005, accepted): Riverpod for state, go_router for navigation, Drift on native SQLite for durable local data.
- Preferred managed backend: Firebase (Auth, Firestore, Functions, Storage). No server is configured or deployed yet.
- Offline workout state must be locally durable and sync with idempotent event identifiers. Firebase cache alone is insufficient for durable media and conflict-prone writes.
- Group and role authorization must be enforced server-side. Private prayers, reflections, nutrition, injuries and body measurements must not appear in group queries.
- Scripture can be completed before, after, during safe rest periods, or at separate times of day. Prompts are optional.
- Team challenges and scoreboards are server-authoritative; no spirituality-quality scoring or points for eating less.
- Initially adult men's groups; design domain boundaries for future households and youth without enabling youth functionality by default.
- Product decisions live under `docs/decisions/`. Q1 to A3 stay in `docs/reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md`. A conversation answer becomes authoritative through the maintainer's merge of its record. Honor existing answers. Never infer behavior from the prototype. An open question holds only the cases that need its answer. Never silently override an open or decided record.
- **Two kinds of choice.** A reversible detail within approved behavior (layout, internal naming, neutral copy) is the builder's call. Test it and list the choice and how to reverse it in the PR. The maintainer owns product behavior, privacy, safety, identity, access, data integrity, scoring, money, licences, dependencies, terms, communications, health, release and hard-to-reverse changes. If a detail affects any of these, use the record process below.
- **A question only the maintainer can answer is an open record, in the pull request that finds it** (his decision D1 of 2026-12-05, record `2026-12-05-d1-every-question-is-an-open-record`). Add `docs/decisions/<date>-<slug>.md` with `status: open` and two to four lettered choices. For each choice say what a man sees, what it costs to build, what it makes harder later, and any privacy, safety, scoring or licence consequence. Mark one choice `Claude's pick.` and say why in one sentence. `affects` names the contracts; Consequences names what waits on it. The pull request description links the record instead of asking in prose, and a contract or prompt that says BLOCKED or "Your call" names the record's id beside it. Then go on with the work that does not depend on the answer. A question that is only in a chat, a pull request description or a BLOCKED line has not been asked. The format is in `docs/decisions/README.md`; who is told that it waits is in `docs/development/DECIDE-FROM-THE-SITE.md`.
- **Agents never mention a person**: not in a comment, a pull request, a commit or a record, and never with `@`. Only the workflow `.github/workflows/decision-notify.yml` mentions people, and only those named in `.github/decision-people.yml` or in a record's `ask` field (decision D3 of 2026-12-05). Agents never add a name to either.

## Protected operations
- GitHub rulesets, not instructions or AI reviews, enforce protected branches and mandatory checks. The live ruleset requires `ci-gate` and ZERO human approvals. Do not claim a second human review is enforced. Never push to `main`, force-push, bypass protections, or merge before required checks pass.
- **Agent push rule.** Require explicit human authorization in this session naming non-main branches and permitted actions. One instruction may cover repeated updates in the named batch. Before each push check the target, local checks, secret scan and remote SHA. A first publication can precede the PR and its checks. For an existing PR inspect its current head, threads and CI on GitHub. An authorized fix may answer open threads or repair a failed check. Identify the threads and failure it addresses. For other updates require passing `ci-gate` and no unresolved threads. Never treat a previous head's result as current. If authorization or evidence is missing, keep changes local and continue independent work. Never force-push, target main, resolve another reviewer's threads, bypass, approve or merge. A maintainer verifies the ready run and outstanding threads before merging.
- **One workflow may open a pull request.** By the maintainer's decision D3 of 2026-12-02 (record `2026-12-02-d3-one-workflow-may-open-the-record-pull-request`), one workflow may push a branch named `decision/<record id>` and open a pull request for it when the maintainer accepts an answer. It is the `record` job of `.github/workflows/decision-record.yml`, the only job in this repository with `contents: write`. It changes one record under `docs/decisions/` and refuses to push if anything else differs from `main`; it never merges, and no AI model runs in it. Nothing else gains from this: no other workflow pushes or opens a pull request, and the agent push rule above is unchanged.
- AI reviews are advisory and never count as approval. Agents must not self-approve, self-merge, change branch protections, or impersonate a human reviewer. A tool that wrote a change is not an independent reviewer of it.
- Hosted review today: a Claude review runs automatically on pull requests that change `mobile/`, `firebase/` or `functions/` (`.github/workflows/claude-code-review.yml`). The separate functional AI review gate (`docs/development/FLUTTER-AI-REVIEW-GATE.md`) is staged and its ruleset is disabled; never claim it is enforced.
- Contributor development is emulator-first, with `demo-*` project IDs and no cloud CLI login. No default cloud Firebase MCP, Firebase deployment, or PROD credentials on colleague devices. Never run `flutterfire configure` automatically or include production FirebaseOptions in contributor builds. Follow `docs/architecture/ADR-0002-emulator-first-firebase.md`.
- Project MCP stdio commands use the allowlisted Node launcher. Never add a Firebase cloud MCP or request credentials automatically.

## Working agreement
1. Read the task's prompt or feature contract and any applicable ADR before work. `docs/development/START_HERE.md` is workstation setup for people; read it only for setup problems.
2. One focused task per branch. Never change `main` directly. Contributors use the project `fs-start` / `fs-save` / `fs-sync` / `fs-share` / `fs-status` helpers.
3. The maintainer makes product decisions for dependencies, authentication and data access, scoring, health permissions and communications, and may do so without a separate reviewer. Prototype-only changes do not approve production behavior.
4. Finish an existing eligible change first. Use [Overnight development](docs/development/OVERNIGHT.md) to find conflicts and run independent tasks in separate worktrees. One writer per shared file. No global PR limit. A blocked case, denied tool or unavailable device is a handoff for that case. Continue the next authorized task. The pilot includes the complete app, including groups, teams and the board.
5. Keep Flutter features under `mobile/lib/src/features/`; UI depends on application and domain code, not Firebase SDK types.
6. Do not commit credentials, Firebase service account JSON, signing keys, personal data, or large generated media.
7. Pull requests report changed files, test commands and results, potential data exposure, and unresolved decisions.
8. Never claim an integration is tested until it has actually been run. Label what you did not run NOT VERIFIED.

## The work board
- `docs/knowledge/WORK.md` is the one board. Read your row before starting.
- Choose one route per PR. Update your own row directly when you own the board change, or add a unique `docs/knowledge/batch/<slug>.json` following [the batch format](docs/development/OVERNIGHT.md#progress-notes). The note queues the board row, Atlas item and parity changes together. Never edit another branch's note.
- After a merge batch one writer reconciles merged notes against source and tests, updates `WORK.md`, parity and `docs/architecture/explorer/page-flow.json` once, and removes only consumed notes in that PR. Use the screen, blocker, release item or tooling list. Pending work has no evidence credit. Do this before release checks.
- Edit only your own row. Do not record CI or merge state in the repository; link the pull request or branch instead. GitHub is the source for that.
- After editing a row, run `python3 tooling/knowledge/work_board.py --check`. The board view (`docs/knowledge/WORK-BOARD-VIEW.md`, the Obsidian Kanban board) and "Do this next" on the dashboard (`docs/knowledge/WORK-FOCUS.md`, which `docs/HOME.md` embeds) are made from `WORK.md` where they are read and are never committed (decision D1 of 2026-12-06): in the `main` checkout by `python3 tooling/knowledge/live_status.py --pull`, and on the documentation site by its build. Never commit either view, never edit them by hand, and never move a card to change status. `python3 tooling/knowledge/check.py` fails in `ci-gate` when `WORK.md` cannot be read, when a view is in Git, or when HOME no longer embeds its focus note. To look at the board in your own worktree, `python3 tooling/knowledge/work_board.py --write` makes both views there, git-ignored.
- CI requires a row update or a fresh valid note for changes under `mobile/lib/`, `firebase/` or `functions/` and for branches named on the board. Security decisions, contract behavior, tests and design changes stay with the code.
- The maintainer may have uncommitted edits in the Obsidian checkout. Preserve them. If `live_status.py` reports an ACTION, follow the knowledge-steward skill with the usual branch and push authorization. Never stash, revert, or commit in that checkout.
- A branch cut before the board generator existed gets it by merging `origin/main`. Do that before you edit the board. A branch cut before decision D1 of 2026-12-06 still carries the committed views: merge `origin/main` once, and if Git reports a conflict, delete `docs/knowledge/WORK-BOARD-VIEW.md` (`git rm`). In `docs/HOME.md` resolve only the old generated block, in favour of `main`'s "Do this next" heading and its `![[WORK-FOCUS]]` embed, keep the branch's other edits to HOME, and look at the diff before you commit.
- The pull request description is the handoff. Create `docs/knowledge/handoffs/<task>.md` only for work that must pause across sessions before a pull request exists.
- `docs/knowledge/HISTORY.md`, `docs/knowledge/archive/**` and `versions/**` are reference only. Leave them out of default searches unless the task needs a specific historical record.

## Docs are part of done
Keep the PR handoff short. Update a source of truth only when its facts change. Use a progress note for shared status while other writers work. Write only what the merged change will prove.
Keep planned work distinct from implemented behavior.

| If your pull request changes | Update in the same pull request |
|---|---|
| Board, screen status or parity | Update the row directly or queue one batch note. Generated views stay local |
| New private data or permissions | Contract access table, positive and negative tests, and the governing decision |
| A boundary, data store, service or permission | `docs/architecture/SYSTEM.md`, plus an ADR for a lasting decision |
| A feature's behavior | Its contract under `docs/features/<slug>/`: status, implementation paths, verified tests |
| Colors, type, spacing or shared widgets | `docs/design/DESIGN-SYSTEM.md` (CI-checked) |
| Dart files | Generate the local inventory on demand. Never commit `FLUTTER-INVENTORY.md` |
| Screen routes, files, verified tests or device runs | Add evidence directly in `docs/architecture/explorer/page-flow.json` or name the screen, cases and evidence in the batch note. Repair invalidated claims promptly |

| A product decision | A record under `docs/decisions/`, drafted by an agent in a small pull request; the maintainer's merge approves it. Q1 to A3 stay on `docs/reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md` |

- GitHub is the source for PR status. One coordinator refreshes the clean main checkout with `python3 tooling/knowledge/live_status.py --pull` after a batch. With an occupied or dirty checkout use `--stdout`. Never commit generated views.

## HTML prototype workflow
- `index.html` is the active prototype. Use a short-lived `prototype/<topic>` branch and a PR to `main`, with a screenshot or notes for visual changes.
- Preserve `versions/app-vN.html` as append-only history; record a milestone in a new version file and never rewrite an older one.
- Run `python3 dev/make_preview.py`, open `dev/preview.html`, and note any untested `window.claude` behavior. The local mock is not proof of data access, sharing, identity or persistence.
- Only `index.html`, `versions/**`, `dev/*.html`, `dev/mock-claude.js`, `seed/devotionals*.json`, `seed/lifts.json`, `seed/esv-verses.json` and root `README.md` qualify for the lighter prototype review. `seed/db-rules.json`, `seed/tasks.json`, `seed/weekly-challenges.json`, `seed/movement-standards.json`, `dev/make_preview.py`, `dev/patches/**`, `dev/firebase/**` and `docs/development/**` are review-protected.
- If a prototype change alters authorization, scoring or privacy semantics, escalate to the maintainer. Do not introduce prototype runtime dependencies into `mobile/` or treat its backend adapter as production authorization.

## Pull request classification
- **Prototype:** the explicit exceptions above. Lightweight preview CI, required PR.
- **Application:** `mobile/` and production app architecture. Flutter CI applies.
- **Infrastructure and security:** `tooling/`, workflows, agent instructions, MCP settings, Firebase config, ADRs and protected seed rules. Policy CI and a maintainer decision.
- A mixed PR receives the strictest applicable checks. Prefer splitting unrelated changes. The maintainer decides when to merge; agents never self-merge.

## Checks
- `cd mobile && flutter pub get && flutter analyze && flutter test`, using the Flutter version pinned in `.github/workflows/ci-gate.yml`.
- `cd mobile && flutter build apk --debug` once Android platform files exist.
- `python3 tooling/knowledge/check.py` after changing anything under `docs/knowledge/`, `docs/features/` or `docs/HOME.md`.
- `python3 tooling/knowledge/work_board.py --check` after changing `docs/knowledge/WORK.md`; CI rejects a `WORK.md` the generator cannot read. The board view and HOME's "Do this next" are never committed.
- `python3 tooling/architecture/generate.py --check` validates inventory generation. Use `--write` for Obsidian and `--stdout` for read-only review.
- `python3 tooling/prototype/embed_seed.py --write` after changing a program or challenge file under `seed/` (decision L11). It regenerates the copy of that content inside `index.html`; CI rejects a copy that differs. Edit `seed/`, never the copy.
- `python3 tooling/architecture/build_explorer.py --check` after changing the router, a feature contract's frontmatter or a row on the board. It lists Atlas page-flow evidence your change made stale. Stale evidence does not fail `ci-gate`; it removes that item's credit until `docs/architecture/explorer/page-flow.json` is updated. Repair incorrect evidence directly or identify the lost credit in the batch note. Add `--strict` when you edit `page-flow.json` itself.
- `python3 tooling/decide/unrecorded.py` before opening a pull request that changes a contract or a task prompt. It lists each BLOCKED or "Your call" the branch adds with no open record beside it. The site lists the same for every open pull request under "Needs your attention". It is a report and fails nothing.
- `python3 tooling/skills/sync.py --check` after changing a skill. `.agents/skills` is canonical; `.claude/skills` must match.
- Do not claim Android or iOS device behavior until it has been run and recorded.

## Skills and roles
Use one builder per task. Name the skill you are using in the pull request description.

| Use this skill | When |
|---|---|
| `flutter-vertical-slice` | Building or changing one Flutter feature |
| `flutter-platform-parity` | Porting or comparing a prototype screen |
| `independent-code-review` | Reviewing a change you did not write |
| `flutter-architecture-review` | Reviewing boundaries, imports and ADR compliance |
| `firebase-security-review` | Reviewing rules, auth, scoring or private data |
| `knowledge-steward` | Updating the work board or retiring a stale note |
| `task-coordinator` | Only when the maintainer asks for multi-agent coordination |

Use one full independent review and one check of fixes, focused on changed behavior and regressions. For identity, access, deletion, scoring, migrations, private data and durable sync, add one focused risk review. Record the reviewed SHA and any coverage gaps. No automatic loop. Recheck new code and changed assumptions.

A reproducible serious user failure, Critical/High defect with a credible path, failed required check or violated contract blocks readiness. Privacy, security, safety and data integrity concerns block regardless of rating or ability to reproduce locally. Record exact steps, a failing test or the threatened invariant. Fix small issues directly or list them with a regression test or next action. Minor wording and speculative concerns alone do not hold a PR. If material risks remain, hand that PR to the maintainer with the evidence and continue elsewhere. Only a human merges after checking fresh CI and threads.

## Architecture records
- `docs/architecture/SYSTEM.md` separates current and planned architecture. `docs/architecture/CODE-MAP.md` links to the locally generated inventory. Update SYSTEM and add an ADR when a boundary or lasting decision changes.
- The Architecture Explorer is generated by `python3 tooling/architecture/build_explorer.py --write`; keep `docs/architecture/explorer/model.json` aligned with real code and never label a proposed component as implemented.
- For Flutter, Dart or library questions, check the pinned SDK and `mobile/pubspec.lock` and current official documentation. See `docs/knowledge/FLUTTER-AI-DOCS.md`. Android and iOS come first; web is a preview; desktop is proposed only (`docs/knowledge/FLUTTER-PLATFORMS.md`).

## Feature contracts
High-risk work (auth, Firebase rules, scoring, group privacy, offline sync, health-related data, architectural boundaries) needs the maintainer's approved requirements, design and tasks contract under `docs/features/`. Agents may draft a contract but may not mark it approved. See `docs/features/README.md`.
