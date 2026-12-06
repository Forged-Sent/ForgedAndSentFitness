# Steps and health data: tasks (proposed)

Tasks for [FNS-021](requirements.md), to be carried out once the maintainer approves the contract and answers the records it names. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **The Steps box with a typed count**, private: the store as record `2026-12-06-health-what-is-kept` says, its migration, the goal as record `2026-12-06-steps-goal` says, the box on Today and its golden images; close and reopen on a real SQLite file; tests that nothing reaches a group read, a sync request, a log or the scoring ledger.
2. **Reading from the health store**, if record `2026-12-06-health-what-is-read` chooses it: the dependency (the maintainer's decision), the port and its fake, the two adapters, the permission asked when he turns it on, Settings' switch (with the Settings contract), the privacy policy text, the iOS purpose text and the Android manifest entries; tests with the fake for granted, refused and taken back; a run on one iPhone and one Android phone, recorded.
3. **The steps chart on Train**, if the kept record keeps a count per day.
4. **Visibility and scoring**, only if records `2026-12-06-health-who-sees` and `2026-12-06-health-scoring` choose anything but their picks, and only with S4b.
5. Each step updates the parity rows, this contract's status fields and the Atlas items in the same pull request.

Rollback: each step adds a table, a page or an adapter; turning the box back to "Not active yet" and the switch off hides them, and the data stays on the phone until he erases it.
