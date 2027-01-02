# Fuel tasks (proposed)

Tasks for [FNS-011](requirements.md), to be carried out once the maintainer approves the contract and answers the records it names. **Nothing here is started.** Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Water, private, with export and erase.** Add the Fuel tables and migration. Build the water bar with +8, -8 and a typed amount. Test the [changeable 3 L daily goal](../../decisions/2026-12-05-fuel-water-goal.md) and reopening a real SQLite file. Include Fuel in the manual export. Verify that erasing the phone’s data removes it and ordinary sign-out keeps it. Test that nothing from Fuel leaves the phone, reaches a log or changes anything a group can read, including derived counts and activity indicators.
2. **Today's boxes**, as record `2026-12-05-fuel-today-boxes` is answered, with Today's tests and golden images.
3. **Fasting today** (record `2026-12-05-fuel-first-release`, D): one switch per date, private; what it does to Today's boxes as record `2026-12-05-fuel-today-boxes` says, with a test for it.
4. **Food** (record `2026-12-05-fuel-first-release`, D): the food log with daily totals, macro bars, copy day and the 7-day chart, with numbers from where record `2026-12-05-fuel-food-source` says; targets worked out from his age, height, weight and activity with a floor and the doctor line, as record `2026-12-05-fuel-calorie-targets` decided (B), those body numbers kept on the phone, with tests for the floor and for the line beside the target.
5. **Export and erase** for each later table, in the pull request that adds it.
6. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback: each step adds tables and a page; turning the tab back into its placeholder hides them, and the data stays on the phone until he erases it.
