---
kind: feature-spec
feature_id: FNS-004
status: approved
risk: medium
owner: maintainer
source_ref: claude/s3-workout-logging
source_sha: fa4f0d767b967f2091e77ea3e8613e0ce14c2b84
approved_by: Chad (GitHub Chadillac12), 2026-11-22, https://github.com/Forged-Sent/ForgedAndSentFitness/pull/85#issuecomment-7077562958
test_plan: plan schedule and prescription rules, workout repository rules against the Drift and in-memory stores, kill and reopen on a real SQLite file, schema migration from versions 1 and 2 to version 3, Train and workout page widget tests including the prayer gate and screen-reader labels, Finish held while a set he entered is not stored, the pause flush, the release-build clock guard, golden images at 390x844 in dark and light, one emulator run of start, two sets, kill, relaunch, finish
verified_tests: mobile/test/features/workout/workout_plan_test.dart, mobile/test/features/workout/prescription_test.dart, mobile/test/features/workout/workout_library_test.dart, mobile/test/features/workout/drift_workout_repository_test.dart, mobile/test/features/workout/memory_workout_repository_test.dart, mobile/test/features/workout/train_page_test.dart, mobile/test/features/workout/workout_page_test.dart, mobile/test/features/workout/workout_flush_test.dart, mobile/test/features/workout/workout_golden_test.dart, mobile/test/storage/migration_test.dart, mobile/test/app/start_clock_test.dart, mobile/integration_test/workout_restart_1_start_test.dart, mobile/integration_test/workout_restart_2_finish_test.dart, mobile/test/features/workout/rest_alert_keeper_test.dart, mobile/test/features/workout/rest_alert_test.dart, mobile/test/alerts/local_notification_rest_alerts_test.dart, mobile/test/alerts/rest_alerts_import_test.dart, mobile/test/features/settings/settings_repository_test.dart, mobile/test/features/workout/weight_by_equipment_test.dart, mobile/integration_test/workout_sets_restart_1_add_test.dart, mobile/integration_test/workout_sets_restart_2_verify_test.dart, mobile/integration_test/workout_superset_test.dart, mobile/integration_test/next_day_restart_1_first_day_test.dart, mobile/integration_test/next_day_restart_2_day_after_test.dart, mobile/integration_test/last_time_restart_1_this_week_test.dart, mobile/integration_test/last_time_restart_2_next_week_test.dart, mobile/integration_test/next_day_restart_3_rest_day_test.dart, mobile/integration_test/midnight_workout_test.dart, mobile/integration_test/keyboard_workout_test.dart, mobile/integration_test/rest_restart_1_start_test.dart, mobile/integration_test/rest_restart_2_verify_test.dart, mobile/integration_test/workout_finish_check_test.dart, mobile/integration_test/workout_rest_timer_test.dart, mobile/integration_test/screens_audit_test.dart, mobile/integration_test/last_time_moved_restart_1_wednesday_test.dart, mobile/integration_test/last_time_moved_restart_2_later_friday_test.dart, mobile/test/app/largest_text_sizes_test.dart, mobile/test/features/workout/exercise_order_test.dart
implementation_paths: mobile/lib/src/features/workout, mobile/lib/src/storage/app_database.dart, mobile/lib/src/storage/app_database.steps.dart, mobile/drift_schemas, mobile/lib/src/design/fs_dialog.dart, mobile/lib/src/design/fs_number_field.dart, mobile/lib/src/design/fs_chevron_row.dart, mobile/lib/src/design/fs_marks.dart, mobile/lib/src/design/fs_typography_workout.dart, mobile/lib/src/core/time_text.dart, mobile/lib/main.dart, mobile/assets/content, mobile/lib/src/alerts, seed/movements.json, mobile/lib/src/design/fs_whole_words.dart
verification: see the pull request that adds this page for the commands and their output; for each proposed addition below, the pull request that adds it; for the device tests added on 2026-12-09, `mobile/README.md` under "The device tests that walk the built screens" says what each shows and where it ran
---

# Workout logging, one program

Build step S3 of the [prototype-to-Flutter review](../../reviews/2026-11-10-prototype-to-flutter/02-BUILD-PLAN.md), built from prompt [P07](../../reviews/2026-11-10-prototype-to-flutter/prompts/P07-S3-workout-logging.md). This page was drafted by Claude. **Approved by the maintainer, Chad (GitHub `Chadillac12`), on 2026-11-22**, in [his comment on pull request #85](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/85#issuecomment-7077562958): "I approve FNS-004." The head of the branch at that moment was `681587d`. In his review of the same day he confirmed the rules taken from the prototype as built, approved the golden images, and let the workout prayer stand with no reference; each is recorded in its section below. What is listed below as not verified stays not verified; his approval is of this page as it is written.

It rests on the maintainer's decisions on the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page: Q9 (day boundary), Q10 (use before sign-in), Q11 (the workout prayer), L11 (content source), Q5 (points) and Q6 (streak); and on the design in [the architecture page](../../reviews/2026-11-10-prototype-to-flutter/07-ARCHITECTURE.md), journey J2.

## The maintainer's decisions of 2026-11-13

The maintainer decided these six points for S3 on 2026-11-13, in the session that built it. They were recorded here because, at the time, the [Decisions](../../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) page was the maintainer's to edit. A decision given after 2026-11-28 is a record under [docs/decisions/](../../decisions/README.md). The app is built to each of them.

| # | Point | The maintainer's decision | How it is built |
|---|---|---|---|
| 1 | **A new member's first week** (review finding U1) | The calendar week, as built | Week 1 is the plan week that holds his next lifting day, today included. Lifting days of that week that are already past stay unlogged |
| 2 | **Android back on the workout prayer** | The same as "Not now" | The prayer closes and nothing starts |
| 3 | **Recovery days** | They are sessions, and finishing one checks the box | A recovery day is started through the prayer like a lifting day, and finishing it checks the Workout box |
| 4 | **RPE and RIR in prescriptions** | Show the guidance | Shown as `seed/workouts.json` has them: "3 x 5 (RPE 7, rest 2 min)". The prototype strips them from its own copy and shows "3 x 5 (rest 2 min)" |
| 5 | **The start button's words** | Keep "Pray, then train" | v254's words. The prototype on `main` says "Start workout" |
| 6 | **A set with a weight and no reps** | It does not block Finish. The summary says which sets were not counted and why | True on every lift, loaded or not, and for a timed set with no seconds. He is told before he finishes; the summary has a line "Not counted: 140 lb, no reps". On a loaded lift this differs from the prototype, which holds Finish up there: see the differences below |

## User outcome

A man opens Train and sees today and this week from the Forged program. He opens today's session and taps Start. The workout prayer comes first; Amen starts the clock, and "Not now" starts nothing. He logs each set with last time's values beside it, uses the rest timer, and finishes. The workout locks into a summary, and the Workout box on Today checks itself. If the phone kills the app in the middle, what he logged is there when he opens it again, and the clock is right; the one limit, a change still on its way to the file at the instant of the kill, is stated under "What is saved, and how". Nothing leaves his phone.

## Acceptance and failure cases

**Train**

- Today's card: the date, where the day stands ("Ready to train", "Workout complete", "Rest day", "Nothing finished yet today"), and the session to open, or one line that says why there is none.
- "Your week": Monday to Sunday, each with its session or "Rest day" / "Sabbath" / "Plan starts Monday". A day with a session opens its workout page. A finished day shows a check.
- **A new member (U1, decision 1 above):** he has a session on his next lifting day at the latest, which is never more than two days away. He never waits for "next week".
- A workout begun on an earlier day and not finished has its own card at the top of Train, with the way back into it. The card stays when today's workout is started too, and when that earlier day is no longer in the week shown; with more than one such workout it is the most recent.

**The workout page**

- Before it is started: the plan's exercises and prescriptions, and the start button, "Pray, then train" (decision 5 above). Only today's session can be started. Another day's page shows its plan and says so.
- **The prayer (Q11):** the start button shows the workout prayer with **Amen** and **Not now**. Amen starts the session. Not now, and Android back (decision 2 above), close it and start nothing. A tap outside the box does nothing.
- In progress: one row per set with a box for reps (or seconds) and, where the lift takes one, a box for the weight in pounds. Last time's value for the same set stands under the set's number. A mark fills once the set is logged. An exercise with nothing to count has one "Done?" tick.
- **Last time (U3):** found by the movement, on the most recent earlier day he logged reps for it. Never by where the exercise stood in the plan. Each set keeps the position it was logged in: a set he left empty that day has nothing beside it today, and the sets after it are not moved up.
- **Rest timer:** per exercise, starting at the rest its prescription writes. Start, Pause, Resume, Reset, and 15 seconds less or more. At zero it reads "GO". The page itself makes no sound; the phone alerts him at zero with a notification if he allows it (a proposed addition, below).
- **Clock:** the time since Amen, in a bar that stays at the top.
- **Finish:** nothing is finished while a set he entered is not stored (see the failure states below). The workout is then checked as the store holds it, not as the page last drew it: a set with reps and no weight, where the lift needs one, must be fixed first; the page outlines it. Sets that will not be counted are listed, and he may finish without them: a set with nothing entered, and a set with a weight and no reps or seconds (decision 6 above). Finishing locks the workout into a summary: when it was finished, pounds moved, sets logged, and each logged set as text. A set entered halfway has a line too, which says it was not counted and what it is missing: "Not counted: 140 lb, no reps". A set left empty has no line. Nothing in a finished workout can be changed, on the screen or in the store.
- **The Workout box on Today** is checked by finishing a workout and by nothing else. A tap on it opens Train.
- **On a rest day the Workout box is not a to-do** (the maintainer, 2026-11-21). A rest day is a day his stored plan gives to rest: the weekly rest day, or the optional fourth day while it is off, the two days Train calls "Rest day". The box then reads "Rest day", is drawn faded like a box that is not active, offers no tap, shows no point value, and is announced to a screen reader as not available. It is left out of the ring, the tally and meter of "Today's boxes" and the Body line, so those count six boxes and it does not keep the day from being complete. The streak never counted it (Q6). **The days before his plan starts and after it ends follow the same rule** (the maintainer, 2026-11-21), in the words Train has for the day: the box reads "Plan starts Monday" (the weekday the plan starts on) or "Plan complete". A member who has not opened Train has no plan yet, so the box is the ordinary one for him. If the plan or the program cannot be read, the box is unchanged and Today still opens.

**What is saved, and how**

- **The session is its own record.** When Amen is tapped the session is stored with a copy of what the plan prescribed: for every exercise the movement id, the name shown and the prescription text, and one row per set. From then on it never reads the plan again, so changing the plan cannot change a session (P07 acceptance 4).
- **Every change is written at once.** Each keystroke in a set's box, each tick and each rest timer button is its own write to the database, in the order they were made. When the app is paused the page waits for the last of them. A change still waiting its turn is written also when he leaves the page first. The order is kept for the session, not for one opening of the page: if he leaves the page and opens it again while storage is slow and changes are still waiting, what he changes on the reopened page is stored after them, and Finish and the pause wait for them too (`WorkoutWrites` in `workout_view_model.dart`; four tests in `workout_flush_test.dart` that failed before it). One limit of this, accepted by the maintainer on 2026-11-22: the rest timer's last value is remembered by the page that set it, so a "+15" tapped on a reopened page while an earlier timer change is still waiting starts from what the store holds at that moment, and that one tap can be lost. There is no save button, and nothing is kept only in memory for longer than its turn takes (P07 acceptance 1). One limit, stated plainly: a change that is still waiting its turn at the instant the process is killed outright is not in the file. The device test kills the app only after it has read both sets back from the file, so it proves that what was written survives, not that nothing can be caught in that instant.
- **Time comes from stored instants.** The clock is the time since the stored start; the rest timer counts down to a stored instant. Both are right after the app was closed and opened again.
- **The day (Q9, U2):** a session belongs to the local date it was started on and keeps it. It can be logged and finished after midnight, with no time limit, and finishing checks the Workout box of the day it started on (P07 acceptance 3). One session per day.
- **From the tap on Finish the set boxes and ticks take nothing,** until Finish fails or is given up ("Go back", a set to fix), or the summary takes their place. A change made in that time would take its turn behind the finish; the store drops a change to a finished workout and says nothing, so the page would show it as entered and it would be gone. Found by the hosted review of pull request #85 after the maintainer's approval, and fixed on its own branch; four tests in `workout_page_test.dart`, three of which failed before the fix.
- **Finishing is one transaction** with the day's completion event, whose id is made when the session starts. Finishing twice records one completion (P07 acceptance 2). If the box cannot be checked the session is not finished either. A session is read in one transaction as well, so a read that overlaps a finish gives the session wholly before it or wholly after it.
- **Schema version 3** adds four tables: plans, sessions, exercises, sets. Version 2 is the journal's (build step S2). A database file of version 1 or version 2 opens in this build with every row it had.
- **Owner (Q10):** the local profile, as in S1. Each owner has his own database file.

**Nothing about the body**

The app stores and asks for nothing about his body: no body weight, measurements, injuries or readiness. The only weight it stores is the weight on the bar, or the load added to a bodyweight lift, and the box for that says not to enter body weight. So the prototype's sleep and stress questions, its after-workout questions, its injury notice, and the body weight it adds to volume for bodyweight lifts are all left out.

**The clock a test can set**

The emulator test has to run on a lifting day whatever day it really is, so `startApp` can be given a clock. **A release build cannot:** `clockForStart` throws when it is given one in release mode, the app's own `main()` passes none, and no build flag, setting, link or stored value reaches it. `mobile/test/app/start_clock_test.dart` tests all of that.

**Failure and edge states**

- **A change cannot be stored:** the page says "That did not save. Try again." The line stays until that change is stored: the same box typed in again, the same tick, a button of the same rest timer, the start or the finish. Another change being stored does not clear it. The box itself goes back to what is stored when he leaves it.
- **A set he entered is not stored when he taps Finish:** nothing is finished, and he is not asked about blank sets. Finish first waits for the changes still being written. If a set's reps or seconds, its weight or its tick could not be stored, the page goes to the top, where "That did not save. Try again." stands, and the box he was in goes back to what is stored. Finish works once each of those is stored: the same box typed in again, or the same tick. A rest timer that did not save does not hold Finish up, because where a timer stood is no part of a finished workout. Leaving the page forgets what did not save: the boxes then show what is stored, and that is what he finishes.
- **The session cannot be stored:** nothing starts; the page says the same and Start stays.
- **Finishing cannot be saved:** the workout stays open and the page says so. The same when the workout cannot be read back from the store for the check before it is locked.
- **Midnight passes between opening the page and Amen:** nothing is started; the page says "It is a new day. Open today's workout from Train." This holds whether midnight comes while the prayer is open or before he taps the start button: until 2026-12-09 the page said it only in the first case, and in the second showed "No workout was logged on this day." Found by an agent reading this page against the code, and fixed on its own branch, `claude/fix-workout-midnight`; six tests in `workout_page_test.dart`, three of which failed before the fix.
- **The plan, or today's session, cannot be loaded:** Train says so and offers "Try again", which reads all of it again.
- **Nothing can be kept (the web preview):** Train and the workout page say "Nothing you check here is saved."
- **Storage cannot be opened at start-up,** including a migration that fails: as in S1, the app opens on the status page and says nothing is saved.

**Known gaps, on the [work board](../../knowledge/WORK.md)**

- A workout that is never finished stays "in progress" on Train for good.
- The rest timer's alert comes late on Android when he left the app or locked the phone more than about a minute before zero: from 41 seconds to 2 minutes 14 seconds late, measured. That holds on Android 14 and later until he switches the phone's "Alarms & reminders" on for the app, which a button on the workout page opens; with it on, the alert came 1.0 second after zero (the proposed addition below).

**What must not change**

- Nothing is written to Firebase, and no feature code imports its SDK.
- The app computes no score and awards no points. The streak still counts devotional days (Q6).

## The workout prayer and scripture

The prayer's six lines are the prototype's `WORKOUT_PRAYER`, copied by a script into `mobile/assets/content/workout_prayer.json` and compared with `index.html` by a test. They were never typed or recalled.

The prayer carries no reference and is not set as a quotation, but it **echoes scripture closely**, which the maintainer should know before release:

- its fourth line follows **1 Corinthians 16:13-14** nearly word for word;
- its first line alludes to **1 Corinthians 6:19-20**;
- its second line alludes to **Ephesians 6:11**.

It is not counted among the bundled ESV verses (decision Q7), because it is not marked as a quotation of any translation. **The maintainer's review of 2026-11-22:** the prayer shows no reference, as built. Whether its wording follows a translation closely enough to matter for a licence is part of his "Scripture licence" row on the [work board](../../knowledge/WORK.md).

## Rules taken from the prototype

The project's rule is that product behavior is not inferred from the prototype. Every rule below is the prototype's, read from `index.html` on `main` (identical in v254 unless noted), built as it stands, and listed here for the maintainer to confirm. Six points were decided on 2026-11-13, in the table at the top. **The maintainer confirmed the rest of this table as built on 2026-11-22**, in his review of pull request #85. Two rules he wanted changed before any pilot were rows on the [work board](../../knowledge/WORK.md), not built, when he approved this page: whether a lift needs a weight was to come from a field in `seed/`, not from the movement's name; and the rest timer was to alert at zero, also when the phone is locked. Both are built now, each as a proposed addition near the end of this page that awaits his approval.

| Rule | Prototype function | How it works |
|---|---|---|
| The plan with no setup | `planDraft`, `defaultLiftDays` | Forged, Full Gym, rest on Sunday, lifting on Monday, Wednesday and Friday, no fourth day. Approved as a default for S3, which has no plan editor |
| Which plan day a date shows | `planIndex` | A plan week runs from the day after the rest day to the rest day. Its three lifting days show the week's first, third and fifth entries, the other three days the second, fourth and sixth, the rest day the seventh |
| What a day holds | `workoutFor` | Before the plan, after it, the rest day, the optional fourth day (off), or a session. Recovery days are sessions |
| Day and week labels | `rowLabel`, `drawTrain`, `drawDayWorkout` | "Plan starts Monday", "Plan complete", "Sabbath / Rest, worship, family", "Rest day / Optional day is off", else the title with "Core · 45 min" |
| Only today can be started | `drawWorkoutPageNow` | "Start workout" shows for today's session only |
| Names by equipment | `moveName` | A movement is shown by its name for the member's equipment setup |
| Sets in a prescription | `parseSets` | "3 x 5 (…)" is three rows aiming for 5; "2 x 25 sec" is timed; "1 x 5, 1 x 3, 1 x 1" is one row each; a superset line counts only its sets; anything else is one "Done?" tick. At most 12 rows |
| Rest in a prescription | `restOf`, `restBar` | "rest 2 min" is 120 seconds; a range takes its top; outside 10 seconds to 10 minutes is ignored. With none written: 60 seconds after the second exercise of a superset, else 90. The first exercise of a superset has no timer |
| Rest timer buttons | `timerStart`, `timerAdj` | 15 seconds less or more, within 15 seconds to 10 minutes; a running timer moves by as much as its full length did; "GO" at zero. One difference at the limits is listed below |
| Whether a set needs a weight | `needsWeight`, `canAddWeight` | Decided from the words in the movement's name: a loaded implement needs a weight, a known bodyweight move does not, a pull-up or dip may take added weight. Since the proposed addition "whether a set needs a weight comes from `seed/`" below, the app reads the answer from `seed/movements.json`, where every value is the one this rule gave |
| When a set is logged | `paintDone` | Reps (or seconds) over zero, and a weight where the lift needs one |
| Number limits | `numField` | Reps to 999, weight to 2,000 lb, added weight to 400 lb, one decimal place for weight |
| Last time | `liftSessions`, `lastWorking` | The most recent earlier day with reps logged for that movement; each set's value beside the same set; the last working set in one line |
| The check before finishing | `workoutFixes`, `openFixes` | Reps with no weight on a loaded lift must be fixed; sets he may finish without are listed, eight at most. What the app does with a weight and no reps is the maintainer's decision 6, and differs from the prototype as listed below |
| The Workout box | `previewWorkout`, the "auto" box | Checked by finishing; "Checks itself when you finish a workout", then "Finished in Train". What it says on a day with no workout ("Rest day", "Plan starts Monday", "Plan complete") is not from the prototype: it is the maintainer's decision of 2026-11-21 |
| The clock | `wkElapsed`, `fmtElapsed` | The time since the start: "12:34", or "1:02:03" from an hour up; "Workout time", then "Finished in" |
| The locked summary | `drawLockedSummary`, `volOf` | "Finished at 6:42 PM. Locked."; volume is weight times reps; each logged set as "5 reps × 135 lb", "8 reps (bodyweight)", "25 sec" or "Done"; a timed set with a weight typed shows it in the same form, "30 sec × 40 lb" or "25 sec (bodyweight + 10 lb)" |
| The prayer's box | `openWorkoutPrayer` | "Before you train", "Workout prayer", the six lines, Amen |

**Where the app deliberately differs from the prototype**

- **U1:** the plan starts with the week of his next lifting day, not on the first day after the next rest day.
- **U2:** a session stays open past midnight and keeps its start day. The prototype stops offering it once the day changes.
- **U3:** a session stores each exercise's movement id and prescription. The prototype stores sets by position and reads the names from whatever the plan says later.
- **Q11:** the prayer has "Not now".
- At ten minutes "+15" does nothing, and at fifteen seconds "−15" does nothing. In the prototype the full length stays at the limit too, but a running timer still moves by the 15 seconds, so a rest can run longer than ten minutes or be cut to nothing.
- **Decision 6:** a weight typed with no reps, or no seconds, does not hold Finish up on any lift. He is told before he finishes ("Some sets will not be counted", with "a weight but no reps" beside the set), and the summary says "Not counted: 140 lb, no reps". The prototype treats the two kinds of lift differently: on a loaded lift it holds Finish up ("add the reps"); on a bodyweight or timed lift it calls the set blank and lets him finish, and the weight is then shown nowhere.
- Because of that, the box that holds Finish up says "A set with reps needs its weight before you finish." The prototype's "Every set needs reps and weight before you finish" would no longer be true.
- **Decision 5:** the start button says "Pray, then train", as v254 does. The prototype on `main` says "Start workout".
- Reps are whole numbers. The prototype accepts one decimal place.
- Volume leaves out body weight, because the app stores none.
- The summary counts "sets logged" and has no PR count; PRs are a later step.
- The rest timer's page makes no sound. Since the proposed addition below, the phone alerts him at zero with a notification, also when it is locked or he is in another app. A rest is started by hand, as in the prototype: logging a set neither starts nor ends one.
- Two lines are reworded because the prototype's point at a plan form that S3 does not have: "Rest day. The optional 4th training day is off." and, once the calendar has run past the plan, "You have reached the end of this plan." The second is the maintainer's wording of 2026-11-20: the line is shown whether or not he logged anything, so it does not say he finished.
- Train's row says "In progress · Tap to continue" for a started session, and "Finished · Tap to view" for a finished one.
- Lines between exercises are solid, not dashed.

## Content (decision L11)

The app bundles the Forged program and the movement names as copies of `seed/` files, kept identical by a test. For the workout library, comparing `seed/` with the copy inside `index.html` gave:

| Content | Difference | What was done |
|---|---|---|
| Workouts | Only RPE and RIR: `seed/` has them, the copy in `index.html` has none | `seed/` kept, and the app shows them (decision 4 above) |
| Movements | The same 218 movements and videos, in a different field layout | No change |
| Themes | The copy in `index.html` has a `brief` on all 28 themes; `seed/` had none | `brief` added to `seed/workout-themes.json` by script: a field only one side has is kept |
| Program descriptions | Two lines differ. `seed/` was last changed on 2026-10-25, `index.html` on 2026-10-29 | The newer wording copied into `seed/workout-programs.json` by script |
| Meta, alternates, standards | Identical | No change |

Not done in this step: the challenge point values, which differed and are scoring content in a review-protected file that S3 does not read; and generating the prototype's embedded copy from `seed/`, which needed a tool and P07 allows none. Both were done afterwards, in [#76](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/76) (decision L11): the copy inside `index.html` is now generated from `seed/` and checked in CI.

## Proposed addition, written after the approval: add or remove a set

**This section is not part of what the maintainer approved on 2026-11-22.** It was added afterwards, with the change that builds it, at his request of 2026-11-21 and to his rules of 2026-11-22. It is **proposed** until he approves it; the rest of this page stands as approved.

**What he can do**

- **Add a set.** Under the rows of an exercise whose sets are counted there is "Add set". A tap adds one row at the end with the same target as the set before it. An exercise takes twelve rows at most, the limit a prescription already has; at twelve the button is gone. An exercise that is only marked done ("Done?") has no button.
- **Remove a set he added, while it is empty.** A row he added shows "Remove" under it for as long as nothing is entered in it. Once anything is typed in the row, reps or a weight, also a zero, the button is gone: he clears the row first. The rows after a removed row move up by one.
- **A row from the plan is never removed.** Leaving it empty already means it is not counted.
- **Nothing changes in a finished workout.** The summary has no buttons, and the store refuses both changes for a finished session. An empty row he added and left is kept as it stood, and is not counted.
- **"Last time" still lines up by position.** An added set is found the next time beside the set in the same place, once he adds a row there.

**How it is built**

- **No change to the database.** A set he adds is one more row in the session's existing set table; removing one deletes that row and renumbers the rows after it, in one transaction. The schema is still version 3.
- **Which rows are his.** A session keeps each exercise's prescription as it was when the session was started, and its rows are numbered from 0 with no gaps. The rows the prescription asks for are the plan's; a row after them is one he added (`plannedSetCount` in `prescription.dart`). Nothing new is stored to tell them apart.
- **The store decides, not the screen.** The store adds nothing past twelve rows and removes a row only if, as it holds it at that moment, the row is one he added, nothing is entered in it and the session is not finished. Both changes take their turn in the session's write queue behind what he typed before. So "Remove" tapped a moment after typing in that row removes nothing: the typing is stored first.
- **What the store cannot know, the page holds back** (added after the Codex review of this change). From the tap on "Remove" until the row is gone, the row is drawn faded and takes no tap, no keyboard and no screen-reader action: what he typed into it then would go to a set that no longer exists and be lost without a word. And "Remove" is not offered for a row with something he typed that could not be stored, nor is the removal sent if such a failure arrives after the tap: the store would see an empty row and take away the place for it. The row stays for him to type in again.
- **An id in use is not added twice.** Asking twice to add a set with the same id adds one row, in both stores. The id of a row that was removed is not remembered: the app makes a new id for every tap on "Add set" and never sends one again, so nothing asks for a removed row back. Remembering removed ids would need something new stored, and is not built.
- **While the workout is being finished, neither button takes a tap** (added when this change was brought up to `main`, which by then closed the set boxes from the tap on Finish). "Add set" and "Remove" are closed with the boxes, until Finish fails or is given up, or the summary takes their place. A row change made in that time would take its turn behind the finish; if the finish then failed, it would be stored though he was told nothing.
- **If it cannot be stored** the page says "That did not save. Try again." That does not hold Finish up, because nothing he entered is missing.

**Limits, stated plainly**

- Which rows are the plan's is read from the stored prescription text each time. If the way a prescription is read ever changes, a workout still in progress from before could be read differently. A finished workout is not affected: nothing in it can be added or removed.
- An added set does not change the prescription line shown above the rows ("3 x 5" stays "3 x 5"), the rest timer, or the summary's layout. The summary lists an added set he logged like any other.
- Nothing marks an added row as added on the screen, other than its "Remove" while it is empty.

**Tests** (each failed before the change it belongs to): twelve rules run against both stores in `workout_repository_contract.dart`; add, remove, close and reopen on a real SQLite file in `drift_workout_repository_test.dart`; fifteen widget tests in `workout_page_test.dart`, among them "Remove" tapped while typing is still on its way to the store, typing after the tap, typing that failed to be stored, both buttons tapped while Finish is being saved, and a row that keeps the keyboard when the Remove above it goes; `plannedSetCount` in `prescription_test.dart`. On the Android emulator, 2026-11-22: `integration_test/workout_sets_restart_1_add_test.dart` and `_2_verify_test.dart` (add two sets, log one, remove the empty one, kill, relaunch, find them as left, clear and remove), and the workout restart pair again on this build. Two golden images redrawn and **not approved**: `workout_live_dark.png` and `workout_live_light.png` now show a fourth, added row with its "Remove", and "Add set".

**Not verified:** a phone; iOS beyond CI's simulator build; the two new buttons with a screen reader on a device. One Codex review was run on this change (two High, one Medium), followed by one fix round; the fix round itself has not been reviewed.

## Proposed addition, written after the approval: supersets drawn as one group

**This section is not part of what the maintainer approved on 2026-11-22.** It was added afterwards, with the change that builds it, at his request of 2026-11-21 and to his rules of 2026-11-22 and 2026-11-23. It is **proposed** until he approves it.

**What he sees.** On a day with a superset, its two exercises stand in one group on the workout page: a bar down the left, the word "Superset" above them, and "A1" and "A2" before their names. It is so before the workout is started and while it is logged. The finished workout's summary is as it was.

**Where the pair comes from**

- **The program's own mark.** The day's `superset` mark in `seed/workouts.json` (for example `[5, 6]`: the sixth and seventh exercises), which the bundled copy keeps. Not the words "Superset A1" in the prescription. A mark is accepted only if it is two or more neighbouring places inside the day's exercises; anything else is read as no superset. 209 of the Forged program's 365 days carry one, always a pair.
- **Before the workout is started** the page draws from the plan's day.
- **A started session keeps its own copy of the mark** (the maintainer's decision of 2026-11-23). When Amen is tapped the mark is stored with the session, like the movements and prescriptions, and from then on the page draws the group from what the session holds. A started session never reads the program again, for this or for anything else.

**The database: schema version 4**

- One new column on the sessions table, `superset_places`: the places joined by commas (`5,6`), or empty for a session with no superset.
- **A workout already in the file is left ungrouped.** The update adds the column empty and does not fill it from the plan: a session started before version 4 was started without a mark, and is drawn with no group, also while it is still in progress.
- The step leaves the column alone if it is already there, so an update cut off before the new version number was recorded finishes on the next launch.
- The schema of version 4 is frozen in `mobile/drift_schemas/`, beside versions 1 to 3.

**No rule changes.** The rest timer rules (the first of the two has no timer, the second has one) and the summary are as before. The prescription line is shown as it is written, with its own "Superset A1:".

**Tests**

- Both stores (`workout_repository_contract.dart`): a session keeps the mark it was started with, through every later change and when finished; one started without a mark has none. On a real SQLite file: the mark survives closing and reopening.
- Migrations (`migration_test.dart`, `schema_migration_test.dart`): versions 1, 2 and 3 each migrate to exactly the frozen version 4; a version 3 workout keeps every row and gets an empty column; a version 3 file on disk opens through the app's own start-up call with its workout still his to log, ungrouped, and the next workout keeps its mark; an update to version 4 that was cut off still opens.
- The mark and the labels (`workout_library_test.dart`): every plan day's mark against `seed/workouts.json`; what counts as a mark; a session's labels come from the mark it holds; a mark that does not fit the session's exercises gives none. A guard: in the bundle the mark and the prescriptions' own words name the same places.
- The page (`workout_page_test.dart`), seven widget tests: before the start; during the workout, with the mark stored and the rest timer rules as before; a screen reader; a day with none; the summary; a session that holds no mark; a session whose mark is its own.
- Nine of these failed when the mark was not copied at the start or not stored.
- Added on 2026-11-26, after the Codex review of #94. The view model (`workout_flush_test.dart`): a started workout opens, whole and with its group, and takes a set when neither the plan nor the program can be read; before this the page asked the program for the day first, and a workout already stored did not open if that failed. The page: the first exercise of a superset has no timer anywhere in its card, on screen or not; a day with no superset shows no group at any place from the top of the page to its foot, before the start and while it is logged.
- Golden images, all **not approved**: two new, `workout_superset_dark.png` and `workout_superset_light.png`; four redrawn because the group is in view, `workout_before_` and `workout_prayer_`, dark and light.
- On the Android emulator, 2026-11-23: `integration_test/workout_superset_test.dart`; the three-part upgrade test, which now also checks that the workout the new build starts keeps its mark and shows its group, on a file that went from version 2 to version 4; and `integration_test/upgrade_from_s3_after_install_test.dart`, this build installed over the S3 build with a workout in progress: version 3 to version 4, the workout kept, drawn with no group, and finished.

**Not verified:** a phone; iOS beyond CI's simulator build; the group with a screen reader on a device. The other three programs are not bundled; their marks are the same shape in `seed/` (always a pair), but no test here reads them. Two Codex reviews were run on this change, each followed by one fix round; the last fix round has not been reviewed.

## Proposed addition, written after the approval: the rest timer alerts at zero

**This section is not part of what the maintainer approved on 2026-11-22.** It was added afterwards, with the change that builds it, to two decisions of his. On 2026-11-28: the rest timer alerts at zero, also when the phone is locked or the app is in the background, with a scheduled local notification; one notification permission and one new dependency are accepted for it; the pull request proposes the package and his merge decides it. On 2026-11-29, after the first measurements: the app declares `SCHEDULE_EXACT_ALARM`, with a way from the workout page to the phone's "Alarms & reminders" setting, and without the grant behaves as before; what starts and ends a rest stays unchanged; `timezone`, `VIBRATE` and version 22.3.3 are accepted. The lasting decisions are recorded in [ADR-0011](../../architecture/ADR-0011-rest-alert-notifications.md), itself proposed. This section is **proposed** until he approves it.

**What he sees.** He starts a rest timer. When it reaches zero his phone alerts him with a notification that reads "Rest is over", with the sound and vibration his phone gives notifications. It comes when the phone is locked, when he is in another app, and when this app is open. The page is as before: at zero the timer reads "GO", and the page itself makes no sound.

**What starts and ends a rest is unchanged.** A rest starts with its Start button, as before and as in the prototype. Logging a set neither starts a rest nor ends one, so the alert follows the timer he sees and nothing else. The maintainer decided on 2026-11-29 to leave it so.

**The rules**

- **One source.** The alert's moment is the stored instant the rest timer already counts down to (`rest_ends_at_utc_ms`). `RestAlertKeeper` (`application/rest_alert_keeper.dart`) reads the running rests from the store in one query (`WorkoutRepository.restEnds`) and has the phone hold exactly one alert for each, at that instant. The store and the phone are its only record: every time it runs it compares the store with what the phone holds. It runs after every rest timer button, after Finish, when the app starts and when he comes back to the app.
- **One alert for one rest.** Every alert carries, unseen, the stored end of the rest it is for: a whole number, nothing else. The phone alerts once for one exercise and one end. If the phone's alarm and the app give the same alert at the same moment, he hears it once. The alert of a new rest is heard although the alert of an earlier rest of the same exercise is still on the screen; the earlier one is cleared when the keeper next looks. (This is how Android behaves. iOS cannot tell the two apart in the same way; see "Not verified".)
- **An alert is not set twice without a reason, and setting it twice cannot lose it.** While the app runs, the keeper remembers which stored end it set each waiting alert for and leaves that alert alone. After a relaunch it remembers nothing and sets each waiting alert once more, on purpose: a phone that was told to stop the app has dropped its alarms, and the list of waiting alerts would still name them. Setting an alert that does wait replaces it in one step; nothing is taken back first, so a call that fails, or an app that dies half way, leaves the old alarm in place. If the phone would not take an alert at all, the others are still set, and the app gives that one itself when the rest is over, if it is still running then.
- **One alert for each exercise that is resting.** Each exercise has its own timer, so each has its own alert, held under a number worked out from the exercise's id.
- **A rest that ends another way takes its alert with it:** Pause, Reset, and Finish, which stops every rest of the workout. 15 seconds less or more moves the alert with the timer. Starting a rest again after it ran out clears the old alert and sets one new one.
- **A rest that ran out** keeps its alert on the phone until he clears it, starts that rest again, puts the timer back or finishes the workout.
- **Killed and started again during a rest:** at start the app puts the phone's alerts in line with the store, before any page is opened. There is still one alert, at the stored end. If the phone dropped the alert when the app was stopped, it is set again. A rest that ended and was alerted while the app was gone is not alerted a second time. If the app is started just as the rest ends and the phone's alarm goes off while the app is still reading, the app sets nothing again for an alert it finds on the screen; and if the alarm goes off a moment later still, the alert the app sets again is the same alert and is not heard.
- **An alert more than a minute late is not given by the app.** If he opens the app and a rest is over with its alert still waiting, the app gives it then, once, if the rest ended less than a minute ago. If it ended longer ago (the phone was restarted and lost its alarm), the app takes the waiting alert back and shows none: he is in the app, and the page reads "GO".
- **The permission is asked for when he first starts a rest timer,** by the phone's own prompt, and only once that timer change is stored. Never at app launch, when the workout page opens or when a workout starts. **Once:** that he was asked is stored, before the prompt is shown, as one row of the settings table that was already there (`rest_alert_asked`); no schema change.
- **If he says no,** nothing is scheduled, the timer works on screen exactly as before, and he is not asked again, also after the app was killed. He learns that alerts are off from one line at the top of the workout page while a workout is in progress, under "Started 6:00 PM. Log each set, then rest.", in the same small muted text: "Rest alerts are off. To be alerted when a rest is over, turn on notifications for this app in the phone's settings." No dialog, no button, nothing that repeats. The same line stands if he later turns the app's notifications off in the phone's settings, and goes when he turns them on; the app looks again each time he comes back to it.
- **On time needs one more thing from him on Android 14 and later, and the app never asks for it.** There, a newly installed app may not set exact alarms until he switches "Allow setting alarms and reminders" on for it, under the phone's "Alarms & reminders". While a workout is in progress, alerts are allowed and that switch is off, the page says so in a second quiet line in the same place and style: "Rest alerts can come late while the phone is locked. To be alerted on time, allow alarms and reminders for this app." Under it is one small outlined button, "Alarms & reminders", the app's existing small button. It opens the phone's own setting for this app and nothing else does: no dialog, no prompt, at no other time. When he comes back with the switch on, the running rest's alert is set again as an exact one, and the line and the button go. If he leaves it off, nothing changes. If he switches it off again later, Android stops the app and drops its exact alarms; the next time he opens the app its alerts are set again, inexact, and the line is back. When notifications themselves are off, only the first line shows.
- **What the notification says:** "Rest is over", and nothing else. No exercise, weight, reps or number, nothing about his body, nothing from the journal. The capability takes a number and moments and has no parameter for text, so no caller can add any. What an alert carries besides, unseen, is the stored end of its rest as a number. On Android the phone's settings also show the channel's name and description: "Rest timer", "An alert when a rest is over."
- **With the app open at zero** he is alerted the same way: the notification, which the phone shows as a banner over the app. So that this does not wait for a late alarm (see below), the keeper wakes itself two seconds after the earliest stored end; if the phone has not shown that rest's alert yet, the app has it shown then, in place of the waiting one, so he is alerted once.
- **The web preview has no alert** and says nothing about one. The app's adapter is not compiled into the web build, and the app calls nothing of the package there. Flutter still registers the package's own web part in the web build, as it does for every plugin that has one, and ships that part's one script file (`notifications_service_worker.js`, 3 KB) among the assets of every build, the Android one too; registering only names a class, and nothing loads the script unless the package is initialized, which the app never does on the web (web build read on 2026-11-28).
- **Not built:** a sound or vibration of the app's own; a switch in the app to turn alerts off (the phone's settings do that); setting alerts again after the phone restarts (a rest lasts minutes, and the app puts them right when it is next opened); a receiver for the notice Android sends when "Alarms & reminders" is switched on (the app looks again when he comes back to it, so a rest already running when he switches it on from the phone's own menus, without returning to the app, keeps its inexact alarm).

**Android: how close to zero the alert comes.** The phone is asked with an alarm.

- **With "Alarms & reminders" switched on** the alarm is exact (`setExactAndAllowWhileIdle`). Measured: 1.0 second after zero on a rest of three minutes with the phone locked and the app's process frozen by Android.
- **Without it** (every new install on Android 14 and later, until he switches it on) the alarm is inexact (`setAndAllowWhileIdle`), which Android delivers when it suits it. While the app's process runs, the keeper gives the alert itself two seconds after zero. But Android freezes the process of an app that is in the background, about 70 seconds after he left it in these measurements. From then on only the alarm is left, and it came from 41 seconds to 2 minutes 14 seconds late. So: with the app open, or left less than about a minute before zero, the alert comes two seconds after zero; with the phone locked for longer, which is the ordinary case for a rest of two or three minutes, it comes late.
- Android 12 and 13 grant the permission when the app is installed, and Android 11 and earlier need none, by Android's documentation; neither was run.

The app declares `SCHEDULE_EXACT_ALARM` and not `USE_EXACT_ALARM`; why, and what Google Play says of each, is in [ADR-0011](../../architecture/ADR-0011-rest-alert-notifications.md).

Measured on 2026-11-28 and 2026-11-29 on the emulator `FS_S1_Restart_API_36` (Android 16, API 36), from the system's own log of posted notifications. Each time the app was sent to the background and the screen switched off straight after the rest was started; the lock screen was showing, except in the two rows of the build made only to measure. The rows dated 2026-11-29 are the code as it is now, with the permission in the manifest; the others are the code before it.

| Case | Rest | The rest ended | The alert was posted | After zero |
|---|---|---|---|---|
| This build, the app open | 60 s | 04:16:55.3 | 04:16:57.5 | 2.2 s |
| This build under `flutter test`, in the background, locked | 60 s | 04:14:11.9 | 04:14:14.0 | 2.1 s |
| This build started from the launcher, in the background, locked, the process left alone | 60 s | 04:11:55.6 | 04:11:57.6 | 2.1 s |
| The same, with a rest of three minutes. Android froze the process at 04:04:17.8, 67 seconds after he left the app, and thawed it to deliver the alarm | 180 s | 04:06:00.6 | 04:06:41.8 | **41.2 s** |
| The same once more, in the evening, on the final code. Android froze the process at 22:13:02.8, 71 seconds after he left the app | 180 s | 22:14:46.3 | 22:17:00.2 | **133.8 s** |
| This build, the app's process killed after the screen was locked: only the phone's alarm is left | 60 s | 04:09:34.2 | 04:10:19.1 | **44.9 s** |
| The same once more, in the evening, on the final code | 60 s | 22:08:22.4 | 22:09:05.7 | **43.3 s** |
| A build with `SCHEDULE_EXACT_ALARM` declared and not granted, process killed | 60 s | 03:41:53.0 | 03:42:36.1 | 43.1 s |
| The same build with that permission granted through `adb`, process killed | 60 s | 03:39:45.0 | 03:39:45.6 | 0.6 s |
| **2026-11-29, "Alarms & reminders" off** (as installed). Started from the launcher, in the background, locked, the process left alone. Android set a window of 2 minutes 12 seconds and froze the process at 11:15:38.3, about 70 seconds after he left the app | 180 s | 11:17:20.8 | 11:19:33.4 | **132.5 s** |
| **2026-11-29, "Alarms & reminders" switched on** in the phone's setting, which the app's own button opened. The same case. The alarm's window was nil (`window=0 exactAllowReason=permission`); Android froze the process at 11:22:45.8 | 180 s | 11:24:11.1 | 11:24:12.1 | **1.0 s** |
| 2026-11-29, under `flutter test`, in the background, locked, the setting off | 60 s | 11:26:38.8 | 11:26:40.9 | 2.1 s |
| 2026-11-29, the app open, the setting off | 60 s | 11:29:24.2 | 11:29:26.2 | 2.1 s |

Android gave each inexact alarm a window of three quarters of the time that was left when it was set (43 of 57 seconds; 132 of 176 seconds for the rest of three minutes). It delivered the alarm at the end of the window on the rests of a minute. On the rest of three minutes it delivered it 41 seconds into the window the first time and at the very end of it the second time: 2 minutes 14 seconds after zero, on a rest of 3 minutes. Android's own documentation promises less: an inexact alarm "never goes off before the supplied trigger time" and is invoked "within one hour". So what was seen is not a limit either. The two rows of the build made only to measure were taken on 2026-11-28 with the emulator's lock screen switched off (screen off only), and count from the alarm's whole second. With the process killed and the setting on, the code as it is now was not measured.

**Tests**

- The keeper (`rest_alert_keeper_test.dart`, with a fake phone that alerts once for one number and one end, and counts what he would hear): one alert at the stored end, carrying that end, however often it runs; an alert moved with its timer, the old one taken back first; each way a rest ends early; a rest started again after it ran out, with the old alert cleared and the new one heard; asked only after a start, stored before the prompt, never twice, also after a relaunch; a refusal schedules nothing; notifications turned on or off later in the phone's settings; a relaunch with the alert kept, dropped by the phone though still listed, already shown, cleared, still waiting within a minute of the end, and still waiting long after it; a relaunch with a phone that takes no new alert, which keeps the one it held; a relaunch just before the end with the phone's alarm going off while the keeper reads, and just after it has read, heard once each time; the database file closed and opened again, with the alert set once for the stored end, and after a refusal nothing asked; the wake-up after the end, once; an alert already held not set again; two rests with a phone that refuses one of them, the other still set; an alert the phone would not take given by the app; the phone alerting between two of the keeper's readings, and between its reading and its own alert, heard once; on time or late, with the setting opened only when he asks, the alert set again once he allows it, and nothing changed when he does not; an older reading of the store never undoing a newer one; a phone or a store that cannot be reached.
- The app (`rest_alert_test.dart`, widget tests): Start schedules one alert for the stored end; 15 seconds more or less; two exercises at once; logging a set changes neither timer nor alert; Pause, Resume, Reset, Finish and a new start; nothing asked at launch or when a workout starts; asked at the first rest; a refusal leaves the timer running and asks no more, with the one line on the page and no way to alerts on time offered; kill and relaunch during a rest and after it, the alert set again exactly once; the alert with the app open, on the workout page and on another tab; alerts on time: nothing said where the phone gives them, the line and the button where it does not, the button opening the setting and the alert set again on time when he allows it, everything as it was when he does not, and no line before a workout is started or after it is finished; a platform with no alerts.
- Both stores (`workout_repository_contract.dart`): which rests count as running, per owner, and that Finish ends them. The settings stores (`settings_repository_test.dart`): asked is false, then true, and still true after the database file is closed and reopened.
- The adapter (`local_notification_rest_alerts_test.dart`, at the package's method channel): the one line of text and nothing else; the stored end carried as a number in the tag and the payload; the moment in UTC, moved up to a whole second and never down; an inexact alarm unless the phone allows exact ones; nothing taken back before an alert is set; the waiting alarm taken back without a tag and a shown alert cleared with its tag; what waits and what is shown read back with their ends, on Android by channel and tag and on iOS by payload; nothing asked except by `ask`, and the phone's setting opened only by `openOnTimeSetting`.
- The boundary (`rest_alerts_import_test.dart`): only the adapter imports `flutter_local_notifications` or `timezone`, and only the file that picks it on a phone imports the adapter.
- No golden image changed.
- On the Android emulator, 2026-11-29: `integration_test/rest_alert_test.dart`, which needs a hand from outside the app (`mobile/README.md`, "The rest alert test"): the phone's prompt at the first rest, the line and the button about alerts on time, one alarm held by the system and carrying the stored end, the alert posted with the app in the background and the lock screen showing, Reset clearing it, the alert with the app open, Pause taking a waiting alert back. Built as an app and started from the launcher: the button opening the phone's "Alarms & reminders" setting, the switch turned on there from outside, and the alarm exact afterwards. The four restart pairs, the added-set pair and the superset test passed on the same emulator afterwards.

**Host files changed, and why**

- `mobile/android/app/src/main/AndroidManifest.xml`: the plugin's `ScheduledNotificationReceiver`, not exported. Without it a scheduled alert is never shown. And one permission, `SCHEDULE_EXACT_ALARM` (the maintainer's decision of 2026-11-29). The plugin's boot receiver and `RECEIVE_BOOT_COMPLETED` are left out. The plugin's own manifest adds `POST_NOTIFICATIONS` and `VIBRATE` to the built app.
- `mobile/android/app/build.gradle.kts`: core library desugaring (`desugar_jdk_libs` 2.1.4), which the plugin's build requires.
- `mobile/ios/Runner/AppDelegate.swift`: the app is made the notification center's delegate, which the plugin needs to show an alert while the app is open. **Never compiled or run on this change's workstation.**

**Not verified**

- **iOS, all of it.** The alert has not been seen on an iPhone or on a simulator: not in the background, not on a locked screen, not with the app open. The iOS permission prompt has not been seen. iOS knows a notification by its number alone, so the rule "one alert for one rest" is not kept there as it is on Android: the app giving an alert at the moment iOS gives it could be heard twice, and nothing was run to see whether it is. The two `Package.resolved` files were not checked on a Mac (the plugin's Swift package names no remote package, so they should not change). CI's `ios-simulator` job proves only that the app builds.
- A physical Android phone, and any Android version other than 16. Makers' own battery savers (the package's page names Xiaomi and Huawei) can keep scheduled notifications from showing; none was tried.
- The refusal, and the line that says alerts are off, on a device: host tests only. The same for kill and relaunch during a rest, for leaving the phone's setting off after opening it, and for switching it off again later.
- Android 12 and 13, where the permission is granted at install, and Android 11 and earlier, where none is needed.
- With the app's process killed and "Alarms & reminders" on: measured only on 2026-11-28 with a build made to measure, not with the code as it is now.
- The sound and the vibration themselves: the emulator's record shows the alert was posted and that the system alerted for it, not what he hears.
- Battery saver, Doze after the phone has lain still for a long time, and a rest across a change of the phone's clock or time zone.
- The package is pinned at 22.3.3, not the newest (23.0.4, which needs Android SDK platform 37; the workstation has up to 36). 22.3.3 lacks two later fixes: scheduling on an iPhone set to a calendar other than the Gregorian one, and a deprecated Android alarm call.

## Proposed addition, written after the approval: whether a set needs a weight comes from `seed/`

**This section is not part of what the maintainer approved on 2026-11-22.** It was added afterwards, with the change that builds it, at his request of 2026-11-22: a field in `seed/` for whether a lift needs a weight, required before any pilot. It is **proposed** until he approves it; the rest of this page stands as approved.

**What he sees.** Nothing changes on screen. For every movement and equipment setup the field gives the answer the name rule gave (`needsWeight` and `canAddWeight`, in the table of rules above), so every set row, "last time" line, finish check and summary is as it was.

**Where the answer comes from**

- **A field on each movement in `seed/movements.json`, one value per equipment setup:** `weightByEquipment`, beside `byEquipment`, which holds the names. Its three values are the names of the app's `WeightMode`, which a session already stores for each exercise:
  - `required`: a loaded lift. A set with reps and no weight holds Finish up until a weight is typed; a timed set never does.
  - `optional`: a bodyweight lift that may take added weight with a belt, vest or plate. The box may stay empty.
  - `none`: no weight box.
- **Per setup, not per movement,** because the answer follows the name a man sees, and one movement's names can differ: Back Squat is a barbell lift in Full Gym and a tempo bodyweight squat in Bodyweight Only. The file has 218 movements, 872 movement-and-setup pairs and 438 different names, and each name has the same value wherever it appears.
- **The app reads the field and no name.** `WorkoutLibrary.weightModeOf` returns the file's value; the name rule is gone from `mobile/lib/`. A movement or setup the file gives no value for is treated as `optional`: the box is there and never holds Finish up. The bundled file has a value for every one, and a test holds it to that. A value other than the three stops the workout library from loading, with the movement and setup named; a test holds the bundled file to the three.
- **A workout already started keeps the setting it was started with,** as before: a session stores it for each exercise when Amen is tapped.
- **Copies.** `mobile/assets/content/movements.json` is a byte-for-byte copy of `seed/movements.json`, made with a file copy; no script makes it, and the test "the movements say what seed/movements.json says" holds the two equal. The copy inside `index.html` was written by `python3 tooling/prototype/embed_seed.py --write` (decision L11). The prototype's code is unchanged: it still decides from the name, and carries the field unread. Whether it should read it is an open question, record [`2026-12-05-prototype-reads-the-weight-field`](../../decisions/2026-12-05-prototype-reads-the-weight-field.md).
- **No change to the database.** The schema is still version 4.

**Names whose answer is doubtful.** For 28 names the rule's answer is doubtful: a band or a cardio machine asked for a weight in pounds, backpack moves in the Bodyweight Only setup that require one, and a Jefferson Curl whose instructions say to use no weight. They are listed on [the doubtful names page](doubtful-weight-names.md), each with the value expected and whether a man in the pilot can reach it; only Band Pull-Apart can. None is changed here. Which ones change is an open question, record [`2026-12-05-which-doubtful-names-change-their-weight-setting`](../../decisions/2026-12-05-which-doubtful-names-change-their-weight-setting.md).

**Tests** (`weight_by_equipment_test.dart`): every movement gives one of the three values for each of its four setups; every value is the one the name rule gave, for all 872 pairs of the file as it stood when the field was added, with the rule kept as a frozen copy in that test file and nowhere else, and a list for names changed on purpose later; the app reads the value and not the name; a missing value; a wrong value refused by movement and setup; the examples that tested the rule in `prescription_test.dart`, moved here. The comparison test failed when one value was changed (Band Pull-Apart, Full Gym, set to `none`), and passed again when it was put back. On one iPhone 17 simulator (iOS 27.2), 2026-12-05: the workout restart pair passed on this change.

**Not verified:** a phone (a simulator is not one); Android; the added-set pair and the superset test on the simulator, which `docs/development/RUN-COMMANDS.md` gives no Mac way to run; the golden images, which are compared on Windows only (no image file changed); the other three programs, which are not bundled.

## Proposed addition, written after the approval: reorder the exercises of a workout

**This section is not part of what the maintainer approved on 2026-11-22.** He asked on 2026-11-21 that a man can drag the exercises of a workout into another order. He decided how on 2026-12-12: record [`2026-12-05-reorder-exercises`](../../decisions/2026-12-05-reorder-exercises.md), choice **A**, "For that session only, and the two lifts of a superset move together as one block." It is **proposed** until he approves it; the rest of this page stands as approved.

**What he can do, as decided**

- **He moves an exercise to another place in today's workout,** or the two exercises of a superset together, as one block.
- **The new order holds for that session only.** His plan is not changed. Next week the plan's order comes back.
- **"Last time" is found by the exercise, not by its place,** as approved above (U3), so a new order does not change it.
- **The superset's rest timer rule stays as it is:** the first of the two has no timer, the second has one.
- **If the superset grouping above is not approved,** the pair still moves as one, without the drawn group.
- **A finished workout cannot be reordered.** Nothing in it can be changed, as approved above.

His note with the answer asks for a way to keep a new order for later weeks too. That was choice C of the record, and it is not decided by it: it is the open record `2026-12-12-keep-a-new-exercise-order-for-later-weeks`, and nothing here builds it.

**What he sees.** While a workout is in progress, a small "Reorder" button stands above the first exercise when the workout has two blocks or more. A tap turns the exercises into one short row each: the exercise's name, or for the superset "Superset" with both its lifts, A1 over A2, and a handle at the right. He drags a row by its handle to another place. A line above the rows says that a superset moves as one, and that the order is for today and next week the plan's order comes back. "Done", where "Reorder" was, brings the set rows back in the new order, with everything he typed. While the rows are short, the set rows, the rest timers and Finish are not on the page; a running rest goes on counting from its stored instant, and its alert is unchanged. Before Amen there is no session, so the plan's order cannot be changed there; the finished summary has no "Reorder"; while Finish is being saved, "Reorder" takes no tap. **While a set he typed in has not saved** ("That did not save. Try again."), "Reorder" takes no tap either: the short rows would take the box away, and what he typed with it. A tap while a set is still being saved waits for its answer first.

**With a screen reader** each short row is read as its names and its place, "Barbell Back Squat, 1 of 6", and offers the actions Flutter gives a list in an order: Move up, Move down, Move to the start and Move to the end, as far as the row can go. No drag is needed.

**At the default text size** the one thing that moves on the page is everything from the first exercise down, by the height of the "Reorder" row and a gap under it: 48 points. Nothing moves before Amen, in the prayer or in the summary.

**How it is built**

- **No change to the database.** The order is each exercise's existing `position` in the session, and the superset mark is the session's existing `superset_places`, which is rewritten with the places the two lifts stand at in the new order. Both are written in one transaction. The schema is still version 4.
- **The store decides** (`reorderExercises` in both stores). It takes the whole order and stores it only if the session is not finished and the order names each of its exercises once, with the superset's two lifts next to each other in their own order (`isExerciseOrder` in `exercise_order.dart`). Anything else changes nothing. A session that holds no mark, or one that does not fit its exercises, has no superset there, and each exercise moves alone; its mark is left as it is.
- **The blocks** are each exercise, and the superset's lifts together (`exerciseBlocks`). A move is a block moved to another place among the blocks (`orderWithBlockMoved`); the page never sends an order that splits the pair.
- **The superset's rest timer rule is unchanged:** it is read from each exercise's own prescription, so the first of the pair still has no timer and the second still has one, wherever they stand. Nothing about a set or a rest timer is changed by a move.
- **"Last time" is unchanged:** it is found by the movement, and each set keeps its own position.
- **Next week the plan's order comes back:** a new session is made from the plan's day, never from an earlier session, and the plan is never written by a move.
- **Every move takes its turn** in the session's write queue (`WorkoutWrites`), behind what he typed before. The page shows the new order from the tap, and keeps showing the order he asked for last until its own write is stored and the store is seen to hold it, so what the store holds on the way (an earlier move, or the order before both) never shows; two quick moves start from the order shown. If a move cannot be stored the page says "That did not save. Try again." and goes back to the order the store holds. A move that failed does not hold Finish up: nothing he entered is missing.
- **A drop moves the row he picked up,** found by its exercise, not by the place it was picked up from: if a move that failed puts the rows back while he drags, the place he picked it from may hold another row by then.
- **The drag** is Flutter's own `SliverReorderableList`, in the page's scroll view, with `ReorderableDragStartListener` on a 48-point handle, which starts a drag anywhere in its box, not only on the lines drawn in it; no package was added. It scrolls the page when the row is dragged to the top or the foot of the screen.

**Tests** (each failed before the code it tests; the store and domain tests failed against a store that refused every order, the page tests because the page had no "Reorder"): 14 rules in `exercise_order_test.dart`; 8 rules against both stores in `workout_repository_contract.dart` (a new order and its mark, nothing else changed: what is entered, a tick, a running and a paused rest, a split or turned superset refused, a wrong list refused, a finished workout and an unknown session refused, a watcher told, "last time" by the movement, next week's session in the order it is given); reorder, close and reopen on a real SQLite file in `drift_workout_repository_test.dart`; 10 widget tests in `workout_page_test.dart` (where "Reorder" is offered, the short rows, Move up and Move down with what he typed going with the lift, the superset moved as one with its group, labels and rest timer rule, a drag by the handle, a drag and Move up at 3.12 times the text size on a 375 by 667 screen with nothing overflowing, close and reopen, next week's plan order with last time beside the right lift, a move that cannot be stored, and "Reorder" while Finish is being saved); and, after the review of the change, four more there (a drag from near a corner of the handle's box, a move that fails while he drags the same row again, "Reorder" while a set has not saved, and while one is still being saved) and one in `workout_flush_test.dart` (the order he asked for last stays on the page while the store holds an earlier one). The device test pair `integration_test/workout_reorder_restart_1_move_test.dart` and `_2_verify_test.dart` (drag, Move up, kill, reopen, order kept) is written and **not run**.

**Golden images:** none was changed. `workout_live_dark.png` and `workout_live_light.png` no longer match the page: they show the exercises 48 points higher, with no "Reorder" row.

**Not verified:** a phone or a simulator: the device pair has not run; Android; VoiceOver or TalkBack on a device; a drag by a real finger; the golden images, which are compared on Windows only.

## Proposed addition, written after the approval: the rest of the workout page

**This section is not part of what the maintainer approved on 2026-11-22, and nothing in it is built.** It was drafted by Claude in the overnight run of 2026-12-06 with prompt P08's method, as his decision D4 of 2026-12-05 asks for the areas of the app that had no contract: a proposal whose open questions are decision records. It covers the Atlas item `c-workout`, the parts of the prototype's workout page that S3 left out. It is **proposed** until he approves it, and each open question is decided only by its record. It changes no rule above; where a choice in a record would change one, the record says so, and the change is made after his answer with prompt P18.

**Already decided, or proposed elsewhere, and not asked again here**

- **Nothing about his body** (above, approved): the prototype's "After your workout" questions (energy, pain and where, form and on which lift) stay out in every proposal below. Changing that rule is the maintainer's, with the open record `2026-11-24-fns-008-item-10-fns-004-and-body-data` (proposed in pull request #109).
- **The check before a workout and Stop · Pain on every lift** are FNS-008, proposed in pull request #109. The prototype's "Before you lift" card (sleep and stress) is not proposed apart from it.
- **A timer on each timed set, timed rounds and the in-app keypad** are FNS-009, proposed in pull request #109.
- **Plan setup, equipment, the other programs, swaps for a body area and Foundation** are FNS-007, proposed in pull request #109.
- **A workout never finished**, **the two additions above** and **the rest alert** are the open records `2026-12-05-workout-never-finished`, `2026-12-05-fns-004-add-a-set-and-supersets` and `2026-12-05-adr-0011-and-the-rest-alert-addition`. What the optional fourth day offers on this page is the open record `2026-12-05-rest-day-activity`. **Reordering exercises** was decided on 2026-12-12 (record `2026-12-05-reorder-exercises`, choice A), in the proposed addition above.
- **Points.** Point values stay hidden until server scoring exists (Q5), apart from the preview switch Q5 allows, off by default and labelled "Points: preview, not official", which FNS-002 already has and nothing below extends; points for a PR are part of S4b's rule set (FNS-006); the Instagram share stays out until scoring is decided (Q1). Nothing below awards a point.
- **The exercise page** that a lift's name opens is its own proposed contract, [FNS-020](../exercise-detail/feature.md), added with this section.

**What he sees, as proposed.** Each item is either proposed here, or waits on the open record named beside it.

1. **Swaps.** "Alt" on a lift that has alternates in `seed/alternates.json`, with the seed's own line that the swaps are general guidance and not medical advice. Which reasons he may pick from (equipment and low impact only, or the body areas too): **BLOCKED** on record `2026-12-06-workout-swaps`. Proposed whatever it decides: a swap holds for that session only, and a lasting swap is plan setup's (FNS-007); on a lift where he tapped Stop · Pain (FNS-008, if built) no Alt is offered, so its two outcomes stand; the session stores the movement he did, with the planned one beside it, so "last time" follows the lift he actually did (U3); the reason he picked by is never stored; the planned movement and the fact of a swap stay on the phone, and a workout that is sent or shared carries only the movement he did.
2. **Add an exercise.** Whether he can add one, and whether he can log a workout of his own beside his plan: **BLOCKED** on record `2026-12-06-workout-add-exercise-and-own-workouts`.
3. **Warm-up and cool-down.** Proposed: the day's warm-up movements (the `warmup` list of each day in `seed/workouts.json`, already in the app's bundled copy) above the first exercise, and the theme's warm-up and cool-down text (`warmup` and `finisher` in `seed/workout-themes.json`, copied into the app the same way, L11) above and below the exercises, as an overview to read: nothing to tick, nothing stored. Each warm-up movement's name opens its exercise page. A timer for a warm-up hold is FNS-009's open item and is not proposed here. FNS-007 leaves applying his restrictions to warm-ups to a feature of its own, with no contract, so the list is shown as the program wrote it and claims nothing about his restrictions. Whose voice the text speaks in: **BLOCKED** on record `2026-12-06-workout-coach-voice`.
4. **Warm-up sets.** Whether he can log warm-up sets, and whether they count: **BLOCKED** on record `2026-12-06-workout-warm-up-sets`. Under its pick, rows marked "W1", "W2" above the working sets never count toward pounds moved, sets logged, a PR or "last time".
5. **Personal records.** Whether the summary marks a PR, and what counts as one: **BLOCKED** on record `2026-12-06-workout-personal-records`. Proposed whatever it decides: worked out on his phone from his own finished workouts, by movement, from working sets with reps, never warm-ups; no points.
6. **Weight advice.** Whether the page suggests a weight for today: **BLOCKED** on record `2026-12-06-workout-weight-advice`. In no choice does advice use anything about his body.
7. **Lift notes and history.** A note per lift for next time: **BLOCKED** on record `2026-12-06-workout-lift-notes`. Proposed and not waiting on it: "History" under a lift's "last time" opens every earlier day he logged that movement, newest first, with each working set as logged and warm-up rows marked; read from his own store, nothing to change.
8. **Auto-fill.** Whether the empty sets after one he typed in are filled for him: **BLOCKED** on record `2026-12-06-workout-auto-fill`. Its pick leaves it to FNS-009's keypad (proposed in pull request #109), which carries the weight to the next set when he taps "Log set".
9. **Pause.** Whether the workout clock pauses, and what a pause stops: **BLOCKED** on record `2026-12-06-workout-pause`.
10. **Unlock to edit.** Whether he can change a finished workout: **BLOCKED** on record `2026-12-06-workout-change-a-finished-workout`. Until it is answered, a finished workout stays locked, as approved above.
11. **Share to Rally and the workout image.** Whether he can share a finished workout, and where: **BLOCKED** on record `2026-12-06-workout-share`. Whatever it decides, an image or a card holds only the fields that record lists (the plan's title for the day or "My own workout", the date, the time it took, pounds moved, the library name of each movement he did with its sets, "Another exercise" for one he typed by name, a PR mark if chosen) and never a note, a name he typed, a planned movement or anything about his body. The Instagram share stays out (Q1).
12. **The coach's guidance.** The day's brief, purpose and notes (`brief`, `purpose` and `notes` in `seed/workout-themes.json`) above the exercises before the start and while he logs. Whether they are shown, and in whose voice: **BLOCKED** on record `2026-12-06-workout-coach-voice`.
13. **Readiness and after-workout ratings.** Readiness is FNS-008's check, proposed in pull request #109. The after-workout ratings stay out, as approved above.

**Authorization, privacy and data**

- **Owner and place:** as above. Everything here is his, on his phone, in his own database file. Nothing in this section sends anything; under record `2026-12-06-workout-share` a post to Rally would follow FNS-012's rules (proposed).
- **What is new in the store**, each only if its item is built: the movement he swapped to, beside the planned one, which stays on the phone; an exercise he added, with its movement id and the prescription he set; the kind of a set row, if record `2026-12-06-workout-warm-up-sets` chooses warm-up rows; a lift note, kept apart from the workout tables if record `2026-12-06-workout-lift-notes` chooses A; the pause instants if record `2026-12-06-workout-pause` chooses one. Each is a schema change with a migration tested from every earlier version, as before.
- **Nothing about his body:** no swap reason, no rating, no pain, no body weight.
- **Sync:** what the proposed S4a contract (FNS-005) sends of a finished workout is FNS-005's. When is decided (record `2026-11-30-s4a-w1-two-phones-change-one-workout`, 2026-12-06): a workout travels once, when it is finished, and nothing in progress leaves the phone. A rest timer's state never leaves the phone (record `2026-11-30-s4a-w2-rest-timer-state-sync`, 2026-12-07). Nothing proposed here adds to it: no lift note in any choice of record `2026-12-06-workout-lift-notes`, no planned movement or swap, and no warm-up kind or effort answer until FNS-005 says so.
- **Scoring:** none. A PR, if shown, is his own information on his phone.
- **Negative tests, proposed:** a swap reason is never written to the store; a workout that is sent or shared carries no planned movement and no "Swapped from"; a shared image or card holds only the fields record `2026-12-06-workout-share` lists, tested with a sensitive name typed for a workout of his own and for an exercise; nothing from this section reaches a log line, a crash report or a notification; a finished workout cannot be changed unless record `2026-12-06-workout-change-a-finished-workout` says so; a warm-up row never changes "last time" or a PR, and under the warm-up record's pick never changes pounds moved or sets logged either; no lift note reaches a workout row or an export if the notes record chooses A.

**Failure and offline.** Everything here is local, so it works the same with no network, except opening a video (FNS-020) or a post to Rally. Every new change takes its turn in the session's write queue, as a set does; a change that cannot be stored says "That did not save. Try again." as before. Finish waits for the changes still being written, and, as approved above for a set, nothing is finished while a change he made is not stored: a swap, an added exercise or a warm-up row that failed holds Finish up until it is stored or he leaves the page, with a planned test that forces the failure, taps Finish, and finishes after a retry that works. A rest timer that did not save still does not hold Finish up.

**Planned tests**, for whatever the records choose: both stores for each new row and its rules, with close and reopen on a real SQLite file; widget tests of each new control with a screen reader and at text scale 1.3; the migration from every earlier version; golden images in dark and light for each changed page.

**Not verified:** nothing in this section is built or run.

## Proposed addition, written after the approval: the rest of Train

**This section is not part of what the maintainer approved on 2026-11-22, and nothing in it is built.** Drafted with the section above, in the same way and under the same rules. It covers the Atlas item `c-train`. It is **proposed** until he approves it, and each open question is decided only by its record.

**Already decided, or proposed elsewhere, and not asked again here**

- **Plan setup and the other three programs** are FNS-007, proposed in pull request #109.
- **The optional fourth day's choice** (do the workout, his own recovery, or full rest) and anything on a rest day are the open record `2026-12-05-rest-day-activity`.
- **The weekly challenge buttons** are FNS-013 (proposed) and its first-release record.
- **The steps chart** waits on steps and health data, the Atlas item `c-steps`.
- **The weight chart.** In the prototype it draws his body weight from a Sabbath weigh-in box on Today. Whether the app records body weight at all is not decided: FNS-004 as approved stores nothing about his body, body weight is a body measurement and private by `AGENTS.md`, and the weigh-in is among Today's remaining boxes (the Atlas item `c-today`), which are asked separately. The chart waits on that, and nothing here proposes a weigh-in.

**What he sees, as proposed.**

1. **Calendar strip and other weeks.** Proposed: a strip of weeks, Monday to Sunday, that he swipes back to earlier weeks and forward to later ones, from the plan's first week to its last. A tap on a day shows that day as "Your week" does today: its session, "Rest day", "Sabbath", or a check if finished. An earlier day opens what is stored for it: its finished summary, or a workout begun that day and not finished, which he can go back into as the card on Train already allows; "No workout logged" only for a day with no stored session. A later day opens its plan, read-only. Only today's session can be started, as approved above, and the card for an unfinished workout stays as it is.
2. **Move day and reset week.** Whether he can trade a day's session with another day: **BLOCKED** on record `2026-12-06-train-move-day`.
3. **Own workouts.** **BLOCKED** on record `2026-12-06-workout-add-exercise-and-own-workouts`.
4. **Volume chart.** Proposed: pounds moved on each day of the week shown, and the week's total beside the week before, worked out on his phone from his own finished workouts by the same rule as the summary's pounds moved (so warm-up rows count only if record `2026-12-06-workout-warm-up-sets` says they do); sets not counted are left out, and no body weight is added (approved above). Nothing is scored.
5. **"New to the gym."** Proposed: the program's own beginner's guide (the part of the `notes` in `seed/workout-themes.json` that opens "New to the gym? Here is how to read your workout."; the prototype's label for it is "New to the gym? Start here"), on a sheet from Train, read-only. Whose voice it speaks in: **BLOCKED** on record `2026-12-06-workout-coach-voice`.
6. **"Ready to protect."** **BLOCKED** on record `2026-12-06-train-ready-to-protect`.
7. **Weight chart** and **steps chart:** wait on the items named above.

**Authorization, privacy and data.** Train reads only his own store and, until S4a is built, sends nothing. A trade of days, if record `2026-12-06-train-move-day` allows one, changes his plan. Once S4a is built his plan syncs (record `2026-11-30-s4a-w3-workout-plan-sync`, decided 2026-12-07): "It syncs as one document he replaces; the change the server receives last wins." Of two changes to his plan made on two phones without seeing each other, whatever each change is, the one the server receives last is his plan. Proposed: a trade, if built, is stored as a change to the plan, so it reaches his other phones like any other change to it; whether a trade for one week belongs in the plan is for the move-day record and its build. "Ready to protect", if built, is his alone, on his phone, never in a group read, a profile or a board. Nothing here is scored.

**Failure and offline.** All local before S4a: a trade is saved on the phone, or not at all. Once S4a is built, a saved change to the plan waits to be sent and is settled as FNS-005 says. A week whose workouts cannot be read says so and offers "Try again", as Train does today. A trade that cannot be stored changes nothing and says so.

**Planned tests:** the strip over the plan's start, its end and the turn of a year; the volume total against a hand count, warm-ups left out; each record's choice once answered, in both stores where it stores anything; widget tests with a screen reader and at text scale 1.3; golden images in dark and light.

**Not verified:** nothing in this section is built or run.

## Proposed addition, written after the approval: what the S4a answers change here

**This section is not part of what the maintainer approved on 2026-11-22, and nothing in it is built.** It records what his answers of 2026-12-06 and 2026-12-07 to the three questions of the S4a contract, [FNS-005](../sign-in-own-data-sync/requirements.md), change on this page once S4a is built. FNS-005 is proposed, and nothing of it is built. Until it is, the rules approved on 2026-11-22 hold as they are today: nothing leaves his phone, and a day holds one session. The details of how are FNS-005's; when S4a is built, its tasks amend this page again with what was built.

- **A workout leaves the phone once, when it is finished.** Decided 2026-12-06 (record [`2026-11-30-s4a-w1-two-phones-change-one-workout`](../../decisions/2026-11-30-s4a-w1-two-phones-change-one-workout.md)): "A workout travels once, when it is finished. Nothing in progress leaves the phone, so no two phones can change one workout. Two workouts of one day, from two phones, are both kept." For this page that means, once S4a is built: a finished workout, which the approved rules lock for good today (whether he may change one later is the open record `2026-12-06-workout-change-a-finished-workout`), is kept on his account and shown on his other phones; a workout in progress stays on the phone it was started on; and a day can hold a second finished workout that came from another phone. Proposed by FNS-005: the store's key of one session per owner per day becomes the check that starting a workout already makes, so starting a second workout on a day that holds one is still refused; Train opens such a day on the workout in progress, or else the one finished last, says the day has another, and opens each; "last time" for a lift uses the one finished last.
- **A rest timer's state never leaves the phone.** Decided 2026-12-07 (record [`2026-11-30-s4a-w2-rest-timer-state-sync`](../../decisions/2026-11-30-s4a-w2-rest-timer-state-sync.md)): "It never leaves the phone. A phone alerts only for a rest started on it." The instant a running rest reaches zero and the seconds left on a paused one are never sent, so the rest alert (the proposed addition above, and ADR-0011, both unchanged by the answer) alerts only on the phone where the rest was started. Finishing a workout already clears both values.
- **His plan syncs as one document he replaces.** Decided 2026-12-07 (record [`2026-11-30-s4a-w3-workout-plan-sync`](../../decisions/2026-11-30-s4a-w3-workout-plan-sync.md)): "It syncs as one document he replaces; the change the server receives last wins." For this page, once S4a is built: the plan Train reads (the program, the equipment, the rest day, the lifting days, the fourth day and the start day) can arrive from his account, and Train's week and the rest-day rule for Today's Workout box read the plan the phone holds, as they do today. A session keeps what its day prescribed, as approved above, so a plan that arrives cannot change a workout already started. Proposed for FNS-005 in pull request #159: the default plan Train makes the first time it opens never replaces a plan his account holds.
- **Nothing about his body** is stored, as approved above, so none can travel with a workout or the plan. What is sent of each is FNS-005's, and proposed there.

**Tests and evidence:** FNS-005's tasks own them. **Not verified:** nothing here is built or run.

## Built after the approval: the page where its words did not fit at the largest text sizes

**This section is not part of what the maintainer approved on 2026-11-22.** It says what was built on his decision of 2026-12-10 (Workout-Q21, record [`2026-12-09-text-that-does-not-fit-at-the-largest-sizes`](../../decisions/2026-12-09-text-that-does-not-fit-at-the-largest-sizes.md), choice A, "fix all six"), in the pull request that records that decision; the record is decided only once he merges it. None of this page's approved words is changed: this page promises nothing about text size.

**What he sees** at text sizes larger than the default. An iPhone's largest Larger Text size is 3.12 times.

- **"+ added" is whole in its box.** The grey word in an empty number box was one line that faded at the box's edge: "+ adde" at 1.94 times on an iPhone SE, "+ add" at 3.12 on an iPhone 17. Where the word is wider than its box it is now drawn smaller, by just enough to fit. The line above a bodyweight lift's sets, which says never to enter his body weight, is unchanged.
- **"SET 1" keeps its word whole.** In its 52-point column the label broke inside its word at 3.12 times on an iPhone 17 ("SE" over "T 1"). Where "SET" is wider than the column the label is now drawn smaller, by just enough for the word to fit. Where the word fits and only the number does not, the number goes to the next line at the label's own size, as before.
- **The box he types in is in view on a short page.** On an iPhone SE at 3.12 times, with the number keyboard open, the "‹ Back" row and the workout clock were taller than what was left of the page, and no set row was on the screen. Where the list of sets would have less room than one number box is tall, the "‹ Back" row and the clock now scroll with the list in place of standing fixed above it, and the box he is typing in is brought into view above the keyboard. He reaches "‹ Back" and the clock by scrolling up. When the keyboard closes they stand fixed again. The rows keep their place on the screen when the top moves (near the end of the list a closing keyboard can still move them, as it does on any list), and the box keeps the keyboard and what he typed.
- **Where everything fits, nothing changes.** At the default text size on the screens tested (390 by 844, an iPhone 17, an iPhone SE) the hint and the label are drawn at their own size where they were, and with the keyboard open the top stands fixed. So it does on an iPhone 17 at 3.12 times and an iPhone SE at 2.0 times with the keyboard open. The rule for the top is the room the list has, not the text size: a window short enough does the same at the default size.

**How it is built.** The hint is fitted in `FsNumberField`; the label by a new shared widget, `FsWholeWords`. The page measures its top each time it is laid out; it is the same height fixed or scrolling. Where the page's height less that is under the height of one number box (`FsNumberField.heightOf`), the top is the first part of the scroll view. Where the page does not know the top's height for its width and text size, in its first frame or after the text size changed, it draws the top at the start of the scroll view, where it would stand fixed, and the next frame stands it fixed if the list has room. So no frame overflows. The scroll view is what a `ListView` of the same rows builds, and stays the same widget when the top moves, so no row is built again. After the text size changes every row has a new height, so the box he was typing in keeps the keyboard and what he typed but may be out of view; he scrolls to it.

**Tests** (`mobile/test/app/largest_text_sizes_test.dart`, groups 2, 3 and 4; each test at a large size failed before its fix): "+ added" whole and inside its box at 2.0 and 3.12 times on a 375 by 667 screen and at 3.12 on 402 by 874, where before it got 112.5 points of the 117 or 183 it needs; the label's words "SET" and "1" at 3.12 times, where before they were "SE", "T", "1"; on a 375 by 667 screen at 3.12 times with a 235-point keyboard and a 20-point status bar, the whole box on the page above the keyboard with nothing overflowing, where before the page overflowed by 3.0 points, the same as on the simulator, with what he typed before the keyboard came up kept, then typing into it, "‹ Back" moving with the list, and the top fixed again with what he typed kept once the keyboard closes; the rows in the same place on the screen when the top begins to scroll and when it stands fixed again, at one place in the list; nothing changed where the list has room (five cases); a window too short at the default size; the text size turned up to 3.12 times under an open keyboard of 235 and of 260 points, with no frame overflowing (before this was built so, the first overflowed by 24 points and the second squeezed the list to less than a box); at the default size on three screens, the page drawn in its first frame where it settles; and `FsNumberField.heightOf` equal to the real box's height at three sizes; and, at the default size on three screens, starting the workout with the page scrolled a little leaves "‹ Back" where it is in every frame (added after the last review, which found that it jumped for one frame on the iPhone SE). The page's other tests pass unchanged. On the Mac the golden scenes of the workout page, drawn before and after, are the same pixel for pixel.

**Not verified:** a phone (a simulator is not one); Android; the golden images, which are compared on Windows only (no image file changed); a screen reader on a device; any text size between those tested; other words in the set row, such as last time's value under the label, which stands in the same narrow column.

## Boundaries and evidence

- **Source:** `mobile/lib/src/features/workout/` (domain, data, presentation); `mobile/lib/src/storage/` (tables, migration steps); `mobile/drift_schemas/` (the frozen schema of each version); five shared widgets and text roles under `mobile/lib/src/design/`; `mobile/assets/content/` (the program, the movement names, the prayer).
- **Architecture:** [ADR-0005](../../architecture/ADR-0005-flutter-client-stack.md) and [SYSTEM](../../architecture/SYSTEM.md).
- **Prototype:** layout from `versions/app-v254.html` at `3ff4a6f` (decision Q1); behavior from `index.html` on `main`. Reference pictures and comparison sheets in `docs/design/reference/s3-train-workout/`. What differs is listed above and on the [parity page](../../knowledge/PROTOTYPE-PARITY.md).
- **P07's acceptance items and their tests:** listed in `mobile/README.md` and in the pull request.

**Not verified**

- iOS: built only by CI's simulator job; never run.
- A physical phone. The emulator test of start, two sets, kill, relaunch, finish passed on 2026-11-13 on one emulator only: `FS_S1_Restart_API_36`, from the installed `system-images;android-36;google_apis_playstore;x86_64` image (Android 16, API 36), on the maintainer's Windows workstation. No CI lane has an emulator, and no other Android version was tried.
- The migration on a member's phone. It was seen once on that emulator, which still held an S1 build and its version 1 database with three completion events: the S3 build was installed over it, the file read version 2 afterwards, and the three events and both day states were still there. That is one observation, not a test that is repeated. It was made on 2026-11-13, when the workout tables were schema version 2; since the journal (S2) merged first they are version 3. That upgrade was run on the same emulator on 2026-11-20 with a test in three parts (`mobile/integration_test/upgrade_*`): a build of `main` wrote two journal entries and completed a day, this build was installed over it without uninstalling, the file read version 3 afterwards with both entries and the completed day, a workout was started, and all of it was still there after a kill and relaunch. Not on a phone. Since 2026-11-22 that test moves its own clock to the next lifting day, so it runs on any day of the week.
- The golden images are compared on Windows only. (The maintainer approved them on 2026-11-22.)
- A release build was not made, so the clock guard is proven by its unit test, not by running a release build.
- The keyboard on a real device: that the box being typed in stays in view above it.
- A rest timer across a daylight-saving change, and a phone whose clock is set back during a workout: the clock then shows 0:00 until it catches up.

## Tasks

- [x] Storage: schema version 3 (the journal's tables are version 2), the migrations from versions 1 and 2 and their tests.
- [x] Rules: the plan schedule, prescription parsing, one session per day, finish once, locked when finished.
- [x] Content: the Forged program, movement names and the prayer bundled, each checked against its source; L11 applied to the workout library.
- [x] Screens: Train, the workout page, the prayer, the Workout box on Today.
- [x] Tests for each of P07's five acceptance items.
- [x] Maintainer: the six points at the top, decided on 2026-11-13.
- [x] Maintainer: confirm the rules taken from the prototype. Confirmed as built on 2026-11-22.
- [x] Maintainer: look at the golden images beside the prototype and approve them. Approved on 2026-11-22.
- [x] Maintainer: approve this contract, or say what to change. Approved on 2026-11-22: ["I approve FNS-004."](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/85#issuecomment-7077562958)
