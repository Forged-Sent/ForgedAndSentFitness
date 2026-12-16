import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../domain/fuel_day.dart';
import 'fuel_repository.dart';

/// Fuel in the member's SQLite file, through Drift.
///
/// It uses rows of the key and value table the settings are in, so the
/// database does not change: one row for a day's water, one for a day he
/// marked as a fast, and one for his goal.
class DriftFuelRepository implements FuelRepository {
  DriftFuelRepository(this._db);

  final AppDatabase _db;

  static String _waterKey(String ownerId, LocalDate day) =>
      'fuel_water:$ownerId:${day.iso}';
  static String _fastKey(String ownerId, LocalDate day) =>
      'fuel_fast:$ownerId:${day.iso}';
  static String _goalKey(String ownerId) => 'fuel_water_goal:$ownerId';

  /// A row that holds no number the app could have written counts as
  /// nothing: only plain digits, up to [maxWaterOz].
  static int? _ounces(String? text) =>
      text != null && _written.hasMatch(text) ? int.parse(text) : null;
  static final RegExp _written = RegExp(r'^(0|[1-9][0-9]{0,2})$');

  @override
  Stream<FuelDay> watchDay(String ownerId, LocalDate day) {
    final water = _waterKey(ownerId, day);
    final fast = _fastKey(ownerId, day);
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.isIn(<String>[water, fast]));
    return query.watch().map((rows) {
      final values = <String, String>{for (final r in rows) r.key: r.value};
      return FuelDay(
        waterOz: _ounces(values[water]) ?? 0,
        fasting: values[fast] == 'true',
      );
    }).distinct();
  }

  @override
  Future<void> changeWater(String ownerId, LocalDate day, int change) {
    final key = _waterKey(ownerId, day);
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.appSettings,
      )..where((t) => t.key.equals(key))).getSingleOrNull();
      await _put(key, '${waterAfter(_ounces(row?.value) ?? 0, change)}');
    });
  }

  @override
  Future<void> setFasting(String ownerId, LocalDate day, bool fasting) {
    final key = _fastKey(ownerId, day);
    return fasting ? _put(key, 'true') : _remove(key);
  }

  @override
  Stream<int?> watchWaterGoal(String ownerId) {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.equals(_goalKey(ownerId)));
    return query.watchSingleOrNull().map((row) {
      final goal = _ounces(row?.value);
      return goal == 0 ? null : goal;
    }).distinct();
  }

  @override
  Future<void> setWaterGoal(String ownerId, int? goalOz) {
    final key = _goalKey(ownerId);
    return goalOz == null || goalOz <= 0
        ? _remove(key)
        : _put(key, '${waterAfter(goalOz, 0)}');
  }

  Future<void> _put(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  Future<void> _remove(String key) =>
      (_db.delete(_db.appSettings)..where((t) => t.key.equals(key))).go();
}
