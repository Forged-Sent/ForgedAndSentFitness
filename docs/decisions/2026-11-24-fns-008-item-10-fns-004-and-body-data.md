---
kind: decision
decision_id: 2026-11-24-fns-008-item-10-fns-004-and-body-data
title: Is FNS-004 amended so the app may store check-in answers and Stop Pain taps?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008, FNS-004
supersedes: none
code: Check-in-Q1
---

## Question

Item 10 of [FNS-008](../features/session-check-in-and-pain/requirements.md): the approved workout contract, [FNS-004](../features/workout-logging/feature.md), says "The app stores and asks for nothing about his body". The check-in and pain flow stores check-in answers and Stop Pain taps in the same Flutter app, on the phone only. Is FNS-004 amended for them, in the pull request that builds FNS-008? Decided around it: the flow is built in the Flutter app (record `2026-11-28-fns-008-item-9-flutter`); nothing is built to report pain, and nothing leaves the phone (record `2026-11-28-fns-008-item-8-he-asks-the-men`); no pain location is asked or stored (the maintainer's decision of 2026-11-24). For the journal (FNS-003) "device-only" means never on the project's servers and never in scoring (the maintainer, 2026-11-17); whether these answers go into the phone's own backup is a question of its own (record `2026-12-06-fns-008-phone-backups`).

- **A.** Yes, in the pull request that builds FNS-008: FNS-004 then says the app also keeps his check-in answers and Stop Pain taps, on the phone only, in tables no sync reads.
- **B.** Yes, but first, in a small pull request of its own, so the change to an approved contract is approved before any FNS-008 code is written.
- **C.** Yes, narrower: the app keeps only what the screens need, what the check led to, what he chose and which lift he stopped, and forgets his answers on sleep, soreness, pain and drive once he has chosen. Claude's pick.

**Why C:** he sees the same screens and the phone keeps the least about his body, because nothing reads his answers once he has chosen (record `2026-11-28-fns-008-item-8-he-asks-the-men`).

**A in full.** He sees the check, the rest and lighter screens and Stop Pain as FNS-008 describes them. In the same pull request as the code, FNS-004's line is changed to say what is kept: for each session his four answers, whether he skipped the check and what he chose; for each Stop Pain tap the lift, the time and whether he skipped or ended; and nothing else about his body. It costs no more than FNS-008 already plans: two tables of their own in his database file, apart from the workout tables, with a migration and a test that no sync request carries them. Later, the amendment and the code are approved by one merge. Privacy: health-related answers are kept on the phone, in his own file, never on the project's servers and never in scoring; whether the phone's own backup copies them waits on record `2026-12-06-fns-008-phone-backups`. No safety, scoring or licence consequence.

**Pros of A:** One approval, with the code.

**Cons of A:** Keeps all four answers and stop times.

**B in full.** He sees what A gives him, and the same is kept. It costs one more small pull request that changes only FNS-004's page, before FNS-008 is built; because nothing is built then, the page has to call the storage planned, not existing, until the build merges. Later, two approvals instead of one, and a page that describes planned storage between them. Privacy as A. No safety, scoring or licence consequence.

**Pros of B:** The contract change is approved before any code.

**Cons of B:** Two approvals · A page describing planned storage in between.

**C in full.** He sees the same screens. Once he has chosen, the phone keeps what the check led to (rest, the lighter suggestion, or as written), what he chose, and which lifts he stopped in that workout; his answers on sleep, soreness, pain and drive, and the time of a stop, are not kept. FNS-004 is amended to say exactly that. If he taps "Change my answer" after choosing, the check starts empty rather than with his earlier answers. It costs about what A costs, with smaller tables, a change to FNS-008's design, which lists the answers as kept, and a test that they are gone once he has chosen. Later, if the maintainer ever wants a man to see his own check-ins over time, or to set the pilot's numbers from them, nothing earlier is there. Privacy: the least about his body is kept on the phone, and so the least can reach a backup, whatever record `2026-12-06-fns-008-phone-backups` decides. No safety, scoring or licence consequence.

**Pros of C:** Keeps the least about his body · Same screens.

**Cons of C:** Tapping "Change my answer" starts the check again.

## Answer

Not answered yet.

## Consequences

FNS-008 cannot be built in Flutter while FNS-004 says the app stores nothing about his body. The amendment is the maintainer's to approve.

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
