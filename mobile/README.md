# Forged & Sent mobile (Flutter)

Minimal Flutter foundation intended for human review.

## Bootstrap
```sh
flutter create --platforms=web --project-name=forged_and_sent --org=com.forgedandsent .
flutter pub get
flutter analyze
flutter test
flutter run
```

Preview only requires the generated web host, which stays temporary and git-ignored, as do desktop hosts and `.metadata`.

`android/` and `ios/` are committed. They are Flutter 3.47.8 template output (`--org=com.forgedandsent --project-name=forged_and_sent`; Android `applicationId` `com.forgedandsent.forged_and_sent`, iOS bundle ID `com.forgedandsent.forgedAndSent`, iOS deployment target 15.0), with two reviewed customizations: the iOS display name in `ios/Runner/Info.plist` is "Forged & Sent", the same as the Android label, and the ADR-0002 Android Network Security Configuration. `android/app/src/main/AndroidManifest.xml` references `@xml/network_security_config`; `android/app/src/main/res/xml/network_security_config.xml` blocks cleartext for every host (`base-config cleartextTrafficPermitted="false"`), so main, profile and release builds block cleartext on all supported API levels (minSdk 24; without it API 24-27 would allow cleartext by default). Debug builds use the same-named overlay `android/app/src/debug/res/xml/network_security_config.xml`, which keeps that base and allows HTTP only to the Android Emulator host `10.0.2.2`. Re-running `flutter create` only adds missing files; it does not rewrite committed ones. Local files (`local.properties`, Gradle wrappers, `Pods/`, `Flutter/ephemeral/`, generated plugin registrants) stay ignored by the hosts' own `.gitignore` files.

What is not done yet: release signing (Android release builds still use the template's debug key), final store identifiers, any `google-services.json` or `GoogleService-Info.plist` (Firebase stays emulator-only, see ADR-0002), a committed iOS `Podfile`, and runs on a physical device; the only emulator and simulator runs so far are the two restart tests, below (the network security policy has only been checked in the built debug, profile and release APKs, not exercised on a device or emulator, including API 24-27). Physical devices using `FNS_EMULATOR_HOST=<LAN IP>` are not covered by the debug policy and would need a separate reviewed change. iOS builds need macOS/Xcode.

## Scope
The app opens on the six-tab shell from build step S0: the brand bar, the hero header and the tab bar, in dark and light, with bundled fonts. Since build step S1, Today shows the date, the mission line, a progress ring and the day's boxes, and the devotional box opens the day's reading; Amen is saved in the member's own SQLite file on the phone and is still there after a restart. Since build step S2 the reading ends with a "Write it down" box, and the Walk tab is the member's private journal, kept in the same SQLite file. Since build step S3, Train shows this week of the Forged program, and a day's workout can be started through the workout prayer, logged set by set with a rest timer, and finished; the Workout box on Today then checks itself, and a workout in progress survives the app being killed. The other three tabs are placeholders, the other five boxes are shown as not active yet, and nothing is sent anywhere. Colors, type and shared widgets live in `lib/src/design/` and are described in `docs/design/DESIGN-SYSTEM.md`; where the fonts, the hero photograph and the bundled readings came from is in `assets/SOURCES.md`. What the feature promises is in `docs/features/today-devotional/feature.md`.

The developer status page (Today's round profile button, then Build status) is the smoke test. In emulator mode (`FS_ENV=emulator`) the app signs in anonymously to the local practice Firebase and checks Firestore and Storage, and if that check fails the app opens on the status page and says so. It never connects to cloud Firebase, and uses none of the legacy app's private data. Start real development with a vertical slice using fake repository adapters, then add backend integration after a group-access ADR and security tests.


## Generated code

The Drift schema code, `lib/src/storage/app_database.g.dart`, is generated and committed. CI does not generate it. After changing a table in `lib/src/storage/app_database.dart`:

```sh
dart run build_runner build
```

### Changing a table means a new schema version

The database is at schema version 6. A member's file may be at any earlier version, so every change to a table is a migration, and it is tested. The schema of each version is frozen in `drift_schemas/`. After changing a table:

1. Raise `schemaVersion` in `lib/src/storage/app_database.dart` and add a step to `_upgradeSteps` there.
2. Regenerate, in this order:

```sh
dart run build_runner build
dart run drift_dev schema dump lib/src/storage/app_database.dart drift_schemas/
dart run drift_dev schema steps drift_schemas/ lib/src/storage/app_database.steps.dart
dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/storage/generated_migrations/
```

3. Add the new version to `test/storage/migration_test.dart` and `test/storage/schema_migration_test.dart`.

`lib/src/storage/app_database.steps.dart` and everything under `test/storage/generated_migrations/` are generated and committed. Never edit a frozen schema file of a version that has shipped.

## Bundled workout content

`assets/content/workouts_forged.json`, `movements.json` and `workout_prayer.json` are copies: the first two of files under `seed/`, the third of the `WORKOUT_PRAYER` list inside `index.html`. They are made by a script, never typed, and `test/features/workout/workout_library_test.dart` fails if a copy says anything its source does not. `assets/SOURCES.md` says how each was made.

## The restart tests on an Android emulator

There are three, each in two halves. This section is about the first and the journal's; the workout's is the next section.

Two files under `integration_test/` prove that a checked devotional box survives the app being killed. A test cannot outlive the app it runs in, so the test is in two halves, run one after the other with the app's process stopped in between. Both start the real app with its real database file.

```sh
flutter emulators --launch <emulator id>
flutter test integration_test/restart_1_complete_test.dart -d <device id> --no-uninstall
flutter test integration_test/restart_2_verify_test.dart -d <device id>
```

The first reads to the end, says Amen and leaves the app installed. The second starts a new process, expects the box to be checked, and uninstalls the app. Run both on the same day: a box checked before midnight is, correctly, not checked the next day. No CI lane has an emulator, so this test runs only where someone runs it. It last passed on 2026-11-12 on an emulator made for this test, `FS_S1_Restart_API_36`, from the installed `system-images;android-36;google_apis_playstore;x86_64` image (Android 16, API 36), and passed there again on 2026-11-19.

It also passes on an iPhone simulator, run the same way with `-d <simulator id>`: both files passed on 2026-11-19 on one iPhone 17 simulator (iOS 27.2). iOS lets a drag pass the end of the reading and spring back, which can leave Amen unlocked below the screen, so `readToTheEnd` in `restart_support.dart` brings Amen onto the screen before the tap. The Android emulator run passed again with that change on 2026-11-20, on the S3 build.

The private journal has the same kind of test: the first file writes an entry under the day's reading, the second starts a new process and finds it in the journal with every word.

```sh
flutter test integration_test/journal_restart_1_write_test.dart -d <device id> --no-uninstall
flutter test integration_test/journal_restart_2_verify_test.dart -d <device id>
```

It passed on 2026-11-19 on the same emulator, and on the same day on one iPhone 17 simulator (iOS 27.2). It has not run on a phone.

Changing and deleting an entry have a device test too, in three parts, each a new process: the first writes two entries and changes the words of one, the second finds the change and deletes that entry, the third finds it still gone and the other entry still there.

```sh
flutter test integration_test/journal_edit_restart_1_change_test.dart -d <device id> --no-uninstall
flutter test integration_test/journal_edit_restart_2_delete_test.dart -d <device id> --no-uninstall
flutter test integration_test/journal_edit_restart_3_gone_test.dart -d <device id>
```

It passed on 2026-11-20 on the same emulator. The database file, copied off the emulator between the parts, held one entry at revision 2 after the change; after the delete it held the same row at revision 3, marked deleted, with no words left in it. It has not run on a phone or on iOS.

Two things to know before running any of them:

- **Run them only on an emulator or simulator, or on a device whose app data may be lost.** The last command of each set ends by uninstalling the app, and with it everything the app holds on that device.
- **Give a newly started emulator a few minutes first.** The tests wait a fixed, short time for the app to start and for a save to finish. On an emulator that had only just booted they have failed while the app itself was working, and passed a few minutes later with nothing changed.

## The workout restart test

Two more files prove that a workout in progress survives the app being killed (prompt P07, acceptance 5: start, two sets, kill, relaunch, finish).

```sh
flutter emulators --launch <emulator id>
flutter test integration_test/workout_restart_1_start_test.dart -d <device id> --no-uninstall
flutter test integration_test/workout_restart_2_finish_test.dart -d <device id>
```

The first starts today's workout through the prayer, types two sets, checks that they are already in the database file, and leaves the app installed with the workout in progress. The second starts a new process, expects the two sets in their boxes and a clock that shows the real time since the first run's Amen, finishes the workout, and expects a locked summary and the Workout box on Today checked. It uninstalls the app.

- **Start with the app not installed.** The first half expects a new install with no workout stored.
- **The clock.** A workout can be started only on a day that has one, and logging weights needs a lifting day. So both halves start the app with its clock moved forward by whole days to the next Monday, Wednesday or Friday; on those days it is not moved at all. The clock still runs. Run both halves on the same real day, and not across midnight.
- **A release build cannot be given a clock.** `startApp` passes the clock through `clockForStart`, which throws in release mode; `test/app/start_clock_test.dart` tests that, and that nothing else in the app can set the clock. These two files run in debug mode.

No CI lane has an emulator, so this test too runs only where someone runs it. It passed on 2026-11-13 and again on 2026-11-20 on `FS_S1_Restart_API_36` (Android 16, API 36), both Fridays, so the clock was not moved.

## The added-set restart test

Two files prove that a set he added during a workout survives the app being killed. They are run like the workout restart test, with the same clock, and start with the app not installed.

```sh
flutter test integration_test/workout_sets_restart_1_add_test.dart -d <device id> --no-uninstall
flutter test integration_test/workout_sets_restart_2_verify_test.dart -d <device id>
```

The first starts today's workout, adds two sets to the first lift, logs the second and removes the first, which is empty, and checks the database file. The second starts a new process, expects the added set in its row with what he logged and no "Remove" on any row that holds something or came from the plan, clears the added row, removes it, and checks the file again. It uninstalls the app.

It passed on 2026-11-22 on `FS_S1_Restart_API_36`, a Sunday, with the clock moved to Monday.

## The upgrade test

Three files check that this build can be installed over the one before it: a database at schema version 2 (the day's boxes and the journal) is meant to become this build's version, 6 (the workout tables, the superset mark a session keeps, each event's chain length for rule R2, and the send states sync needs), with nothing lost. The device run of this test was recorded before version 5; it has not been run on a device at version 6 (NOT VERIFIED). Part 1 runs from a checkout of the older build, so it is copied there first; it uses only what both builds have.

```sh
# in a checkout of the older build (main before S3), after copying
# integration_test/upgrade_support.dart and upgrade_1_on_older_build_test.dart into it
flutter test integration_test/upgrade_1_on_older_build_test.dart -d <device id> --no-uninstall
# in this checkout
flutter test integration_test/upgrade_2_after_install_test.dart -d <device id> --no-uninstall
flutter test integration_test/upgrade_3_after_relaunch_test.dart -d <device id>
```

Part 1 writes two journal entries, one under the reading and one from the journal, and completes the day's devotional. Part 2 is this build installed over that one: it expects the box checked and both entries, opens Train, starts today's workout through the prayer and types two sets. Part 3 is a new process: the same, and the workout still in progress with its two sets. Parts 2 and 3 also check that the workout this build started keeps its day's superset mark in the file and shows its two exercises as one group.

- **Start with the app not installed,** and run all three on the same real day, not across midnight.
- **Run it only on an emulator or simulator, or on a device whose app data may be lost.** The last command ends by uninstalling the app.
- **It runs on any day of the week, with the device's date left alone.** Part 2 starts a workout, which needs a lifting day, so all three parts start the app with its clock moved forward by whole days to the next Monday, Wednesday or Friday, as the workout restart test does; on those days it is not moved. Parts 2 and 3 use the app's own `startApp(testClock:)`. The older build has no such door, so part 1 starts it the way its `main()` does, with the clock put in beside the store (`startOlderAppOnLiftingDay` in `upgrade_support.dart`).

It passed on 2026-11-20 on `FS_S1_Restart_API_36` (Android 16, API 36), a Friday. The database file was copied off the emulator before and after: `user_version` 2 with two journal entries and one completed day, then 3 with the same rows and the workout tables and indexes. It has not run on a phone or on iOS, and no CI lane runs it. Until 2026-11-22 it used the phone's own clock and failed on a day with no workout; on that day, a Sunday, it failed so once more and then passed with its own clock moved to Monday, the emulator's date untouched.

## The upgrade from the S3 build

One more file proves the step from schema version 3 to version 4 on a device: this build installed over the build before a session kept its superset mark, with a workout in progress.

```sh
# in a checkout of the S3 build (main at pull request #85)
flutter test integration_test/workout_restart_1_start_test.dart -d <device id> --no-uninstall
# in this checkout
flutter test integration_test/upgrade_from_s3_after_install_test.dart -d <device id>
```

The first is the workout restart test's first half as the S3 build has it: it starts today's workout and logs two sets. The second starts this build on the same file: the workout is still there with its two sets, its sixth and seventh exercises are not drawn as a group (the update gives a session no mark it was not started with), and it can be logged and finished. Both move their clock to the next lifting day. Start with the app not installed; it ends by uninstalling the app.

## The rest alert test

One file proves on a device that the phone alerts him when a rest is over: the phone's own prompt at the first rest, one alarm held by the system, the notification posted while the app is in the background and the screen is off, and the alert taken back by Reset and by Pause. It also checks what the page says about alerts on time: on Android 14 and later a newly installed app may not set exact alarms, so the page must show the line "Rest alerts can come late while the phone is locked..." and the button "Alarms & reminders" under it.

```sh
flutter test integration_test/rest_alert_test.dart -d <device id>
```

**It needs a hand from outside the app, twice.** A test cannot answer the phone's prompt, press Home or lock the screen. Run these from a second terminal when the test prints the line named:

```sh
# "DEVICE TEST: answer the phone's prompt (Allow)": tap Allow on the emulator's screen.
# Without a hand on the screen: find the button, then tap its middle.
adb -s <device id> shell uiautomator dump /sdcard/ui.xml
adb -s <device id> exec-out cat /sdcard/ui.xml        # look for text="Allow" and its bounds
adb -s <device id> shell input tap <x> <y>

# "DEVICE TEST: rest alert set ... until <time>": leave the app and lock the screen.
adb -s <device id> shell dumpsys alarm                # one alarm for com.forgedandsent.forged_and_sent
adb -s <device id> shell input keyevent KEYCODE_HOME
adb -s <device id> shell input keyevent KEYCODE_SLEEP

# After the rest's end: the phone's own record. This, not the test, is the
# proof that the alert was posted, and when.
adb -s <device id> shell dumpsys notification --noredact
adb -s <device id> logcat -b events -d | grep -E "notification_enqueue|notification_alert"

# After <time>: wake, unlock and bring the app back. The test carries on.
adb -s <device id> shell input keyevent KEYCODE_WAKEUP
adb -s <device id> shell wm dismiss-keyguard
adb -s <device id> shell monkey -p com.forgedandsent.forged_and_sent -c android.intent.category.LAUNCHER 1
```

**A third hand, only when the test is built to press the button** (the comment on `onTimeMode` in the test file says how). The test then presses "Alarms & reminders" on the page, the phone's own setting for this app opens, and the test waits up to 40 seconds for it to be switched on:

```sh
# "DEVICE TEST: the phone's Alarms & reminders setting is open": switch it on and go back.
adb -s <device id> shell dumpsys activity activities | grep ResumedActivity   # com.android.settings
adb -s <device id> shell uiautomator dump /sdcard/ui.xml
adb -s <device id> exec-out cat /sdcard/ui.xml        # look for text="Allow setting alarms and reminders"
adb -s <device id> shell input tap <x> <y>
adb -s <device id> shell cmd appops get com.forgedandsent.forged_and_sent SCHEDULE_EXACT_ALARM   # SCHEDULE_EXACT_ALARM: allow
adb -s <device id> shell input keyevent KEYCODE_BACK
adb -s <device id> shell dumpsys alarm                # the app's alarm now has window=0
```

Uninstalling the app takes the grant away again.

Its rules:

- **Answer the prompt within 20 seconds.** The rest is running while the prompt is open, and the test stops if less than 25 seconds of it are left to leave the app and lock the phone in.
- **Start with the app not installed.** It must be the first rest ever started on that install, because that is when the phone asks. The test says so and stops if notifications are already allowed.
- **Run it only on an emulator or simulator, or on a device whose app data may be lost.** It ends by uninstalling the app.
- **The clock.** Like the workout restart test it moves the app's clock to the next lifting day. The phone's alarm is set by the phone's clock, so the app tells the keeper how far apart the two are (`restAlertClockAheadProvider`, set only when `startApp` is given a clock). In the app as the phone starts it there is nothing to tell.
- **What it does not prove.** The rest in this test is one minute, and for about that long after he leaves the app its process still runs and gives the alert itself, two seconds after zero. After about a minute in the background Android freezes the process, and only the phone's own alarm is left: an inexact one, which can be late, unless "Alarms & reminders" is switched on, and then an exact one. To see that alarm deliver the alert, build the test as an app and start it from the launcher, with no test host attached. Either kill the process, as below, or give the test a rest long enough for Android to freeze it, three minutes for example: the comment on `restSeconds` in the test file says how.

  ```sh
  flutter build apk --debug -t integration_test/rest_alert_test.dart
  adb -s <device id> install build/app/outputs/flutter-apk/app-debug.apk
  adb -s <device id> shell monkey -p com.forgedandsent.forged_and_sent -c android.intent.category.LAUNCHER 1
  # tap Allow, press Home and lock as above, then:
  adb -s <device id> shell am kill com.forgedandsent.forged_and_sent
  # read the same records after the rest's end, then:
  adb -s <device id> uninstall com.forgedandsent.forged_and_sent
  ```

  `flutter test` cannot do this itself: when the app's process dies it force-stops the app, and a force-stop removes the app's alarms. What was measured this way on 2026-11-28 and 2026-11-29, with the setting off and on, is in the [feature contract](../docs/features/workout-logging/feature.md), in the section on the alert.
- **Not run on iOS.** The steps above are for Android. Nothing here has been run on a simulator or an iPhone.

## Where each of P07's acceptance items is tested

| # | Acceptance item | Test |
|---|---|---|
| 1 | Kill mid-set and relaunch: every entered set present and the clock correct | On a real SQLite file: `test/features/workout/drift_workout_repository_test.dart`, "kill mid-set and relaunch: every entered set is there and the clock is right (P07 acceptance 1)". On the screen: `test/features/workout/workout_page_test.dart`, group "kill mid-set and relaunch (P07 acceptance 1, on the screen)". On the emulator: item 5 |
| 2 | Finish twice: one completion | `test/features/workout/workout_repository_contract.dart`, "twice records one completion (P07 acceptance 2)", run against both stores by `drift_workout_repository_test.dart` and `memory_workout_repository_test.dart`. On the screen: `workout_page_test.dart`, "twice records one completion (P07 acceptance 2)" |
| 3 | A session started at 23:50 can be finished at 00:10 | `workout_repository_contract.dart`, "a session started at 23:50 can be finished at 00:10, and it belongs to the day it started on (P07 acceptance 3)", against both stores. On the screen: `workout_page_test.dart`, group "a session started at 23:50 can be finished at 00:10 (P07 acceptance 3, review finding U2)" |
| 4 | Changing the plan afterwards does not alter the finished session | `workout_repository_contract.dart`, "changing the plan afterwards does not alter the finished session (P07 acceptance 4)", against both stores. On the screen: `workout_page_test.dart`, group "changing the plan afterwards (P07 acceptance 4)" |
| 5 | One integration test on the Android emulator: start, two sets, kill, relaunch, finish | `integration_test/workout_restart_1_start_test.dart`, then `integration_test/workout_restart_2_finish_test.dart` |
