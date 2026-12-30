# P16: Verify a screen for release

Use after an approved slice works. The Atlas counts an item as Verified only when the tested case has passing evidence on both physical platforms at one source revision. See [candidate evidence](../../../development/OVERNIGHT.md#candidate-evidence). This prompt can prepare a verification plan when hardware or credentials are unavailable; it must not record a run that did not happen.

```text
Verify the selected Forged & Sent screen against its approved feature contract and remaining release requirements.

1. Verify the repository, exact source revision, platform versions and current implementation. Read AGENTS.md, the relevant contract, WORK, PROTOTYPE-PARITY and the screen's page-flow evidence. List unresolved product decisions before testing, each by the id of its open decision record. One that has no record yet is written as one in the pull request, with its choices (docs/decisions/README.md, the maintainer's decision D1 of 2026-12-05).
2. Exercise the approved happy path and its failure paths. Cover navigation/back/tab state, save failure, offline/restart recovery, ownership/privacy, accessibility and large text where applicable. Inspect existing tests before adding focused regressions.
3. Run applicable automated checks. Exercise the journey on Android and iOS, recording separately whether each result is a widget test, emulator/simulator run or physical-device run. Record device/OS/app revision and actual observed results. Never substitute emulator evidence for a physical-device requirement.
4. Check remaining content permissions, safety/privacy requirements, signing/distribution and operational requirements against their authoritative records. Write each unresolved decision as an open record, as in step 1, and go on; do not approve or deploy production services as part of verification.
5. Report PASS, PARTIAL, BLOCKED or NOT VERIFIED per criterion, with evidence and the next responsible action. A criterion that is BLOCKED on the maintainer names its open record. Record each real run where the repository records device runs, then add a `deviceRuns` entry to `docs/architecture/explorer/page-flow.json` that quotes that record, with the platform, the kind (emulator, simulator or phone), the device and the screens it covered. For phones quote the exact per-case receipt with revision and OS version per docs/development/OVERNIGHT.md. Close a release item only with its recorded requirement and matching PASS receipt. Run the separate candidate check for a release assessment. Run `build_explorer.py --check --strict` after changing the inventory.

Deliver a concise acceptance report with reproducible commands, screenshots when useful, failures, platform gaps and remaining release gates. A high checklist percentage is not an approval or permission to release. Preserve existing work and follow the repository's push and review rules.
```

Use [P15](P15-next-app-screen-task.md) to turn a remaining gap into one implementation task, and [P10](P10-independent-review.md) for independent review of the resulting PR.
