import 'dart:async';

import 'package:drift/drift.dart' show InsertMode;

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';

/// Device-only settings: one switch, and two things the app remembers.
abstract interface class SettingsRepository {
  /// How many days with a full-day dialog are remembered: enough for a
  /// clock or a time zone that moves the date back and forth.
  static const int fullDaysKept = 3;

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

  /// Whether Today's full-day dialog was shown on [day]. It is shown once a
  /// day, also when the app is closed and opened again, or the phone's date
  /// goes back a day. The last [fullDaysKept] days are remembered.
  Future<bool> fullDayShownOn(LocalDate day);

  /// Remembers that the dialog was shown on [day].
  Future<void> markFullDayShown(LocalDate day);

  /// Where Today's first steps for a new man stand: null until Today has
  /// asked whether he is new, then false while he has them, and true once
  /// they are gone: he closed them, did each one they showed, or was no new
  /// man when the app first asked.
  Stream<bool?> watchFirstOrdersGone();

  /// Remembers that he is a new man and has them. Changes nothing once
  /// either mark is set.
  Future<void> markFirstOrdersOpen();

  /// Remembers that they are gone. It is never set back.
  Future<void> markFirstOrdersGone();
}

/// [days] with [day] as the last of them, and no more than are kept.
List<String> _withFullDay(List<String> days, LocalDate day) {
  final all = <String>[...days.where((String d) => d != day.iso), day.iso];
  final over = all.length - SettingsRepository.fullDaysKept;
  return over > 0 ? all.sublist(over) : all;
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  static const String _showPreviewPoints = 'show_preview_points';
  static const String _restAlertAsked = 'rest_alert_asked';
  static const String _fullDayShown = 'full_day_shown';
  static const String _firstOrdersGone = 'first_orders_gone';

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
  Future<bool> fullDayShownOn(LocalDate day) async =>
      (await _fullDays()).contains(day.iso);

  @override
  Future<void> markFullDayShown(LocalDate day) => _db.transaction(() async {
    final days = _withFullDay(await _fullDays(), day);
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _fullDayShown,
            value: days.join(','),
          ),
        );
  });

  /// The days the dialog was shown on, the last one last.
  Future<List<String>> _fullDays() async {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_fullDayShown));
    return (await query.getSingleOrNull())?.value.split(',') ??
        const <String>[];
  }

  @override
  Stream<bool?> watchFirstOrdersGone() {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_firstOrdersGone));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : row.value == 'true',
    );
  }

  @override
  Future<void> markFirstOrdersOpen() => _db
      .into(_db.appSettings)
      .insert(
        AppSettingsCompanion.insert(key: _firstOrdersGone, value: 'false'),
        mode: InsertMode.insertOrIgnore,
      );

  @override
  Future<void> markFirstOrdersGone() => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: _firstOrdersGone, value: 'true'),
      );
}

/// Settings held in memory only: the web preview and widget tests.
class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository({
    bool showPreviewPoints = false,
    bool restAlertAsked = false,
    bool? firstOrdersGone,
  }) : _show = showPreviewPoints,
       _asked = restAlertAsked,
       _ordersGone = firstOrdersGone;

  final StreamController<void> _changes = StreamController<void>.broadcast();
  bool _show;
  bool _asked;
  bool? _ordersGone;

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

  List<String> _fullDays = const <String>[];

  @override
  Future<bool> fullDayShownOn(LocalDate day) async =>
      _fullDays.contains(day.iso);

  @override
  Future<void> markFullDayShown(LocalDate day) async =>
      _fullDays = _withFullDay(_fullDays, day);

  @override
  Stream<bool?> watchFirstOrdersGone() {
    return Stream<bool?>.multi((controller) {
      controller.add(_ordersGone);
      final changes = _changes.stream.listen(
        (_) => controller.add(_ordersGone),
      );
      controller.onCancel = changes.cancel;
    });
  }

  @override
  Future<void> markFirstOrdersOpen() async {
    if (_ordersGone != null) return;
    _ordersGone = false;
    _changes.add(null);
  }

  @override
  Future<void> markFirstOrdersGone() async {
    _ordersGone = true;
    _changes.add(null);
  }
}
