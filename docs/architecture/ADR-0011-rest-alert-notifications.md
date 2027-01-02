# ADR-0011: The rest timer's alert: the notification boundary, two permissions, and exact alarms

- Status: **Proposed.** The decisions recorded here are the maintainer's, of 2026-11-28 and 2026-11-29. This record of them was drafted by an AI agent in the pull request that builds them ([#106](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/106)) and is the maintainer's to accept. **Implemented on Android; the iOS side is written and has never been run.**
- Date: 2026-11-29
- Decision owner: project maintainer
- Number: ADR-0010 is kept for prompt P13 (agents merging after review), so this is ADR-0011.

## Context

The workout page has a rest timer for each exercise. Until now it only counted down on the page: a man who locked his phone or opened another app between sets was not told when his rest was over. The maintainer decided on 2026-11-28 that the rest timer alerts at zero, also when the phone is locked or the app is in the background, with a scheduled local notification, and accepted one notification permission and one new dependency for it. This is the app's first use of a phone capability that needs his consent, and its first plugin with native code besides the database.

Three things about Android shaped the rest:

- An app in the background does not keep running. On the emulator (Android 16) the system froze the app's process about 70 seconds after he left it. From then on, only an alarm the system itself holds can alert him.
- Without leave to set exact alarms, an alarm is inexact: Android's guide says it "never goes off before the supplied trigger time" and that "the system invokes the alarm within one hour of the supplied trigger time". Measured here, an alert for a rest of three minutes came from 41 seconds to 2 minutes 14 seconds after zero.
- Leave to set exact alarms is one of two permissions, and both come with conditions (below).

The feature contract is [FNS-004](../features/workout-logging/feature.md), in its section on the alert. Platform evidence is in [FLUTTER-PLATFORMS.md](../knowledge/FLUTTER-PLATFORMS.md).

## Decision

### 1. Notifications sit behind a capability interface

`RestAlerts` (`mobile/lib/src/alerts/rest_alerts.dart`) is the only thing the rest of the app knows about the phone's alerts for a rest (the devotional and open workout reminders have their own interfaces in sections 5 and 6). One adapter, `local_notification_rest_alerts.dart`, implements it with the package `flutter_local_notifications` (pinned at 22.3.3; `timezone` 0.11.2 is named beside it because the scheduling call takes a date of its type). The web preview and every other platform get `UnsupportedRestAlerts`, which reports "not supported" and does nothing.

- No file outside `mobile/lib/src/alerts/` imports the package or `timezone`, and only the file that picks the adapters on a phone imports them. A test (`rest_alerts_import_test.dart`) fails otherwise.
- Screens and view models never see the package. `RestAlertKeeper` (`features/workout/application/`) is plain Dart on the interface; tests give it a fake phone.
- The interface has no parameter for text. An alert takes a number (worked out from the exercise's id) and moments, so nothing about a workout, a weight, reps, his body or his journal can be put into one. The adapter's one fixed line is "Rest is over".
- The package can be replaced by rewriting the one adapter. That is why [ADR-0005](ADR-0005-flutter-client-stack.md), which decides the client stack, does not name it.

### 2. One source for the time, and one alert for one rest

- The alert's moment is the stored instant the timer on the page already counts down to. The keeper reads the running rests from the store and brings the phone in line with them; it keeps no clock and no record of its own across a relaunch.
- Every alert carries the stored end of the rest it is for: on Android as the notification's tag, on both platforms in its payload. It is a whole number (microseconds since 1970) and nothing else. On Android a notification is known by its tag and its number together, so the same alert given twice, once by the phone's alarm and once by the app, is one notification, and the second is not heard; and the alert of a new rest is heard although the alert of an earlier rest of the same exercise is still on the screen.
- Setting an alert that already waits replaces it in one step. Nothing is taken back first, so a call that fails, or an app that dies half way, cannot lose an alarm that was good.

### 3. The notification permission

- Android 13 and later: `POST_NOTIFICATIONS`, which the plugin's own manifest adds to the built app. iOS: leave to show alerts and play sounds; no badge is asked for.
- It is asked for by the phone's own prompt **when he first starts a rest timer**, once that timer is stored. Never at app launch, when the workout page opens or when a workout starts.
- **Once.** That he was asked is stored before the prompt is shown. If he says no, nothing is scheduled, the timer works on the page as before, and the app never asks again. One quiet line at the top of the workout page says alerts are off and that the phone's settings turn them on.
- The plugin's manifest also adds `VIBRATE`, which Android grants at install with no prompt. The maintainer accepted it on 2026-11-29.

### 4. Exact alarms: `SCHEDULE_EXACT_ALARM`, granted by him, and not `USE_EXACT_ALARM`

The maintainer's decision of 2026-11-29: the app declares `SCHEDULE_EXACT_ALARM`, offers a way from the workout page to the phone's "Alarms & reminders" setting, and without the grant behaves as before.

- **What the permission is.** Android's guide: "Unlike `USE_EXACT_ALARM`, the `SCHEDULE_EXACT_ALARM` permission must be granted by the user. Both the user and the system can revoke the `SCHEDULE_EXACT_ALARM` permission." And: "The `SCHEDULE_EXACT_ALARM` permission is not pre-granted to fresh installs of apps targeting Android 13 (API level 33) and higher." So on Android 14 and later a newly installed copy of this app may not set exact alarms until he switches "Allow setting alarms and reminders" on for it. Android 12 and 13 grant it at install; Android 11 and earlier need no permission.
- **With the grant** the adapter sets the alert as an exact alarm that also fires while the phone is idle (`setExactAndAllowWhileIdle`).
- **Without the grant** nothing else changes: the alert is an inexact alarm (`setAndAllowWhileIdle`), the app itself gives the alert two seconds after zero while its process runs, and when the phone has been locked for more than about a minute the alert may come late.
- **The app never asks for it.** While a workout is in progress and alerts are allowed but not on time, the workout page says so in one quiet line, "Rest alerts can come late while the phone is locked. To be alerted on time, allow alarms and reminders for this app.", with a small button, "Alarms & reminders", under it. The button opens the phone's own setting for this app (`ACTION_REQUEST_SCHEDULE_EXACT_ALARM`). Nothing else opens it. When he comes back with it switched on, the waiting alert is set again as an exact one and the line and the button go.
- **Revoked later.** Android's guide: "When the `SCHEDULE_EXACT_ALARM` permission is revoked for your app, your app stops, and all future exact alarms are canceled." The app sets its alerts again, inexact, the next time it is opened, and the line is back.
- **Why not `USE_EXACT_ALARM`.** It needs no grant and he cannot revoke it. Android's guide lists it as "Granted automatically", "Limited use cases", and subject to Google Play policy. Android's reference says it "is only intended for use by apps that rely on exact alarms for their core functionality", and that "You should continue using SCHEDULE_EXACT_ALARM if your app needs exact alarms for a secondary feature that users may or may not use within your app." Google Play's policy page lists as acceptable "The app is an alarm or timer app." and "The app is a calendar app that shows event notifications.", says apps that ask for it "are subject to review", and that those that do not meet the criteria "will be disallowed from publishing on Google Play". A devotional workout app with a rest timer in it is not plainly a "timer app". `SCHEDULE_EXACT_ALARM` is the permission Android names for "secondary features (which should still be user facing)". (Android's guide and reference, and Google Play's page support.google.com/googleplay/android-developer/answer/9888170, read on 2026-11-28 and 2026-11-29.)

### 5. What is left out on purpose

- **No boot receiver** and no `RECEIVE_BOOT_COMPLETED`. A rest lasts ten minutes at most; the app puts its alerts right when it is next opened.
- **No receiver for the broadcast Android sends when the permission is granted** (`ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED`), which Android's guide recommends. The app looks again whenever he comes back to it, which is where he is after the setting. If he switches the setting on from the phone's own menus during a rest and does not return to the app, that one rest's alert stays inexact.
- **No sound or vibration of the app's own**, and no switch in the app to turn alerts off. The phone's settings do both.
- **Nothing else uses notifications by this record.** Group messages and anything sent from a server are not decided here and need their own decision. The morning devotional's reminder has one (record `2026-12-06-settings-reminders`, choice B, 2026-12-26) and comes through a capability of its own, `DevotionalReminders`; the adapters share one setup of the package, `phone_notifications.dart`. It adds no permission. All three features share the phone’s notification permission. Turning the reminder on in Settings asks for it if he has not given it, each time he turns it on; after a no there, the rest timer does not ask by itself. The rest timer still asks once at most.

### 6. One local reminder per unfinished workout

[The open workout decision](../decisions/2026-12-12-reminder-for-a-workout-left-open.md) chose B. `OpenWorkoutReminders` uses the existing phone setup and a separate range of notification numbers from the devotional and rest alerts. The adapter supplies a single fixed line, “A workout is still in progress”. A tap opens Train’s card, including on a cold start, only after its opaque key matches an open workout in the current store; a deferred action checks again. If a journal draft, workout edit or dialog is open, the app protects that work and provides an “Open Train” action for afterwards. The reminder carries an opaque alarm key derived from the local owner and session. The app sends no workout details, text, account identifiers or links to the lock screen.

- An affirmative result from the first rest alert permission request records eligibility in local settings. If the phone already allows notifications at the first rest, there is no request and therefore no open workout reminder. This includes phones where permission is on by default. Scheduling requires that record, current notification permission and enabled rest and workout reminder channels where the phone exposes them. Generic permission grants, shared prompt flags, stored timers and ambiguous legacy eligibility values cannot establish eligibility. The workout reminder never asks for permission or an exact alarm.
- **Permission evidence limitation:** the existing phone API reports the permission state after a request, not whether a prompt was shown. A change to app-wide permission between the preceding check and the request could therefore make a positive result ambiguous; older Android versions may not show a prompt. This path remains unverified on devices and cannot prove explicit consent in that race. A stronger platform boundary is needed to settle it.
- Starting a workout without logging activity schedules nothing. The phone holds one pending alarm per open workout, scheduled two hours after the latest committed change. This branch can schedule another after delivery if he resumes logging. Whether to allow that is [open](../decisions/2027-01-02-open-workout-after-delivery.md). Delivery can be late. A failed write leaves the deadline alone. Finish, Finish now and Discard cancel the corresponding reminder after the transaction succeeds.
- On launch and resume, the app checks pending and delivered reminders against open sessions for the current owner. It removes obsolete reminders without recreating alarms the phone has dropped. There is no new receiver, dependency, server message, database column or table for alarms.
- Desktop and web use the unsupported adapter. Actual delivery after process death and device restart remains **NOT VERIFIED** on both phone platforms.

The devotional reminder works from a rolling schedule of local calendar dates and their UTC times. It can keep a late alarm at its original instant when a time-zone change leaves it on the same local date. An observed delivery is kept in local settings and survives later channel muting or confirmation of the same time. See the [Settings contract](../features/settings/requirements.md#the-morning-devotionals-reminder).

## What was measured

On the emulator `FS_S1_Restart_API_36` (Android 16, API 36), from the system's own log of posted notifications. Each time the app was sent to the background and the screen locked straight after the rest was started; Android froze the app's process about 70 seconds later. The whole table, with the times, is in the [feature contract](../features/workout-logging/feature.md).

| Case | Rest | After zero |
|---|---|---|
| The app open, or left less than about a minute before zero (the app gives the alert itself) | 60 s | 2.1 to 2.2 s, on both days |
| Phone locked, no exact-alarm permission in the manifest, 2026-11-28 | 180 s | 41.2 s, and on a second run 133.8 s |
| The same with the app's process killed, 2026-11-28 | 60 s | 44.9 s and 43.3 s |
| Phone locked, `SCHEDULE_EXACT_ALARM` declared and **not granted** (as installed), 2026-11-29 | 180 s | **132.5 s** |
| Phone locked, `SCHEDULE_EXACT_ALARM` **granted** in the phone's setting, which the app's own button opened, 2026-11-29 | 180 s | **1.0 s** |

On 2026-11-29 the system's records were: as installed, `cmd appops get ... SCHEDULE_EXACT_ALARM` reported no grant and the alarm had `window=+2m12s289ms`; after the switch, `SCHEDULE_EXACT_ALARM: allow` and the alarm had `window=0 exactAllowReason=permission`. Up to one second of the "after zero" is the app's own: the alarm is set for the next whole second, never before the timer reads zero.

## Alternatives considered

- **No exact-alarm permission** (the pull request as first opened). The alert came up to three quarters of the rest late when the phone was locked, which is the ordinary case. The maintainer rejected it on 2026-11-29.
- **`USE_EXACT_ALARM`.** No trip to the settings for him, and Google Play's review for the app. Rejected: section 4.
- **A foreground service that keeps the app awake during a rest.** It needs its own permission and a notification that stays up for the whole rest, and Android's alarm guide does not offer it for this purpose. Not built or measured.
- **Asking for the notification permission at first launch.** Rejected by the maintainer's decision of 2026-11-28: he is asked when he first has a use for it.
- **Naming the package in ADR-0005.** Not done: section 1.

## Consequences

- The built Android app declares three permissions for this feature: `POST_NOTIFICATIONS` and `VIBRATE` from the plugin, `SCHEDULE_EXACT_ALARM` from the app's own manifest. The Play listing has to answer for the first and the third.
- On Android 14 and later a man gets alerts on time only after one trip to the phone's settings, which the app offers and never forces. Until then his alerts can be late, and the page tells him so for as long as that is true.
- Host files carry the feature: the plugin's alarm receiver and the permission line in `AndroidManifest.xml`, core library desugaring in `android/app/build.gradle.kts`, and the notification delegate in `ios/Runner/AppDelegate.swift`.
- A second feature that wants notifications must come through a capability interface of its own or widen this one by a decision, and must not pass text through `RestAlerts`.

## Not verified

- **iOS, all of it:** the alert, the prompt, the lock screen, the app open. iOS has no tags, so there the app giving an alert at the moment iOS gives it could be heard twice. CI's `ios-simulator` job proves only that the app builds.
- A physical Android phone, any Android version other than 16, and any maker's battery manager.
- Android 12 and 13, where the permission is granted at install, and Android 11 and earlier, where none is needed: read from Android's documentation, not run.
- The sound and the vibration themselves; Doze after the phone has lain still for a long time; battery saver.
- What Google Play asks of an app that declares `SCHEDULE_EXACT_ALARM`. No declaration form for it was found; none was submitted.
