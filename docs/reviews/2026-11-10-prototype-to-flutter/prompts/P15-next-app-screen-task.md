# P15: Prepare the next app screen task

Use this for one selected screen in the [Atlas page flow](../../../architecture/explorer/README.md). Its original S0–S3 prompt may be complete while the full feature still has gaps. This prompt first produces a concrete, bounded task from current evidence; it does not approve product behavior. P08/P09 describe the old combined S4 and must be reconciled with the current S4a/S4b contracts before use.

Copy the block. The Atlas's **Copy task brief** button appends the screen's brief: what is built, what remains and what waits on a decision, its contracts and acceptance, routes, files, tests, device runs and the source revision. Otherwise add the screen name yourself.

```text
Prepare the next production-app task for the selected Forged & Sent screen.

1. Verify repository, branch, HEAD and working tree. Read AGENTS.md, the screen's current WORK rows, PROTOTYPE-PARITY, feature contract and applicable ADRs. Treat the Atlas snapshot as a pointer; verify every status against current source and recorded tests.
2. Describe the member outcome, what already works, the full remaining scope, and the next useful dependency. Separate implemented Flutter behavior from prototype behavior, placeholders, proposed contracts and unverified checks.
3. Choose one small task that advances the finished app. If privacy, data ownership, health/safety, scoring or another product rule is unresolved, write it as an open decision record in the pull request, with two to four choices as docs/decisions/README.md says (the maintainer's decision D1 of 2026-12-05), and do not implement that rule. Then go on with the part of the task that does not depend on it. S4a and S4b use their current contracts; P09 is not executable as written.
4. Produce a ready-to-run task with: approved scope and exclusions, affected pages/routes/components/files, acceptance criteria, positive/failure/offline tests, Android and iOS checks, remaining device/release requirements, and the responsible person. Link the evidence for each claim. State whether the task is ready to implement or blocked on a named open record, by its id.
5. When implementation is separately requested and scope is approved, work on a focused branch, make the smallest complete change, run the relevant tests, update the owned WORK row (its board view and "Do this next" are made where they are read and never committed), and update the screen's items, tests and paths in `docs/architecture/explorer/page-flow.json` in the same PR, checking it with `build_explorer.py --check --strict`. A test file's existence does not prove a passing run; a screenshot does not prove durable behavior.

Deliver the bounded task and its blockers first. Preserve existing user changes and follow the repository's push, independent-review and merge rules. Do not grant product approval, infer permission from an Atlas percentage, or treat a completed original prompt as completion of the full feature.
```

After implementation, use [P16](P16-screen-release-verification.md) for device/release evidence and [P10](P10-independent-review.md) for independent code review. [WORK](../../../knowledge/WORK.md) remains the task-status source; the [screen inventory](../../../knowledge/PROTOTYPE-PARITY.md) records broader feature gaps.
