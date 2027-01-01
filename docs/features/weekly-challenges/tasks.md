# Weekly challenges tasks (proposed)

Tasks for [FNS-013](requirements.md), to be carried out once S4b's groups, rule set and board exist, the maintainer approves this contract, and the records it names are answered. The offline guide can be read separately. No attempt or group feature is enabled. Each task has its own pull request and tests. The guide progress note in this batch queues the shared work-board, parity and Atlas updates for this batch.

1. **Rules first.** Firestore rules for attempts under the group path, with emulator tests for every row of the requirements table, positive and negative.
2. **The page.** The guide uses the Family, Iron and Endure slots named in `2026-12-05-challenges-first-release`, A. Compare all 52 weeks with the source, test changing weeks, accessibility and retry, and check light and dark images. The official group week, deadline and instructions for recording attempts come with the group feature.
3. **Attempts** with ids made on the phone, waiting and failed states, the server's deadline check as record `2026-12-05-challenges-deadline` says, and a test with the phone's clock set back.
4. **Proof**, as records `2026-12-05-challenges-proof`, `2026-12-05-challenges-proof-viewers` and `2026-12-05-challenges-proof-keeping` say: Storage rules, limits, the lifecycle with a test, and removal with his account.
5. **Standings** from the server, grouped as record `2026-12-05-challenges-age-brackets` says, with point values hidden until S4b (Q5).
6. **Account deletion** removes his attempts and proof, and removes his name from the standings the server wrote, with a test of what another member can read afterwards.
7. Each step updates this contract’s status fields in its pull request. Include the parity and Atlas changes there or queue them in its [batch note](../../development/OVERNIGHT.md#progress-notes) for the shared update after merge.

The guide can be withdrawn by removing the link from Train and its bundled display data. It has no saved state. If the later group feature is withdrawn, attempts already on the server stay until deleted.
