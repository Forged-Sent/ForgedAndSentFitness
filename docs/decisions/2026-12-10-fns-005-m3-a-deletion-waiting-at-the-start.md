---
kind: decision
decision_id: 2026-12-10-fns-005-m3-a-deletion-waiting-at-the-start
title: What the phone does at a start while its account deletion is still waiting for the server's answer
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the Mac session's review of FNS-005 on 2026-12-10 (its finding M3), asked for as an open record by the maintainer's decision D9
affects: FNS-005
supersedes: none
option: A
updated: FNS-005, P19
---

## Question

When he confirms "Delete my account" on a phone, it writes an erase record marked "waiting for the server" and sends the request ([FNS-005](../features/sign-in-own-data-sync/design.md), Account deletion, the phone's steps 1 to 5). At every start, a record with that mark makes the phone send the same request again, and it erases his file only on "recorded" naming that id. Nothing says what happens at a start when that send gets no answer (no network, or the server slow): whether his file is opened, whether the sync worker runs, what he sees, and where this stands against the first-launch terms page, which only "finishing a recorded erase and an interrupted move" come before (design, "The page"). What should the phone do?

- **A.** His file stays closed and the sync worker does not run. Before every other screen, the terms page included, the app shows "Your account is being deleted. This phone is waiting for the server's answer.", with "Try again". When "recorded" comes, the erase runs; on a definite refusal, the record is removed and the app opens as usual. Claude's pick.
- **B.** His file opens as usual, with a line on Today that his deletion is waiting; the sync worker does not run until an answer comes.
- **C.** The phone shows the signed-out profile, as after a sign-out, while the record waits; his file stays closed.

**Why A:** he confirmed that this phone's copy is to be erased, so nothing of it is shown or sent while the answer is outstanding, and the screen tells him why the app is not opening.

**A in full.** What he sees: one screen with that line and "Try again", at every start until an answer names the id; nothing of his file. Cost: one screen and its state at the start, tests of a start with no answer, with "recorded" and with a refusal, before the terms page. Harder later: nothing much. Privacy: his file is never opened while the deletion he confirmed waits for a definite answer (K61).

**B in full.** What he sees: the app as usual, with a line about the deletion. Cost: a line on Today and a hold on the worker. Harder later: the app works on a file he asked to erase, and what he records meanwhile is erased with it. Privacy: his file is read after he confirmed its erase.

**C in full.** What he sees: the signed-out profile, as if he had signed out. Cost: the start path picks the profile. Harder later: he may record days into the profile while waiting, and a refusal later must take him back to his file. Privacy: his file stays closed.

## Answer

> K46: A, kept as an accepted limit. The time checks come first, and a second phone that is refused tells him to check the phone's date and time and keeps his file closed. M3: A, as the record says. This comment is the decision, recorded as D10.

## Consequences

Choice A (D10, record `2026-12-10-d10-fns-005-k46-a-accepted-limit-and-m3-a`): at a start with a waiting erase record and no answer, his file stays closed and the sync worker does not run; before every other screen, the terms page included, the app shows "Your account is being deleted. This phone is waiting for the server's answer." with "Try again"; "recorded" naming the id runs the erase; a definite refusal removes the record and the app opens as usual, unless its answer says a deletion is under way (K46, K63, K84). FNS-005's design (the start's steps, "The page" and the sync worker's start), its tests on the tasks page and P19's slice 10 say so in the pull request that answers this record, and K58 moves to the review history as fixed. Nothing before slice 10 waits on it. This record does not approve FNS-005.

## Source

Finding M3 of the Mac session's review of FNS-005 (pull request 168), 2026-12-10, still standing at `52c9e12`; asked for as an open record by the maintainer's decision D9 of 2026-12-10.

Answered in the maintainer's comment of 2026-12-10 on pull request 168, quoted whole above, which he names D10. His merge of that pull request approves this record; it does not approve FNS-005.
