---
kind: decision
decision_id: 2026-12-12-reminder-for-a-workout-left-open
title: Is he reminded of a workout in progress that has had no change for some time, and how?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-12, from the maintainer's note on his answer to record 2026-12-05-workout-never-finished
affects: FNS-004, ADR-0011
supersedes: none
atlas_item: workout-left-open-reminder
option: B
proposed_by: sfcsmithc-afk
answer_number: 259
updated: FNS-004, docs/architecture/ADR-0011-rest-alert-notifications.md
---

## Question

A workout he starts stays in progress until he finishes it or discards it from Train's "Workout in progress" card (decided 2026-12-12, record `2026-12-05-workout-never-finished`, A). Nothing outside the app tells him one is still open. The only notification the app gives is the rest timer's alert, "Rest is over" (ADR-0011, proposed, and record `2026-12-05-adr-0011-and-the-rest-alert-addition`, open), and ADR-0011 says any other reminder needs its own decision. Nothing in progress leaves the phone (decided 2026-12-06, record `2026-11-30-s4a-w1-two-phones-change-one-workout`), and no server sends anything. With his answer of 2026-12-12 the maintainer asked for a reminder when a workout in progress has had no change for some time; answer A does not cover it. Is he reminded, and how?

- **A.** No reminder: the card on Train is the only sign, as today.
- **B.** One reminder from the phone itself, "A workout is still in progress", two hours after the last change he made to it, and only if he has already allowed the rest alert's notifications. Claude's pick.
- **C.** The same reminder, and the app asks for the notification permission when he starts a workout, if he was never asked.
- **D.** A push from a server, two hours after the last change it heard of.

**Why B:** it reminds him through the notification path that is already built, with no new prompt and nothing leaving the phone.

**A in full.** He sees the card on Train when he opens the app, and nothing else. It costs nothing. Later, a workout he forgot stays open until he next opens Train. No privacy, safety, scoring or licence consequence.

**Pros of A:** Costs nothing · No new notification.

**Cons of A:** A forgotten workout is found only when he opens Train.

**B in full.** Two hours after the last set, tick or rest timer he changed in a workout in progress, the phone shows one notification, "A workout is still in progress"; a tap opens the app on Train, where the card is. Each change moves the one waiting reminder to two hours after that change; Finish, "Finish now" and Discard take it back; one reminder per workout. Nothing is stored in the database for it: the phone holds the alarm, as it holds the rest alert's, so a killed app still reminds him, and there is no schema change. The two hours are a number in the code; another length is a small change. He gets it only if he said yes to the rest alert's prompt, which comes at his first rest; a man who never started a rest timer is not reminded. It costs a second fixed line in the alerts interface of ADR-0011, which today takes no text and has the one line "Rest is over", a change to ADR-0011's "nothing else uses notifications", the keeper's rules for one more alarm and their tests, and one device run each on Android and iOS. An inexact alarm is enough for it, so it needs nothing of "Alarms & reminders". Later, the alerts interface carries two kinds of alert, and every change to the rest alert must keep the reminder working. Privacy: the line is fixed and shows on the lock screen; it says a workout is open and nothing about his sets or his body. No safety, scoring or licence consequence.

**Pros of B:** Reminds him even when the app was killed · No new prompt · Nothing leaves the phone · No schema change.

**Cons of B:** Not for a man who never allowed the rest alert · ADR-0011 and its interface change · One more alarm to keep working.

**C in full.** He sees the same reminder as in B, and the phone's prompt for notifications when he taps Amen to start a workout, if he was never asked. Every man who starts a workout is asked once, so more men get reminders. It costs what B costs, and a change to ADR-0011's rule that the prompt comes only at his first rest, "never at app launch, when the workout page opens or when a workout starts", with its tests. Later, the prompt comes at a moment he is about to train, when he is least likely to read it, and a "no" there also turns off the rest alert. Privacy as B. No safety, scoring or licence consequence.

**Pros of C:** Reaches every man who allows notifications.

**Cons of C:** Changes when the app asks for the permission · A "no" at Amen turns off the rest alert too.

**D in full.** He gets the reminder from a server, also on his other phones. It needs S4a's account and sign-in, a server function that watches workouts in progress, and the phone sending each change of a workout in progress to the server. That is against the decided W1, that nothing in progress leaves the phone, which would have to change first, with the rules and tests of FNS-005. It needs a new dependency for server push (Firebase Cloud Messaging) and its permission. Later, every workout in progress is on a server, and two phones can change one workout, the problem W1 was decided to avoid. Privacy: what he does in a workout in progress is stored on a server. No safety, scoring or licence consequence beyond that.

**Pros of D:** Reaches all his phones.

**Cons of D:** Against the decided W1 · Needs S4a, a server function and a new dependency · Workouts in progress on a server.

## Answer

**B.** One reminder from the phone itself, "A workout is still in progress", two hours after the last change he made to it, and only if he has already allowed the rest alert's notifications.

Proposed by sfcsmithc-afk in [answer 259](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/259). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: any reminder of a workout left open, and the change B or C would make to ADR-0011 and to the proposed section of FNS-004 on the rest alert. Nothing is built until it is answered; the card on Train, with "Finish now" and "Discard", is built without it.

It does not decide how long a workout may stay open (decided: until he finishes or discards it), whether he may change a workout's length (record `2026-12-12-change-a-workouts-length`), or anything about the rest alert itself (record `2026-12-05-adr-0011-and-the-rest-alert-addition`).

## Source

The maintainer's note on his answer to record `2026-12-05-workout-never-finished` ([answer 194](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/194)), quoted in that record. Written as an open record by the overnight run of 2026-12-12, branch `claude/workout-finish-or-discard`, which builds answer A. ADR-0011 (`docs/architecture/ADR-0011-rest-alert-notifications.md`), sections 1, 3 and 5; FNS-004, its section on the rest alert.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 259](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/259), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
