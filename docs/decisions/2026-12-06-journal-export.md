---
kind: decision
decision_id: 2026-12-06-journal-export
title: How does he export his journal, and what does the file hold?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003
affects: FNS-003, FNS-005
supersedes: none
atlas_item: c-journal-export
---

## Question

Q8 is decided: the journal is kept on the phone for the pilot, "with manual export". How the export works was never written: FNS-003 lists it as open (item 4), and the proposed S4a contract (FNS-005) offers an export at account deletion only "if the app already has one" and adds none. In the prototype "Download your data" in Settings makes a JSON, CSV or Markdown file of his check-ins, points, workouts, food, weigh-ins, PRs and Rally posts, once a day, and leaves his journal out; a single entry can be sent to a mentor, which is archived (D3a of 2026-11-30). Settings has a contract of its own. How does he export his journal, and what does the file hold?

- **A.** "Export my journal" on the Journal page makes one readable text file of every entry, oldest first, with its date, time, question, tags and words, which he saves or sends with the phone share sheet after a line that the file is not protected. Claude's pick.
- **B.** One file of all his data from Settings (days, workouts and journal, and later whatever else is kept on the phone), in a form a program can read back, with nothing readable apart from it.
- **C.** Both: the readable journal file from the Journal page, and the full file from Settings.

**Why A:** it is the export Q8 promises, in the place he keeps the journal, in a form he can read in ten years, and it is the one S4a can offer when he deletes his account.

**A in full.** He sees "Export my journal" at the foot of the Journal page, a line that says the file can be read by anyone who gets it, and the phone's share sheet with a file named for the date. It costs a small slice: writing the file from the store, the share sheet, and tests that every entry that is not deleted is in it, that a deleted one is not, and that nothing is written to a log. Later, a full export of everything else is a question for Settings, and encryption (Q8's later step) does not change this file: it is his copy, in plain text. Privacy: the words leave the app's care the moment he sends the file; where it goes (a cloud drive, an email) is his choice, and the app says so. No safety, scoring or licence consequence.

**B in full.** He sees "Export my data" in Settings and one file, readable by a program, of everything the app keeps for him. It costs more: a file format for every table, kept in step with every schema change, and tests for each; and the Settings contract has to carry it. Later, the same file can bring his data to a new phone, which is a question of its own. Privacy: as A, for everything at once, journal included, in a form that is hard to read by eye. No safety, scoring or licence consequence.

**C in full.** He sees both. It costs A and B. Later, two formats to keep. Privacy as A and B. No safety, scoring or licence consequence.

In no choice is an export sent anywhere by the app itself, made without his tap, or offered to anyone else.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Export" item of the Journal page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED; item 4 of FNS-003's open list; the export FNS-005 offers at account deletion; and the Atlas item `c-journal-export`. B and C also add to the Settings contract, written separately.

This record does not decide sync or encryption (Q8, FNS-005), what else Settings exports, or phone backups (FNS-003, item 1, answered), and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-003, item 4 of its open list; FNS-005 (`docs/features/sign-in-own-data-sync/requirements.md`) and the record `2026-11-19-s4a-account-deletion-in-s4a`; the maintainer's D3a of 2026-11-30; the prototype v254 (`drawExportSettings`, `jrShare` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.
