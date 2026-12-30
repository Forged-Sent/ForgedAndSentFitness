# Steps and health data: design (proposed)

Design page for [FNS-021](requirements.md). **Proposed, not approved, and not built.** Everything here is a proposal for the implementing pull requests to confirm or change in review. The open questions and their records are on the requirements page.

## Shape

- A feature folder `mobile/lib/src/features/steps/` with a view, a Riverpod view model and a repository (ADR-0005), as the other features.
- Local data as record `2026-12-06-health-what-is-kept` decides, in a small store of its own apart from the main database file: a typed count and a read count per date, kept apart, the Steps box's check, the goal with its dated changes, the reading switch and any cached permission state, marked so the phone does not back it up or move it to a new device (on iOS a flag on the file and its side files; on Android the app's backup and data-transfer rules). The count shown is worked out from the two as record `2026-12-06-steps-typed-and-read` says. The main file's backup stays as approved for the journal.
- The Steps box's check is not one of Today's completion events: Today reads it from this store, and nothing from it enters S4a's outbox (FNS-005 has to list the Steps box as kept on the phone first).
- **One port for the health store**, an interface the feature owns, with a fake for tests and one adapter per platform behind it. Only the adapter imports the health package, and only the file that picks it on a phone imports the adapter, as the rest alert's adapter is kept (`rest_alerts_import_test.dart`); a test holds that boundary.
- The port has one method that reads today's steps and one that asks for permission; nothing that writes, and no type but steps unless a record adds one.
- Today reads the Steps box's state through the repository, never through a shared document.

## Platform facts, as read on 2026-12-06 (NOT VERIFIED on a phone)

From the documentation of the CARP `health` Flutter package, read through Context7 on 2026-12-06. Whether that package is the dependency is the maintainer's decision, with the pull request that adds it.

- **iOS (HealthKit):** HealthKit does not tell an app whether read access was granted; a read the user refused returns no samples. So the app cannot say "you refused"; it can say "no steps were found" and where to look.
- **Android (Health Connect):** the app can tell whether a permission was granted. Health Connect's permission screen links to the app's privacy policy through an entry in the app's manifest, and Google's review of an app with sensitive health permissions may need it.
- Both platforms need text in the app's own files that says why it reads steps; the store reviews read it.
- The Codex review of this pull request cited Apple's App Review Guidelines (5.1.3) on keeping personal health information out of iCloud, and Google Play's policy on sharing Health Connect data with others; neither was read here. The pull request that builds reading reads the rules current then.

## Trust boundaries

- Everything stays on the phone. The repository has no method that sends anything. Nothing from this feature is in the code that talks to Firebase, and a test holds that, as for the journal (`journal_privacy_test.dart`).
- The logging rules of S2 apply: no count, goal or source is printed, logged or reported.
- The scoring ledger (ADR-0007) is given the daily count and the Steps check, and nothing else from this feature, once S4b's scoring exists: record `2026-12-06-health-scoring` was decided C on 2026-12-26 (a step bonus worked out on the server, with a cap S4b sets). His group may see his daily count once groups exist (record `2026-12-06-health-who-sees`, C).

## What the prototype does that the app should not copy

Observations of v254, not decided behavior:

- **The day's step count is written into the day's record, which every member can read**, while Settings tells him "The group sees your checked boxes, never the numbers." The two do not agree.
- **A step bonus with no ceiling**, worked out on the phone from a number he can type, up to 200,000 (review finding R6).
- **A recorded workout in the health store checks the Workout box**, against FNS-004's approved rule that only finishing a workout in the app does.
- **A weight read from the health store fills the weigh-in**, which waits on its own record.
- **One goal for every man**, 10,000 steps or 7,000 on his Sabbath.

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
