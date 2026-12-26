# Steps and health data: tasks (proposed)

Tasks for [FNS-021](requirements.md), to be carried out once the maintainer approves the contract and answers the records it names. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **The Steps box with a typed count**, private: the store as record `2026-12-06-health-what-is-kept` says, apart from the main database file and out of the phone's backup; the goal as record `2026-12-06-steps-goal` says; the box on Today and its golden images; close and reopen on a real file; tests that nothing reaches a group read, S4a's outbox, a sync request, a log or the scoring ledger. Whether the number is typed with FNS-009's keypad is FNS-009's open item.
2. **Reading from the health store**, if record `2026-12-06-health-what-is-read` chooses it: the dependency (the maintainer's decision), the port and its fake, the two adapters, the permission asked when he turns it on, Settings' switch (with the Settings contract), the privacy policy text, the iOS purpose text and the Android manifest entries; tests with the fake for granted, refused and taken back; a run on one iPhone and one Android phone, recorded.
3. **The steps chart on Train**, if the kept record keeps a count per day.
4. **Visibility**, with S4b: his daily step count to his group, as record `2026-12-06-health-who-sees` decided (C), with the store's rules checked; that field and nothing else.
5. **Scoring**, with S4b's rule set: the Steps box and a capped step bonus worked out on the server from the daily count, as record `2026-12-06-health-scoring` decided (C); the bonus waits on a goal that is a number (record `2026-12-06-steps-goal`).
6. Each step updates the parity rows, this contract's status fields and the Atlas items in the same pull request.

Rollback: each step adds a table, a page or an adapter; turning the box back to "Not active yet" and the switch off hides them, and the data stays on the phone until he erases it.
