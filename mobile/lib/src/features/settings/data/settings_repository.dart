import 'dart:async';

import 'package:drift/drift.dart' show SimpleSelectStatement;

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../domain/appearance.dart';
import '../domain/devotional_reminder.dart';

/// Device-only settings.
abstract interface class SettingsRepository {
  /// Whether what is set here is still there after the app is closed.
  bool get durable;

  /// Decision Q5: point values are hidden until the server scores them.
  /// This switch, off by default, shows the prototype's values, labelled
  /// "preview, not official".
  Stream<bool> watchShowPreviewPoints();

  Future<void> setShowPreviewPoints(bool show);

  /// Dark, light, or as the phone is set, which it is until he chooses.
  Stream<Appearance> watchAppearance();

  Future<void> setAppearance(Appearance appearance);

  /// Whether he has been asked, once, to allow the rest timer's alert.
  /// False until [markRestAlertAsked]. The app asks only while this is
  /// false, so it never asks a second time.
  Future<bool> restAlertAsked();

  /// Remembers that he has been asked. It is never set back.
  Future<void> markRestAlertAsked();

  /// The first rest alert permission request returned an affirmative answer.
  /// A generic permission grant or legacy value does not establish this.
  Future<bool> restAlertAllowedAfterStart();

  Future<void> markRestAlertAllowedAfterStart();

  /// The morning devotional's reminder (record
  /// `2026-12-06-settings-reminders`, choice B). Off until he turns it on.
  Stream<DevotionalReminder> watchDevotionalReminder();

  /// The same, read once.
  Future<DevotionalReminder> devotionalReminder();

  /// Whether it is on and its time are stored together, in one step.
  /// A changed setting clears its previous schedule and delivery history.
  Future<void> setDevotionalReminder(DevotionalReminder reminder);

  /// The days for which the phone was given a reminder as it is set now, each
  /// with its moment.
  Future<Map<LocalDate, DateTime>> remindersGiven();

  Future<void> setRemindersGiven(Map<LocalDate, DateTime> given);

  /// Recent dates whose reminders were observed as delivered.
  Future<Set<LocalDate>> observedReminderDays();

  Future<void> setObservedReminderDays(Set<LocalDate> days);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  static const String _showPreviewPoints = 'show_preview_points';
  static const String _restAlertAsked = 'rest_alert_asked';
  // The earlier pre-release flag could have been inferred from a timer.
  static const String _restAlertAllowed =
      'rest_alert_permission_observed_at_start';
  static const String _devotionalReminder = 'devotional_reminder';
  static const String _remindersGiven = 'devotional_reminders_given';
  static const String _observedReminder = 'devotional_reminder_observed';
  static const String _appearance = 'appearance';

  final AppDatabase _db;

  @override
  bool get durable => true;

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
  Stream<Appearance> watchAppearance() {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_appearance));
    return query.watchSingleOrNull().map((row) => Appearance.named(row?.value));
  }

  @override
  Future<void> setAppearance(Appearance appearance) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: _appearance, value: appearance.name),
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
  Future<bool> restAlertAllowedAfterStart() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_restAlertAllowed));
    return (await query.getSingleOrNull())?.value == 'rest_prompt_yes';
  }

  @override
  Future<void> markRestAlertAllowedAfterStart() => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _restAlertAllowed,
          value: 'rest_prompt_yes',
        ),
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
        if (await devotionalReminder() == reminder) return;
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
        )..where((t) => t.key.isIn([_remindersGiven, _observedReminder]))).go();
      });

  @override
  Future<Set<LocalDate>> observedReminderDays() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_observedReminder))).getSingleOrNull();
    if (row == null || row.value.isEmpty) return <LocalDate>{};
    try {
      // The original format was a single ISO date in the same row.
      return row.value.split(',').map(LocalDate.parse).toSet();
    } on FormatException {
      return <LocalDate>{};
    }
  }

  @override
  Future<void> setObservedReminderDays(Set<LocalDate> days) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _observedReminder,
          value: days.join(','),
        ),
      );

  @override
  Future<Map<LocalDate, DateTime>> remindersGiven() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_remindersGiven))).getSingleOrNull();
    if (row == null || row.value.isEmpty) return <LocalDate, DateTime>{};
    try {
      return <LocalDate, DateTime>{
        for (final one in row.value.split(','))
          LocalDate.parse(
            one.split('=').first,
          ): DateTime.fromMillisecondsSinceEpoch(
            int.parse(one.split('=').last),
            isUtc: true,
          ),
      };
    } on FormatException {
      return <LocalDate, DateTime>{};
    }
  }

  @override
  Future<void> setRemindersGiven(Map<LocalDate, DateTime> given) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _remindersGiven,
          value: <String>[
            for (final MapEntry(key: day, value: at) in given.entries)
              '$day=${at.millisecondsSinceEpoch}',
          ].join(','),
        ),
      );
}

/// Settings held in memory only: the web preview and widget tests.
class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository({
    bool showPreviewPoints = false,
    bool restAlertAsked = false,
    Appearance appearance = Appearance.phone,
  }) : _show = showPreviewPoints,
       _appearance = appearance,
       _asked = restAlertAsked;

  final StreamController<void> _changes = StreamController<void>.broadcast();
  bool _show;
  bool _asked;
  bool _restAlertAllowed = false;
  DevotionalReminder _reminder = const DevotionalReminder();
  Appearance _appearance;

  @override
  bool get durable => false;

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
  Stream<Appearance> watchAppearance() {
    return Stream<Appearance>.multi((controller) {
      controller.add(_appearance);
      final changes = _changes.stream.listen(
        (_) => controller.add(_appearance),
      );
      controller.onCancel = changes.cancel;
    });
  }

  @override
  Future<void> setAppearance(Appearance appearance) async {
    _appearance = appearance;
    _changes.add(null);
  }

  @override
  Future<bool> restAlertAsked() async => _asked;

  @override
  Future<void> markRestAlertAsked() async => _asked = true;

  @override
  Future<bool> restAlertAllowedAfterStart() async => _restAlertAllowed;

  @override
  Future<void> markRestAlertAllowedAfterStart() async {
    _restAlertAllowed = true;
  }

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
    if (_reminder == reminder) return;
    _reminder = reminder;
    _observedDays = const <LocalDate>{};
    _givenReminders = <LocalDate, DateTime>{};
    _changes.add(null);
  }

  Set<LocalDate> _observedDays = const <LocalDate>{};

  @override
  Future<Set<LocalDate>> observedReminderDays() async => _observedDays;

  @override
  Future<void> setObservedReminderDays(Set<LocalDate> days) async {
    _observedDays = Set<LocalDate>.unmodifiable(days);
  }

  Map<LocalDate, DateTime> _givenReminders = <LocalDate, DateTime>{};

  @override
  Future<Map<LocalDate, DateTime>> remindersGiven() async => _givenReminders;

  @override
  Future<void> setRemindersGiven(Map<LocalDate, DateTime> given) async =>
      _givenReminders = given;
}
