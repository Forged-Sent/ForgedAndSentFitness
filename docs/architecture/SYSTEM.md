# Forged & Sent system architecture

**Status:** foundation only, not a deployed production system. This page is the architectural source of truth for *intended component boundaries*. [CODE-MAP.md](CODE-MAP.md) is generated from actual Dart source to show implemented file imports and functions.

## What exists today (`main`, since PR #4)

```mermaid
flowchart LR
    Person[Developer / local browser / emulator] --> Entry[mobile/lib/main.dart]
    Entry --> UI[forged_sent_app.dart: app, themes, status page]
    UI --> Router[fs_router.dart: six-tab shell routes]
    Router --> Pages[tab_pages.dart: placeholder pages for three tabs]
    Router --> Screens[features: Today, the day's reading, the journal, Settings, Train, a day's workout]
    Screens --> VM[Riverpod view models: today, train, workout]
    Screens --> JVM[journal_view_model.dart: draft, entries, save and delete]
    JVM --> Core
    JVM --> LocalStore
    Screens --> Design
    VM --> Core[core: clock, local date, event ids]
    VM --> Content[Bundled content: readings, ESV text, boxes, mission lines, the Forged program, movement names, the workout prayer]
    VM --> LocalStore[local_store.dart: owner id + repositories]
    VM --> Keeper[rest_alert_keeper.dart: keeps the phone's rest alerts in line with the stored rest timers]
    UI --> Keeper
    Keeper --> LocalStore
    Keeper --> Alerts[alerts/rest_alerts.dart: the RestAlerts capability]
    Entry --> OpenAlerts[open_rest_alerts.dart: picks the adapter on a phone, none on the web]
    OpenAlerts --> Alerts
    OpenAlerts --> Notify[local_notification_rest_alerts.dart: flutter_local_notifications, Android and iOS]
    Entry --> Open[open_local_store.dart: opens the store for this platform]
    Open --> LocalStore
    Open --> Native[native_storage.dart: local profile + database file]
    Open --> Repos[drift_day_repository.dart, drift_journal_repository.dart, settings_repository.dart, drift_workout_repository.dart]
    Repos --> Sqlite[app_database.dart: Drift tables on SQLite, schema version 4]
    Native --> Sqlite
    UI --> Design[src/design: theme, shell, hero header, card, button, icons]
    Router --> Design
    Pages --> Design
    Entry --> Runtime[forged_firebase_runtime.dart: demo-only connector]
    Runtime --> Auth[Local Firebase Auth emulator :9099]
    Runtime --> DB[Local Firestore emulator :8080]
    Runtime --> Store[Local Storage emulator :9199]
    Rules[firebase/firestore.rules + storage.rules] -. denied by default .-> DB
    Rules -. denied by default .-> Store
    Demo[firebase.json + .firebaserc : demo-forgedandsent] --> Auth
    Demo --> DB
    Demo --> Store
    Legacy[index.html + seed: behavior prototype only] -. reference .-> UI
```

**Implemented:** `main()` selects preview or emulator mode and rejects cloud mode; `ForgedFirebaseRuntime.connectEmulators()` attaches client SDKs to local endpoints, performs an anonymous Auth smoke sign-in on a second app of its own (since S4a slice 2), and returns the session repository. `ForgedSentApp` opens the six-tab shell from build step S0: a go_router `StatefulShellRoute` with one stack per tab, drawn by the design system under `mobile/lib/src/design/` in an explicit dark and an explicit light theme, with bundled fonts and the hero photograph. Fuel, Board and Rally are placeholders; since build step S2 the Walk tab is the private journal. `FoundationHomeScreen` is the developer status page, reached from Settings and shown first when a start-up check fails. Local Firestore and Storage rules allow authenticated developer smoke paths and deny other paths. That smoke permission is **not** suitable for production data.

**Today and the day's reading (build step S1):** `main()` opens the member's local store before the first frame. On a phone that is one SQLite file per owner, through Drift; before sign-in the owner is a local profile made on first launch (decision Q10). Today shows the date, the mission line, a progress ring and the day's boxes; the devotional box opens the day's bundled reading, and Amen records a completion event and the day's state in one transaction. A Riverpod view model combines the day's record, the streak, the bundled content and one setting. Time comes from one injected clock and days are a `LocalDate`, so Today moves to the new day at local midnight and when the app is resumed. The web preview has no database: it keeps the day in memory and says so. Nothing in this path imports a Firebase SDK, and nothing is sent anywhere. Contract: [Today and the day's devotional](../features/today-devotional/feature.md).

**Private journal (build step S2):** "Write it down" under the day's reading, a Journal page and an entry page write to two tables in the same per-owner SQLite file: `journal_entries` (what each entry says now) and `journal_changes` (every save and delete in order, never any text). A change and the entry it produces are written in one transaction, and the screen says "Saved" only after it commits. An entry's id is made once on the phone, so a retry writes the same entry. Decision Q8: entries stay on the device and are not encrypted. Two things are in place for later and are not built: the text goes through one codec, with the stored format recorded per row, so encryption is a second codec and not a new schema; and stable ids, revision numbers, the change list and empty tombstones for deleted entries are what a sync would use. The schema went from version 1 to 2 with a tested migration. Nothing in the journal feature imports Firebase, and the Firebase connector imports nothing from the app; a test holds both. Android and iOS include an app's files in the phone's own backup by default, and the hosts set nothing to exclude the database, so a man's journal can be in his own Google or iCloud backup. The maintainer decided on 2026-11-17 to leave phone backups on: "device-only" means never on the project's servers and never in scoring.

**Train and workout logging (build step S3):** Train shows today and this week of the bundled Forged program, placed on the member's week by his plan. A day's workout is a page under Train, at `/train/workout/<date>`. Starting a session, after the workout prayer, stores it with a copy of what the plan prescribed: for every exercise the movement id, the name shown and the prescription text, and one row per set. From then on the session is its own record and never reads the plan: the workout page reads the stored session first, and asks for the plan and the bundled program only on a day with no session, so a started workout opens and can be logged when neither can be read. The copy includes the day's superset mark (since schema version 4), and the workout page draws the two exercises of a superset as one group from the session's own mark. Every change to a set or a rest timer is its own write to the database, queued in the order it was made, and the page waits for the last of them when the app is paused; nothing about a workout in progress lives only in a view model. Finish waits for them too and does nothing while a set the member entered has not been stored, and from the tap on Finish the set boxes take nothing until it fails or the summary shows; its check before the workout is locked reads the session from the database, not from the page's copy. The clock and the rest timer are worked out from stored instants. A session belongs to the local day it was started on and can be finished after midnight. Finishing sets the finish time and records the day's Workout completion event, whose id was made when the session started, in one transaction, so finishing twice records one completion. The app stores nothing about the member's body. Contract: [Workout logging](../features/workout-logging/feature.md).

**The rest timer's alert (a capability, and the app's first permission):** when a rest timer reaches zero the phone shows a notification that says only "Rest is over", also when it is locked or the app is in the background. `RestAlerts` in `mobile/lib/src/alerts/rest_alerts.dart` is the capability interface: is it supported, is it allowed, ask, does the phone give alerts on time, open the phone's setting for that, schedule a number at a moment for a rest's stored end, show a number now, take a waiting one back, clear a shown one, and what the phone holds. It takes no text, so nothing about a workout can be put in an alert; every alert carries the stored end of its rest as a number, which is what lets the phone alert once for one rest. `local_notification_rest_alerts.dart` is the one adapter and the only file that imports `flutter_local_notifications` (and `timezone`); `open_rest_alerts.dart` picks it on Android and iOS and picks `UnsupportedRestAlerts` everywhere else, through a conditional import, so the adapter is not compiled into the web build and the app calls nothing of the package there. `mobile/test/alerts/rest_alerts_import_test.dart` holds that boundary. `RestAlertKeeper` in `mobile/lib/src/features/workout/application/` is plain Dart between the two: it reads the running rests from the workout store (`WorkoutRepository.restEnds`, the same stored instants the timer on the page counts down to) and makes the phone hold exactly one alert for each, after every rest timer change, after Finish, at app start and on resume. The store and the phone are its only record, so the same step puts things right after the app was killed. **Permissions:** the app asks for one, to post notifications (`POST_NOTIFICATIONS` on Android 13 and later; alert and sound on iOS). It is asked for the first time a rest timer is started, never at launch, and once: that he was asked is one row of the existing settings table, with no schema change. The app also declares `SCHEDULE_EXACT_ALARM` (the maintainer's decision of 2026-11-29) and never asks for it: on Android 14 and later it is off until he switches "Alarms & reminders" on for the app, and the workout page says in one quiet line that alerts can come late, with a small button that opens that setting. With it on, the phone's alarm is exact: 1.0 second after zero on a locked phone, measured on 2026-11-29. With it off, the alarm is inexact; while the app's process runs, the keeper gives the alert itself two seconds after the stored end, but Android freezes that process about a minute after he leaves the app, and from then on the alert came from 41 seconds to 2 minutes 14 seconds late in the measurements of 2026-11-28 and 2026-11-29. Nothing about this leaves the device and nothing is logged. Not run on iOS. The boundary, the permissions and the choice of `SCHEDULE_EXACT_ALARM` over `USE_EXACT_ALARM` are recorded in [ADR-0011](ADR-0011-rest-alert-notifications.md), which is proposed. See the [feature contract](../features/workout-logging/feature.md), where this is a proposed addition.

**Schema versions:** the database is at version 4. Version 1 (S1) holds completion events, day states and settings; version 2 (S2) adds the two journal tables; version 3 (S3) adds workout plans, sessions, exercises and sets; version 4 adds one column to the sessions table, the day's superset mark, which sessions already in the file keep empty. The schema of every version is frozen under `mobile/drift_schemas/`; `app_database.steps.dart` is generated from those and each migration step is written against the frozen schema it produces, inside a transaction. Each step leaves alone a table, an index or a column that is already there, so an update that was cut off after the step and before the new version number was recorded finishes on the next launch instead of failing on every launch. `mobile/test/storage/migration_test.dart` and `mobile/test/storage/schema_migration_test.dart` open a version 1, a version 2 and a version 3 database, and a version 1 and a version 3 file on disk through the app's own start-up call, and check the schema and every row. A migration that fails is a store that cannot be opened: the app starts on the status page and says nothing is saved. SQLite's foreign-key checks are switched on when the database opens.

**The clock a test can set:** `startApp` in `main.dart` takes an optional clock, which only the emulator restart test under `integration_test/` passes, so that test can run on a lifting day. `clockForStart` throws if a release build is given one, `main()` passes none, and no build flag, setting or stored value reaches it.

**Native hosts:** `mobile/android/` and `mobile/ios/` are committed Flutter 3.47.8 template hosts (`com.forgedandsent`, project `forged_and_sent`). The iOS display name in `mobile/ios/Runner/Info.plist` is "Forged & Sent", the same as the Android label. The only other customization is the ADR-0002 Android Network Security Configuration: `src/main/res/xml/network_security_config.xml` (referenced from the main manifest) blocks cleartext for all hosts in main, profile and release builds on every supported API level (minSdk 24), and the same-named debug overlay in `mobile/android/app/src/debug/res/xml/` additionally permits cleartext HTTP only to the Android Emulator host alias `10.0.2.2`. They contain no Firebase native config or signing material. For the rest timer's alert they are no longer plain templates in three places: the Android manifest declares the notification plugin's `ScheduledNotificationReceiver` (not exported) and the permission `SCHEDULE_EXACT_ALARM`, and the built app also carries `POST_NOTIFICATIONS` and `VIBRATE` from the plugin's own manifest; `mobile/android/app/build.gradle.kts` turns on core library desugaring, which the plugin requires; and `mobile/ios/Runner/AppDelegate.swift` makes the app the notification center's delegate, one line, not compiled outside CI. Otherwise they hold no custom native code; the Dart entrypoint and emulator-first runtime above are unchanged. A local Windows debug APK build passed. On 2026-11-19 a debug iOS simulator build from the committed host passed on the maintainer's Mac (Xcode 27.2), was installed on one iPhone 17 simulator (iOS 27.2) and opened on Today; the two-file restart test passed there, and nothing has run on a physical iPhone. Web and desktop hosts remain temporary and git-ignored.

**Firestore rules for a man's own data (S4a slice 1, built before its contract, FNS-005, is approved):** `firebase/firestore.rules` holds the rules of the paths under `users/{uid}` that the rules table of [FNS-005](../features/sign-in-own-data-sync/design.md#firestore-rules-as-a-table) names: his completion events; his finished workouts (a session, its exercises and its sets, accepted only in the one write that creates the finished session); his plan, with a record of each change, each accepted only in the write that carries the other; his agreement to the terms; his account state, which he reads and only a server Function may write; and the deletion decisions, which no client reads or writes. A request passes only when the uid in the path is the signed-in man's, he signed in with Apple, Google or email and password, his session began after the last "Sign out everywhere", and his account is not being deleted. The last two are read from `users/{uid}/account/state`. Every document is checked field by field, a day as a day of the calendar (the maintainer's decision D6), and everything else is refused, groups and collection-group queries included. The emulator's `developer_smoke` path carries the same two conditions. S4a keeps nothing in Storage: `firebase/storage.rules` lets no client store, list or delete anything, and lets the owner ask after the one object the app's start-up check asks for, `developer_smoke/{uid}/__healthcheck_missing__.txt`, only while nothing is stored under that name, with the same two conditions, read from Firestore (D6). The rules run in the Local Emulator Suite only, and `tooling/firebase/tests/` tests them there. **In the app, only the agreement record uses them yet** (S4a slice 2, below): no outbox and no sync is built, and no Function exists to write the account state.

**Sign-in and the session (S4a slice 2, built before FNS-005 is approved; on branch `claude/s4a-slice-02-session`, not on `main` until it merges):** the session repository's interface is `mobile/lib/src/firebase/session_contract.dart`, which imports nothing; the Firebase Auth adapter beside it, `firebase_session_repository.dart`, implements it and imports no app code, so the guard of the journal's privacy test holds as it was; the app reaches the interface through `features/session/application/session.dart`. Sign-in is by Apple, Google, or email and password behind the 18+ terms box; in the emulator suite Apple and Google use the Authentication emulator's mock ID tokens, and their real sheets are not built (open record `2026-12-09-s4a-apple-sign-in-package`). After a sign-in his own SQLite file, named by his account's id, is opened, or made at his first sign-in on the phone, in place of the signed-out profile's (`app/active_store.dart`): every repository the screens use comes from the store shown, so each provider that held the old store is made again, and a new owner gets a new router, so no page of the old owner's stays open. One coordinator moves the app between owners: while a file opens, or if it cannot be opened, an empty store stands in and nothing of anyone is shown (with "Try again"), and an open that finishes for an owner no longer wanted is closed unseen. A session the phone restored opens his file at start, also when the emulators' start-up check fails. Sign-in, the agreement and its retry run in an app-scoped `SessionActions`, one sign-in at a time, with the account's uid carried to the record. His agreement to the terms is recorded at `users/{uid}/agreements/{version}`, or noted as owed in his own file's settings when the server cannot be reached, and made when the app next starts or returns. Firestore's own offline cache is turned off before the first Firestore call, and the start-up health check signs in anonymously on a second Firebase app of its own, so it never takes the place of his session. The way into sign-in is Settings › Account (open record `2026-12-09-s4a-where-sign-in-is-offered`). No sign-out screen yet (slice 9) and no adoption of the signed-out profile's days (slice 5).

**The first-launch terms page (S4a slice 2; S4a-Q1, choice A):** before every screen, while the phone holds no agreement to the current version of the terms, the router leads every location to `/terms`: the 18+ box and "I agree", O5's marked placeholder in place of the terms text. The agreement, a version and a time, is kept in `terms_agreement.json` in the app's support folder, outside every database file, written to a new file and renamed over the old one; it is never sent. Settings shows it under "Legal". Device tests start past it through `startApp(testTermsAgreed: true)`, which a release build refuses.

**Not implemented or validated:** an outbox or any sync of the locally stored events, real group membership, the workout features S3 left out (plan setup and the other three programs, swaps, added exercises, personal records, sharing, charts, and anything about the member's body), the rest of the private data model (only the journal exists), journal export, encryption of the journal, server-authoritative scoring, DEV/PROD deployment, and authenticated role authorization. Nothing the app records leaves the device. Do not infer these from the diagram.

## Planned target architecture (design intent, not present code)

```mermaid
flowchart TB
    View[Flutter Views / widgets] --> VM[ViewModels: immutable state + commands]
    VM --> UseCase[Use cases: only complex cross-repository logic]
    VM --> Repo[Abstract repositories: single sources of truth]
    UseCase --> Repo
    Repo --> Local[Durable local database + idempotent event outbox]
    Repo --> Service[Firebase and HTTP adapters]
    Local --> Sync[Retrying sync coordinator / conflict handling]
    Sync --> Service
    Service --> Secure[Auth + protected Firestore and Storage rules]
    Secure --> Server[Trusted Cloud Functions / server scoring]
    Server --> Groups[Group roles, challenges and scoreboards]
    Server --> Private[Private prayer, reflection and health-data boundaries]
```

**Direction:** UI depends on view models, view models on repositories (and optional use cases), repositories on data sources. Firebase SDK types stay out of views and domain interfaces. Local durable events precede an offline action being represented as safely saved. All group authorization and score authority are enforced on trusted backends.

**Accepted client stack (partly implemented):** [ADR-0005](ADR-0005-flutter-client-stack.md) selects Riverpod for presentation state and composition, go_router for navigation, and Drift/native SQLite for the durable local event store. All three are in `mobile/pubspec.yaml` at exact versions. go_router drives the tab shell (step S0). Riverpod holds presentation state, and Drift stores the day's completion events in the member's SQLite file (step S1). The planned diagram does not imply working sync.

**Decision records on `main`:** ADR-0001 to ADR-0009, ADR-0011 and ADR-0012, in this folder. Each number means one decision. ADR-0010 is kept for prompt P13 and does not exist yet.

| ADR | Decision | Status |
|---|---|---|
| [ADR-0001](ADR-0001-mobile-foundation.md) | Flutter app, Firebase backend, independent developer environments | Accepted direction; implementation pending |
| [ADR-0002](ADR-0002-emulator-first-firebase.md) | Emulator-first development, least-privilege Firebase | Accepted baseline; implemented |
| [ADR-0003](ADR-0003-flutter-targets.md) | One Flutter codebase, platforms certified one at a time | Proposed |
| [ADR-0004](ADR-0004-hosted-ai-review-gate.md) | Hosted AI review gate | Proposed; staged, ruleset disabled |
| [ADR-0005](ADR-0005-flutter-client-stack.md) | Client stack: Riverpod, go_router, Drift | Accepted; partly implemented |
| [ADR-0006](ADR-0006-group-level-isolation.md) | Group-level isolation | Accepted in Phase 0; planned, nothing built |
| [ADR-0007](ADR-0007-server-scoring-ledger.md) | Server-authoritative scoring ledger | Accepted in Phase 0; planned, nothing built |
| [ADR-0008](ADR-0008-membership-document-authorization.md) | Membership documents authorize | Proposed, and stays so until S4b starts (the maintainer, 2026-11-19); planned, nothing built |
| [ADR-0009](ADR-0009-faith-participation-privacy.md) | Faith participation and privacy | Accepted in Phase 0; planned, no server part built |
| [ADR-0011](ADR-0011-rest-alert-notifications.md) | The rest timer's alert: notifications behind a capability, the notification permission, `SCHEDULE_EXACT_ALARM` | Proposed; implemented on Android, iOS never run |
| [ADR-0012](ADR-0012-documentation-site.md) | Read-only documentation site and isolated proposals | Local pipeline implemented; Pages enablement and first deployment await verification |

**Carried forward from Phase 0 (planned, not implemented):** ADR-0006 to ADR-0009 are the four decisions that answer Q4 on the [Decisions](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page carries forward. They were written on branch `arch/firebase-reconciliation` (commit `0d21d21`, under `docs/adr/`) as ADR-0004, ADR-0005, ADR-0018 and ADR-0012. Their text is unchanged; each record ends with how it stands on `main`. Use the numbers on `main`. Nothing they describe is built: no group, no membership document, no Cloud Function and no ledger.

**Phase 0 records that are not on `main`:** the other fifteen records on that branch (its ADR-0001 to ADR-0003, ADR-0006 to ADR-0011, ADR-0013 to ADR-0017 and ADR-0019) are not carried forward by Q4 and are not decisions of this project as it stands. Their numbers are that branch's own: its ADR-0006, for example, is offline-first storage, not group isolation. When a page cites one, it must say "Phase 0" and the branch.

## Engineering and review pipeline

For a beginner walkthrough of branches, checks and reviews, use [Project 101](../development/PROJECT-101.md). **Current configured path:** branch, local checks, PR, applicable GitHub checks, maintainer decision. AI reviews are advisory. The separate functional AI gate is staged, not an enforced step in the current path.

```mermaid
flowchart LR
    A[Task branch / worktree] --> B[Local checks and matching docs]
    B --> C[Push feature branch + draft PR]
    C --> D[GitHub applicable jobs + ci-gate]
    D --> E[Maintainer decision under current rules]
    E --> F[Merge when required checks pass]
    B -. optional .-> R[Independent local AI review]
    C -. configured paths .-> K[Automatic Claude advisory review]
    C -. staged, not required .-> S[Functional AI status: ruleset disabled]
    R -. findings .-> B
    K -. findings .-> B
```


Review agents are **advisory**: their findings are evidence, not human approvals. A tool that wrote a change is not counted as an independent reviewer of that change. Local hooks are bypassable. GitHub `ci-gate` is active; the separate `flutter-ai-review` required-status ruleset is **disabled** while its producer is implemented and tested. Once activated, GitHub rules can require the coordinator's status, but the models still do not approve or merge PRs. Codex reviews use the connected Codex GitHub account; Claude reviews use the maintainer's `CLAUDE_CODE_OAUTH_TOKEN` repository secret. Verified same-repository Dependabot PRs use the Codex route through a trusted default-branch dispatch, bypassing the usual PR-author collaborator check only for that route. The scheduled reconciler has `actions: write` to dispatch a gate run when native Codex evidence appears or a new Dependabot PR head needs its initial run. The trusted publisher job grants `pull-requests: write` for the implementor comment and `statuses: write` for commit statuses. A PR #48 branch-targeted run posted failure handoffs with this scope; clean PASS handoff and final success still need hosted verification. A same-event main-ref dispatch with `issues: write` alone also received HTTP 403, while the branch-targeted run with added PR write posted handoffs. The narrowed PR-write-only scope has not been hosted-tested. For a functional PASS, the publisher first posts `pending`. The notifier posts or deduplicates the handoff, rechecks PR identity, unique head, run ownership and native Codex evidence when applicable, then writes final `success`. A failed handoff or final write leaves an existing pending status in place. If the initial pending write fails, the notifier refuses to finalize; the check may be absent rather than pending. The local publisher API wrapper limits calls to PR/status/evidence reads, handoff comment posts and commit-status posts; it rejects PR review and state-mutation endpoints. Automatic runs use the default-branch workflow. Manual branch-targeted acceptance uses that branch's workflow permissions but checks out publisher code from the default branch, so it cannot host-test unmerged Python changes. The coordinator must bind review evidence to the current PR head and base. Classification errors before review are visible in the workflow status. See [ADR-0004](ADR-0004-hosted-ai-review-gate.md) for trust limits. No model may silently log into cloud Firebase, deploy, push to `main`, approve its own PR, or bypass branch protection.

## Read-only documentation publishing

The [documentation site](../development/DOCS-SITE.md) has a local build pipeline under `tooling/site/`. Public GitHub Pages availability is **NOT VERIFIED** and waits on the maintainer enabling Pages and verifying the first deployment. [ADR-0012](ADR-0012-documentation-site.md) records the requested service and its limits.

The Atlas's [page-flow view](explorer/README.md#app-page-flow-and-delivery) lists every screen from app start to the last planned page, with the paths between them, and connects each to the router, its files, its contract, the prompt library and the work board. `page-flow.json` records scope items, paths, blockers, device runs and the release checklist; the generator checks every reference and counts four things: items built, built items with a test of their own in a contract's record, items verified on real phones, and release items closed. Unbuilt work stays in the count. Contract status, work-board state and whether a decision record is still open are read at build time, so an approval or an answer closes its blocker without an edit to the inventory. Stale evidence costs an item its credit and never fails the build. Each screen also shows a picture of prototype v254, beside the app's golden image where there is one, or the reason the prototype has no such screen; the pictures are taken by the recipes in `explorer/prototype-recipes.json`, which pins the prototype file by commit. No number estimates effort or authorizes release. This is a read-only view and does not configure app routes or change product approvals.

The publishing workflow checks out trusted `main`, records that SHA, and uses it for the collector, tests, configuration and build scripts. A separate pinned Quartz 4 checkout renders a disposable copy of main's docs plus the existing single-file Architecture Atlas and the pictures it names. The same build publishes [the prototype preview](../development/DOCS-SITE.md#the-prototype-preview) under `/prototype/`: prototype v254 read from the one commit pinned in `prototype-recipes.json`, with made-up data, wrapped by main's own build step and driver, so each screen in the Atlas can open it at that screen. Open same-repository PR Markdown is fetched as data in batches at an immutable head SHA; fork content is excluded. No PR code runs in the publishing workflow. Proposed pages have mandatory banners, labeled search titles, no shared tags and sanitized HTML. Invalid proposal inputs or broken proposal links omit that PR's whole preview with an explicit error in Proposed and Needs your attention; main validation errors still stop publication.

Collection has only read permissions for contents, pull requests, checks, statuses and issues. Only the deployment job has `pages: write` and `id-token: write`, and it runs on main pushes, scheduled runs or manual main runs. An answer posted from the [Decide page](../development/DOCS-SITE.md#answers) never starts the publishing workflow itself. `decision-site.yml`, with `actions: write` and `issues: read`, reads the answer's label and its author's role and starts the publishing workflow on `main` only for an answer from someone with the Triage role or higher. `decision-answer.yml` keeps one comment on an answer, with `issues: write` and no other permission. Neither can change a file, a branch or a pull request, and no AI model runs in either. `decision-record.yml` is the one exception the maintainer allowed (decision D3 of 2026-12-02): when he accepts an answer, its `record` job, with `contents: write`, `pull-requests: write` and `issues: write`, changes one record under `docs/decisions/` on a branch `decision/<record id>` and opens a pull request. It runs only after a job that can only write to issues has checked who accepted and what was answered, it refuses to push if anything but that record differs from `main`, it never merges, and no AI model runs in it. No other job in the repository has `contents: write`. `decision-notify.yml` (the maintainer's decisions D2, D3 and D5 of 2026-12-05) tells the team a question waits: after a push to `main` that changes `docs/decisions/`, on Mondays at 07:00 Arizona time and when started by hand, it comments on the one issue "Decisions waiting for the team" and mentions the people `.github/decision-people.yml` or a record's `ask` field names, only those GitHub lists as collaborators and the teams that file names. Its one job has `issues: write` and `contents: read`, runs one at a time, uses no action, and no AI model runs in it; GitHub has no grant narrower than every issue of the repository, so keeping to one issue is the script's own rule. PR events produce preview artifacts, never Pages deployments. The independent `docs-site-tests.yml` workflow runs for every PR into main, including Atlas source changes outside docs, and executes candidate merge Python tests and the full offline build, including sanitizer tests, Quartz canaries and the Atlas, with `contents: read`, no secrets and no publishing artifacts or authority. It cannot supply inputs to the trusted publisher. It is advisory CI, separate from the required `ci-gate`.

This is a public, read-only documentation service with no accounts, analytics or app data access. Git remains the source of truth. Noindex is a search-engine request, not access control; allowed remote images can contact other hosts, and the prototype preview loads its fonts from Google. The preview is the prototype, not the app: it holds no member data and has no backend. It holds the prototype's browser storage in memory, so nothing is kept in the browser; in a browser that will not allow that, the prototype is not started and the page says so. The maintainer can disable the workflow and unpublish Pages without changing the Markdown sources.

## Architecture maintenance contract

1. Before adding a new view, domain repository, service, data store, backend boundary or permission model, update **this** page in the same PR, and add an ADR for lasting tradeoffs.
2. Run `python3 tooling/architecture/generate.py --write` after changing `mobile/lib/**`. Commit the generated [CODE-MAP.md](CODE-MAP.md). CI runs `--check` and rejects stale maps.
3. A diagram edge means a dependency only when the arrow corresponds to real source imports; the target-design diagram is explicitly conceptual.
4. Update test coverage and README/START_HERE.md when the developer workflow changes. Never represent emulator smoke checks as production-ready authorization.
5. Reviewers must inspect the diagram against code and flag any disagreement as a finding. Use the [architecture review skill](../../.agents/skills/flutter-architecture-review/SKILL.md).

## Key file entry points

| Role | Source |
|---|---|
| Flutter startup | `mobile/lib/main.dart` |
| App, themes and developer status page | `mobile/lib/src/app/forged_sent_app.dart` |
| Tab shell routes and placeholder pages | `mobile/lib/src/app/fs_router.dart`, `mobile/lib/src/app/shell_destinations.dart`, `mobile/lib/src/app/tab_pages.dart` |
| Today, the day's reading and Settings | `mobile/lib/src/features/today/`, `mobile/lib/src/features/devotional/`, `mobile/lib/src/features/settings/` ([feature contract](../features/today-devotional/feature.md)) |
| Train and a day's workout | `mobile/lib/src/features/workout/` ([feature contract](../features/workout-logging/feature.md)) |
| The rest timer's alert: the capability, its adapter, and what keeps the phone in line with the store | `mobile/lib/src/alerts/`, `mobile/lib/src/features/workout/application/rest_alert_keeper.dart` |
| Local date, clock, event ids and time text | `mobile/lib/src/core/` |
| Local storage: Drift tables, migration steps, the local profile, the database file, and the store the app is given | `mobile/lib/src/storage/`, `mobile/drift_schemas/`, `mobile/lib/src/app/local_store.dart`, `mobile/lib/src/app/open_local_store.dart` |
| Design system: tokens, themes, shell, components, icons | `mobile/lib/src/design/` ([design system page](../design/DESIGN-SYSTEM.md)) |
| Bundled fonts, hero photograph and content | `mobile/assets/` (sources and checksums in `mobile/assets/SOURCES.md`) |
| Local emulator adapter | `mobile/lib/src/firebase/forged_firebase_runtime.dart` |
| Android host (template + network security policy) | `mobile/android/app/build.gradle.kts`, `mobile/android/app/src/main/AndroidManifest.xml`, `mobile/android/app/src/main/res/xml/network_security_config.xml`, `mobile/android/app/src/debug/res/xml/network_security_config.xml` |
| iOS host (template) | `mobile/ios/Runner.xcodeproj/project.pbxproj`, `mobile/ios/Runner/Info.plist`, `mobile/ios/Runner/AppDelegate.swift` |
| Firebase emulator config | `firebase.json`, `.firebaserc` |
| Rules, and their emulator tests | `firebase/firestore.rules`, `firebase/storage.rules`, `tooling/firebase/tests/` |
| Required checks | `.github/workflows/ci-gate.yml` |
| Staged hosted review coordinator | `.github/workflows/flutter-ai-review.yml`, `tooling/review/github_gate.py`, `tooling/review/flutter_scope.py`, `tooling/review/reconcile_codex.py`, `tooling/review/notify_implementor.py` |
| Developer bootstraps | `tooling/windows/**`, `tooling/macos/**`, `tooling/shell/**` |
| Independent reviewers | `tooling/review/**`, `.agents/skills/**`, `.claude/skills/**` |
| Current symbol map | `docs/architecture/CODE-MAP.md` |

## Standards and source references

- Flutter [architecture guide](https://docs.flutter.dev/app-architecture/guide) and [recommendations](https://docs.flutter.dev/app-architecture/recommendations).
- Firebase [Security Rules unit tests](https://firebase.google.com/docs/rules/unit-tests).
- The existing [mobile architecture ADR](ADR-0001-mobile-foundation.md) and [emulator-first ADR](ADR-0002-emulator-first-firebase.md).

## Open this architecture as an interactive website

Use the one-click `launchers/windows/more/Architecture Atlas.cmd` or `launchers/mac/more/Architecture Atlas.command` launcher from a real Git clone. The offline [Architecture Atlas](explorer/README.md) shows clickable current/planned/process diagrams, an every-tracked-file source inventory, detected functions and their source lines, import/reference relationships, reverse dependencies, and the complete checked-in Markdown documents in a safe reader. You can also download the `forged-sent-architecture-atlas` artifact from the latest PR CI run.

`docs/architecture/explorer/model.json` holds curated component/function descriptions. `tooling/architecture/build_explorer.py` reads the actual current repo and generates `build/architecture-explorer/index.html` plus its self-contained assets. Do not confuse lexical file mentions with verified call relationships. The generated site intentionally excludes the huge content bodies of archived prototype versions.
