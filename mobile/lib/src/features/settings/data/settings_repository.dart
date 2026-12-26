import 'dart:async';

import 'package:drift/drift.dart' show SimpleSelectStatement;

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../domain/devotional_reminder.dart';

/// Device-only settings.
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

  /// The morning devotional's reminder (record
  /// `2026-12-06-settings-reminders`, choice B). Off until he turns it on.
  Stream<DevotionalReminder> watchDevotionalReminder();

  /// The same, read once.
  Future<DevotionalReminder> devotionalReminder();

  /// Whether it is on and its time are stored together, in one step.
  /// What was remembered of the setting before it ([remindedThrough]) goes
  /// with it, in one step.
  Future<void> setDevotionalReminder(DevotionalReminder reminder);

  /// The last day for which the phone was given a reminder as it is set now,
  /// or null.
  Future<LocalDate?> remindedThrough();

  Future<void> setRemindedThrough(LocalDate day);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  static const String _showPreviewPoints = 'show_preview_points';
  static const String _restAlertAsked = 'rest_alert_asked';
  static const String _devotionalReminder = 'devotional_reminder';
  static const String _remindedThrough = 'devotional_reminder_through';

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
  Stream<DevotionalReminder> watchDevotionalReminder() => _reminderRow
      .watchSingleOrNull()
      .map((row) => DevotionalReminder.fromStored(row?.value));

  @override
  Future<DevotionalReminder> devotionalReminder() async =>
      DevotionalReminder.fromStored(
        (await _reminderRow.getSingleOrNull())?.value,
      );

  SimpleSelectStatement<$AppSettingsTable, AppSettingRow> get _reminderRow =>
      _db.select(_db.appSettings)
        ..where((t) => t.key.equals(_devotionalReminder));

  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) =>
      _db.transaction(() async {
        await _db
            .into(_db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: _devotionalReminder,
                value: reminder.stored,
              ),
            );
        await (_db.delete(
          _db.appSettings,
        )..where((t) => t.key.equals(_remindedThrough))).go();
      });

  @override
  Future<LocalDate?> remindedThrough() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_remindedThrough))).getSingleOrNull();
    if (row == null) return null;
    try {
      return LocalDate.parse(row.value);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> setRemindedThrough(LocalDate day) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _remindedThrough,
          value: day.toString(),
        ),
      );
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
  DevotionalReminder _reminder = const DevotionalReminder();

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

  @override
  Stream<DevotionalReminder> watchDevotionalReminder() {
    return Stream<DevotionalReminder>.multi((controller) {
      controller.add(_reminder);
      final changes = _changes.stream.listen((_) => controller.add(_reminder));
      controller.onCancel = changes.cancel;
    });
  }

  @override
  Future<DevotionalReminder> devotionalReminder() async => _reminder;

  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) async {
    _reminder = reminder;
    _through = null;
    _changes.add(null);
  }

  LocalDate? _through;

  @override
  Future<LocalDate?> remindedThrough() async => _through;

  @override
  Future<void> setRemindedThrough(LocalDate day) async => _through = day;
}
