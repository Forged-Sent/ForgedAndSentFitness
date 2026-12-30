---
name: knowledge-steward
description: Maintain the board through direct updates or batch reconciliation and retire stale notes safely.
---
# Work board and notes
1. `docs/knowledge/WORK.md` is the one board. Find the row for your task before changing anything.
2. Update your own row directly or add one progress note per PR using [Overnight development](../../../docs/development/OVERNIGHT.md#progress-notes). Never commit generated views or move cards to change status.
3. One writer reconciles merged notes into WORK, parity and the Atlas after a batch. Verify each claim, remove only consumed notes and run `python3 tooling/knowledge/work_board.py --check` and `python3 tooling/architecture/build_explorer.py --check --strict`.
4. The pull request description is the handoff: what changed, checks actually run, what is NOT VERIFIED, the next action. A question only the maintainer can answer is not left in the description, a row or a BLOCKED line: write it as an open decision record with its choices in the same pull request, as `AGENTS.md` says (decision D1 of 2026-12-05), link the record from the pull request description, and go on with what does not depend on it. A row that waits on it names the record's id. Create `docs/knowledge/handoffs/<task>.md` only for work that pauses across sessions before a pull request exists, and set its status to completed when the pull request opens.
5. Verify any claim in a note against code and tests at a named commit before repeating it.
6. To retire a note, find its inbound links, mark it superseded with a successor link and date, and update those links in the same pull request. Never rewrite `versions/` snapshots, accepted ADR history, generated CODE-MAP, or another agent's row.
7. Follow the Docs are part of done table in AGENTS.md for affected pages. Preserve local main checkout edits. Use --stdout when it is occupied.
8. Never hand-write pull request or CI state. After opening or updating a pull request, and at the end of a session, run `python3 tooling/knowledge/live_status.py --pull` to refresh the dashboard: "needs your attention", the board view and "Do this next".
9. Run `python3 tooling/knowledge/check.py` and report NOT VERIFIED for anything you could not run.

## The maintainer's own edits
The maintainer edits `docs/knowledge/WORK.md` in Obsidian, in the `main` checkout, and does not commit. `python3 tooling/knowledge/live_status.py --pull` prints an `ACTION:` line when it sees that. Publish the edit for him before you finish.
1. Leave the `main` checkout as it is: no commit, stash, checkout or reset there.
2. Save his edit as a patch outside the repository: `git -C <main checkout> diff --output=<temp folder>/board.patch -- docs/knowledge/WORK.md`.
3. In your own worktree, on a new branch from `origin/main`, run `git apply --3way <temp folder>/board.patch`. If it does not apply cleanly, stop and show him the conflict.
4. Run `python3 tooling/knowledge/work_board.py --check`. If it reports a problem with a row, do not guess a fix: tell him which row and why.
5. Commit `docs/knowledge/WORK.md`, and nothing generated, with a message that says the edit is his. Ask him for the push, then open the pull request.
6. After it merges, run `python3 tooling/knowledge/live_status.py --pull` again. It puts back an uncommitted edit that is already on `main`, then fast-forwards the `main` checkout.
For any other file the `ACTION:` line lists, tell him and ask whether to publish it the same way.
