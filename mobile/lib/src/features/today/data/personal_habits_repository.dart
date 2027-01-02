import 'dart:async';

import '../../../core/local_date.dart';
import '../domain/personal_habit.dart';

abstract class PersonalHabitsRepository {
  Stream<PersonalHabits> watch();

  /// Reads and changes the owner's snapshot atomically.
  Future<void> update(PersonalHabits Function(PersonalHabits) change);

  Future<void> saveName(
    HabitSlot slot, {
    required String? expectedId,
    required String newId,
    required String name,
  }) {
    final title = name.trim();
    if (title.isEmpty || title.length > maxHabitNameLength) {
      return Future<void>.error(const PersonalHabitStoreFailure());
    }
    return update((habits) {
      final current = habits[slot];
      final id = expectedId == null && current?.id == newId
          ? newId
          : expectedId;
      return habits.change(
        slot,
        id,
        (current) =>
            current?.rename(title) ?? PersonalHabit(id: newId, name: title),
      );
    });
  }

  Future<void> remove(HabitSlot slot, String id) => update(
    (habits) =>
        habits[slot] == null ? habits : habits.change(slot, id, (_) => null),
  );

  Future<void> setChecked(
    HabitSlot slot,
    String id,
    LocalDate day, {
    required bool checked,
  }) => update(
    (habits) => habits.change(
      slot,
      id,
      (current) => current!.setChecked(day, checked: checked),
    ),
  );
}

/// One preview profile. Like the rest of preview state, it ends at relaunch.
class MemoryPersonalHabitsRepository extends PersonalHabitsRepository {
  PersonalHabits _value = const PersonalHabits.empty();
  final _changes = StreamController<PersonalHabits>.broadcast();

  @override
  Stream<PersonalHabits> watch() => Stream.multi((controller) {
    controller.add(_value);
    final subscription = _changes.stream.listen(controller.add);
    controller.onCancel = subscription.cancel;
  });

  @override
  Future<void> update(PersonalHabits Function(PersonalHabits) change) async {
    final next = change(_value);
    if (identical(next, _value)) return;
    _value = next;
    _changes.add(next);
  }
}
