# Settings tasks (proposed)

Task 2, Appearance, implements [the maintainer’s decision](../../decisions/2026-12-06-settings-appearance.md) while [FNS-015](requirements.md) is still proposed. The remaining tasks wait for contract approval and the decisions they need. Each task is a pull request with its tests, its work-board row and its Atlas items.

1. **Sections that come and go with their features**: the registration of a section by its feature, and a test that no section is drawn for a feature that is not built.
2. **Appearance**, as record `2026-12-06-settings-appearance` decided (B): Dark, Light or Follow the phone, kept on this phone. Done.
3. **Reminders**, as record `2026-12-06-settings-reminders` decided (B, 2026-12-26: one, for the morning devotional, off until he turns it on), not built, with tests on a controlled clock for a change of time zone, a change of clock time, a refused permission, turning it off, and an upgrade to a build without the section.
4. **Download my data**, as record `2026-12-06-settings-download-my-data` says: if it chooses one download in Settings, a test for each built area's part and that nothing of another man is in it; if it chooses only the journal and body data, a test that the Settings download holds both and nothing else; if it chooses an export per area, the export task of each area's own contract.
5. Each other section arrives with the contract named for it on the requirements page, in that contract's pull request.
6. Each step updates the parity row, this contract's status fields and the Atlas items in the same pull request.

Rollback: a section is a widget registered by its feature; removing it removes the row and nothing else, with one exception: a build that removes the reminders section also cancels every reminder the phone has scheduled, so no notification is left that he cannot turn off. A test upgrades from a build with a reminder scheduled and checks that it is gone.
