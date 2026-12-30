---
kind: decision
decision_id: 2026-12-06-settings-reminders
title: Does the first release send daily reminders, and which?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed contract FNS-015 (Settings)
affects: FNS-015
supersedes: none
atlas_item: c-settings-reminders
code: Settings-Q3
option: B
proposed_by: sfcsmithc-afk
answer_number: 231
---

## Question

Prototype v254's Settings has "Daily reminders": a morning devotional time and an evening check-in time, with the note "Notifications turn on when the mobile app launches"; the prototype itself sends none. In the Flutter app the only notification is the rest timer's alert at zero, whose package and permissions are proposed and not yet approved (ADR-0011, record `2026-12-05-adr-0011-and-the-rest-alert-addition`). What the app sends a man is the maintainer's to decide (AGENTS.md). Does the first release send daily reminders, and which?

- **A.** None: the first release sends no daily reminder.
- **B.** One, for the morning devotional, at a time he sets, off until he turns it on, sent by the phone itself. Claude's pick.
- **C.** Both of the prototype, the morning devotional and the evening check-in, each off until he turns it on, sent by the phone itself.

**Why B:** it serves the daily reading the app is built around, at the least cost, and it reaches him only if he asks for it.

**A in full.** Settings has no reminders section. It costs nothing. Later, adding a reminder adds a permission prompt and a settings section then. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · No notification prompt.

**Cons of A:** No nudge toward the daily reading.

**B in full.** In Settings he turns on "Morning devotional" and picks a time; each day at that time his phone shows a notification that opens today's reading. It costs a daily notification scheduled on the phone, with no server; the notification permission, which the built rest-timer alert already asks for the first time he starts a rest (its package and permissions are still proposed in ADR-0011), so turning the reminder on checks the phone's current permission and asks only if it has not been given; a setting kept on the phone, and tests for a change of time zone, a change of clock time, and turning it off. Later, a second phone has its own setting, and words for the notification are written with the build. Privacy: the notification shows on a locked screen, so it says nothing from his journal or his day. Licence: as proposed it quotes no scripture, so the ESV notice rules do not reach it. No safety or scoring consequence: a reminder checks nothing.

**Pros of B:** Serves the daily reading the app is built around · Off until he turns it on · No server needed.

**Cons of B:** A schedule, a setting and tests to build · Uses the notification permission.

**C in full.** As B, and an evening notification at the time he sets, reminding him of the day's boxes. It costs B and a second schedule and setting, with its tests. Later, an evening reminder of what is not done can read as pressure, and its words have to follow the boxes as they change. Privacy: as B, and the evening notification never lists what he has or has not done. No safety, scoring or licence consequence beyond B's.

**Pros of C:** Matches both prototype reminders.

**Cons of C:** Costs B plus a second schedule · An evening reminder of what is undone can feel like pressure.

## Answer

**B.** One, for the morning devotional, at a time he sets, off until he turns it on, sent by the phone itself.

Proposed by sfcsmithc-afk in [answer 231](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/231). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Reminders item of Settings in the Atlas and the reminders section of the proposed contract FNS-015 (`docs/features/settings/requirements.md`). It does not decide ADR-0011 or the rest-timer alert.

This record does not approve FNS-015.

## Source

The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings section "Daily reminders" (`h-s-rem`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-settings`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 231](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/231), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
