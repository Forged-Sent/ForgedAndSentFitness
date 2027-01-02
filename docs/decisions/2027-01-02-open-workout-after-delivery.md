---
kind: decision
decision_id: 2027-01-02-open-workout-after-delivery
title: Can changing a workout after its reminder appeared lead to another reminder?
status: open
decided_on:
decided_by: maintainer
recorded_from: review of pull request 405 on 2027-01-02
affects: FNS-004, ADR-0011
supersedes: none
---

## Question

[The open workout decision](2026-12-12-reminder-for-a-workout-left-open.md) chose one reminder per workout, two hours after the last change, with the alarm kept by the phone and no reminder record in the database. Review of #405 found that once he dismisses it, closes the app and comes back to log another set, the app cannot tell from the phone's list of reminders whether this workout already reminded him. Should that new set start another two hours?

- **A.** No. Allow a private mark on this phone for the open workout so a later edit cannot cause a second reminder. Claude's pick.
- **B.** Yes. A new saved change after the reminder appeared can start another wait, even after he dismissed it.

**Why A:** he can dismiss the reminder knowing that it will stay quiet for the rest of that workout.

**A in full.** When he returns to the workout he can keep logging without another alert. To keep this promise after a restart, allow the app to remember locally that it already requested a reminder for this open workout. An edit moves a reminder that is still waiting. If a scheduled reminder disappears and the phone cannot say why, the app stays quiet, so a dropped alert could be missed. This needs storage, tests for interrupted writes and a way to remove the mark when the workout ends. The mark stays private to this owner and device and carries no workout text. It never contributes to sync or scoring.

**Pros of A:** One reminder for the whole workout · Dismissal stays effective after a restart.

**Cons of A:** Needs a private mark on the phone · A lost alarm may mean no reminder.

**B in full.** If he dismisses the alert, logs another set and leaves the workout open for two more hours, he can receive another alert. Just opening the workout or dismissing the alert starts no timer. This is how the proposed change in #405 behaves. It needs no extra stored history, but can interrupt him several times during a long workout. Later limiting it to one would require a way to tell that the phone already held a reminder. No workout details leave the device or affect scoring.

**Pros of B:** Another reminder if he resumes and forgets again · No new stored mark.

**Cons of B:** Dismissing the first alert does not silence the rest of that workout.

## Answer

Open. Nobody has decided this.

## Consequences

The delivery rule in #405 waits for this choice. Either way the notification text, two-hour wait, rest alert permission requirement and cancellation on Finish, Finish now or Discard stay as decided. This choice does not cover the daily devotional reminder.

## Source

[Review of #405](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/405) and [ADR-0011](../architecture/ADR-0011-rest-alert-notifications.md). Once a dismissed notification disappears, the pending and active lists cannot distinguish it from a reminder that was never scheduled.
