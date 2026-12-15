---
kind: decision
decision_id: 2026-11-24-fns-007-item-12-backups-sign-out-export
title: What happens to the screening answers in phone backups, at sign-out and in an export?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-007 draft of 2026-11-24, pull request 100
affects: FNS-007, FNS-005
supersedes: none
code: Plan-Q2
---

## Question

Item 12 of [FNS-007](../features/plan-setup-and-screening/requirements.md): the screening answers (the four red-flag answers, the body areas, whether plan building is stopped) stay on the phone, in a table of their own in his database file (FNS-007's design). What happens to them in the phone's own backup, at sign-out, and in an export? For the journal ([FNS-003](../features/private-journal/requirements.md)) the maintainer decided on 2026-11-17 that the phone's own backups stay on, "device-only" meaning never on our servers and never in scoring; that answer is not assumed to carry over here. At sign-out his file stays on the phone, locked to his account, and "Sign out and erase this phone" is a separate action (record `2026-11-19-s4a-sign-out-keeps-file-and-separate-erase`, for FNS-005, proposed); every choice below keeps that, so they differ on backups and export. Decision Q8 names a manual export for the pilot; none is built or scheduled.

- **A.** As the journal and the rest of his file: his phone backup copies the answers where he has it on, they stay locked on the phone at sign-out, and an export, once one exists, includes them.
- **B.** As the journal for backups and sign-out, and left out of any export. Claude's pick.
- **C.** Kept out of the phone backup: a phone restored from a backup has no health check for him; at sign-out they stay locked on the phone; no export includes them.

**Why B:** it treats the answers as the maintainer treated the journal on 2026-11-17, and keeps health answers out of a file made to leave the phone.

**A in full.** He sees nothing different from the journal. With his phone's backup on, his Google or iCloud backup, or a computer backup, holds his file, screening answers included, not encrypted by the app (FNS-003, item 1), and a phone restored from it has his plan and his health check. At sign-out they stay in his file, locked to his account; "Sign out and erase this phone" removes them from that phone and not from a backup (FNS-005). An export, when one is built, carries them with the rest of his data. It costs nothing now. Later, any export he sends to someone carries his health answers, and leaving them out then changes what an export holds. Privacy: the answers reach his own backup account and any file he exports, never a project server, a group or a board. Safety: on a restored phone his old answers stand until he changes them. No scoring or licence consequence.

**Pros of A:** Same as the journal; restored phones keep his health check.

**Cons of A:** Health answers are in his phone backup and in any export.

**B in full.** Backups and sign-out as A. An export, when one is built, leaves the screening answers out and says so. It costs one rule in the export and a test that no screening answer is in it. Later, if he asks for all of his data, his health answers have to reach him another way, or the rule changes. Privacy: the answers reach his own backup account, never an export, a project server, a group or a board. Safety: as A. No scoring or licence consequence.

**Pros of B:** Treats the answers as the journal is treated · Health answers never go in an exported file.

**Cons of B:** If he asks for all his data, his health answers must reach him another way.

**C in full.** The answers are kept in a second file on the phone that the phone backup leaves out. A phone restored from a backup has his plan but no health check, so what he sees then is what record `2026-11-24-fns-007-existing-plan-and-health-check` decides for a man with a plan and no check. At sign-out they stay on the phone, locked with his file; "Sign out and erase this phone" removes both files. No export includes them. It costs a second database file with its own migration and restart tests, a backup rule for that file on Android and on iOS, and an erase that reaches both files; FNS-007's design keeps them as a table in his one file today. Later, every migration, erase and account deletion has two files to handle. Privacy: the answers never reach a backup or an export. Safety: on a new phone his old answers do not carry over unasked. No scoring or licence consequence.

**Pros of C:** Health answers never leave the phone, even in backups.

**Cons of C:** A restored phone has no health check · A second file to manage.

## Answer

Not answered yet.

## Consequences

Until it is answered, nothing is assumed: the screening record is not added to any export, and its handling at sign-out follows whatever the sign-in contract (FNS-005, proposed) does with his file.

## Source

Raised as a BLOCKED item of FNS-007 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
