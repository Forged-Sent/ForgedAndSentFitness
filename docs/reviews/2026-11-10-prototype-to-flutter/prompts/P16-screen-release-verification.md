# P16: Verify a screen for the finished app

Use after an approved slice works. The page-flow checklist deliberately keeps physical-device acceptance and release requirements open until there is evidence. This prompt can prepare a verification plan when hardware or credentials are unavailable; it must not mark those checks complete.

```text
Verify the selected Forged & Sent screen against its approved feature contract and remaining release requirements.

1. Verify the repository, exact source revision, platform versions and current implementation. Read AGENTS.md, the relevant contract, WORK, PROTOTYPE-PARITY and the screen's page-flow evidence. List unresolved product decisions before testing.
2. Exercise the approved happy path and its failure paths. Cover navigation/back/tab state, save failure, offline/restart recovery, ownership/privacy, accessibility and large text where applicable. Inspect existing tests before adding focused regressions.
3. Run applicable automated checks. Exercise the journey on Android and iOS, recording separately whether each result is a widget test, emulator/simulator run or physical-device run. Record device/OS/app revision and actual observed results. Never substitute emulator evidence for a physical-device requirement.
4. Check remaining content permissions, safety/privacy requirements, signing/distribution and operational requirements against their authoritative records. Escalate unresolved decisions to the maintainer; do not approve or deploy production services as part of verification.
5. Report PASS, PARTIAL, BLOCKED or NOT VERIFIED per criterion, with evidence and the next responsible action. Update only the delivery checks established by the evidence, keeping the denominator and unresolved scope visible. Run the Atlas validator and relevant repository checks after changing its evidence.

Deliver a concise acceptance report with reproducible commands, screenshots when useful, failures, platform gaps and remaining release gates. A high checklist percentage is not an approval or permission to release. Preserve existing work and follow the repository's push and review rules.
```

Use [P15](P15-next-app-screen-task.md) to turn a remaining gap into one implementation task, and [P10](P10-independent-review.md) for independent review of the resulting PR.
