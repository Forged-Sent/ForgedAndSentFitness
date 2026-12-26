---
kind: decision
decision_id: 2026-12-06-journal-export
title: How does he export his journal, and what does the file hold?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003
affects: FNS-003, FNS-005, FNS-002, FNS-004
supersedes: none
atlas_item: c-journal-export
code: Journal-Q4
option: A
proposed_by: sfcsmithc-afk
answer_number: 266
---

## Question

Q8 is decided: the journal is kept on the phone for the pilot, "with manual export". How the export works was never written: FNS-003 lists it as open (item 4), and the proposed S4a contract (FNS-005) offers an export at account deletion only "if the app already has one" and adds none. In the prototype "Download your data" in Settings makes a JSON, CSV or Markdown file, once a day, of his check-ins, points, settings, workouts, food, weigh-ins, PRs, lift notes, Rally posts and his journal with its tags and answered prayers (the screen's own description leaves the journal out, but the file has it); a single entry can be sent to a mentor, which is archived (D3a of 2026-11-30). Settings' contract is being written separately; B and C add to it. FNS-007 and FNS-008, proposed in pull request #109, keep screening answers, check-in answers and Stop · Pain records out of any export unless their own records say otherwise (`2026-11-24-fns-007-item-12-backups-sign-out-export`; FNS-008, item 8). How does he export his journal, and what does the file hold?

- **A.** "Export my journal" on the Journal page makes one readable text file of every entry, oldest first, with its date, time, question, tags and words, which he saves or sends with the phone share sheet after a line that the file is not protected. Claude's pick.
- **B.** One file from Settings, in a form a program can read back, of a closed list: which boxes he checked each day, his finished workouts with their sets, and his journal entries; nothing readable apart from it.
- **C.** Both: the readable journal file from the Journal page, and the full file from Settings.

**Why A:** it is the export Q8 promises, in the place he keeps the journal, in a form he can read in ten years, and it is the one S4a can offer when he deletes his account.

**A in full.** He sees "Export my journal" at the foot of the Journal page, a line that says the file can be read by anyone who gets it, and the phone's share sheet with a file named for the date. It costs a small slice: writing the file from the store, his own entries only, into a private folder of its own that the phone does not back up; deleting it when the share sheet closes, whether he sent it, cancelled or it failed, and emptying that folder each time the app starts, so a copy left by a crash or a kill does not outlive the next launch; and tests that every entry that is not deleted is in it, that a deleted one is not, that no copy is left after a cancel, a failure or a process killed mid-export, and that nothing is written to a log. Later, a full export of everything else is a question for Settings, and encryption (Q8's later step) does not change this file: it is his copy, in plain text. Privacy: the words leave the app's care the moment he sends the file; where it goes (a cloud drive, an email) is his choice, and the app says so. No safety, scoring or licence consequence.

**Pros of A:** The export Q8 promises, where he keeps the journal · Readable in ten years · S4a can offer it on account deletion.

**Cons of A:** The file can be read by anyone who gets it.

**B in full.** He sees "Export my data" in Settings and one file, readable by a program, of everything the app keeps for him. It costs more: a file format for each kind of data on the list, kept in step with every schema change, and tests for each, among them a test that a kind of stored data not on the list is not in the file; and the Settings contract, written separately, has to carry it. The list is closed, field by field: for a day, its date and which boxes he checked; for a workout, its date, exercises and sets as logged; for an entry, its date, question, words and tags. Never anything about his body or health (screening answers, check-in answers and Stop · Pain records stay as FNS-007's record on item 12 and FNS-008's item 8 decide), never nutrition, never a deleted entry, never the store's own change lists; anything added later is added by name, by its own record. Days and workouts leaving the phone in a file amends FNS-002 and FNS-004, which keep them on the phone, after the answer with prompt P18. Later, the same file can bring his data to a new phone, which is a question of its own. Privacy: as A, for everything at once, journal included, in a form that is hard to read by eye. No safety, scoring or licence consequence.

**Pros of B:** Everything the app keeps, in one file a program can read.

**Cons of B:** Costs more: a format kept in step with every schema change · Not easy for him to read.

**C in full.** He sees both. It costs A and B. Later, two formats to keep. Privacy as A and B. No safety, scoring or licence consequence.

**Pros of C:** He gets both kinds of file.

**Cons of C:** Costs A and B · Two formats to maintain.

In no choice is an export sent anywhere by the app itself, made without his tap, or offered to anyone else.

## Answer

**A.** "Export my journal" on the Journal page makes one readable text file of every entry, oldest first, with its date, time, question, tags and words, which he saves or sends with the phone share sheet after a line that the file is not protected.

Proposed by sfcsmithc-afk in [answer 266](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/266). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Export" item of the Journal page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED; item 4 of FNS-003's open list; the export FNS-005 offers at account deletion; and the Atlas item `c-journal-export`. B and C also add to the Settings contract, written separately.

This record does not decide sync or encryption (Q8, FNS-005), what else Settings exports, or phone backups (FNS-003, item 1, answered), and it does not approve the section.

## Source

Q8 on the Decisions page; FNS-003, item 4 of its open list; FNS-005 (`docs/features/sign-in-own-data-sync/requirements.md`) and the record `2026-11-19-s4a-account-deletion-in-s4a`; the maintainer's D3a of 2026-11-30; the prototype v254 (`drawExportSettings`, `jrShare` in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 266](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/266), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
