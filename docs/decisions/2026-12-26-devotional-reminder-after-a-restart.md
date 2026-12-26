---
kind: decision
decision_id: 2026-12-26-devotional-reminder-after-a-restart
title: Does the morning reminder come back by itself after an Android phone restarts?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-26, building the reminder of record 2026-12-06-settings-reminders
affects: FNS-015, ADR-0011
supersedes: none
atlas_item: c-settings-reminder-restart
---

## Question

The morning devotional's reminder is decided (record `2026-12-06-settings-reminders`, choice B, 2026-12-26): each day, at the time he set, sent by the phone itself. Android drops an app's alarms when the phone restarts, and the notification package sets them again after an update of the app only through the same receiver. That receiver needs the permission `RECEIVE_BOOT_COMPLETED`. Android gives it at install and shows him no prompt. The app does not declare it: ADR-0011 left it out on purpose, because a rest lasts ten minutes at most. As built, the reminder is gone after a restart until he next opens the app, and Settings says so. Does the app take the permission?

- **A.** Yes: the app declares `RECEIVE_BOOT_COMPLETED` and the package's receiver, so the reminder comes back by itself. Claude's pick.
- **B.** No: as built. After a restart or an update he has to open the app once, and Settings says so.

**Why A:** a reminder that stops without a word is missed by the very man it is for, the one who has not opened the app.

**A in full.** He notices nothing: the reminder keeps coming after a restart. It costs two entries in the Android manifest, a change to ADR-0011's "no boot receiver", the removal of the line in Settings, and one run on a device that is restarted. A rest alert waiting at the moment of a restart would be set again too; the app already takes back one that is more than a minute late when it is opened. Later, the app starts for a moment at every start of the phone. No privacy, safety, scoring or licence consequence. iOS needs nothing.

**Pros of A:** The reminder keeps coming · No prompt.

**Cons of A:** One more permission in the app · A receiver that runs at every start of the phone.

**B in full.** He sees the line "After your phone restarts or the app updates, open the app once to keep the reminder." It costs nothing: it is built. Later, some men will lose the reminder and not know why. No privacy, safety, scoring or licence consequence.

**Pros of B:** No new permission · Built.

**Cons of B:** The reminder stops after a restart until he opens the app.

## Answer

Open. Nobody has decided this.

## Consequences

What waits on it: the reminder after a restart, in the section "The morning devotional's reminder" of FNS-015. The reminder itself does not wait.

## Source

The package's own set-up page for scheduled notifications on Android (`flutter_local_notifications`, README, "AndroidManifest.xml setup", read 2026-12-26), which asks for the permission and the receiver so that notifications are scheduled again after a reboot. ADR-0011, section 5. Written as an open record by the overnight run of 2026-12-26, branch `claude/settings-devotional-reminder`.
