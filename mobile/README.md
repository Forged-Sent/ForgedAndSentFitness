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

## The added-exercise restart test

Two files prove that an exercise he added during a workout survives the app being killed. They are run like the workout restart test, with the same clock, and start with the app not installed.

```sh
flutter test integration_test/workout_exercise_restart_1_add_test.dart -d <device id> --no-uninstall
flutter test integration_test/workout_exercise_restart_2_verify_test.dart -d <device id>
```

The first starts today's workout, adds two exercises from the library, logs a set of the second and removes the first, which is empty, and checks the database file. The second starts a new process, expects the second exercise in its place, marked "Added by you", with the set he logged and no "Remove exercise", clears the set, removes the exercise and checks the file again. It uninstalls the app.

The library add and remove path in a planned workout passed on an earlier build on 2026-12-15 on `FS_S1_Restart_API_36`, with the clock moved to Wednesday. Device restart for personal workouts and typed exercises is **NOT VERIFIED**.

## The reorder restart test

Two files prove that a new order of a workout's exercises survives the app being killed (record `2026-12-05-reorder-exercises`, choice A). They are run like the workout restart test, with the same clock, and start with the app not installed. The second also runs at 3.12 times the text size: set the phone's text size before the first.

```sh
flutter test integration_test/workout_reorder_restart_1_move_test.dart -d <device id> --no-uninstall
flutter test integration_test/workout_reorder_restart_2_verify_test.dart -d <device id>
```

The first starts today's workout, taps "Reorder", drags the first lift down one place by its handle, moves the superset up one place with the action a screen reader offers ("Move up"), checks the database file, checks that the plan is unchanged, and taps "Done". The second starts a new process, expects the exercises in that order in the file and on the page, the superset still one group, and the plan unchanged. Both compare with the plan's order of the day written out in `workout_reorder_support.dart` (`planOrderByTitle`), not with one read back after the restart. It uninstalls the app. `integration_test/workout_reorder_support.dart` holds what the two share.

The pair passed on the iPhone 17 and iPhone SE (3rd generation) simulators on 2026-12-15. Neither a simulator nor an emulator is a phone.

## The traded-days restart test

Two files prove that two days he traded on Train stay traded after the app is killed. They are run like the workout restart test, with the same clock, and start with the app not installed.

```sh
flutter test integration_test/train_trade_restart_1_trade_test.dart -d <device id> --no-uninstall
flutter test integration_test/train_trade_restart_2_verify_test.dart -d <device id>
```

The first trades today's workout with tomorrow's session. The second starts a new process, expects the week as he traded it, taps "Reset week" and expects the plan's week. It uninstalls the app.

Both passed on 2026-12-26 on an Android emulator (API 36). Not run on an iPhone simulator or on a phone.

## The upgrade test

Three files test that this build can be installed over an older one with nothing lost: part 1 runs on the older build, parts 2 and 3 on this one, which brings the file to its version, 6 (the workout tables, the superset mark a session keeps, each event's chain length for rule R2, and the send states sync needs). It was written for a file at schema version 2 (the day's boxes and the journal); the device runs below say which older build each started from. Part 1 runs from a checkout of the older build, so it is copied there first; it uses only what both builds have.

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

It passed on 2026-11-20 on `FS_S1_Restart_API_36` (Android 16, API 36), a Friday. The database file was copied off the emulator before and after: `user_version` 2 with two journal entries and one completed day, then 3 with the same rows and the workout tables and indexes. It passed again on 2026-12-11 on the same emulator, from version 4 to 5: part 1 on main's build (schema 4), parts 2 and 3 on this build. The database file copied off the emulator read `user_version` 4 with two journal entries after part 1, and 5 with the same two entries after part 2. The same day, from version 4 to 6 with this slice's build as parts 2 and 3: passed, `user_version` 4 then 6 with the same two journal entries. The step from version 2 straight to 5 or 6 has not been run on a device (NOT VERIFIED). It has not run on a phone or on iOS, and no CI lane runs it. Until 2026-11-22 it used the phone's own clock and failed on a day with no workout; on that day, a Sunday, it failed so once more and then passed with its own clock moved to Monday, the emulator's date untouched.

## The upgrade from the S3 build

One more file tests the upgrade from schema version 3 on a device: this build installed over the build before a session kept its superset mark, with a workout in progress. The file goes from 3 through 4, which adds the superset mark, to this build's version, 5.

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

## The device tests that walk the built screens

Added on 2026-12-09, to see the screens of S0 to S3 do on a device what their contracts say. Seven of the sets below kill the app and start it again, to see that what should be kept is kept: the preview switch, an Amen undone, a day and a workout left for the next days, a finished workout a week later and two days later, and a running rest. Each starts the real app with the database file in the app's own folder; `storage_failure_test.dart` first puts a file there that is not a database. `integration_test/device_walk_support.dart` says how they are run; the comment at the top of each file says what it does.

**Where every device test starts the app** (since 2026-12-09). In one of three functions: `launchApp` in `restart_support.dart`, which `startApp` there and `startAppOn` in `device_walk_support.dart` call; `startAppOnLiftingDay` in `workout_restart_support.dart`; and, for the older build of the upgrade test, `startOlderAppOnLiftingDay` in `upgrade_support.dart`. Whatever every device test must do before the app starts is written once in each of those three. The host test `test/device_walk/app_start_test.dart` fails if a file under `integration_test/` starts the app anywhere else, or if one of the three starts it twice or outside its function. It reads the files as text and is not a parser: a launcher added under `lib/` and imported by a device test, or a start held in a variable and called twice, would get past it.

| What it shows | Files, in order | How |
|---|---|---|
| The shell: the app opens on Today; the six tabs each open their page; Today, Train and Walk keep the pages under them while he is on another tab, and a tap on the tab he is on returns it to its first page; the profile button opens Settings and the pen a new, empty entry; light and dark follow the phone | `shell_tabs_test.dart` | One process, the app's clock on a lifting day. Needs the phone's appearance switched from outside the app, twice |
| Settings: no point value until he turns the preview switch on, and the switch is kept (Q5); the way into the journal, the scripture credits, the build status page | `settings_restart_1_switch_test.dart`, `settings_restart_2_verify_test.dart` | Two processes |
| The reading: BSB first, the ESV with Crossway's notice (Q7); Amen, then Undo, and the undo is kept; the streak line and the ring follow | `devotional_undo_restart_1_undo_test.dart`, `devotional_undo_restart_2_verify_test.dart` | Two processes, one local day |
| The day after: a new, unchecked day with its own date (Q9); the streak goes on (Q6); "Not now" on the workout prayer starts nothing (Q11); yesterday's unfinished workout has its card on Train, shows the time since its Amen, can still be logged and finished, and checks its own day's box (U2). Then the rest day: the Workout box reads "Rest day", is not a to-do and is left out of the ring, and Train offers no session | `next_day_restart_1_first_day_test.dart`, `next_day_restart_2_day_after_test.dart`, `next_day_restart_3_rest_day_test.dart` | Three processes: the app's clock on a lifting day, the day after, and that week's Sunday |
| A lift swapped for this workout: "Alt" on the first lift, the first alternate picked, a set logged; after the app was stopped it is still there, and the plan holds its own lift for this day and the next week | `workout_swap_restart_1_swap_test.dart`, `workout_swap_restart_2_verify_test.dart` | Two processes. Added on 2026-12-15, after the runs of 2026-12-09 named below |
| Ending a workout left open, from Train (record `2026-12-05-workout-never-finished`, choice A): the day after a workout was started and the app killed, "Discard" on the "Workout in progress" card asks first, "Keep it" keeps it, and "Discard" deletes it with its set, checks nothing, and the card is gone; "Finish now" opens that day's workout, which asks about the blank sets, and "Finish anyway" locks it with the box of the day it was started checked, not today's, and the card gone | `workout_discard_restart_1_start_test.dart`, `workout_discard_restart_2_discard_test.dart`; `workout_finish_now_restart_1_start_test.dart`, `workout_finish_now_restart_2_finish_test.dart` | Two pairs of two processes: the app's clock on a lifting day, then the day after. Added on 2026-12-13 and not run yet: not among the files said below to have passed |
| The optional fourth day while it is off (record `2026-12-05-rest-day-activity`, A): Train's card still says "Rest day", and its small button "Do the optional workout" opens the day's workout, whose start is a small button too, through the prayer; he logs one set and finishes it, and Today's Workout box reads "Rest day", is not checked and is not counted before, during and after, and again after a kill and reopen, where the set is still stored and shown in the locked summary | `rest_day_workout_restart_1_friday_test.dart`, `rest_day_workout_restart_2_saturday_test.dart`, `rest_day_workout_restart_3_reopen_test.dart` | Three processes: the app's clock on the coming Friday, where Train stores his plan, then twice on the Saturday after it. Added on 2026-12-13 and **not run yet** |
| A week later: last time's values stand beside the same sets of the same lift, and nothing beside a set he left empty (U3); Train shows the new week's seven rows in order, Monday to Sunday | `last_time_restart_1_this_week_test.dart`, `last_time_restart_2_next_week_test.dart` | Two processes, the app's clock seven days apart |
| Last time is found by the movement, not by its place (U3): a lift that stands at another place in the list than on the day he last did it shows its own weight and reps from that day, and a lift he did not do then shows none, also where another lift stood at its place. Lifts counted in reps only: the page shows no last time beside a set counted in seconds | `last_time_moved_restart_1_wednesday_test.dart`, `last_time_moved_restart_2_later_friday_test.dart` | Two processes, the app's clock on the first Wednesday of the program and on a Friday 58 days later, the nearest pair of training days on which a reps lift changes its place |
| The check before finishing: reps with no weight must be fixed, a weight with no reps is listed and left out (decision 6); the locked summary; Train and Today show the day done | `workout_finish_check_test.dart` | One process |
| "Write about this workout" on a finished workout's summary (record `2026-12-06-journal-write-about-a-workout`, choice A): a new private entry whose question names the workout, saved in the journal, with the workout as it was. Added on 2026-12-26, after the runs of 2026-12-09 below, and not run on iOS | `workout_write_about_test.dart` | One process |
| The rest timer against the phone's own clock: 15 seconds more and less, Start, Pause, Resume, Reset, the lower limit, "GO" at zero | `workout_rest_timer_test.dart` | One process. The phone's prompt about notifications opens at the first rest; the test needs no answer |
| A database file that cannot be read: the app opens on the build status page, says nothing is saved, Today works and says the same, and the file is left as it was | `storage_failure_test.dart` | One process |
| Every built screen, at the phone's text size: it opens, and the audit's checks find no layout error, no text cut off or off the side of the screen, and no control without a label, tooltip or hint among the nodes of the tree a screen reader reads | `screens_audit_test.dart` | One process, run once for each text size set on the phone |
| Midnight with the reading open: the page changes by itself to the new day's reading, from the top, with Amen locked again and the line that says why; nothing is saved for either day (Q9) | `midnight_reading_test.dart` | One process, the app's clock started 50 seconds before midnight |
| Midnight between opening a workout and Amen: nothing is started, and the page says it is a new day | `midnight_workout_test.dart` | One process, the app's clock started 45 seconds before midnight on a lifting day |
| A rest that is running when the app is killed is still running after a relaunch, and counts down to the very moment the first process stored; the file still says he was asked about notifications, and the page says "Rest alerts are off" exactly when the phone does not allow them (the test cannot see the phone's prompt, so it does not prove none is shown); the upper limit of ten minutes | `rest_restart_1_start_test.dart`, `rest_restart_2_verify_test.dart` | Two processes, the second while more than 20 seconds of the ten minutes are left; it stops and says so otherwise |
| "Write it down" with the phone's keyboard open: "Save to my journal" stays on the page under the box, and a long entry keeps the line being typed in view | `keyboard_journal_test.dart` | One process. Needs the phone's software keyboard |
| A set's box at the foot of the page, with the phone's keyboard open: it is brought into view above the keyboard and takes what he types | `keyboard_workout_test.dart` | One process. Needs the phone's software keyboard |

```sh
# Start each set with the app not installed. The last file of a set uninstalls it.
flutter test integration_test/settings_restart_1_switch_test.dart -d <device id> --no-uninstall
flutter test integration_test/settings_restart_2_verify_test.dart -d <device id>
# The other pairs are run the same way; the single files with no flag.
```

- **Run them only on a simulator or an emulator, or on a device whose app data may be lost.** `storage_failure_test.dart` puts a file that is not a database where the app keeps its own, and stops if a database file is already there.
- **The clock.** The tests that need a lifting day, the day after one or the same day a week later start the app with its clock moved forward by whole days (`LaterDayClock`), as the workout restart test does. Run a pair on one real day. The two midnight tests start it a little before midnight (`BeforeMidnightClock`) and let it run, so midnight comes in real time and the app's own midnight timer fires; they can be run at any hour. A clock moved by whole days still reads the phone's clock at every look, so a single file that starts on a lifting day has to end before the phone's own midnight too, like a pair. No device's date is moved.
- **The keyboard.** The two keyboard tests need the phone's software keyboard. On an iPhone simulator it opens only while "Connect Hardware Keyboard" is off; with it on they stop and say no keyboard opened. They prove where the page puts things while the keyboard is open, not what its keys do.
- **A hand from outside the app.** `shell_tabs_test.dart` prints `DEVICE DO: appearance dark` and then `DEVICE DO: appearance light`, and waits up to 40 seconds each time for the phone to be switched: `xcrun simctl ui <device id> appearance dark` on an iPhone simulator. The audit and three others print `DEVICE SHOT: <name>` where a picture of the screen is worth taking (`xcrun simctl io <device id> screenshot <name>.png`); nothing depends on one being taken.
- **The text size is the phone's.** The audit changes nothing. On an iPhone simulator the largest size of Settings, Accessibility, Larger Text is `xcrun simctl ui <device id> content_size accessibility-extra-extra-extra-large`, and `content_size large` is the default.
- **At a larger text size a test brings what it taps or reads onto the screen.** When the phone's text is larger than the default, a page can be taller than the screen, and its list builds only what is on the screen. So a test first brings onto the screen today's row on Train, the workout's Start button, the first set's box, "Finish anyway", the locked summary, the workout's clock, the ring and the panel's lines on Today, or a journal entry, and then taps or reads it (`largerText`, `reachAtLargerText` and `bringIntoView` in `integration_test/workout_restart_support.dart`). `reachAtLargerText` waits for the page's list, drags it by at most half its window until the widget is on the screen, turning back at either end, and fails there, naming what it looked for, if the widget never comes. Where a test has moved the list and then checks that something is gone (no number box after Finish, no Start button on a started workout), it looks through the whole list (`expectNowhereOnList`). At the default size none of this does anything: each test does what it did before, and `test/device_walk/larger_text_reach_test.dart` holds the helpers to that on the host. At 3.12 times not every file gets through yet: on the iPhone SE, `last_time_restart_2_next_week_test` waits for the Start button below the screen after tapping Train's row itself, `rest_restart_2_verify_test` waits for "Rest alerts are off" below the screen, `workout_finish_check_test` looks for an RIR row before one is built, and `keyboard_journal_test` checks that the journal box and its button fit together above the keyboard, which they do not at that size (FNS-003 promises that the line he types stays in view, which is a different check).
- **What a run depends on.** The reading test checks the ESV tab for the day it runs on: on a day whose verse has ESV text bundled it sees that text and Crossway's notice, on another the line that says none is bundled; one run sees one of the two. On 2026-12-09 the verse was Luke 2:7, which has ESV text bundled, so the run saw that text and the notice. Every day of the bundled year has ESV text today, so no run reaches the other line. The rest-day test expects the streak to have ended, except when its lifting day is a Friday, where Saturday's Amen keeps it. On 2026-12-09, a Wednesday, the lifting day was that day and the streak had ended by Sunday.
- **The audit can fail.** `test/device_walk/screen_audit_test.dart` is a host test of the audit itself, run with the other host tests: a page with nothing wrong gives no finding, and a line cut by a line limit, words in a box too low for them, words off the side of the screen, a row that overflows, and a button or a text field with no name are each found.
- **What they do not prove.** A simulator is not a phone. The audit reads the tree VoiceOver reads; VoiceOver was not on and nobody listened. Its text checks compare the room a line was given with the room its words need; they are not a person looking. It cannot see a control that is missing from that tree altogether. No test here sees the rest alert, the notification prompt answered, a camera or a sound.

**Where they have passed.** On 2026-12-09, on one iPhone 17 simulator (iOS 27.2; Xcode 27.2, Flutter 3.47.8, a debug build) on the maintainer's Mac, at the phone's default text size: every file in the table above, and the older sets beside them, which are the devotional, journal, journal change-and-delete and workout restart sets, the added-set pair and the superset test (the last two had no iOS run before). That is 34 device test files (the pairs added to the table since, such as the swapped lift's, are not among them), 22 added that day and 12 older, each its own process, all run from branch `claude/verify-s0-s3-ios`; `~/fs-overnight/overnight-15-mac/logs/` on the maintainer's Mac holds one log for each run. The walk of every built screen made 45 looks at a screen of 402 by 874 points, and its checks found nothing. At the largest text size of Settings, Accessibility, Larger Text (3.12 times the default) the same walk got through every screen in 149 looks and found no layout error, nothing off the side and no control without a name, and **two hint texts cut short**: the hint in the box under "Write it down" ("Answer it honestly. Only you can read this." is given 183 points of height and needs 244), and "+ added" in the weight box of a bodyweight lift (70 points given, 210 needed). The contracts promise 1.3 and 2.0 times the text size; 3.12 is beyond them, so both are recorded here and nothing was changed. Not run there: the upgrade tests and `rest_alert_test.dart`. None of the tests added that day has run on Android, and nothing has run on a real iPhone. On 2026-12-11, after the change that brings things into view at larger sizes, the same 34 files passed again at the default text size, on a new iPhone 17 simulator (iOS 27.2); the logs are in `~/fs-overnight/overnight-17-mac/logs/`. On 2026-12-11, after the change that brings each of these onto the screen at larger sizes, on new simulators (iOS 27.2): every one of the 34 files passed again at the default text size on an iPhone 17; at 3.12 times 30 of the 34 passed on an iPhone SE (3rd generation) and 32 of the 34 on an iPhone 18 Pro Max, where only `workout_finish_check_test` and `keyboard_journal_test` stop. The logs are in `~/fs-overnight/overnight-21-mac/logs/` on the maintainer's Mac.

The Journal return flows also have two opt-in restart pairs. Run each pair on a fresh install, keeping the first run's data. `journal_on_this_day_restart_1_write_test.dart` and `journal_on_this_day_restart_2_year_later_test.dart` reopen on Walk with a test clock one year later. `journal_saved_card_restart_1_save_test.dart` and `journal_saved_card_restart_2_verify_test.dart` check entries created through Write another and reopened from storage. The new pairs have not been run on a device.

### What only a real phone can settle

None of this can be settled on a simulator or an emulator, so each stays not verified until someone does it by hand. A debug build is enough, and nothing leaves the phone. Each list takes about five minutes.

**The rest alert on a locked phone** (the proposed addition to the [workout contract](../docs/features/workout-logging/feature.md); never seen on iOS):

1. New install. Train, today's workout, "Pray, then train", Amen.
2. Under the first lift tap **−15** seven times, until the timer reads **0:15**, and tap **Start**.
3. The phone asks to allow notifications, now and not before. Tap **Allow**, and lock the phone at once.
4. Expect one notification on the lock screen about 15 seconds later, "Rest is over", with the phone's own sound and vibration, once.
5. Unlock and open the app: the timer reads **GO**, and no second alert comes.
6. **Reset**, **Start**, and stay in the app: one banner over the app at zero.
7. **Start**, then **Pause** before zero: no alert.

**Saying no to notifications:** delete the app and install it again, start a rest and tap **Don't Allow**. The timer still counts down and reads GO, no alert comes, and the workout page says "Rest alerts are off. To be alerted when a rest is over, turn on notifications for this app in the phone's settings." Kill the app, open it and start another rest: he is not asked again. Turn the app's notifications on in the phone's Settings and come back: the line is gone.

**The keyboard, under a finger:** in the reading, tap the box under "Write it down" and type three lines: the box and "Save to my journal" stay in view above the keyboard. In a workout, tap the reps box of the last set on the screen: it is above the keyboard, not under it.

**VoiceOver, spoken:** turn VoiceOver on and swipe right through Today. Expect the date, the streak, the title, the ring's count, each box by its name with the five that are not active said as dimmed, and the six tabs each as a button with "selected" on Today. Open the reading and swipe to its end: Amen can be reached and says what it waits for.

**For the Atlas's "Verified":** an item counts only when its screen has a recorded passing run on a real Android phone and a real iPhone. The device tests above run on a phone the same way (`-d <phone id>`), on one whose app data may be lost; then prompt P16 records the run.

## Where each of P07's acceptance items is tested

| # | Acceptance item | Test |
|---|---|---|
| 1 | Kill mid-set and relaunch: every entered set present and the clock correct | On a real SQLite file: `test/features/workout/drift_workout_repository_test.dart`, "kill mid-set and relaunch: every entered set is there and the clock is right (P07 acceptance 1)". On the screen: `test/features/workout/workout_page_test.dart`, group "kill mid-set and relaunch (P07 acceptance 1, on the screen)". On the emulator: item 5 |
| 2 | Finish twice: one completion | `test/features/workout/workout_repository_contract.dart`, "twice records one completion (P07 acceptance 2)", run against both stores by `drift_workout_repository_test.dart` and `memory_workout_repository_test.dart`. On the screen: `workout_page_test.dart`, "twice records one completion (P07 acceptance 2)" |
| 3 | A session started at 23:50 can be finished at 00:10 | `workout_repository_contract.dart`, "a session started at 23:50 can be finished at 00:10, and it belongs to the day it started on (P07 acceptance 3)", against both stores. On the screen: `workout_page_test.dart`, group "a session started at 23:50 can be finished at 00:10 (P07 acceptance 3, review finding U2)" |
| 4 | Changing the plan afterwards does not alter the finished session | `workout_repository_contract.dart`, "changing the plan afterwards does not alter the finished session (P07 acceptance 4)", against both stores. On the screen: `workout_page_test.dart`, group "changing the plan afterwards (P07 acceptance 4)" |
| 5 | One integration test on the Android emulator: start, two sets, kill, relaunch, finish | `integration_test/workout_restart_1_start_test.dart`, then `integration_test/workout_restart_2_finish_test.dart` |
