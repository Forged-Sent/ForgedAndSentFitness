import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/journal/data/drift_journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_body_codec.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';

import 'journal_repository_contract.dart';

/// A folder that is deleted when the test ends.
Future<Directory> temporaryFolder() async {
  final folder = await Directory.systemTemp.createTemp('fs-s2-test-');
  addTearDown(() async {
    if (await folder.exists()) await folder.delete(recursive: true);
  });
  return folder;
}

/// A database in a real file in a temporary folder.
Future<AppDatabase> fileDatabase(String name) async {
  final folder = await temporaryFolder();
  final database = openAppDatabase(
    File('${folder.path}/$name.sqlite'),
    background: false,
  );
  addTearDown(database.close);
  return database;
}

/// A stand-in for a codec that encrypts: it stores the text backwards.
class _ReversingCodec implements JournalBodyCodec {
  const _ReversingCodec();

  @override
  String get format => 'reversed-test';

  @override
  String encode(String text) =>
      String.fromCharCodes(text.runes.toList().reversed);

  @override
  String decode(String stored, String format) => format == this.format
      ? String.fromCharCodes(stored.runes.toList().reversed)
      : const PlainJournalBodyCodec().decode(stored, format);
}

void main() {
  group('DriftJournalRepository', () {
    journalRepositoryContract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      return DriftJournalRepository(database);
    });
  });

  group('DriftJournalRepository on a real SQLite file', () {
    test(
      'a guarded delete waits for a held edit and the outcome survives restart',
      () async {
        final folder = await temporaryFolder();
        final file = File('${folder.path}/confirmed-delete.sqlite');
        final db = openAppDatabase(file, background: false);
        final journal = DriftJournalRepository(db);
        final newerReady = Completer<void>();
        final letCommit = Completer<void>();
        try {
          await journal.apply(saveOf('old', 'j1', 'Old text.'));
          final save = db.transaction(() async {
            final result = await journal.apply(
              saveOf('new', 'j1', 'New text.', baseRevision: 1),
            );
            newerReady.complete();
            await letCommit.future;
            return result;
          });
          await newerReady.future;
          final stale = journal.apply(deleteOf('stale', 'j1', baseRevision: 1));
          letCommit.complete();
          expect(await save, JournalOutcome.applied);
          expect(await stale, JournalOutcome.changedElsewhere);
        } finally {
          if (!letCommit.isCompleted) letCommit.complete();
          await db.close();
        }

        final revisedDb = openAppDatabase(file, background: false);
        final revised = DriftJournalRepository(revisedDb);
        final delete = deleteOf('confirmed', 'j1', baseRevision: 2);
        try {
          expect((await revised.entry(owner, 'j1'))!.text, 'New text.');
          expect(await revised.changesFor(owner, 'j1'), hasLength(2));
          expect(await revised.apply(delete), JournalOutcome.applied);
        } finally {
          await revisedDb.close();
        }

        final reopened = openAppDatabase(file, background: false);
        addTearDown(reopened.close);
        final after = DriftJournalRepository(reopened);
        expect(await after.entry(owner, 'j1'), isNull);
        expect(await after.apply(delete), JournalOutcome.duplicate);
        expect(await after.changesFor(owner, 'j1'), hasLength(3));
      },
    );

    test('save, close the database, reopen: the entry is there '
        '(P06 acceptance 1)', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final ownerId = first.ownerId;
      expect(first.journal.durable, isTrue);

      await first.journal.apply(
        saveOf('c1', 'j1', 'My truck.', ownerId: ownerId),
      );
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      expect(reopened.ownerId, ownerId);
      final entry = (await reopened.journal.watchEntries(ownerId).first).single;
      expect(entry.id, 'j1');
      expect(entry.text, 'My truck.');
      expect(entry.day, nov12);
      expect(entry.source, JournalSource.devotional);
      expect(entry.prompt, 'What possession has too much of your heart?');
    });

    test(
      'an edit and a delete both survive a restart (P06 acceptance 3)',
      () async {
        final folder = await temporaryFolder();
        var store = await openLocalStoreIn(folder, background: false);
        final ownerId = store.ownerId;
        await store.journal.apply(saveOf('c1', 'j1', 'keep', ownerId: ownerId));
        await store.journal.apply(saveOf('c2', 'j2', 'drop', ownerId: ownerId));
        await store.close();

        store = await openLocalStoreIn(folder, background: false);
        await store.journal.apply(
          saveOf(
            'c3',
            'j1',
            'keep, edited',
            ownerId: ownerId,
            at: DateTime(2026, 11, 13, 7),
          ),
        );
        await store.journal.apply(deleteOf('c4', 'j2', ownerId: ownerId));
        await store.close();

        store = await openLocalStoreIn(folder, background: false);
        addTearDown(store.close);
        final entry = (await store.journal.watchEntries(ownerId).first).single;
        expect(entry.id, 'j1');
        expect(entry.text, 'keep, edited');
        expect(entry.revision, 2);
        expect(entry.editedAtUtc, DateTime(2026, 11, 13, 7).toUtc());
        expect(await store.journal.entry(ownerId, 'j2'), isNull);
        // A deleted entry stays deleted after the restart too.
        expect(
          await store.journal.apply(
            saveOf('c5', 'j2', 'back', ownerId: ownerId),
          ),
          JournalOutcome.entryGone,
        );
      },
    );

    test('replaying a change after a reopen still applies it once', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final change = saveOf('c1', 'j1', 'My truck.', ownerId: first.ownerId);
      await first.journal.apply(change);
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      expect(await reopened.journal.apply(change), JournalOutcome.duplicate);
      expect(
        await reopened.journal.changesFor(reopened.ownerId, 'j1'),
        hasLength(1),
      );
    });

    test('the change and its entry are stored together', () async {
      final database = await fileDatabase('together');
      final journal = DriftJournalRepository(database);

      await journal.apply(saveOf('c1', 'j1', 'My truck.'));

      final entries = await database.select(database.journalEntries).get();
      final changes = await database.select(database.journalChanges).get();
      expect(entries, hasLength(1));
      expect(changes, hasLength(1));
      expect(changes.single.entryId, entries.single.id);
      expect(changes.single.revision, entries.single.revision);
      expect(entries.single.day, '2026-11-12');
      expect(entries.single.bodyFormat, 'entry-v2/plain-v1');
    });

    test('a save that fails stores nothing, and the retry stores exactly one '
        'entry (P06 acceptance 2)', () async {
      final database = await fileDatabase('atomic');
      final journal = DriftJournalRepository(database);
      // Create the schema, then make every write to the change list fail.
      // It is the second write of the transaction, so the entry has
      // already been written when it fails.
      await database.select(database.journalChanges).get();
      await database.customStatement(
        'CREATE TRIGGER refuse_change BEFORE INSERT ON journal_changes '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );

      await expectLater(
        journal.apply(saveOf('c1', 'j1', 'My truck.')),
        throwsA(anything),
      );
      expect(await database.select(database.journalEntries).get(), isEmpty);
      expect(await database.select(database.journalChanges).get(), isEmpty);
      expect(await journal.watchEntries(owner).first, isEmpty);

      // The disk is fine again. The retry carries the same entry id.
      await database.customStatement('DROP TRIGGER refuse_change');
      expect(
        await journal.apply(saveOf('c2', 'j1', 'My truck.')),
        JournalOutcome.applied,
      );
      expect(
        await database.select(database.journalEntries).get(),
        hasLength(1),
      );
      expect(
        (await journal.watchEntries(owner).first).single.text,
        'My truck.',
      );
    });

    test('a failed edit leaves the entry as it was', () async {
      final database = await fileDatabase('edit');
      final journal = DriftJournalRepository(database);
      await journal.apply(saveOf('c1', 'j1', 'as it was'));
      await database.customStatement(
        'CREATE TRIGGER refuse_change BEFORE INSERT ON journal_changes '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );

      await expectLater(
        journal.apply(saveOf('c2', 'j1', 'changed')),
        throwsA(anything),
      );
      await expectLater(journal.apply(deleteOf('c3', 'j1')), throwsA(anything));

      final entry = (await journal.watchEntries(owner).first).single;
      expect(entry.text, 'as it was');
      expect(entry.revision, 1);
    });

    group(
      'a change the database refuses is reported with none of his words',
      () {
        // The words are bound to the statements that write `journal_entries`,
        // so that is the table these tests make fail. SQLite's own error can
        // quote the values it was given.
        const words = 'zqxv-entry words that stay private';
        const question = 'zqxv-question about his heart';

        Future<void> refuse(AppDatabase database, String change) =>
            database.customStatement(
              'CREATE TRIGGER refuse_entry_${change.toLowerCase()} '
              'BEFORE $change ON journal_entries '
              "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
            );

        /// The error [change] fails with, and what was printed meanwhile.
        Future<(Object, String)> failureOf(
          Future<Object?> Function() change,
        ) async {
          final printed = <String>[];
          Object? thrown;
          await runZoned(
            () async {
              try {
                await change();
              } catch (error) {
                thrown = error;
              }
            },
            zoneSpecification: ZoneSpecification(
              print: (self, parent, zone, line) => printed.add(line),
            ),
          );
          expect(thrown, isNotNull, reason: 'the change was expected to fail');
          return (thrown!, printed.join('\n'));
        }

        test('a new entry', () async {
          final database = await fileDatabase('refused-insert');
          final journal = DriftJournalRepository(database);
          await database.select(database.journalEntries).get();
          await refuse(database, 'INSERT');

          final (error, printed) = await failureOf(
            () => journal.apply(saveOf('c1', 'j1', words, prompt: question)),
          );

          expect(error, isA<JournalStoreFailure>());
          expect('$error', isNot(contains('zqxv')));
          expect(printed, isNot(contains('zqxv')));
          expect(await database.select(database.journalEntries).get(), isEmpty);
          expect(await database.select(database.journalChanges).get(), isEmpty);
        });

        test('an edit, and a delete', () async {
          final database = await fileDatabase('refused-update');
          final journal = DriftJournalRepository(database);
          await journal.apply(saveOf('c1', 'j1', 'as it was'));
          await refuse(database, 'UPDATE');

          final (edit, printedByEdit) = await failureOf(
            () => journal.apply(saveOf('c2', 'j1', words)),
          );
          final (delete, _) = await failureOf(
            () => journal.apply(deleteOf('c3', 'j1')),
          );

          expect(edit, isA<JournalStoreFailure>());
          expect('$edit', isNot(contains('zqxv')));
          expect(printedByEdit, isNot(contains('zqxv')));
          expect(delete, isA<JournalStoreFailure>());
          final entry = (await journal.watchEntries(owner).first).single;
          expect(entry.text, 'as it was');
          expect(entry.revision, 1);
        });

        test(
          'on the background isolate, where a phone runs its database',
          () async {
            final folder = await temporaryFolder();
            final database = openAppDatabase(
              File('${folder.path}/refused.sqlite'),
            );
            addTearDown(database.close);
            final journal = DriftJournalRepository(database);
            await database.select(database.journalEntries).get();
            await refuse(database, 'INSERT');

            // Only the error that comes back is checked here: what the database
            // isolate itself might print cannot be seen from this one.
            final (error, _) = await failureOf(
              () => journal.apply(saveOf('c1', 'j1', words, prompt: question)),
            );

            expect(error, isA<JournalStoreFailure>());
            expect('$error', isNot(contains('zqxv')));
            expect(
              await database.select(database.journalEntries).get(),
              isEmpty,
            );
          },
        );

        test('a store that has been closed', () async {
          final database = await fileDatabase('closed');
          final journal = DriftJournalRepository(database);
          await database.select(database.journalEntries).get();
          await database.close();

          final (error, _) = await failureOf(
            () => journal.apply(saveOf('c1', 'j1', words)),
          );

          expect(error, isA<JournalStoreFailure>());
          expect('$error', isNot(contains('zqxv')));
        });
      },
    );

    test('deleting removes the words from the row, and the question', () async {
      final database = await fileDatabase('delete');
      final journal = DriftJournalRepository(database);
      await journal.apply(saveOf('c1', 'j1', 'words to remove'));
      await journal.apply(deleteOf('c2', 'j1'));

      final row = (await database.select(database.journalEntries).get()).single;
      expect(row.body, isEmpty);
      expect(row.prompt, isEmpty);
      expect(row.deletedAtUtcMs, isNotNull);
      expect(row.revision, 2);
    });

    test(
      'printing a row read from the database does not show its words',
      () async {
        final database = await fileDatabase('print');
        await DriftJournalRepository(database).apply(
          saveOf(
            'c1',
            'j1',
            'words-that-stay-private',
            tags: {JournalTag.prayer, JournalTag.family},
          ),
        );

        final row =
            (await database.select(database.journalEntries).get()).single;
        expect(row.body, contains('words-that-stay-private'));
        expect(row.toString(), isNot(contains('words-that-stay-private')));
        expect(row.toString(), isNot(contains('possession')));
        expect(row.toString(), isNot(contains('prayer')));
        expect(row.toString(), isNot(contains('family')));
        expect(
          row.toString(),
          contains('${row.body.length} stored characters'),
        );
      },
    );

    test('the change list has no column that could hold text', () async {
      final database = await fileDatabase('columns');
      await database.select(database.journalChanges).get();
      final columns = await database
          .customSelect('PRAGMA table_info(journal_changes)')
          .get();
      expect(columns.map((c) => c.data['name']), <String>[
        'id',
        'owner_id',
        'entry_id',
        'kind',
        'revision',
        'counter',
        'at_utc_ms',
        'utc_offset_minutes',
      ]);
    });
  });

  group('the stored form of the text (decision Q8: ready for encryption)', () {
    test(
      'a different codec changes what is in the file, not what he reads',
      () async {
        final database = await fileDatabase('codec');
        final journal = DriftJournalRepository(
          database,
          codec: const _ReversingCodec(),
        );

        await journal.apply(saveOf('c1', 'j1', 'My truck.'));

        final row =
            (await database.select(database.journalEntries).get()).single;
        expect(row.body, isNot(contains('My truck')));
        expect(row.body, contains('.kcurt yM'));
        expect(row.bodyFormat, 'entry-v2/reversed-test');
        expect(
          (await journal.watchEntries(owner).first).single.text,
          'My truck.',
        );
      },
    );

    test(
      'a later codec still reads rows the pilot wrote, and re-writes them',
      () async {
        final database = await fileDatabase('upgrade');
        await DriftJournalRepository(
          database,
        ).apply(saveOf('c1', 'j1', 'written plain'));

        final later = DriftJournalRepository(
          database,
          codec: const _ReversingCodec(),
        );
        expect(
          (await later.watchEntries(owner).first).single.text,
          'written plain',
        );
        await later.apply(saveOf('c2', 'j1', 'written again'));
        final row =
            (await database.select(database.journalEntries).get()).single;
        expect(row.bodyFormat, 'entry-v2/reversed-test');
        expect(
          (await later.watchEntries(owner).first).single.text,
          'written again',
        );
      },
    );

    test(
      'a row in a form this build cannot read is an error, not garbage',
      () async {
        final database = await fileDatabase('unknown');
        final journal = DriftJournalRepository(database);
        await journal.apply(saveOf('c1', 'j1', 'My truck.'));
        await database.customStatement(
          "UPDATE journal_entries SET body_format = 'from-the-future'",
        );

        await expectLater(
          journal.entry(owner, 'j1'),
          throwsA(isA<JournalFormatException>()),
        );
        await expectLater(
          journal.watchEntries(owner).first,
          throwsA(isA<JournalFormatException>()),
        );
        expect(
          const JournalFormatException('from-the-future').toString(),
          isNot(contains('My truck')),
        );
      },
    );
  });

  group('tags and the prayer lists in the file (record '
      '2026-12-06-journal-tags-and-prayers)', () {
    /// Writes a row as a build from before tags did: his words are the
    /// codec's whole text, and the format is the codec's own.
    Future<void> oldRow(
      AppDatabase database,
      String id,
      String body, {
      String format = 'plain-v1',
    }) async {
      await database.select(database.journalEntries).get();
      await database.customStatement(
        'INSERT INTO journal_entries (id, owner_id, day, created_at_utc_ms, '
        'utc_offset_minutes, body, body_format, source, prompt, revision) '
        "VALUES (?, ?, '2026-11-19', 1795100400000, -420, ?, ?, 'pen', '', 1)",
        <Object?>[id, owner, body, format],
      );
    }

    test('tags and the answered date survive closing and reopening', () async {
      final folder = await temporaryFolder();
      var store = await openLocalStoreIn(folder, background: false);
      final ownerId = store.ownerId;
      await store.journal.apply(
        saveOf(
          'c1',
          'j1',
          'For my son.',
          ownerId: ownerId,
          tags: {JournalTag.prayer, JournalTag.family},
        ),
      );
      await store.journal.apply(
        saveOf(
          'c2',
          'j2',
          'Still praying.',
          ownerId: ownerId,
          tags: {JournalTag.prayer},
        ),
      );
      await store.journal.apply(answerOf('c3', 'j1', ownerId: ownerId));
      await store.close();

      store = await openLocalStoreIn(folder, background: false);
      var list = await store.journal.watchEntries(ownerId).first;
      final answered = JournalPrayers.answered(list).single;
      expect(answered.id, 'j1');
      expect(answered.answeredOn, dec31);
      expect(answered.tags.toList(), [JournalTag.family, JournalTag.prayer]);
      expect(JournalPrayers.prayingFor(list).single.id, 'j2');
      // "Undo" after the restart, and close again.
      await store.journal.apply(reopenOf('c4', 'j1', ownerId: ownerId));
      await store.close();

      store = await openLocalStoreIn(folder, background: false);
      addTearDown(store.close);
      list = await store.journal.watchEntries(ownerId).first;
      expect(JournalPrayers.answered(list), isEmpty);
      expect(
        JournalPrayers.prayingFor(list).map((e) => e.id),
        unorderedEquals(<String>['j1', 'j2']),
      );
    });

    test('the tags and the answered date go through the codec with his '
        'words; no other column, and no row of the change list, holds '
        'them', () async {
      final database = await fileDatabase('tags-codec');
      final journal = DriftJournalRepository(
        database,
        codec: const _ReversingCodec(),
      );
      await journal.apply(
        saveOf(
          'c1',
          'j1',
          'My truck.',
          tags: {JournalTag.prayer, JournalTag.godShowedMe},
        ),
      );
      await journal.apply(answerOf('c2', 'j1'));

      final row = (await database.select(database.journalEntries).get()).single;
      expect(row.bodyFormat, 'entry-v2/reversed-test');
      for (final readable in ['My truck', 'prayer', 'god', '2026-12-31']) {
        expect(row.body, isNot(contains(readable)));
      }
      final entry = (await journal.watchEntries(owner).first).single;
      expect(entry.text, 'My truck.');
      expect(entry.tags.toList(), [JournalTag.prayer, JournalTag.godShowedMe]);
      expect(entry.answeredOn, dec31);

      final elsewhere = <Object?>[
        for (final table in ['journal_entries', 'journal_changes'])
          for (final stored
              in await database.customSelect('SELECT * FROM $table').get())
            for (final column in stored.data.entries)
              if (column.key != 'body') column.value,
      ];
      expect(elsewhere, isNotEmpty);
      for (final value in elsewhere) {
        expect('$value', isNot(contains('prayer')));
        expect('$value', isNot(contains('god')));
        expect('$value', isNot(contains('2026-12-31')));
      }
    });

    test(
      'a delete clears the tags and the answered date with the words',
      () async {
        final database = await fileDatabase('tags-delete');
        final journal = DriftJournalRepository(database);
        await journal.apply(
          saveOf(
            'c1',
            'j1',
            'For my son.',
            tags: {JournalTag.prayer, JournalTag.family},
          ),
        );
        await journal.apply(answerOf('c2', 'j1'));
        await journal.apply(deleteOf('c3', 'j1'));

        final row =
            (await database.select(database.journalEntries).get()).single;
        expect(row.body, isEmpty);
        expect(row.prompt, isEmpty);
        // Not even the format says the entry had tags.
        expect(row.bodyFormat, 'plain-v1');
        expect(row.deletedAtUtcMs, isNotNull);
        expect(row.revision, 3);
        expect(await journal.entry(owner, 'j1'), isNull);
      },
    );

    test('a mark, an undo, a change of tags or a delete that fails leaves '
        'the entry as it was, and the retry applies once', () async {
      final database = await fileDatabase('tags-atomic');
      final journal = DriftJournalRepository(database);
      await journal.apply(
        saveOf(
          'c1',
          'j1',
          'For my son.',
          tags: {JournalTag.prayer, JournalTag.family},
        ),
      );
      await journal.apply(
        saveOf('c2', 'j2', 'Answered.', tags: {JournalTag.prayer}),
      );
      await journal.apply(answerOf('c3', 'j2'));
      await database.customStatement(
        'CREATE TRIGGER refuse_change BEFORE INSERT ON journal_changes '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );

      for (final change in <JournalChange>[
        answerOf('c4', 'j1'),
        reopenOf('c5', 'j2'),
        saveOf('c6', 'j1', 'For my son.', tags: const <JournalTag>{}),
        deleteOf('c7', 'j2'),
      ]) {
        await expectLater(
          journal.apply(change),
          throwsA(isA<JournalStoreFailure>()),
        );
      }

      final j1 = (await journal.entry(owner, 'j1'))!;
      expect(j1.isPrayingFor, isTrue);
      expect(j1.tags.toList(), [JournalTag.family, JournalTag.prayer]);
      expect(j1.revision, 1);
      final j2 = (await journal.entry(owner, 'j2'))!;
      expect(j2.answeredOn, dec31);
      expect(j2.revision, 2);

      // The disk is fine again. The retry carries the same change id.
      await database.customStatement('DROP TRIGGER refuse_change');
      expect(await journal.apply(answerOf('c4', 'j1')), JournalOutcome.applied);
      expect(
        await journal.apply(answerOf('c4', 'j1')),
        JournalOutcome.duplicate,
      );
      expect((await journal.entry(owner, 'j1'))!.answeredOn, dec31);
      expect(await journal.changesFor(owner, 'j1'), hasLength(2));
    });

    test(
      'a mark the database refuses is reported with none of his words',
      () async {
        final database = await fileDatabase('tags-refused');
        final journal = DriftJournalRepository(database);
        await journal.apply(
          saveOf(
            'c1',
            'j1',
            'zqxv words of a prayer',
            tags: {JournalTag.prayer},
          ),
        );
        await database.customStatement(
          'CREATE TRIGGER refuse_entry_update BEFORE UPDATE ON journal_entries '
          "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
        );

        Object? thrown;
        try {
          await journal.apply(answerOf('c2', 'j1'));
        } catch (error) {
          thrown = error;
        }

        expect(thrown, isA<JournalStoreFailure>());
        expect('$thrown', isNot(contains('zqxv')));
        expect('$thrown', isNot(contains('rayer')));
        expect((await journal.entry(owner, 'j1'))!.isPrayingFor, isTrue);
      },
    );

    test('an entry written before tags is read as it was, with no tags, '
        'whatever its words look like', () async {
      final database = await fileDatabase('legacy');
      final journal = DriftJournalRepository(database);
      const lookalikes = <String>[
        'Written before tags.',
        '{"text":"not this","tags":["prayer"],"answeredOn":"2026-12-31"}',
        'entry-v2/plain-v1',
        'Dear God, I pray for my family. Prayer.',
        'A "quote", a back\\slash, a new\nline and \u{1F64F}',
      ];
      for (final (i, words) in lookalikes.indexed) {
        await oldRow(database, 'old$i', words);
      }

      for (final (i, words) in lookalikes.indexed) {
        final entry = (await journal.entry(owner, 'old$i'))!;
        expect(entry.text, words);
        expect(entry.tags, isEmpty);
        expect(entry.answeredOn, isNull);
      }
      final list = await journal.watchEntries(owner).first;
      expect(list, hasLength(lookalikes.length));
      expect(JournalPrayers.prayingFor(list), isEmpty);
      expect(JournalPrayers.answered(list), isEmpty);

      // A later codec reads them the same way.
      final later = DriftJournalRepository(
        database,
        codec: const _ReversingCodec(),
      );
      final again = (await later.entry(owner, 'old1'))!;
      expect(again.text, lookalikes[1]);
      expect(again.tags, isEmpty);
    });

    test('tagging an entry written before tags keeps every word, and only '
        'then writes it in the new form', () async {
      final database = await fileDatabase('legacy-tagging');
      final journal = DriftJournalRepository(database);
      const words = '{"text":"not this","tags":["win"]} entry-v2/plain-v1';
      await oldRow(database, 'old', words);

      // It is not a prayer, so it cannot be marked answered.
      expect(
        await journal.apply(answerOf('c1', 'old')),
        JournalOutcome.changedElsewhere,
      );
      var row = (await database.select(database.journalEntries).get()).single;
      expect(row.bodyFormat, 'plain-v1');
      expect(row.body, words);

      expect(
        await journal.apply(
          saveOf(
            'c2',
            'old',
            words,
            tags: {JournalTag.prayer},
            baseRevision: 1,
          ),
        ),
        JournalOutcome.applied,
      );
      row = (await database.select(database.journalEntries).get()).single;
      expect(row.bodyFormat, 'entry-v2/plain-v1');
      final entry = (await journal.entry(owner, 'old'))!;
      expect(entry.text, words);
      expect(entry.tags.toList(), [JournalTag.prayer]);
      expect(entry.answeredOn, isNull);
      expect(entry.revision, 2);
      expect(entry.day.iso, '2026-11-19');
      expect(entry.source, JournalSource.pen);

      expect(
        await journal.apply(answerOf('c3', 'old')),
        JournalOutcome.applied,
      );
      expect((await journal.entry(owner, 'old'))!.answeredOn, dec31);
    });

    test('a row in the new form that this build would not write is an error '
        'that quotes nothing, never a guess', () async {
      final database = await fileDatabase('malformed');
      final journal = DriftJournalRepository(database);
      await oldRow(
        database,
        'j1',
        'zqxv words, not the new form',
        format: 'entry-v2/plain-v1',
      );
      await oldRow(
        database,
        'j2',
        '{"text":"zqxv","tags":["sabbath"]}',
        format: 'entry-v2/plain-v1',
      );

      for (final id in ['j1', 'j2']) {
        Object? thrown;
        try {
          await journal.entry(owner, id);
        } catch (error) {
          thrown = error;
        }
        expect(thrown, isA<JournalFormatException>(), reason: id);
        expect('$thrown', isNot(contains('zqxv')), reason: id);
      }
      await expectLater(
        journal.watchEntries(owner).first,
        throwsA(isA<JournalFormatException>()),
      );

      // A save cannot keep tags it cannot read, so it is refused and
      // writes nothing.
      await expectLater(
        journal.apply(saveOf('c1', 'j2', 'New words.')),
        throwsA(isA<JournalStoreFailure>()),
      );
      // Such an entry can still be deleted.
      expect(await journal.apply(deleteOf('c2', 'j2')), JournalOutcome.applied);
      final rows = await database.select(database.journalEntries).get();
      final deleted = rows.firstWhere((r) => r.id == 'j2');
      expect(deleted.body, isEmpty);
      expect(deleted.deletedAtUtcMs, isNotNull);
    });
  });
}
