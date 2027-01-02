import 'package:drift/drift.dart';

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../domain/journal_entry.dart';
import 'journal_body_codec.dart';
import 'journal_repository.dart';

/// Journal entries in the member's SQLite file, through Drift.
///
/// A change and the entry it produces are written in one transaction, so
/// the app can never show an entry as saved without the row that holds
/// it. His words, his tags and a prayer's answered date pass together
/// through [JournalContentCodec], and so through the [JournalBodyCodec], on
/// their way in and out; no other column holds them.
/// A change that fails is reported as a bare [JournalStoreFailure]: the
/// database's own error is dropped, because it can quote what he wrote.
class DriftJournalRepository implements JournalRepository {
  DriftJournalRepository(
    this._db, {
    JournalBodyCodec codec = const PlainJournalBodyCodec(),
    Future<void> Function()? afterDelete,
  }) : _codec = codec,
       _content = JournalContentCodec(codec),
       _afterDelete = afterDelete;

  final _generations = JournalGenerations();

  @override
  int generation(String ownerId) => _generations.current(ownerId);

  @override
  Stream<int> watchGeneration(String ownerId) => _generations.watch(ownerId);

  final AppDatabase _db;
  final JournalBodyCodec _codec;
  final JournalContentCodec _content;

  /// Cleans up what the file may still hold of a deleted entry. Runs once
  /// the delete is stored, outside its transaction. Null where there is
  /// nothing to clean.
  final Future<void> Function()? _afterDelete;

  @override
  bool get durable => true;

  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) {
    final query = _db.select(_db.journalEntries)
      ..where((t) => t.ownerId.equals(ownerId) & t.deletedAtUtcMs.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAtUtcMs),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map((rows) => rows.map(_entry).toList());
  }

  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    final row = await _row(entryId);
    if (row == null || row.ownerId != ownerId || row.deletedAtUtcMs != null) {
      return null;
    }
    return _entry(row);
  }

  @override
  Future<JournalOutcome> apply(JournalChange change) async {
    final JournalOutcome outcome;
    try {
      outcome = await _apply(change);
    } catch (_) {
      // SQLite's error text can quote the values of the statement that
      // failed, his words among them. It goes no further than here.
      throw const JournalStoreFailure();
    }
    if (outcome == JournalOutcome.applied) _generations.changed(change.ownerId);
    // A delete sent again is stored too, and its cleanup may have failed.
    if (change.kind == JournalChangeKind.delete &&
        (outcome == JournalOutcome.applied ||
            outcome == JournalOutcome.duplicate)) {
      try {
        await _afterDelete?.call();
      } catch (_) {
        // The delete is stored, whatever became of the cleanup.
      }
    }
    return outcome;
  }

  Future<JournalOutcome> _apply(JournalChange change) {
    return _db.transaction(() async {
      final stored = await (_db.select(
        _db.journalChanges,
      )..where((t) => t.id.equals(change.id))).getSingleOrNull();
      final current = await _row(change.entryId);
      if (stored != null) {
        // Only its own owner and entry may hear that a change is stored.
        // Anything else gets the answer an unknown change would get for
        // an entry that is not the asker's.
        if (stored.ownerId != change.ownerId ||
            stored.entryId != change.entryId) {
          return JournalOutcome.entryGone;
        }
        // A save that was stored, and whose entry he has deleted since:
        // those words are not in his journal, so this is not "saved".
        if (change.kind == JournalChangeKind.save &&
            (current == null || current.deletedAtUtcMs != null)) {
          return JournalOutcome.entryGone;
        }
        return JournalOutcome.duplicate;
      }

      if (current != null &&
          (current.deletedAtUtcMs != null ||
              current.ownerId != change.ownerId)) {
        return JournalOutcome.entryGone;
      }

      // A writer that may be out of date says what it knows of the entry:
      // the revision its words were filled from, the changes it has sent,
      // or both. If the entry is not at that revision and its latest
      // change is not one of those, it was changed somewhere else since,
      // and those words are not replaced.
      if (change.guarded &&
          current != null &&
          current.revision != change.baseRevision) {
        final known = change.knownChanges ?? const <String>{};
        final latest =
            await (_db.select(_db.journalChanges)
                  ..where((t) => t.entryId.equals(change.entryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.counter)])
                  ..limit(1))
                .getSingleOrNull();
        if (latest == null || !known.contains(latest.id)) {
          return JournalOutcome.changedElsewhere;
        }
      }

      final atMs = change.atUtc.millisecondsSinceEpoch;
      final int revision;
      switch (change.kind) {
        case JournalChangeKind.save:
          // His words, his tags and the answered date are read and written
          // together, as one content through the codec.
          final before = current == null
              ? null
              : _content.decode(current.body, current.bodyFormat);
          final after = JournalContent.after(change, before);
          if (after == null) {
            // "Mark answered" or "Undo" for no entry, or for one that is
            // not tagged Prayer. Nothing is written.
            return current == null
                ? JournalOutcome.entryGone
                : JournalOutcome.changedElsewhere;
          }
          final encoded = _content.encode(after);
          revision = (current?.revision ?? 0) + 1;
          if (current == null) {
            await _db
                .into(_db.journalEntries)
                .insert(
                  JournalEntriesCompanion.insert(
                    id: change.entryId,
                    ownerId: change.ownerId,
                    day: change.day.iso,
                    createdAtUtcMs: atMs,
                    utcOffsetMinutes: change.utcOffset.inMinutes,
                    body: encoded.body,
                    bodyFormat: encoded.format,
                    source: change.source.stored,
                    prompt: change.prompt,
                    revision: revision,
                  ),
                );
          } else {
            await (_db.update(
              _db.journalEntries,
            )..where((t) => t.id.equals(change.entryId))).write(
              JournalEntriesCompanion(
                body: Value(encoded.body),
                bodyFormat: Value(encoded.format),
                // Marking a prayer answered, or putting it back, is not an
                // edit of his words.
                editedAtUtcMs: change.marksPrayer
                    ? const Value<int?>.absent()
                    : Value<int?>(atMs),
                revision: Value(revision),
              ),
            );
          }
        case JournalChangeKind.delete:
          if (current == null) return JournalOutcome.entryGone;
          revision = current.revision + 1;
          // The words go, and his tags and the answered date with them, as
          // they are in the same body; the row stays so a later sync can
          // say it is gone.
          await (_db.update(
            _db.journalEntries,
          )..where((t) => t.id.equals(change.entryId))).write(
            JournalEntriesCompanion(
              body: const Value(''),
              bodyFormat: Value(_codec.format),
              prompt: const Value(''),
              deletedAtUtcMs: Value(atMs),
              revision: Value(revision),
            ),
          );
      }

      // The next place in this database's order of journal changes. SQLite
      // runs one write transaction at a time, so two changes cannot get the
      // same one; the unique index would refuse it if they did.
      final highest = _db.journalChanges.counter.max();
      final last = await (_db.selectOnly(
        _db.journalChanges,
      )..addColumns([highest])).map((row) => row.read(highest)).getSingle();

      await _db
          .into(_db.journalChanges)
          .insert(
            JournalChangesCompanion.insert(
              id: change.id,
              ownerId: change.ownerId,
              entryId: change.entryId,
              kind: change.kind.stored,
              revision: revision,
              counter: (last ?? 0) + 1,
              atUtcMs: atMs,
              utcOffsetMinutes: change.utcOffset.inMinutes,
            ),
          );
      return JournalOutcome.applied;
    });
  }

  @override
  Future<List<StoredJournalChange>> changesFor(
    String ownerId,
    String entryId,
  ) async {
    final query = _db.select(_db.journalChanges)
      ..where((t) => t.ownerId.equals(ownerId) & t.entryId.equals(entryId))
      ..orderBy([(t) => OrderingTerm.asc(t.counter)]);
    final rows = await query.get();
    return <StoredJournalChange>[
      for (final row in rows)
        StoredJournalChange(
          id: row.id,
          kind: JournalChangeKind.values.firstWhere(
            (kind) => kind.stored == row.kind,
          ),
          revision: row.revision,
          counter: row.counter,
        ),
    ];
  }

  Future<JournalEntryRow?> _row(String entryId) => (_db.select(
    _db.journalEntries,
  )..where((t) => t.id.equals(entryId))).getSingleOrNull();

  JournalEntry _entry(JournalEntryRow row) {
    // His words, tags and answered date come out of the body together.
    final content = _content.decode(row.body, row.bodyFormat);
    return JournalEntry(
      id: row.id,
      ownerId: row.ownerId,
      day: LocalDate.parse(row.day),
      // The instant and the offset come back as they were stored. Neither is
      // folded into the other.
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtcMs,
        isUtc: true,
      ),
      utcOffset: Duration(minutes: row.utcOffsetMinutes),
      text: content.text,
      source: JournalSource.parse(row.source),
      prompt: row.prompt,
      revision: row.revision,
      editedAtUtc: row.editedAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.editedAtUtcMs!,
              isUtc: true,
            ),
      tags: content.tags,
      answeredOn: content.answeredOn,
    );
  }
}
