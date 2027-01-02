import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../data/personal_habits_repository.dart';
import '../domain/personal_habit.dart';

final personalHabitsModelProvider = Provider<PersonalHabitsModel>((ref) {
  final store = ref.watch(localStoreProvider);
  return PersonalHabitsModel(
    store.personalHabits ?? MemoryPersonalHabitsRepository(),
    ref.watch(eventIdProvider),
  );
});

// A refreshed read may keep its last value. The model key keeps that value
// scoped to the store it came from, including across owner changes.
final personalHabitsProvider = StreamProvider.autoDispose
    .family<PersonalHabits, PersonalHabitsModel>(
      (_, model) => model.watch(),
      retry: (_, _) => null,
    );

class PersonalHabitsModel {
  const PersonalHabitsModel(this._repository, this._newId);

  final PersonalHabitsRepository _repository;
  final String Function() _newId;

  Stream<PersonalHabits> watch() => _repository.watch();

  Future<void> Function(String) nameEditor(
    HabitSlot slot,
    PersonalHabit? habit,
  ) {
    // Keep the id if the first write committed but its answer was lost.
    final id = habit?.id ?? _newId();
    return (name) => _repository.saveName(
      slot,
      expectedId: habit?.id,
      newId: id,
      name: name,
    );
  }

  Future<void> remove(HabitSlot slot, PersonalHabit habit) =>
      _repository.remove(slot, habit.id);

  Future<void> setChecked(
    HabitSlot slot,
    PersonalHabit habit,
    LocalDate day, {
    required bool checked,
  }) => _repository.setChecked(slot, habit.id, day, checked: checked);
}
