import 'dart:io';

import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../core/event_id.dart';
import 'app_database.dart';

/// Phone storage: where the files live, who the local member is, and how his
/// database file is opened. Not compiled into the web preview.

/// The folder the app keeps its own files in. It is private to the app and
/// is not the member's Documents folder.
Future<Directory> appDataDirectory() => getApplicationSupportDirectory();

/// Tells SQLite where it may write temporary files. Android does not let an
/// app use the system's temporary folder, which is SQLite's default.
Future<void> useAppTemporaryDirectoryForSqlite() async {
  sqlite3.tempDirectory = (await getTemporaryDirectory()).path;
}

final RegExp _localProfileId = RegExp(
  r'^local-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// The id of the member on this phone before he has signed in.
///
/// Decision Q10: a man may use the app before signing in, with a local
/// profile that is adopted at his first sign-in. The id is made once, on
/// first launch, and kept in a small file beside the database. Adoption at
/// sign-in belongs to build step S4 and is not built.
///
/// Throws a [StateError] if the file exists but does not hold a valid id.
/// Making a new id then would silently hide everything he has recorded.
Future<String> loadOrCreateLocalProfileId(
  Directory folder, {
  String Function() newId = newEventId,
}) async {
  final file = File('${folder.path}${Platform.pathSeparator}local_profile_id');
  if (await file.exists()) {
    final stored = (await file.readAsString()).trim();
    if (!_localProfileId.hasMatch(stored)) {
      throw StateError('The local profile file does not hold a profile id.');
    }
    return stored;
  }
  final id = 'local-${newId()}';
  await folder.create(recursive: true);
  await file.writeAsString(id, flush: true);
  return id;
}

/// The database file of one owner. One file per owner id, so one member's
/// rows cannot appear for another.
File databaseFileFor(Directory folder, String ownerId) =>
    File('${folder.path}${Platform.pathSeparator}forged_$ownerId.sqlite');

/// SQLite leaves the bytes of what is deleted or changed in the file until
/// the space is used again. This makes it overwrite them, in the same
/// transaction, so the words of a journal entry he deleted are not in the
/// file any more (record `2026-12-06-journal-deleted-words`, choice A).
///
/// The app keeps no write-ahead file, where they could stay longer: while a
/// change is being stored, what was there before is in a file beside this
/// one, which SQLite deletes as it stores the change.
void _overwriteFreedSpace(Database database) =>
    database.execute('PRAGMA secure_delete = ON');

/// Opens [file], creating it if it does not exist.
///
/// On a phone the database work runs on a background isolate, so a slow
/// write never stalls the screen. Tests pass `background: false` to keep
/// everything in one isolate.
AppDatabase openAppDatabase(File file, {bool background = true}) {
  return AppDatabase(
    background
        ? NativeDatabase.createInBackground(file, setup: _overwriteFreedSpace)
        : NativeDatabase(file, setup: _overwriteFreedSpace),
  );
}

/// Opens [file] and proves it can be read before anything relies on it.
///
/// Drift opens a database on its first query, not when it is constructed.
/// A file that is corrupt, or that cannot be opened at all, would otherwise
/// be discovered only when Today first asked for the day, long after
/// start-up had reported that storage was fine. So one query is run here.
///
/// If it fails, the database is closed, so the file is not left open, and
/// the error goes to the caller, which starts the app without storage and
/// says so.
Future<AppDatabase> openCheckedAppDatabase(
  File file, {
  bool background = true,
}) async {
  final database = openAppDatabase(file, background: background);
  try {
    // Reading a table makes SQLite read the file's header and its schema.
    await (database.select(database.appSettings)..limit(1)).get();
  } catch (_) {
    try {
      await database.close();
    } catch (_) {
      // The database never opened; there may be nothing to close.
    }
    rethrow;
  }
  await overwriteSpaceFreedBefore(database);
  return database;
}

/// The setting that says the file was rewritten once by a build that
/// overwrites the space it frees.
const String freedSpaceOverwritten = 'freed_space_overwritten';

/// Rewrites a file from an earlier build once, without the space it had
/// freed: words he deleted then could still be in it.
///
/// It is not a schema version: no table changes. If the file cannot be
/// rewritten it is as it was. If it is rewritten and the setting that says so
/// cannot be stored, it is rewritten once more. Either way the app starts all
/// the same, he has everything he had, and the next start tries again.
///
/// It is also asked for after each journal delete: the space freed before can
/// hold copies of words that were still in the entry until then. Once the
/// setting is stored this only reads it. It never throws.
Future<void> overwriteSpaceFreedBefore(AppDatabase database) async {
  try {
    final settings = database.appSettings;
    final done = await (database.select(
      settings,
    )..where((t) => t.key.equals(freedSpaceOverwritten))).getSingleOrNull();
    if (done != null) return;
    await database.customStatement('VACUUM');
    await database
        .into(settings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: freedSpaceOverwritten, value: 'yes'),
        );
  } catch (_) {
    // Asked again after the next journal delete, and at the next start.
  }
}
