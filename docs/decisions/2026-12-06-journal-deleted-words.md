---
kind: decision
decision_id: 2026-12-06-journal-deleted-words
title: When he deletes a journal entry, are its words removed from the app's files at once?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, drafting the rest of the journal as a proposed section of FNS-003, from item 3 of its open list
affects: FNS-003
supersedes: none
atlas_item: c-journal-deleted
code: Journal-Q3
option: A
proposed_by: sfcsmithc-afk
answer_number: 265
---

## Question

Deleting an entry empties its words and its question in the database and marks the row deleted (FNS-003, approved). But SQLite does not overwrite the space it frees, so the bytes of a deleted entry may stay in his database file until that space is used again, and the delete line promises no more than the app does. FNS-003 lists this as open since 2026-11-19 (item 3, "Deleted words on disk") with no record. The journal is not encrypted yet; Q8 asks for a design that encryption can be added to later. Phone backups stay on (decided 2026-11-17), so a backup made before the delete keeps the entry either way. The app's database writes recent changes to a write-ahead file first and folds them into the main file later, so an old copy of a page can also sit in that file for a while. Below the app, the phone's flash storage keeps its own old copies, which no app can reach or promise about. When he deletes a journal entry, are its words removed from the app's files at once?

- **A.** Yes, as far as the app can reach: the database overwrites the space it frees, and a cleanup after each journal delete empties the write-ahead file, at once or at the next start if something held it up. Claude's pick.
- **B.** No change: the words may stay in the file until the space is reused, and the delete line says so plainly.
- **C.** Encrypt the journal now, with a key the phone keeps, so that words left in the file, deleted or not, cannot be read without it.

**Why A:** a man who deletes a confession expects it gone, and the app can make sure it is gone from its own files at a small cost, while saying plainly what lies beyond its reach.

**A in full.** He sees nothing new; "Delete this entry" means what it says on his phone. It costs a small slice: SQLite's `secure_delete` turned on where the database is opened; after a journal delete, a checkpoint that folds the write-ahead file into the main file and cuts it to nothing. The delete itself is saved at once; the cleanup is a second step, and if another reader holds it up or the app is stopped first, a mark stored with the delete makes the app finish it when it next starts, before anything else reads the journal. Tests on a real file: the words are in neither file once the cleanup has run; a checkpoint held up by a reader and then the process killed is finished at the next start. Space freed before this build, by entries deleted earlier, is overwritten by one rewrite of the file at the upgrade. Later, every delete and change in the file writes a little more; on a phone this is small. Privacy: the words are gone from the app's files; what the phone's flash storage keeps underneath is beyond any app, and a backup made before the delete and an export he made still hold them. The delete line says no more than that. No safety, scoring or licence consequence.

**Pros of A:** Deleted words are really gone from the app's files · Small slice.

**Cons of A:** Cannot reach copies outside the app's own files.

**B in full.** He sees a delete line such as "Deleted. The words may stay in the phone's storage until it reuses the space." It costs a change of wording and a test. Later, encryption (Q8) does not reach words already left behind: the codec rewrites live entries on their next save, not the bytes of entries deleted before it came. Privacy: someone with his unlocked phone and forensic tools could find deleted words. No safety, scoring or licence consequence.

**Pros of B:** Only a wording change.

**Cons of B:** Deleted words may stay findable with forensic tools · Later encryption does not reach words left behind.

**C in full.** He sees nothing new, unless the key is lost, when his journal cannot be read. It costs much more: a key kept in the phone's secure store (Keychain on iOS, Keystore on Android), the codec FNS-003 already has for this, rewriting every live entry encrypted at the upgrade and then rewriting the whole database into a new file and removing the old one with its side files, so the plain copies of before, of deleted entries too, are gone; and tests of that upgrade on a file that holds earlier deleted words. A backup restored to a new phone has no key, so C also needs its own answer on restore: a journal that cannot be read there, or a key he keeps himself. A deleted entry's encrypted bytes could still be read while the key exists, so C includes A's overwrite on delete. Later, Q8's encryption is done; whether the journal ever syncs stays FNS-005's question. Privacy: the strongest at rest; a lost key means a lost journal, which the app has to say before it happens. No safety, scoring or licence consequence.

**Pros of C:** Words left in the file cannot be read without the key.

**Cons of C:** Costs much more · A lost key means a journal that cannot be read · Needs its own answer on restoring to a new phone.

## Answer

**A.** Yes, as far as the app can reach: the database overwrites the space it frees, and a cleanup after each journal delete empties the write-ahead file, at once or at the next start if something held it up.

Proposed by sfcsmithc-afk in [answer 265](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/265). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the "Deleted words do not stay in the file" item of the entry page in the proposed section "the rest of the journal" of FNS-003 (`docs/features/private-journal/requirements.md`), which marks it BLOCKED; item 3 of FNS-003's open list; and the Atlas item `c-journal-deleted`.

This record does not decide phone backups (answered on 2026-11-17), sync, or how the export file is kept (record `2026-12-06-journal-export`), and it does not approve the section.

## Source

FNS-003 (`docs/features/private-journal/requirements.md`, item 3 of its open list, and `design.md` on the text codec); Q8 on the Decisions page; the storage on `main` (`mobile/lib/src/storage/native_storage.dart`). Written as an open record by the overnight run of 2026-12-06 (decisions D1 and D4 of 2026-12-05), branch `claude/contract-journal`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 265](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/265), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
