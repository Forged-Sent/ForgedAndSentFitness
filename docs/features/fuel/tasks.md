# Fuel tasks (proposed)

Tasks for [FNS-011](requirements.md), to be carried out once the maintainer approves the contract and answers the records it names. **Nothing here is approved.** Parts of tasks 1, 2 and 3 are built ahead (see the requirements page); the rest is not started. Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Water, private, with export and erase.** The Fuel tables and their migration; the water bar with +8, -8 and a typed amount, and the goal as record `2026-12-05-fuel-water-goal` says; Fuel data in the manual export and removed when he erases the phone's data, with a test that an ordinary sign-out keeps it; close-and-reopen test on a real SQLite file; a test that nothing from Fuel leaves the phone, reaches a log, or changes anything a group can read.
2. **Today's boxes**, as record `2026-12-05-fuel-today-boxes` is answered, with Today's tests and golden images.
3. **Fasting today**, if record `2026-12-05-fuel-first-release` keeps it: one switch per date, private; what it does to Today's boxes as record `2026-12-05-fuel-today-boxes` says, with a test for it.
4. **Food**, only if the first-release record includes it: the food log, with numbers from where record `2026-12-05-fuel-food-source` says, and targets as record `2026-12-05-fuel-calorie-targets` says.
5. **Export and erase** for each later table, in the pull request that adds it.
6. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback of the part built ahead: it adds no table. Take out the Fuel page, Settings' Water goal card and Hydrate's part on Today together; the rows it wrote stay in the settings table and nothing reads them.

Rollback of the rest: each step adds tables and a page; turning the tab back into its placeholder hides them, and the data stays on the phone until he erases it.
