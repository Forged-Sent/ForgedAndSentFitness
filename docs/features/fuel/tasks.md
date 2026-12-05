# Fuel tasks (proposed)

Tasks for [FNS-011](requirements.md), to be carried out once the maintainer approves the contract and answers the records it names. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Water, private.** The Fuel tables and their migration; the water bar with +8, -8 and a typed amount; close-and-reopen test on a real SQLite file; a test that nothing from Fuel leaves the phone or reaches a log.
2. **Today's boxes**, as record `2026-12-05-fuel-today-boxes` is answered, with Today's tests and golden images.
3. **Fasting today**, if record `2026-12-05-fuel-first-release` keeps it: one switch per date, private, changing no box.
4. **Food**, only if the first-release record includes it: the food log, with numbers from where record `2026-12-05-fuel-food-source` says, and targets as record `2026-12-05-fuel-calorie-targets` says.
5. **Export and erase**: Fuel data in the manual export; erased with his other data.
6. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback: each step adds tables and a page; turning the tab back into its placeholder hides them, and the data stays on the phone until he erases it.
