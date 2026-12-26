import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'drift_journal_repository_test.dart' show temporaryFolder;
import 'journal_repository_contract.dart' show deleteOf, saveOf;

/// Record `2026-12-06-journal-deleted-words`, choice A: when he deletes an
/// entry its words are gone from the app's files, not only from the row.
/// Read from the bytes of the files themselves.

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
    await apply(saveOf('c3', 'gone', 'later-words-9914', ownerId: owner));
    expect(_found(folder, 'later-words-9914'), 1);

    await apply(deleteOf('c4', 'gone', ownerId: owner));

    for (final words in <String>[
      'first-words-7731',
      'later-words-9914',
      'asked-words-5520',
    ]) {
      expect(_found(folder, words), 0, reason: words);
    }
    expect(_found(folder, 'kept-words-1182'), 1);
    await store.close();
    expect(_found(folder, 'later-words-9914'), 0);
  });

  test('so are the words of entries of every length, written, changed and '
      'deleted among each other', () async {
    final folder = await temporaryFolder();
    final store = await open(folder);
    final owner = store.ownerId;
    final random = Random(28);
    final live = <String, String>{};
    final gone = <String>[];
    var changes = 0;
    String words(int n) {
      final mark = 'mark-$n-end';
      return List<String>.filled(1 + random.nextInt(220), mark).join(' ');
    }

    for (var n = 0; n < 160; n++) {
      final ids = live.keys.toList();
      final change = random.nextInt(3);
      if (change == 0 || ids.length < 4) {
        live['e$n'] = 'mark-$n-end';
        await store.journal.apply(
          saveOf('c${changes++}', 'e$n', words(n), ownerId: owner),
        );
      } else if (change == 1) {
        final id = ids[random.nextInt(ids.length)];
        gone.add(live[id]!);
        live[id] = 'mark-$n-end';
        await store.journal.apply(
          saveOf('c${changes++}', id, words(n), ownerId: owner),
        );
      } else {
        final id = ids[random.nextInt(ids.length)];
        gone.add(live.remove(id)!);
        await store.journal.apply(
          deleteOf('c${changes++}', id, ownerId: owner),
        );
      }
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

  test('words of an entry deleted before this build are gone once the app has '
      'started, and everything he has is still there', () async {
    final folder = await temporaryFolder();
    var store = await open(folder);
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

    store = await open(folder);

    expect(_found(folder, 'old-deleted-words-3307'), 0);
    final kept = (await store.journal.watchEntries(owner).first).single;
    expect(kept.text, 'kept-words-1182');
    await store.close();
  });

  test('the file is rewritten once, not at every start', () async {
    final folder = await temporaryFolder();
    await (await open(folder)).close();
    final file = folder.listSync().whereType<File>().singleWhere(
      (file) => file.path.endsWith('.sqlite'),
    );
    final after = file.readAsBytesSync();

    await (await open(folder)).close();

    expect(file.readAsBytesSync(), after);
  });

  test('if the file cannot be rewritten the app starts all the same, and '
      'tries again at the next start', () async {
    final folder = await temporaryFolder();
    var store = await open(folder);
    final owner = store.ownerId;
    await store.journal.apply(
      saveOf(
        'c1',
        'gone',
        List<String>.filled(150, 'old-deleted-words-3307').join(' '),
        ownerId: owner,
      ),
    );
    await store.close();
    await _asBeforeThisBuild(
      folder,
      owner,
      (file) => file.execute(
        "UPDATE journal_entries SET body = '', deleted_at_utc_ms = 1",
      ),
    );
    // Someone else reads the file: it cannot be written now.
    final reader = sqlite3.open(databaseFileFor(folder, owner).path)
      ..execute('BEGIN')
      ..select('SELECT * FROM journal_entries');

    store = await open(folder);
    expect(await store.journal.watchEntries(owner).first, isEmpty);
    expect(_found(folder, 'old-deleted-words-3307'), isPositive);
    await store.close();
    reader
      ..execute('COMMIT')
      ..close();

    store = await open(folder);
    expect(_found(folder, 'old-deleted-words-3307'), 0);
    await store.close();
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
