# Overnight development

The goal for each run is one change a maintainer can safely merge. Finish existing work first. Keep every pilot feature, including teams and groups, server scoring and the board. Prioritize by dependency and risk. Account isolation and durable writes come before shared data. Develop independent screens, failure tests and approved group contracts alongside that work.

## Start a run

From a clean task worktree, fetch the baseline and inspect the queue. These commands never publish anything.

```sh
git fetch origin main
python3 tooling/ci/overnight.py --github
```

Add `--path mobile/lib/src/features/workout` to focus on one directory. Repeat `--requires <decision-id>` for the records that actually govern this case. Exit 2 parks a dependent case. Exit 1 means evidence is unavailable or the requested baseline is stale. Refresh or investigate before relying on it. Without `--github` the command reads the fetched baseline offline. It cannot verify freshness, approval of a contract, threads or product intent.

**Give this prompt to the agent** with the authorized tasks and branches for this session.

> Read AGENTS.md and the overnight guide. Finish the oldest eligible requested PR first, checking the latest diff, tests, discussion and merge conflicts. Work on one branch at a time. If it needs a decision, credentials, a device, tool permission or someone else's file, record the precise blocker and take the next independent authorized case. Keep an uncommitted task in its own worktree. Start with a failing test for a defect. Keep real data and credentials out. Leave one concise handoff per task with SHA, outcomes, tests, choices, outstanding risks and the next command. Use NOT VERIFIED for missing checks. No remote writes unless explicitly authorized for this run. Never approve, resolve another reviewer's threads, bypass, deploy or merge.

**Parallel work.** Give each shared file one writer. Check for existing work before starting another branch. A second machine can verify a pinned revision, test on phones, or build in a disjoint area. Keep dependent stacks short. A conflicted branch needs a fresh merge of main and retesting. Never force-push. Prioritize the oldest eligible feature and regressions over extra tooling. Keep existing PRs and colleague feedback together in this repository.

**Opt-in local Claude profile.** From the root of a trusted task checkout use `claude --settings .claude/settings.overnight.json --permission-mode dontAsk` with the prompt. Run `python3 tooling/policy/check.py` first. The profile preauthorizes local app edits, test edits, progress notes and specific checks. Use `cd mobile` for Flutter commands. The profile denies publishing. Project commit prompts remain protected. When a tool is denied, keep the diff and continue in another prepared worktree. Use a separate authorized publication session. Keep normal project settings, hooks and managed policies in place. Never run this profile on untrusted code or as a privileged workflow.

## Bringing an older draft forward

After the pipeline change reaches main, merge the fetched main into the feature branch once in its own worktree. Inspect conflicts before resolving them. If the only change to `docs/architecture/CODE-MAP.md` on the old branch is generated Dart output, keep main's landing page with the single inventory embed. Run `python3 tooling/architecture/generate.py --write --check` on the resolved source. Preserve hand-written guidance and all feature code.

For competing board, parity or Atlas edits, preserve current main and move the branch's distinct progress into its own note. Keep substantive route fixes, corrections to inaccurate evidence and new product decisions in the PR. Inspect every shared app file separately. For workout changes, retain the pending-write check before any destructive action, then retest failed saves and restart recovery. Review the resolved diff, run checks and use an ordinary authorized push.

## Review and landing

1. Use the review rule in AGENTS.md. One independent review, one focused fix check, and one additional risk review for sensitive work. A review stopping is never an approval. Record outstanding risks promptly.
2. On a new branch run applicable checks and publish only with session authorization. A fix can address a named open thread or red gate. Inspect the exact head again after publishing. Keep failed, incomplete or unavailable reviews visible. Seek a maintainer decision on residual material defects.
3. Drafts run policy, decision checks and Atlas checks plus affected suites, including Flutter analysis, unit tests and Firebase rules on app changes. Marking a PR ready triggers the platform checks. Run the CI workflow manually on a branch for a full sweep without changing draft state. A successful draft run alone cannot establish merge readiness.
4. In the morning the maintainer checks current main integration, latest ready run, threads and outstanding decisions, then merges, scopes a fix or closes. Missing `ci-gate` on a decision PR can mean workflow approval is pending. Never bypass. For overlapping changes merge one, revalidate the next. Consider requiring thread resolution and limiting permanent bypass actors in GitHub with a documented emergency path. Changing branch protections belongs to the maintainer.
5. Once a week compare newly built main items and the oldest app draft in the report. Reconcile notes first. Screen/label changes can look like new work. Review the pending product choices together in Decide and reserve time for phones, signing, licences, terms and privacy review.

## Progress notes

For parallel work add one new `docs/knowledge/batch/<unique-slug>.json` to the same PR. Use a lowercase slug of 3 to 91 characters. Keep the file under 4 KiB. Use these four non-empty single-line strings. Example only.

```json
{
  "row": "Train / rest timer",
  "change": "Name the user-visible change and the Atlas case here.",
  "evidence": "Name source and test paths, exact results and NOT VERIFIED gaps.",
  "next": "Name the next action or write None."
}
```

Keep private records, device identifiers and secrets out of notes and test artifacts. The PR still carries actual tests, contract or security changes and decisions. After merging, a single writer uses the pending paths in the report to update WORK, parity and Atlas from the merged code and tests, then removes the consumed notes in that PR. Run `python3 tooling/knowledge/work_board.py --check` and `python3 tooling/architecture/build_explorer.py --check --strict`. Resolve stale proof before claiming credit. A direct row update remains available.

## Candidate evidence

Test the current main build early on dedicated Android and iPhone hardware with synthetic data. Exercise offline restart, failures and account isolation as they become available. Maintainer-only provider testing needs an approved segregated test project and test identities. Check real Google and Apple sign-in, denied cross-account access, revoked credentials and cleanup there before distribution. Contributor builds remain emulator-only. Never provision, deploy or sign in to cloud services from this run.

Use [P16](../reviews/2026-11-10-prototype-to-flutter/prompts/P16-screen-release-verification.md). Give each exercised Atlas item a stable unique `caseId`. For a physical `deviceRuns` entry include `osVersion`, `revision` (40 lowercase hex digits), and `cases` with the exact IDs exercised. Quote this literal line from the run record in the evidence, substituting real values. Use a model name without a serial number.

```text
YYYY-MM-DD | phone | android | model | OS | source-sha | pass | case-one,case-two
```

Repeat for `ios` on the same source. A later failure reopens that case. A closed release item needs recorded basis, resolved blockers, done rows, `revision` and an evidence quote of `PASS | group-id/item-id | source-sha`. In an evidence checkout containing the candidate in its history run the following with `CANDIDATE_SHA` set to the tested build's SHA.

```sh
python3 tooling/architecture/build_explorer.py --release pilot --revision "$CANDIDATE_SHA"
```

Use `public` for distribution. These checks require the full app and matching proof. They are separate from ordinary development CI. They cannot authenticate a tester or authorize a release.
