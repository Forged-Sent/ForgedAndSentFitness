import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show InsertMode;

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../../today/domain/sit_out.dart';
import '../domain/appearance.dart';

/// Choices and remembered state kept on this device.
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

  /// Whether Today's full-day dialog was shown on [day]. It is shown once per
  /// local date (decision 2026-12-06-today-mission-complete, choice A), also
  /// when the app is closed and opened again, or the phone's date goes back,
  /// however many other dates have been marked since. Only a private,
  /// device-only flag per date is kept.
  Future<bool> fullDayShownOn(LocalDate day);

  /// Remembers that the dialog was shown on [day]. Marking a date again
  /// changes nothing, and marks made at the same time are all kept.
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

  /// Reads only this owner's private sit-out history, outside the outbox.
  Stream<SitOutHistory> watchSitOutHistory(String ownerId);

  /// Applies [change] to the latest history for [ownerId] in one write.
  /// A null result means the request was stale or would break a limit.
  Future<bool> changeSitOutHistory(
    String ownerId,
    SitOutHistory? Function(SitOutHistory current) change,
  );
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  static const String _showPreviewPoints = 'show_preview_points';
  static const String _restAlertAsked = 'rest_alert_asked';
  static const String _fullDayShown = 'full_day_shown';
  static const String _firstOrdersGone = 'first_orders_gone';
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

  /// One row per date the dialog was shown on: `full_day_shown:2026-11-15`.
  /// The older single row [_fullDayShown] (a comma-separated list kept to
  /// three days) is only read, never rewritten, so dates saved there still
  /// count as shown.
  static const String _fullDayRowPrefix = 'full_day_shown:';

  @override
  Future<bool> fullDayShownOn(LocalDate day) async {
    final row =
        await (_db.select(_db.appSettings)
              ..where((t) => t.key.equals('$_fullDayRowPrefix${day.iso}')))
            .getSingleOrNull();
    if (row != null) return true;
    return (await _legacyFullDays()).contains(day.iso);
  }

  /// One statement that adds the date's row or leaves it as it is: marking
  /// twice is one mark, and marks made together cannot overwrite each other.
  @override
  Future<void> markFullDayShown(LocalDate day) => _db
      .into(_db.appSettings)
      .insert(
        AppSettingsCompanion.insert(
          key: '$_fullDayRowPrefix${day.iso}',
          value: 'true',
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// The days saved by the earlier version in its single row.
  Future<List<String>> _legacyFullDays() async {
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

  static String _sitOutKey(String ownerId) => 'sit_out_history:$ownerId';

  @override
  Stream<SitOutHistory> watchSitOutHistory(String ownerId) {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_sitOutKey(ownerId)));
    return query
        .watchSingleOrNull()
        .map((row) => row?.value)
        .distinct()
        .map(_decodeSitOut);
  }

  @override
  Future<bool> changeSitOutHistory(
    String ownerId,
    SitOutHistory? Function(SitOutHistory current) change,
  ) => _db.transaction(() async {
    final key = _sitOutKey(ownerId);
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    final next = change(_decodeSitOut(row?.value));
    if (next == null) return false;
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: key,
            value: jsonEncode({
              'version': 1,
              'spans': [
                for (final span in next.spans)
                  [span.start.iso, span.returnedOn?.iso],
              ],
            }),
          ),
        );
    return true;
  });

  // Decode errors contain no stored dates, setting key or owner ID.
  static SitOutHistory _decodeSitOut(String? value) {
    if (value == null) return SitOutHistory.empty;
    const invalid = FormatException('Invalid sit-out history.');
    try {
      // Version 1 has a single object containing two fields and a list
      // of date pairs. Never rewrite a newer or ambiguous shape as v1.
      final fields = <String>{};
      final Object? decoded = jsonDecode(
        value,
        reviver: (Object? key, Object? item) {
          if (key is String &&
              ((key != 'version' && key != 'spans') || !fields.add(key))) {
            throw invalid;
          }
          return item;
        },
      );
      if (decoded case {
        'version': final int version,
        'spans': final List<Object?> spans,
      } when version == 1) {
        return SitOutHistory.fromSpans([
          for (final span in spans)
            switch (span) {
              [final String start, final String? back] => SitOutSpan(
                LocalDate.parse(start),
                returnedOn: back == null ? null : LocalDate.parse(back),
              ),
              _ => throw invalid,
            },
        ]);
      }
    } on FormatException {
      throw invalid;
    }
    throw invalid;
  }
}

/// Settings held in memory only: the web preview and widget tests.
class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository({
    bool showPreviewPoints = false,
    bool restAlertAsked = false,
    bool? firstOrdersGone,
    Appearance appearance = Appearance.phone,
  }) : _show = showPreviewPoints,
       _appearance = appearance,
       _asked = restAlertAsked,
       _ordersGone = firstOrdersGone;

  final StreamController<void> _changes = StreamController<void>.broadcast();
  bool _show;
  bool _asked;
  bool? _ordersGone;
  final _sitOutHistories = <String, SitOutHistory>{};
  final _sitOutChanges = StreamController<String>.broadcast();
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

  final Set<String> _fullDays = <String>{};

  @override
  Future<bool> fullDayShownOn(LocalDate day) async =>
      _fullDays.contains(day.iso);

  @override
  Future<void> markFullDayShown(LocalDate day) async {
    _fullDays.add(day.iso);
  }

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

  @override
  Stream<SitOutHistory> watchSitOutHistory(String ownerId) =>
      Stream.multi((controller) {
        SitOutHistory read() =>
            _sitOutHistories[ownerId] ?? SitOutHistory.empty;
        controller.add(read());
        final changes = _sitOutChanges.stream
            .where((owner) => owner == ownerId)
            .listen((_) => controller.add(read()));
        controller.onCancel = changes.cancel;
      });

  @override
  Future<bool> changeSitOutHistory(
    String ownerId,
    SitOutHistory? Function(SitOutHistory current) change,
  ) async {
    final next = change(_sitOutHistories[ownerId] ?? SitOutHistory.empty);
    if (next == null) return false;
    _sitOutHistories[ownerId] = next;
    _sitOutChanges.add(ownerId);
    return true;
  }
}
