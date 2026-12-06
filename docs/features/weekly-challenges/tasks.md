# Weekly challenges tasks (proposed)

Tasks for [FNS-013](requirements.md), to be carried out once S4b's groups, rule set and board exist, the maintainer approves this contract, and the records it names are answered. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Rules first.** Firestore rules for attempts under the group path, with emulator tests for every row of the requirements table, positive and negative.
2. **The page** from the bundled content, for the challenges record `2026-12-05-challenges-first-release` names; widget tests and golden images.
3. **Attempts** with ids made on the phone, waiting and failed states, the server's deadline check as record `2026-12-05-challenges-deadline` says, and a test with the phone's clock set back.
4. **Proof**, as records `2026-12-05-challenges-proof`, `2026-12-05-challenges-proof-viewers` and `2026-12-05-challenges-proof-keeping` say: Storage rules, limits, the lifecycle with a test, and removal with his account.
5. **Standings** from the server, grouped as record `2026-12-05-challenges-age-brackets` says, with point values hidden until S4b (Q5).
6. **Account deletion** removes his attempts and proof, and removes his name from the standings the server wrote, with a test of what another member can read afterwards.
7. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback: the challenge buttons on Train can be hidden; attempts already on the server stay until deleted.
