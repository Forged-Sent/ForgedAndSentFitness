import 'dart:async';

import '../../../storage/app_database.dart';

/// Device-only settings: one switch, and what the app remembers. They are
/// kept in each owner's own file and never sent.
abstract interface class SettingsRepository {
  /// Decision Q5: point values are hidden until the server scores them.
  /// This switch, off by default, shows the prototype's values, labelled
  /// "preview, not official".
  Stream<bool> watchShowPreviewPoints();

  Future<void> setShowPreviewPoints(bool show);

  /// Whether he has been asked, once, to allow the rest timer's alert.
  /// False until [markRestAlertAsked]. The app asks only while this is
  /// false, so it never asks a second time.
  Future<bool> restAlertAsked();

  /// Remembers that he has been asked. It is never set back.
  Future<void> markRestAlertAsked();

  /// The version of the terms whose record on his account is owed: he
  /// agreed to it while signed in and the server could not be reached
  /// (FNS-005, K16). Null when nothing is owed. It holds the version and
  /// nothing else, in his own file.
  Future<String?> owedAgreement();

  /// Notes that the record of [version] is owed, in place of any other.
  Future<void> setOwedAgreement(String version);

  /// Takes the note away, if it names [version].
  Future<void> clearOwedAgreement(String version);

  /// The version of the terms whose record on his account was last made
  /// from this file, or null if none was. A file with neither this nor an
  /// owed note had its sign-in cut short before either was written.
  Future<String?> recordedAgreement();

  /// Marks [version] as recorded on his account.
  Future<void> setRecordedAgreement(String version);

  /// Whether his account must agree again: the server refused a record of
  /// his agreement for good, and none has been made since (FNS-005, K59 and
  /// K73). While this is so the terms page asks at every start and nothing
  /// of his is sent.
  Future<bool> mustAgreeAgain();

  /// The server refused the record of [version] for good: takes away the
  /// note that it is owed, if it names [version], and marks that his account
  /// must agree again, in one step.
  Future<void> markAgreementRefused(String version);

  /// Marks [version] as recorded on his account and takes away the note
  /// that it is owed, if it names [version], and the mark that he must agree
  /// again, in one step: a file closed or
  /// a phone that dies in between keeps both or neither.
  Future<void> markAgreementRecorded(String version);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  static const String _showPreviewPoints = 'show_preview_points';
  static const String _restAlertAsked = 'rest_alert_asked';
  static const String _owedAgreement = 'agreement_owed';
  static const String _recordedAgreement = 'agreement_recorded';
  static const String _agreeAgain = 'agreement_agree_again';

  final AppDatabase _db;

  @override
  Stream<bool> watchShowPreviewPoints() {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_showPreviewPoints));
    return query.watchSingleOrNull().map((row) => row?.value == 'true');
  }

  @override
  Future<void> setShowPreviewPoints(bool show) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _showPreviewPoints,
          value: show ? 'true' : 'false',
        ),
      );

  @override
  Future<bool> restAlertAsked() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_restAlertAsked));
    return (await query.getSingleOrNull())?.value == 'true';
  }

  @override
  Future<void> markRestAlertAsked() => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: _restAlertAsked, value: 'true'),
      );

  @override
  Future<String?> owedAgreement() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_owedAgreement));
    return (await query.getSingleOrNull())?.value;
  }

  @override
  Future<void> setOwedAgreement(String version) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: _owedAgreement, value: version),
      );

  @override
  Future<String?> recordedAgreement() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_recordedAgreement));
    return (await query.getSingleOrNull())?.value;
  }

  @override
  Future<void> setRecordedAgreement(String version) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: _recordedAgreement, value: version),
      );

  @override
  Future<void> clearOwedAgreement(String version) =>
      (_db.delete(_db.appSettings)
            ..where((t) => t.key.equals(_owedAgreement))
            ..where((t) => t.value.equals(version)))
          .go();

  @override
  Future<bool> mustAgreeAgain() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_agreeAgain));
    return (await query.getSingleOrNull())?.value == 'true';
  }

  @override
  Future<void> markAgreementRefused(String version) =>
      _db.transaction(() async {
        await _db
            .into(_db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(key: _agreeAgain, value: 'true'),
            );
        await clearOwedAgreement(version);
      });

  @override
  Future<void> markAgreementRecorded(String version) =>
      _db.transaction(() async {
        await setRecordedAgreement(version);
        await clearOwedAgreement(version);
        await (_db.delete(
          _db.appSettings,
        )..where((t) => t.key.equals(_agreeAgain))).go();
      });
}

/// Settings held in memory only: the web preview and widget tests.
class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository({
    bool showPreviewPoints = false,
    bool restAlertAsked = false,
  }) : _show = showPreviewPoints,
       _asked = restAlertAsked;

  final StreamController<void> _changes = StreamController<void>.broadcast();
  bool _show;
  bool _asked;

  @override
  Stream<bool> watchShowPreviewPoints() {
    return Stream<bool>.multi((controller) {
      controller.add(_show);
      final changes = _changes.stream.listen((_) => controller.add(_show));
      controller.onCancel = changes.cancel;
    });
  }

  @override
  Future<void> setShowPreviewPoints(bool show) async {
    _show = show;
    _changes.add(null);
  }

  @override
  Future<bool> restAlertAsked() async => _asked;

  @override
  Future<void> markRestAlertAsked() async => _asked = true;

  String? _owed;

  @override
  Future<String?> owedAgreement() async => _owed;

  @override
  Future<void> setOwedAgreement(String version) async => _owed = version;

  @override
  Future<void> clearOwedAgreement(String version) async {
    if (_owed == version) _owed = null;
  }

  String? _recorded;

  @override
  Future<String?> recordedAgreement() async => _recorded;

  @override
  Future<void> setRecordedAgreement(String version) async =>
      _recorded = version;

  bool _agreeAgain = false;

  @override
  Future<bool> mustAgreeAgain() async => _agreeAgain;

  @override
  Future<void> markAgreementRefused(String version) async {
    _agreeAgain = true;
    if (_owed == version) _owed = null;
  }

  @override
  Future<void> markAgreementRecorded(String version) async {
    _recorded = version;
    _agreeAgain = false;
    if (_owed == version) _owed = null;
  }
}
