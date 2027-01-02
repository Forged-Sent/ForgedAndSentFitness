import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/data/drift_journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import '../workout/workout_repository_contract.dart' show newSession;
import 'drift_journal_repository_test.dart' show temporaryFolder;
import 'journal_repository_contract.dart' show deleteOf, saveOf;

/// Record `2026-12-06-journal-deleted-words`, choice A: when he deletes an
/// entry its words are gone from the app's files, not only from the row.
/// Read from the bytes of the files in the folder that holds the database:
/// the database and whatever SQLite keeps beside it. What is looked for is
/// the words each test wrote, and pieces of them.

/// How often [words] stand in any file of [folder].
int _found(Directory folder, String words) {
  var found = 0;
  for (final file in folder.listSync().whereType<File>()) {
    // One character for each byte, so the words can be searched as they are.
    final bytes = latin1.decode(file.readAsBytesSync());
    found += words.allMatches(bytes).length;
  }
  return found;
}

/// Everything in [folder]'s database but the mark of the rewrite: each table
/// with its rows.
Map<String, List<Row>> _everything(Directory folder, String ownerId) {
  final file = sqlite3.open(databaseFileFor(folder, ownerId).path);
  final tables = file
      .select("SELECT name FROM sqlite_master WHERE type = 'table'")
      .map((row) => row['name'] as String);
  final held = <String, List<Row>>{
    for (final table in tables)
      table: file
          .select('SELECT * FROM "$table"')
          .where((row) => row['key'] != freedSpaceOverwritten)
          .toList(),
  };
  file.close();
  return held;
}

/// Whether the mark of the rewrite is in the file.
bool _marked(Directory folder, String ownerId) {
  final file = sqlite3.open(databaseFileFor(folder, ownerId).path);
  final rows = file.select('SELECT 1 FROM app_settings WHERE key = ?', <Object>[
    freedSpaceOverwritten,
  ]);
  file.close();
  return rows.isNotEmpty;
}

/// A number SQLite raises each time it rewrites the whole file. Nothing else
/// in these tests changes it once the tables are made.
int _rewrites(Directory folder, String ownerId) {
  final file = sqlite3.open(databaseFileFor(folder, ownerId).path);
  final version =
      file.select('PRAGMA schema_version').single['schema_version'] as int;
  file.close();
  return version;
}

/// Turns [folder]'s file into one of an app from before this build: space
/// freed there was not overwritten, and it was never rewritten.
Future<void> _asBeforeThisBuild(
  Directory folder,
  String ownerId,
  void Function(Database file) change,
) async {
  final file = sqlite3.open(databaseFileFor(folder, ownerId).path);
  file.execute('PRAGMA secure_delete = OFF');
  change(file);
  file.execute("DELETE FROM app_settings WHERE key = '$freedSpaceOverwritten'");
  file.close();
}

void main() {
  // On the database's own isolate, as on a phone.
  Future<LocalStore> open(Directory folder) => openLocalStoreIn(folder);

  test(
    'deletion removes the words, tag and answered date of a prayer from native files',
    () async {
      final folder = await temporaryFolder();
      final store = await open(folder);
      final owner = store.ownerId;
      final markers = ['private-words-8521', '"prayer"', '2028-09-13'];
      try {
        expect(
          await store.journal.apply(
            saveOf(
              'c1',
              'entry',
              markers.first,
              ownerId: owner,
              tags: {JournalTag.prayer},
            ),
          ),
          JournalOutcome.applied,
        );
        final entry = (await store.journal.entry(owner, 'entry'))!;
        expect(
          await store.journal.apply(
            JournalChange.markAnswered(
              id: 'c2',
              ownerId: owner,
              entryId: 'entry',
              at: DateTime(2028, 9, 13, 12),
              baseRevision: entry.revision,
            ),
          ),
          JournalOutcome.applied,
        );
        for (final marker in markers) {
          expect(_found(folder, marker), greaterThan(0));
        }
        final answered = (await store.journal.entry(owner, 'entry'))!;
        expect(answered.isAnswered, isTrue);
        expect(
          await store.journal.apply(
            deleteOf(
              'c3',
              'entry',
              ownerId: owner,
              baseRevision: answered.revision,
            ),
          ),
          JournalOutcome.applied,
        );
        expect(await store.journal.entry(owner, 'entry'), isNull);
        for (final marker in markers) {
          expect(_found(folder, marker), 0);
        }
      } finally {
        await store.close();
      }
      for (final marker in markers) {
        expect(_found(folder, marker), 0);
      }
    },
  );

  test('the words of a deleted entry, its question, and what it said before '
      'he changed it are in none of the files, while the app is open and '
      'after it is closed; another entry keeps its words', () async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    Future<void> apply(JournalChange change) async =>
        expect(await store.journal.apply(change), JournalOutcome.applied);

    await apply(saveOf('c1', 'keep', 'kept-words-1182', ownerId: owner));
    await apply(
      saveOf(
        'c2',
        'gone',
        'first-words-7731',
        ownerId: owner,
        prompt: 'asked-words-5520',
      ),
    );
    expect(_found(folder, 'first-words-7731'), 1);
    expect(_found(folder, 'asked-words-5520'), 1);
    await apply(
      saveOf(
        'c3',
        'gone',
        'later-words-9914',
        ownerId: owner,
        prompt: 'asked-words-5520',
      ),
    );
    expect(_found(folder, 'later-words-9914'), 1);
    // What it said before is gone as the change is stored.
    expect(_found(folder, 'first-words-7731'), 0);

    await apply(deleteOf('c4', 'gone', ownerId: owner));

    void gone() {
      for (final words in <String>[
        'first-words-7731',
        'later-words-9914',
        'asked-words-5520',
        // Pieces, should a word be cut.
        'first-w',
        's-7731',
        'later-w',
        's-9914',
        's-5520',
      ]) {
        expect(_found(folder, words), 0, reason: words);
      }
      expect(_found(folder, 'kept-words-1182'), 1);
    }

    gone();
    await store.close();
    gone();
  });

  test(
    'so are the words of the longest entry the app takes, in letters of '
    'more than one byte, which does not fit in one page of the file',
    () async {
      final folder = await temporaryFolder();
      final store = await open(folder);
      final owner = store.ownerId;
      // Ten characters, four of them of two bytes or three. No piece of it can
      // stand in an id, which holds only 0 to 9, a to f and hyphens.
      const piece = 'é—ñ zqx€w.';
      final longest = piece * (JournalText.maxLength ~/ piece.length);
      expect(longest.length, JournalText.maxLength);
      // As the bytes stand in the file, one character for each.
      final asStored = latin1.decode(utf8.encode(piece));
      expect(
        await store.journal.apply(saveOf('c1', 'j1', longest, ownerId: owner)),
        JournalOutcome.applied,
      );
      // The entry alone is longer than one of the file's pages, so it
      // cannot stand in one.
      final header = databaseFileFor(folder, owner).readAsBytesSync();
      final pageSize = header[16] << 8 | header[17];
      expect(pageSize, inInclusiveRange(512, 32768));
      expect(utf8.encode(longest).length, greaterThan(pageSize));
      // Whole in the file, but for a piece here and there cut by a page's end.
      expect(_found(folder, asStored), greaterThan(390));

      expect(
        await store.journal.apply(deleteOf('c2', 'j1', ownerId: owner)),
        JournalOutcome.applied,
      );

      expect(_found(folder, asStored), 0);
      // Nor a piece of one, as where it went on from one page to the next.
      for (final part in <String>['zqx', 'é—', '—ñ', '€w']) {
        expect(_found(folder, latin1.decode(utf8.encode(part))), 0);
      }
      await store.close();
    },
  );

  test('so are the words of entries of many lengths, written, changed and '
      'deleted among each other', () async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    final random = Random(28);
    final live = <String, String>{};
    final gone = <String>[];
    var changes = 0;
    Future<void> apply(JournalChange change) async =>
        expect(await store.journal.apply(change), JournalOutcome.applied);
    String words(int n) {
      final mark = 'mark-$n-end';
      return List<String>.filled(1 + random.nextInt(220), mark).join(' ');
    }

    for (var n = 0; n < 160; n++) {
      final ids = live.keys.toList();
      final change = random.nextInt(3);
      if (change == 0 || ids.length < 4) {
        live['e$n'] = 'mark-$n-end';
        await apply(saveOf('c${changes++}', 'e$n', words(n), ownerId: owner));
      } else if (change == 1) {
        final id = ids[random.nextInt(ids.length)];
        gone.add(live[id]!);
        live[id] = 'mark-$n-end';
        await apply(saveOf('c${changes++}', id, words(n), ownerId: owner));
      } else {
        final id = ids[random.nextInt(ids.length)];
        gone.add(live.remove(id)!);
        await apply(deleteOf('c${changes++}', id, ownerId: owner));
      }
      // Before another change can use the space again.
      if (gone.isNotEmpty) expect(_found(folder, gone.last), 0);
    }
    expect(gone, isNotEmpty);
    for (final mark in gone) {
      expect(_found(folder, mark), 0, reason: mark);
    }
    for (final mark in live.values) {
      expect(_found(folder, mark), isPositive, reason: mark);
    }
    await store.close();
  });

  /// A folder whose file is one of an earlier build, with words of a deleted
  /// entry still in it, and one row at least in each table a man fills.
  Future<(Directory, String)> fromAnEarlierBuild() async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    await store.journal.apply(
      saveOf('c1', 'keep', 'kept-words-1182', ownerId: owner),
    );
    await store.journal.apply(
      saveOf(
        'c2',
        'gone',
        List<String>.filled(150, 'old-deleted-words-3307').join(' '),
        ownerId: owner,
      ),
    );
    await store.settings.setShowPreviewPoints(true);
    await store.workouts.startSession(
      newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
    );
    await store.workouts.setReps(
      (await store.workouts.readSession(
        owner,
        const LocalDate(2026, 11, 12),
      ))!.exercises.first.sets.first.id,
      5,
    );
    await store.workouts.finishSession('s1', DateTime(2026, 11, 12, 19));
    await store.close();
    await _asBeforeThisBuild(
      folder,
      owner,
      (file) => file.execute(
        "UPDATE journal_entries SET body = '', deleted_at_utc_ms = 1 "
        "WHERE id = 'gone'",
      ),
    );
    expect(_found(folder, 'old-deleted-words-3307'), isPositive);
    expect(_marked(folder, owner), isFalse);
    return (folder, owner);
  }

  test('words of an entry deleted before this build are gone once the app has '
      'started, and every row of every table is as it was', () async {
    final (folder, owner) = await fromAnEarlierBuild();
    final before = _everything(folder, owner);
    for (final table in <String>[
      'journal_entries',
      'journal_changes',
      'app_settings',
      'completion_events',
      'day_states',
      'workout_sessions',
      'workout_exercises',
      'workout_sets',
    ]) {
      expect(before[table], isNotEmpty, reason: table);
    }

    final store = await open(folder);
    expect(_found(folder, 'old-deleted-words-3307'), 0);
    final kept = (await store.journal.watchEntries(owner).first).single;
    expect(kept.text, 'kept-words-1182');
    await store.close();

    expect(_everything(folder, owner), before);
  });

  test('a file from an earlier build is rewritten at the first start, and '
      'not again at the next', () async {
    final (folder, owner) = await fromAnEarlierBuild();
    final file = databaseFileFor(folder, owner);
    await (await open(folder)).close();
    expect(_found(folder, 'old-deleted-words-3307'), 0);
    expect(_marked(folder, owner), isTrue);
    final after = file.readAsBytesSync();

    await (await open(folder)).close();

    expect(file.readAsBytesSync(), after);
  });

  test('if the file cannot be rewritten the app starts all the same, with '
      'what he has, and tries again at the next start', () async {
    final (folder, owner) = await fromAnEarlierBuild();
    // Someone else reads the file: it cannot be written now.
    final reader = sqlite3.open(databaseFileFor(folder, owner).path)
      ..execute('BEGIN')
      ..select('SELECT * FROM journal_entries');

    var store = await open(folder);
    Future<String> kept() async =>
        (await store.journal.watchEntries(owner).first).single.text;
    expect(await kept(), 'kept-words-1182');
    expect(_found(folder, 'old-deleted-words-3307'), isPositive);
    await store.close();
    reader
      ..execute('COMMIT')
      ..close();
    expect(_marked(folder, owner), isFalse);

    store = await open(folder);
    expect(await kept(), 'kept-words-1182');
    expect(_found(folder, 'old-deleted-words-3307'), 0);
    await store.close();
    expect(_marked(folder, owner), isTrue);
  });

  test('if the file is rewritten and that cannot be marked, the app starts '
      'with what he has, and marks it at a later start', () async {
    final (folder, owner) = await fromAnEarlierBuild();
    void change(String sql) => sqlite3.open(databaseFileFor(folder, owner).path)
      ..execute(sql)
      ..close();
    change(
      'CREATE TRIGGER no_mark BEFORE INSERT ON app_settings '
      "BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    final before = _everything(folder, owner);

    await (await open(folder)).close();
    expect(_found(folder, 'old-deleted-words-3307'), 0);
    expect(_marked(folder, owner), isFalse);
    expect(_everything(folder, owner), before);

    change('DROP TRIGGER no_mark');
    await (await open(folder)).close();
    expect(_marked(folder, owner), isTrue);
    expect(_everything(folder, owner), before);
  });

  /// A folder whose file is one of an earlier build, where a long entry was
  /// made shorter: words it still says are also in the space that freed.
  Future<(Directory, String)> withOldCopiesOfLiveWords() async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    // Letters of three bytes among them, so the entry is longer than a page.
    const piece = 'still-said-words-4402 ———— ';
    final long = piece * (JournalText.maxLength ~/ piece.length);
    for (final change in <JournalChange>[
      saveOf('c1', 'keep', 'kept-words-1182', ownerId: owner),
      saveOf('c2', 'other', 'other-words-6618', ownerId: owner),
      saveOf('c3', 'gone', long, ownerId: owner),
    ]) {
      expect(await store.journal.apply(change), JournalOutcome.applied);
    }
    await store.close();
    await _asBeforeThisBuild(
      folder,
      owner,
      (file) => file.execute(
        "UPDATE journal_entries SET body = 'still-said-words-4402, shorter' "
        "WHERE id = 'gone'",
      ),
    );
    // Where the entry says it now, and older copies.
    expect(_found(folder, 'still-said-words-4402'), greaterThan(1));
    expect(_marked(folder, owner), isFalse);
    return (folder, owner);
  }

  test('if the file could not be rewritten at the start, deleting an entry '
      'rewrites it, so older copies of its words go too; the delete after '
      'that does not rewrite it again', () async {
    final (folder, owner) = await withOldCopiesOfLiveWords();
    final reader = sqlite3.open(databaseFileFor(folder, owner).path)
      ..execute('BEGIN')
      ..select('SELECT * FROM journal_entries');
    final store = await open(folder);
    addTearDown(store.close);
    reader
      ..execute('COMMIT')
      ..close();
    expect(_marked(folder, owner), isFalse);
    expect(_found(folder, 'still-said-words-4402'), greaterThan(1));
    final before = _rewrites(folder, owner);

    expect(
      await store.journal.apply(deleteOf('c4', 'gone', ownerId: owner)),
      JournalOutcome.applied,
    );

    expect(_found(folder, 'still-said-words-4402'), 0);
    expect(_found(folder, 'kept-words-1182'), 1);
    expect(_found(folder, 'other-words-6618'), 1);
    expect(_marked(folder, owner), isTrue);
    final after = _rewrites(folder, owner);
    expect(after, greaterThan(before));

    expect(
      await store.journal.apply(deleteOf('c5', 'other', ownerId: owner)),
      JournalOutcome.applied,
    );
    expect(_rewrites(folder, owner), after);
    expect(_found(folder, 'other-words-6618'), 0);
    final kept = (await store.journal.watchEntries(owner).first).single;
    expect(kept.text, 'kept-words-1182');
  });

  test('if the file cannot be rewritten after a delete either, the delete is '
      'stored all the same, and sending it again rewrites the file', () async {
    final (folder, owner) = await withOldCopiesOfLiveWords();
    final reader = sqlite3.open(databaseFileFor(folder, owner).path);
    void hold() => reader
      ..execute('BEGIN')
      ..select('SELECT * FROM journal_entries');

    hold();
    final database = await openCheckedAppDatabase(
      databaseFileFor(folder, owner),
    );
    addTearDown(database.close);
    reader.execute('COMMIT');
    var held = true;
    final journal = DriftJournalRepository(
      database,
      afterDelete: () async {
        // Someone reads the file just after the delete is stored.
        if (held) hold();
        await overwriteSpaceFreedBefore(database);
      },
    );
    final delete = deleteOf('c4', 'gone', ownerId: owner);

    expect(await journal.apply(delete), JournalOutcome.applied);
    expect(await journal.entry(owner, 'gone'), isNull);
    expect(_found(folder, 'still-said-words-4402'), isPositive);
    expect(_marked(folder, owner), isFalse);

    held = false;
    reader
      ..execute('COMMIT')
      ..close();
    expect(await journal.apply(delete), JournalOutcome.duplicate);
    expect(_found(folder, 'still-said-words-4402'), 0);
    expect(_found(folder, 'kept-words-1182'), 1);
    expect(_marked(folder, owner), isTrue);
    expect(await journal.changesFor(owner, 'gone'), hasLength(2));
  });

  test('a cleanup that throws does not make a stored delete look failed, and '
      'only a stored delete asks for one', () async {
    final folder = await temporaryFolder();
    final database = await openCheckedAppDatabase(
      File('${folder.path}/cleanup.sqlite'),
    );
    addTearDown(database.close);
    var asked = 0;
    final journal = DriftJournalRepository(
      database,
      afterDelete: () async {
        asked++;
        throw StateError('no cleanup');
      },
    );

    expect(
      await journal.apply(saveOf('c1', 'j1', 'some words')),
      JournalOutcome.applied,
    );
    expect(
      await journal.apply(deleteOf('c2', 'nope')),
      JournalOutcome.entryGone,
    );
    expect(asked, 0);
    expect(await journal.apply(deleteOf('c3', 'j1')), JournalOutcome.applied);
    expect(asked, 1);
  });

  test('a delete that is not stored keeps the entry and its words', () async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    await store.journal.apply(
      saveOf('c1', 'j1', 'kept-words-1182', ownerId: owner),
    );
    final reader = sqlite3.open(databaseFileFor(folder, owner).path)
      ..execute('BEGIN')
      ..select('SELECT * FROM journal_entries');

    await expectLater(
      store.journal.apply(deleteOf('c2', 'j1', ownerId: owner)),
      throwsA(isA<JournalStoreFailure>()),
    );
    reader
      ..execute('COMMIT')
      ..close();

    final entry = (await store.journal.watchEntries(owner).first).single;
    expect(entry.text, 'kept-words-1182');
    // Tried again, it goes, words and all.
    await store.journal.apply(deleteOf('c2', 'j1', ownerId: owner));
    expect(_found(folder, 'kept-words-1182'), 0);
    await store.close();
  });

  test('the app keeps no write-ahead file. With one, the words of a deleted '
      'entry would stay in it: a build that turns it on has to empty it after '
      'each delete, as the record says', () async {
    final folder = await temporaryFolder();
    final database = await openCheckedAppDatabase(
      File('${folder.path}/mode.sqlite'),
    );
    final mode = await database.customSelect('PRAGMA journal_mode').getSingle();
    expect(mode.data.values.single, 'delete');
    await database.close();
  });
}
