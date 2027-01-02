import 'dart:async';

import '../domain/journal_entry.dart';

/// The boundary between the journal screens and wherever entries are kept.
///
/// Plain Dart. The app uses the Drift implementation on a phone and the
/// in-memory one in the web preview and in widget tests. Decision Q8:
/// entries are kept on the device only. Nothing here, and nothing behind
/// it, talks to Firebase.
abstract interface class JournalRepository {
  /// Whether what is saved survives closing the app. False only for the
  /// in-memory store, and the screens say so.
  bool get durable;

  /// In-process owner generation, advanced synchronously after an applied
  /// change commits through this repository instance.
  int generation(String ownerId);

  /// Current generation followed by committed changes for this owner.
  Stream<int> watchGeneration(String ownerId);

  /// One owner's entries that have not been deleted, newest first: the
  /// current list at once, then again after every change.
  Stream<List<JournalEntry>> watchEntries(String ownerId);

  /// One entry, or null if there is none with this id or it was deleted.
  Future<JournalEntry?> entry(String ownerId, String entryId);

  /// Stores [change] and brings its entry up to date in one transaction.
  ///
  /// A save for an id with no entry makes the entry. A save for an existing
  /// entry replaces its text, and its tags when the save names them
  /// ([JournalChange.tags]); otherwise it keeps them. A mark
  /// ([JournalChange.markAnswered], [JournalChange.reopen]) sets only a
  /// prayer's answered date, and writes nothing for an entry that is not
  /// tagged Prayer. A delete empties the entry, its tags and answered date
  /// with its words, and marks it deleted. A change whose id is already
  /// stored changes nothing, and so
  /// does any change to an entry that was deleted. A change that says what
  /// its editor knew of the entry ([JournalChange.knownChanges],
  /// [JournalChange.baseRevision]) changes nothing if the entry was
  /// changed somewhere else since.
  ///
  /// Throws a [JournalStoreFailure] if the transaction did not commit;
  /// nothing is stored then.
  Future<JournalOutcome> apply(JournalChange change);

  /// Every stored change for one entry, oldest first, as (change id, kind,
  /// revision). Self-check retries use it to verify the saved revision; it
  /// also supports tests and later sync. It contains no entry text.
  Future<List<StoredJournalChange>> changesFor(String ownerId, String entryId);
}

/// A journal change that was not stored.
///
/// It carries no detail on purpose. The database's own error can quote the
/// values of the statement that failed, which are his words, and whatever
/// catches this may print it or send it somewhere.
class JournalStoreFailure implements Exception {
  const JournalStoreFailure();

  @override
  String toString() =>
      'JournalStoreFailure: the journal change was not stored.';
}

/// A row of the change list. It carries no text.
class StoredJournalChange {
  const StoredJournalChange({
    required this.id,
    required this.kind,
    required this.revision,
    required this.counter,
  });

  final String id;
  final JournalChangeKind kind;

  /// The entry's revision once this change was applied.
  final int revision;

  /// This change's place in this database's order of journal changes.
  final int counter;
}

/// An in-process signal; it contains no journal text or persistent data.
class JournalGenerations {
  final _values = <String, int>{};
  final _events = StreamController<String>.broadcast(sync: true);

  int current(String ownerId) => _values[ownerId] ?? 0;

  void changed(String ownerId) {
    _values[ownerId] = current(ownerId) + 1;
    _events.add(ownerId);
  }

  Stream<int> watch(String ownerId) => Stream.multi((controller) {
    final sub = _events.stream.listen((id) {
      if (id == ownerId) controller.add(current(ownerId));
    });
    controller.add(current(ownerId));
    controller.onCancel = sub.cancel;
  });
}
