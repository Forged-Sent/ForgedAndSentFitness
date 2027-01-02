import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../domain/personal_habit.dart';
import 'personal_habits_repository.dart';

/// The owner's two small habit records belong to a reserved settings key.
/// Settings are outside the completion event, score and sync stores.
class DriftPersonalHabitsRepository extends PersonalHabitsRepository {
  DriftPersonalHabitsRepository(this._db, String ownerId)
    : _key = 'today.personal_habits:${Uri.encodeComponent(ownerId)}';

  final AppDatabase _db;
  final String _key;

  Selectable<QueryRow> _query() => _db.customSelect(
    'SELECT value FROM app_settings WHERE key = ?',
    variables: [Variable<String>(_key)],
    readsFrom: {_db.appSettings},
  );

  @override
  Stream<PersonalHabits> watch() async* {
    try {
      await for (final row in _query().watchSingleOrNull()) {
        yield _decode(row);
      }
    } on PersonalHabitsUnreadable {
      rethrow;
    } catch (_) {
      throw const PersonalHabitStoreFailure();
    }
  }

  @override
  Future<void> update(PersonalHabits Function(PersonalHabits) change) async {
    try {
      await _db.transaction(() async {
        final row = await _query().getSingleOrNull();
        final current = _decode(row);
        final next = change(current);
        if (identical(next, current)) return;
        // Bind the text directly, avoiding generated settings objects whose
        // diagnostic strings include their values.
        await _db.customInsert(
          'INSERT INTO app_settings (key, value) VALUES (?, ?) '
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          variables: [Variable<String>(_key), Variable<String>(_encode(next))],
          updates: {_db.appSettings},
        );
      });
    } on PersonalHabitsUnreadable {
      rethrow;
    } catch (_) {
      // SQLite errors may quote the statement's private bound values.
      throw const PersonalHabitStoreFailure();
    }
  }

  static PersonalHabits _decode(QueryRow? row) {
    if (row == null) return const PersonalHabits.empty();
    try {
      final raw = row.read<String>('value');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final habits = <HabitSlot, PersonalHabit>{
        for (final slot in HabitSlot.values)
          if (data.containsKey(slot.name))
            slot: _decodeHabit(data[slot.name] as Map<String, dynamic>),
      };
      // Recognize only the format the app has written. A round trip also
      // catches duplicate JSON keys, which jsonDecode would silently collapse.
      final decoded = PersonalHabits.fromSlots(habits);
      if (_encode(decoded) != raw ||
          habits.values.map((habit) => habit.id).toSet().length !=
              habits.length) {
        throw const PersonalHabitsUnreadable();
      }
      return decoded;
    } catch (_) {
      // FormatException can include the full private document as its source.
      throw const PersonalHabitsUnreadable();
    }
  }

  static PersonalHabit _decodeHabit(Map<String, dynamic> record) {
    final id = record['id'] as String;
    final name = record['name'] as String;
    final dates = (record['days'] as List<dynamic>).cast<String>();
    if (record.length != 3 ||
        id.isEmpty ||
        name.trim().isEmpty ||
        name.length > maxHabitNameLength) {
      throw const PersonalHabitsUnreadable();
    }
    final checkedDays = dates.map((date) => LocalDate.parse(date).iso).toSet();
    if (checkedDays.length != dates.length) {
      throw const PersonalHabitsUnreadable();
    }
    return PersonalHabit(id: id, name: name, checkedDays: checkedDays);
  }

  static String _encode(PersonalHabits habits) => jsonEncode({
    for (final slot in HabitSlot.values)
      if (habits[slot] case final habit?)
        slot.name: {
          'id': habit.id,
          'name': habit.name,
          'days': habit.checkedDays.toList(),
        },
  });
}
