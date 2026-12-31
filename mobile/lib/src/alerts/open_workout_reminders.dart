import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Only the phone holds alarm numbers and their opaque workout keys.
typedef OpenWorkoutAlarm = ({int id, String key});

abstract interface class OpenWorkoutReminders {
  bool get supported;

  /// Reads permission and channel settings without asking.
  Future<bool> allowed();

  /// Waiting and delivered workout reminders, with other alert types omitted.
  Future<Set<OpenWorkoutAlarm>> held();

  Future<void> schedule(OpenWorkoutAlarm alarm, {required DateTime atUtc});
  Future<void> cancel(OpenWorkoutAlarm alarm);

  Stream<void> get taps;
  Future<bool> startedTheApp();
}

/// Workout reminders use negative ids below the morning devotional range.
/// Rest alerts use nonnegative ids.
const int firstOpenWorkoutAlarmId = -64;

class UnsupportedOpenWorkoutReminders implements OpenWorkoutReminders {
  const UnsupportedOpenWorkoutReminders();

  @override
  bool get supported => false;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<Set<OpenWorkoutAlarm>> held() async => const <OpenWorkoutAlarm>{};

  @override
  Future<void> schedule(
    OpenWorkoutAlarm alarm, {
    required DateTime atUtc,
  }) async {}

  @override
  Future<void> cancel(OpenWorkoutAlarm alarm) async {}

  @override
  Stream<void> get taps => const Stream<void>.empty();

  @override
  Future<bool> startedTheApp() async => false;
}

final openWorkoutRemindersProvider = Provider<OpenWorkoutReminders>(
  (ref) => const UnsupportedOpenWorkoutReminders(),
);
