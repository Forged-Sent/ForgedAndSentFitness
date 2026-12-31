import '../../../core/local_date.dart';

enum HabitSlot { first, second }

const int maxHabitNameLength = 60;

class PersonalHabit {
  PersonalHabit({
    required this.id,
    required this.name,
    Iterable<String> checkedDays = const [],
  }) : checkedDays = Set<String>.unmodifiable(checkedDays);

  final String id;
  final String name;
  final Set<String> checkedDays;

  bool checkedOn(LocalDate day) => checkedDays.contains(day.iso);

  PersonalHabit rename(String value) =>
      PersonalHabit(id: id, name: value, checkedDays: checkedDays);

  PersonalHabit setChecked(LocalDate day, {required bool checked}) {
    if (checked == checkedOn(day)) return this;
    final next = {...checkedDays};
    if (checked) {
      next.add(day.iso);
    } else {
      next.remove(day.iso);
    }
    return PersonalHabit(id: id, name: name, checkedDays: next);
  }
}

/// Private daily habits, independent of the program's completions.
class PersonalHabits {
  const PersonalHabits.empty() : _habits = const {};

  PersonalHabits.fromSlots(Map<HabitSlot, PersonalHabit> habits)
    : _habits = Map<HabitSlot, PersonalHabit>.unmodifiable(habits);

  final Map<HabitSlot, PersonalHabit> _habits;

  PersonalHabit? operator [](HabitSlot slot) => _habits[slot];

  int get count => _habits.length;

  int checkedOn(LocalDate day) =>
      _habits.values.where((habit) => habit.checkedOn(day)).length;

  /// The slot can be edited only by a caller looking at its current identity.
  /// A stale tap can never act on a replacement habit.
  PersonalHabits change(
    HabitSlot slot,
    String? expectedId,
    PersonalHabit? Function(PersonalHabit?) edit,
  ) {
    final current = _habits[slot];
    if (current?.id != expectedId) throw const PersonalHabitStoreFailure();
    final next = edit(current);
    if (identical(next, current)) return this;
    final habits = {..._habits};
    if (next == null) {
      habits.remove(slot);
    } else {
      habits[slot] = next;
    }
    return PersonalHabits.fromSlots(habits);
  }
}

/// A bare error keeps database values and private names out of diagnostics.
class PersonalHabitStoreFailure implements Exception {
  const PersonalHabitStoreFailure();

  @override
  String toString() => 'The personal habit change could not be stored.';
}

/// The row exists, but this build cannot safely interpret it.
final class PersonalHabitsUnreadable extends PersonalHabitStoreFailure {
  const PersonalHabitsUnreadable();

  @override
  String toString() => 'The stored personal habits are unreadable.';
}
