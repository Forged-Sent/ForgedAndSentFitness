---
kind: decision
decision_id: 2026-12-06-journal-deleted-words
title: When he deletes a journal entry, are its words removed from the phone's storage at once?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003, from item 3 of its open list
affects: FNS-003
supersedes: none
atlas_item: c-journal-deleted
---

## Question

Deleting an entry empties its words and its question in the database and marks the row deleted (FNS-003, approved). But SQLite does not overwrite the space it frees, so the bytes of a deleted entry may stay in his database file until that space is used again, and the delete line promises no more than the app does. FNS-003 lists this as open since 2026-11-19 (item 3, "Deleted words on disk") with no record. The journal is not encrypted yet; Q8 asks for a design that encryption can be added to later. Phone backups stay on (decided 2026-11-17), so a backup made before the delete keeps the entry either way. When he deletes a journal entry, are its words removed from the phone's storage at once?

- **A.** Yes: the database overwrites freed space as it frees it, so the words of a deleted entry are gone from his file when the delete is saved. Claude's pick.
- **B.** No change: the words may stay in the file until the space is reused, and the delete line says so plainly.
- **C.** Encrypt the journal now, with a key the phone keeps, so that words left in the file, deleted or not, cannot be read without it.

**Why A:** a man who deletes a confession expects it gone, and SQLite can do that with one setting at a small cost.

**A in full.** He sees nothing new; "Delete this entry" means what it says on his phone. It costs a small slice: SQLite's `secure_delete` turned on for his database file, a test that a deleted entry's words are not in the file's bytes after the delete, and a check of the write-ahead file, which holds recent changes until they are folded into the file. Later, every delete and change in the file writes a little more; on a phone this is small. Privacy: the words are gone from this phone; a backup made before the delete, and an export he made, still hold them, and the line says so. No safety, scoring or licence consequence.

**B in full.** He sees a delete line such as "Deleted. The words may stay in the phone's storage until it reuses the space." It costs a change of wording and a test. Later, encryption (Q8) makes the leftover bytes unreadable when it comes. Privacy: someone with his unlocked phone and forensic tools could find deleted words. No safety, scoring or licence consequence.

**C in full.** He sees nothing new, unless the key is lost, when his journal cannot be read. It costs much more: a key kept in the phone's secure store (Keychain on iOS, Keystore on Android), the codec FNS-003 already has for this, what happens to the journal when a backup is restored to a new phone without the key, and tests. Later, Q8's encryption is done, and sync (FNS-005) can carry entries the server cannot read. Privacy: the strongest; a lost key means a lost journal, which the app has to say before it happens. No safety, scoring or licence consequence.

## Answer

Not answered yet.

## Consequences

What waits on it: the "Deleted words do not stay in the file" item of the entry page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED; item 3 of FNS-003's open list; and the Atlas item `c-journal-deleted`.

This record does not decide phone backups (answered on 2026-11-17), sync, or how the export file is kept (record `2026-12-06-journal-export`), and it does not approve the section.

## Source

FNS-003 (`docs/features/private-journal/requirements.md`, item 3 of its open list, and `design.md` on the text codec); Q8 on the Decisions page; the storage on `main` (`mobile/lib/src/storage/native_storage.dart`). Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.
