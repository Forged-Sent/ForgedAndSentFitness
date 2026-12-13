# Rally tasks (proposed)

Tasks for [FNS-012](requirements.md), to be carried out once S4b's groups and membership exist, the maintainer approves this contract, and the records it names are answered. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Rules first.** Firestore rules for posts and replies under the group path, with emulator tests for every row of the requirements table, positive and negative.
2. **Post and reply**, text, with ids made on the phone, sending and failed states, edit and delete of his own; widget tests and golden images.
3. **Report and block**, as records `2026-12-05-rally-moderation` and `2026-12-05-rally-block` say, with an owner's review of a report on the Owner tools page in the app, where every action is checked on the server (record `2026-12-06-owner-tools-in-the-app`, choice A; FNS-006), and any other reviewer's where record `2026-12-05-rally-moderation` says, in the same release as posting (proposed): Apple's guideline 1.2 asks apps with posts from their users for a way to report and to block, as review finding U7 notes.
4. **Media**, only if record `2026-12-05-rally-post-contents` allows it: Storage rules, limits, and the lifecycle record `2026-12-05-rally-keeping` names.
5. **The Rally Call box**, as record `2026-12-05-rally-call-box` says: a server function and its tests if the record chooses one, or a change to Today alone.
6. **What else the first release holds**, as record `2026-12-05-rally-first-release` says.
7. **Account deletion** removes his posts, replies, reactions and media, with a test.
8. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback: Rally is a tab; turning it back into its placeholder hides it. Posts already on the server stay until deleted under the keeping record.
