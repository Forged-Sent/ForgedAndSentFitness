# Private journal: design

Part of [FNS-003](requirements.md). Approved by the maintainer on 2026-11-19; the record is on that page.

## Data

Two tables in the member's Drift database (`mobile/lib/src/storage/app_database.dart`), added at schema version 2.

| Table | One row is | Key | Holds text |
|---|---|---|---|
| `journal_entries` | What one entry says now | Entry id: a UUID made once on the phone | Yes: `body` and `prompt` |
| `journal_changes` | One save or one delete, in order | Change id: a UUID made per tap | No |

`journal_entries` columns: `id`, `owner_id`, `day` (local date first saved), `created_at_utc_ms` and `utc_offset_minutes` (the instant and the phone's offset, kept apart as completions are), `body`, `body_format`, `source` (`devotional`, `pen` or, since the button on a finished workout, `workout`), `prompt` (the reflection question, or the workout's date and title), `edited_at_utc_ms`, `deleted_at_utc_ms`, `revision`.

`journal_changes` columns: `id`, `owner_id`, `entry_id`, `kind` (`save` or `delete`), `revision` (the entry's revision after the change), `counter` (unique, this database's order of journal changes), `at_utc_ms`, `utc_offset_minutes`.

**One transaction.** `JournalRepository.apply(change)` writes the change row and the entry row together or not at all. The screen says "Saved" only after it returns.

**Rules**, the same in the Drift store and the in-memory one, held by one set of tests run against both:

- A save for an id with no entry makes the entry.
- A save for an existing entry replaces its text, sets the edited time and raises the revision. Its day, created time, source and question do not change.
- A delete empties `body` and `prompt`, sets the deleted time and raises the revision.
- A change whose id is already stored changes nothing. The screens use this: trying the same words again after a failed save sends the same change id, so a save that was stored without its answer coming back is not stored a second time. Different words are a new change to the same entry.
- A change to a deleted entry, or to another owner's entry, changes nothing.

## Why this shape (decision Q8)

Q8 asks for device-only storage now, and a design that sync and encryption can be added to without a rework.

- **Encryption later.** The text passes through `JournalBodyCodec` at the repository, and each row records the format it was written in (`plain-v1` today). An encrypting codec is a second implementation that still reads `plain-v1` rows and re-writes them on the next save. No table, repository interface, view model or screen changes. A test does this with a stand-in codec.
- **Sync later.** Entries have stable client-made ids and a revision; deletes leave an empty tombstone; `journal_changes` is the ordered list a sync would send from. None of that is sent anywhere today.
- **Why the change list holds no text.** An append-only log that carried the words would keep them after he deleted the entry.

**Considered and not chosen:** one table with upsert by id (enough for "a retry never makes a second entry", but nothing for a sync to work from, and it departs from the event-plus-state rule the project uses for completions); events that carry the text (deleted words would live on in the log).

**Migration.** Version 1 to 2 creates both tables inside one transaction and skips a table that already exists, so an update that was cut off partway finishes on the next launch instead of failing on every launch. The schema of each version is frozen as a file in `mobile/drift_schemas/` (`drift_dev schema dump`), and `schema_migration_test.dart` uses Drift's schema verifier to check that a version 1 file ends up with exactly the frozen version 2, and that a new install has the same. The commands are in `mobile/README.md`.

**A draft that is out of date does not replace newer words.** If a save under the reading was stored without its answer coming back, the box still holds the draft while the entry is already in his journal, where he can change it. So a save from the draft names every change the draft has sent for its entry (`JournalChange.knownChanges`), and the store applies it only if the entry does not exist yet or its latest change is one of those. Otherwise it writes nothing and answers `changedElsewhere`. A save from the entry page is guarded the same way and also names the revision its box was filled from (`JournalChange.baseRevision`): it is applied if the entry is still at that revision, or if its latest change is one the page itself sent. The Walk tab and Today each keep their own pages, so the same entry can be open twice; the page that saves second is refused, keeps what he typed, and goes on as a new entry. The draft then lets go of the entry's id, as it already does when its entry was deleted: his words stay in the box, the box says they are not saved, and the next save writes a separate entry. The same change sent again is still recognised by its id first, so retrying the same words changes nothing, with two exceptions inside that check. A stored save whose entry has since been deleted is answered `entryGone`, not `duplicate`, so no screen says "Saved" for words that are not in the journal. And a stored change is admitted only to its own owner and for its own entry; anyone else gets `entryGone`, the answer for an entry that is not his. All of this is checked inside the transaction, in both stores, by the tests both run. A save that names neither a revision nor any change is applied whatever the history; no screen sends one.

## Trust boundaries

- The journal feature and `mobile/lib/src/storage/` import no Firebase SDK. `mobile/lib/src/firebase/` imports nothing from the app, so it cannot reach an entry. A test fails if either changes.
- Failures are caught without logging the error, because a database error message can quote the statement's values. The Drift store goes one step further and never lets that error out: `apply` catches whatever the database throws and throws a bare `JournalStoreFailure`, so a later caller that logs or reports errors cannot carry his words off. Tests refuse an insert, an update and a delete and check the error that comes back.
- `JournalEntry.toString`, `JournalChange.toString` and the database row class `JournalEntryRow` (written by hand for this reason) print lengths, not words. Drift's generated `JournalEntriesCompanion`, the object a write is built from, still prints its values; nothing prints one, and no app code prints or logs at all, which a test holds.

## Screens and state

| Screen | File | State |
|---|---|---|
| "Write it down" under the reading | `features/journal/presentation/write_it_down.dart` | `devotionalDraftProvider`: text, status (idle, empty, saving, saved, failed), and the entry id and time made at the first save attempt |
| Journal page, `/walk` (the Walk tab) and `/today/journal` | `journal_page.dart` | `journalEntriesProvider`, a stream from the store. One page, routed twice by `_journalRoute` in `fs_router.dart`; on Walk it has no Back |
| Entry page, `new` and `entry/:entryId` under either Journal page | `journal_entry_page.dart` | Its own: the box, busy, message, the revision and the words the box was filled with, and for a new entry the id and time made at the first save attempt |

The shared box is `FsTextArea` in the design system. Its length limit and the save's are the same measure, UTF-16 code units, as the prototype's `maxlength` is, so the box never accepts what the save refuses. An edit in the middle of a full box is refused, not made to fit by cutting words from the end. The box asks the keyboard not to learn from what is typed (`enableIMEPersonalizedLearning: false`); Android keyboards honor that, and iOS has no such setting.

**A page that holds him is not left by a tab tap.** While a save or a delete is on its way the entry page refuses Back, from the moment he taps and not only once the page is drawn again (`StayWhileBusy`, a `PopEntry` on its route). Tapping the tab he is already on returns that tab to its first page, which would close the page as surely as Back, so `fs_router.dart` asks the page on top of that tab's stack first and does nothing while it refuses. The rule is about the page, not the journal: any page that refuses Back this way is treated the same.

**An entry deleted somewhere else while it is open.** The entry page remembers the words its box was filled with. If the entry disappears from the list while the box holds other words, those are his and unsaved: the page keeps the box, shows the sentence for a refused save and goes on as a new entry. Otherwise it shows that the entry is gone.

**Retrying a read in an open editor.** `journal_entry_page.dart` invalidates the owner’s Journal stream from the error state. Loading and errors show a status without the entry’s contents. The current draft and base revision stay in the editor’s state, and a recovered read never rebases a draft onto newer words. The save and tombstone rules still apply. A store change expires the editor and blocks any retry callback held by the old screen.

**Which question an entry answers.** The draft takes the reflection question on screen when he begins to write and keeps it. If midnight passes and the page moves to the next day's reading before he saves, the box still shows, and the entry still records, the question he was answering. The entry is filed under the date of the save (decision Q9).

**The reading's scroll.** A text box scrolls inside itself. The reading unlocks Amen when its own scroll reaches the end, so it now ignores scroll events that come from a box inside it. Without that, the empty journal box (which has nothing to scroll) unlocked Amen at once; the existing Amen tests caught it.

## Differences from the prototype

| Difference | Kind |
|---|---|
| The editor is a page, not a dialog | Platform adaptation: keyboard and Android back |
| Discard takes a second tap instead of a confirm box | Adaptation: the app has no dialog component yet (`FsDialog` is planned) |
| No 15-second deadline and no "still awaiting confirmation" state | Adaptation: a local transaction commits or fails at once; the prototype waits on a network write |
| Save from the pen or New entry | [Journal-Q2 A](../../decisions/2026-12-06-journal-after-a-save.md) replaces the original landing with the saved entry and three shortcuts. The entry page uses the owner’s current entry by ID. A stale confirmation cannot restore a deleted entry. |
| The saved message has no check mark glyph | Adaptation: a screen reader would read the glyph |
| Empty-state text names "New entry" and today's reading, not "the pen at the top of any page" | The pen works only on Today so far |
| Tags, prayer tabs, search, "On this day", sharing | Out of scope in P06 |

**Rollback restriction:** A single saved v2 entry, even without tags, can make the entire journal stream unreadable to an older app. Never roll back to a reader without v2 support. After the first Sabbath self-check is saved, even a build that reads v2 bodies must also recognize the `watch` journal source. A reader that rejects that source can fail to load the whole journal. Never roll back to a build without both capabilities after a self-check has been saved. The data remains intact and is readable again with the current app.

## Journal additions after the original approval

The original approval of 2026-11-19 predates these additions. Tags and prayers, the saved card, “On this day”, native deleted-word cleanup and “Write about this workout” are implemented under separate decisions. Search remains proposed. The private Sabbath self-check is implemented. Export and the self-check’s share step still need implementation. See [requirements.md](requirements.md) for each decision and its status.

- **Tags and answered dates.** The Prayer tag identifies a prayer. Each save encodes the words, explicit tags and optional answer date with `JournalContentCodec` and then `JournalBodyCodec`. The existing `body_format` distinguishes `entry-v2/<codec>` from legacy text, including prose that looks like JSON. Every new save uses the same format whether tagged or untagged. A build predating tags cannot read a resaved entry. Unknown fields, duplicate keys, unknown or repeated tags and invalid dates fail closed without quoting content. This format change needs no schema migration. The pilot remains unencrypted on the device under Q8, with the existing backup policy.
- **Concurrency and deletion.** Each mark, undo and edit has a change ID and uses the entry's revision. A repeated request cannot toggle the state again. When a stale edit has unchanged words, he must reopen the current entry. If he changed the words, the editor offers to save his draft as a separate entry. Only an explicit Save creates that entry with his selected tags and no answer date. A tag change alone cannot restore deleted words. Marking changes neither the words nor their edit timestamp. No tag or answer date enters the change list. A delete clears the body and prompt in the tombstone transaction. No journal data is used for scores or sent to a group or the sync outbox.
- **After a save** `presentation/journal_entry_page.dart` checks the saved entry ID against a fresh owner-scoped list before showing its excerpt or status. On a failed read, the card hides both. Retry only reads and must still be in the same store.
- **On this day** uses the live list on the Journal page under [Journal-Q5 A](../../decisions/2026-12-06-journal-on-this-day.md). A tag filter hides the reminder. Read it checks the current local day, store and entry again before opening it. No copy of the text, search index or history of views is stored. Search remains proposed.
- **Export design** (record `2026-12-06-journal-export`): written from the store by the repository, his own entries that are not deleted only, decoded through the codec, into a private folder of its own that the phone does not back up; the share sheet takes the file, and the file is deleted when the sheet closes, whether he sent it, cancelled or it failed; the folder is emptied at every start, so a copy left by a crash does not outlive the next launch; nothing is logged while it is written.
- **Deleted words** (record `2026-12-06-journal-deleted-words`, decided 2026-12-26, choice A; built): `PRAGMA secure_delete = ON` is set as the file is opened, before anything else runs in it (`openAppDatabase` in `mobile/lib/src/storage/native_storage.dart`), so SQLite writes zeros over what a change frees, in that change's own transaction. The file is in SQLite's default journal mode, `delete`: the record spoke of a write-ahead file, and there is none, so its checkpoint, its mark and the finish at the next start are not built. A test pins the mode. After the file is opened and read once, `VACUUM` rewrites it a single time, for space that earlier builds freed; the setting `freed_space_overwritten` says it is done. That is not a schema version, since no table changes. Until the setting is present, the native store retries at startup and immediately after a stored journal delete, including a replay. That covers copies left in old free space when an earlier build shortened a still-live entry. The retry runs outside the successful delete transaction. Failure leaves cleanup pending and cannot turn the delete into a failed write. A successful rewrite whose marker could not be saved is repeated. The tests read the bytes of the real files: one entry changed and deleted, 160 changes of entries of sampled lengths, the longest entry the app takes, an entry deleted before this build, a rewrite held up by another reader, a delete and replay after a blocked upgrade, a mark that could not be stored, and a delete that is not stored.
- **The self-check** uses one ordinary entry with source `watch` and question “Sabbath self-check”. The Journal reads the weekly Sabbath from the stored plan and finds any matching entry by its recorded date in that owner’s live list. The draft’s Sabbath determines whether it can stay open after midnight. The first valid Save captures the entry’s own date, UTC instant and offset for all retries. The save checks the draft’s Sabbath, the entry’s first-save date and any late save associated with that Sabbath. The current store keeps only the late entry ID and Sabbath date in memory. A fresh read excludes deleted entries, and replacing the store drops the associations. Deletion and private storage use the same paths as other entries. A separate delivery step under [Journal-Q6 B](../../decisions/2026-12-06-journal-sabbath-self-check.md) still needs an approved platform handoff. Before it can run, verify the owner, saved revision and exact preview again. Cancel on deletion, change or an unreadable revision.
