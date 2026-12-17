import 'dart:io';

import '../features/journal/data/drift_journal_repository.dart';
import '../features/settings/data/settings_repository.dart';
import '../features/today/data/drift_day_repository.dart';
import '../features/workout/data/drift_workout_repository.dart';
import '../storage/native_storage.dart';
import 'local_store.dart';

/// Opens the store in the app's own folder.
Future<LocalStore> openLocalStore() async {
  await useAppTemporaryDirectoryForSqlite();
  return openLocalStoreIn(await appDataDirectory());
}

/// Opens a signed-in man's own store in the app's own folder.
Future<LocalStore> openAccountStore(String uid) async {
  await useAppTemporaryDirectoryForSqlite();
  return openAccountStoreIn(await appDataDirectory(), uid);
}

/// An account's id as Firebase makes them: letters and digits. Anything
/// else is refused before it can name a file.
final RegExp _accountId = RegExp(r'^[A-Za-z0-9]{1,128}$');

/// Opens the store of the account [uid] in [folder], making its file at
/// his first sign-in on this phone. It is a file of its own, apart from the
/// signed-out profile's, so nothing of the profile is in it and nothing of
/// it is in the profile's. Tests call this with a temporary folder.
///
/// Throws if [uid] could not be an account's id, or if the file is corrupt
/// or cannot be opened. Nothing is left open in that case.
Future<LocalStore> openAccountStoreIn(
  Directory folder,
  String uid, {
  bool background = true,
}) async {
  if (!_accountId.hasMatch(uid)) {
    throw ArgumentError.value(uid, 'uid', 'is not an account id');
  }
  await folder.create(recursive: true);
  final database = await openCheckedAppDatabase(
    databaseFileFor(folder, uid),
    background: background,
  );
  final days = DriftDayRepository(database);
  return LocalStore(
    ownerId: uid,
    days: days,
    journal: DriftJournalRepository(database),
    settings: DriftSettingsRepository(database),
    workouts: DriftWorkoutRepository(database, days),
    close: database.close,
  );
}

/// Opens the store kept in [folder]: finds or creates the local profile,
/// then opens that profile's database file and reads from it once. Tests
/// call this with a temporary folder.
///
/// Throws if the profile file is damaged, or if the database file is
/// corrupt or cannot be opened. Nothing is left open in that case.
Future<LocalStore> openLocalStoreIn(
  Directory folder, {
  bool background = true,
}) async {
  final ownerId = await loadOrCreateLocalProfileId(folder);
  final database = await openCheckedAppDatabase(
    databaseFileFor(folder, ownerId),
    background: background,
  );
  final days = DriftDayRepository(database);
  return LocalStore(
    ownerId: ownerId,
    days: days,
    journal: DriftJournalRepository(database),
    settings: DriftSettingsRepository(database),
    workouts: DriftWorkoutRepository(database, days),
    close: database.close,
  );
}
