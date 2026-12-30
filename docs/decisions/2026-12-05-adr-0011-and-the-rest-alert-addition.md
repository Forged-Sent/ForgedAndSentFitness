---
kind: decision
decision_id: 2026-12-05-adr-0011-and-the-rest-alert-addition
title: Is ADR-0011 (rest alert notifications), with its proposed addition to FNS-004, approved for the pilot?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, from the Atlas item adr-0011
affects: ADR-0011, FNS-004
supersedes: none
atlas_item: adr-0011
code: Workout-Q1
option: B
proposed_by: sfcsmithc-afk
answer_number: 222
---

## Question

The rest timer alerts at zero with a scheduled local notification, built in pull request #106 to the maintainer's decisions of 2026-11-28 and 2026-11-29 (records `2026-11-28-rest-timer-scheduled-local-notification`, `2026-11-29-rest-alert-package`, `2026-11-29-rest-alert-schedule-exact-alarm`, `2026-11-29-rest-start-and-end-unchanged`). Those decided what is built. Two documents describing it are still proposed: ADR-0011 (notifications behind a capability, the two permissions, `SCHEDULE_EXACT_ALARM` and not `USE_EXACT_ALARM`), and the section of FNS-004 headed as a proposed addition about the alert. The alert is required before any pilot (the maintainer, 2026-11-22). Is that record approved, and how?

- **A.** Approve ADR-0011 and the FNS-004 addition as written.
- **B.** Approve ADR-0011 and the addition for Android now, with these named changes, and their iOS part only after it has run on an iPhone: the way to the "Alarms & reminders" setting moves onto the "alerts are off" line, as he first asked; the app also listens for the setting being switched on, to set the alert of a running rest again as an exact one; and the High finding of the third review of #106 (post the alert first, take the alarm back second) is fixed first. Claude's pick.
- **C.** Not for the pilot: the alert is turned off in the pilot build, and ADR-0011 and the addition stay proposed. This needs his rule of 2026-11-22, that the alert is required before any pilot, to change too.

**Why B:** the alert is built and measured on Android, has never been seen on iOS, and the third review's findings were left unaddressed when #106 merged, so approving it as written would approve behavior nobody has seen.

**A in full.** He sees the alert as built: "Rest is over", meant for the moment the rest reaches zero, also with the phone locked. Measured once, on one Android 16 emulator on 2026-11-29 with the phone locked: 1.0 s after zero with "Alarms & reminders" switched on, 2 min 13 s late with it off; nothing was measured on a phone. It costs nothing more to build. Later, the iOS path is approved unrun, and on iOS the app and the phone may both sound one alert: #106 predicted this from how iOS names notifications ("Your call" 5); nobody has run it to see. The third review of #106 found one High and five Medium faults (for example: the app takes the waiting alarm back before posting its own, so a failure between the two leaves no alert); the alert code has not changed on `main` since #106. Privacy: the text is fixed and shows on the lock screen; nothing about him is in it. No scoring or licence consequence. Google Play's questions about the two permissions are still to answer.

**Pros of A:** Nothing more to build · Measured on time on Android with the setting on.

**Cons of A:** Approves iOS behavior nobody has run · Leaves the third review's High and five Medium findings · Two minutes late with the setting off.

**B in full.** He sees the same alert on Android and the way to the setting on the line he asked for. When he switches the setting on during a rest, the app is meant to set that rest's alert again as an exact one; this is proposed and has to be shown to work, including a rest that ends while he is in the setting. On iOS nothing is approved until a run on an iPhone shows one alert, heard once. It costs a small change to the workout page and its tests, a receiver for Android's notice that the setting changed, the reordering the review asked for with its tests, and one iPhone run. Later, the receiver is one more Android path to keep working with each Android release. ADR-0011 and the addition then read as approved for Android, with their iOS part still proposed until the iPhone run, which a later pull request records. No privacy, scoring or licence consequence beyond A's.

**Pros of B:** Approves only what has been seen to work · Fixes the High finding first · Puts the setting link where he asked for it.

**Cons of B:** Small extra build, plus one iPhone run · One more Android path to keep working · iOS stays proposed until then.

**C in full.** He sees the rest timer count down on screen, as before #106, and nothing when the phone is locked. It costs a switch that turns the alert off in the pilot build, and tests that it is off. Later, his rule of 2026-11-22 that the alert is required before any pilot has to change for a pilot to go ahead, and a pilot without it may lose time to a missed rest. No privacy, scoring or licence consequence.

**Pros of C:** Small: a switch and its tests.

**Cons of C:** No alert when the phone is locked · Needs his rule that the alert is required before a pilot to change · Men may miss the end of a rest.

## Answer

**B.** Approve ADR-0011 and the addition for Android now, with these named changes, and their iOS part only after it has run on an iPhone: the way to the "Alarms & reminders" setting moves onto the "alerts are off" line, as he first asked; the app also listens for the setting being switched on, to set the alert of a running rest again as an exact one; and the High finding of the third review of #106 (post the alert first, take the alarm back second) is fixed first.

Proposed by sfcsmithc-afk in [answer 222](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/222). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the work-board row "The rest timer alerts at zero, also when the phone is locked" (Decision needed), the Atlas item `adr-0011`, and the FNS-004 section headed as a proposed addition about the alert.

Approving this record does not approve the ADR or the contract by itself. After the answer is merged, an agent changes ADR-0011's status and the FNS-004 section to say what was approved, in a pull request of its own (prompt P18), and only the maintainer's merge of that makes them so. It does not decide reminders, group messages, server pushes or any other use of notifications: ADR-0011 says each needs its own decision. It does not answer Google Play's permission questions.

## Source

ADR-0011 and its status line; the proposed section of `docs/features/workout-logging/feature.md`; the work-board row; and pull request #106's description: its "Your call" items 1 (the way to the setting), 3 (no receiver for the setting being switched on) and 5 (iOS heard twice), and its third review (one High, five Medium, one Low, none addressed). `git log` shows no change to `mobile/lib/src/alerts/local_notification_rest_alerts.dart` or `rest_alert_keeper.dart` on `main` since #106. Written as an open record by the overnight run of 2026-12-05 (decision D1 of that day), branch `claude/open-questions-seven`, for the Atlas item `adr-0011`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 222](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/222), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
