import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../alerts/open_workout_reminders.dart';
import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import 'rest_alert_keeper.dart';

/// An opaque lookup key for a phone alarm. Workout ids are local random ids,
/// and no user-entered text, workout values or raw ids go in its payload.
String openWorkoutAlarmKey(String ownerId, String sessionId) {
  final identity = '${ownerId.length}:$ownerId$sessionId';
  final first = restAlertId('Workout reminder: $identity');
  final second = restAlertId('$identity: Workout reminder');
  return first.toRadixString(16).padLeft(8, '0') +
      second.toRadixString(16).padLeft(8, '0');
}

class OpenWorkoutReminderKeeper {
  OpenWorkoutReminderKeeper({
    required OpenWorkoutReminders reminders,
    required LocalStore? Function() currentStore,
    required Clock clock,
    required Duration Function() clockAhead,
  }) : _reminders = reminders,
       _currentStore = currentStore,
       _clock = clock,
       _clockAhead = clockAhead;

  static const Duration delay = Duration(hours: 2);

  final OpenWorkoutReminders _reminders;
  final LocalStore? Function() _currentStore;
  final Clock _clock;
  final Duration Function() _clockAhead;

  Future<void> _turn = Future<void>.value();
  final Map<String, DateTime> _lastChange = <String, DateTime>{};

  Future<void> _queue(Future<void> Function() action) {
    if (!_reminders.supported) return Future<void>.value();
    // Phone errors never become failed workout writes.
    return _turn = _turn
        .then((_) => action())
        .then<void>((_) {}, onError: (Object _) {});
  }

  Future<bool> _allowedOnReconcile(LocalStore store) async {
    final confirmed = await store.settings.restAlertAllowedAfterStart();
    // Older builds share the prompt marker with devotional notifications.
    // A stored running or paused rest is independent evidence of actual use.
    if (!confirmed && !await store.workouts.hasStoredRest(store.ownerId)) {
      return false;
    }
    if (!await _reminders.allowed() || !identical(store, _currentStore())) {
      return false;
    }
    if (!confirmed) await store.settings.markRestAlertAllowedAfterStart();
    return true;
  }

  /// A real, committed edit. A rest start may still be asking for its own
  /// permission; when that finishes, use the newest committed edit.
  Future<void> activity(
    LocalStore store,
    String sessionId,
    DateTime at, {
    Future<void>? restPermission,
  }) async {
    if (!_reminders.supported || !identical(store, _currentStore())) return;
    final key = openWorkoutAlarmKey(store.ownerId, sessionId);
    _lastChange[key] = at;
    if (restPermission != null) await restPermission;
    await _queue(() async {
      if (!identical(store, _currentStore())) return;
      final changedAt = _lastChange[key];
      if (changedAt == null ||
          !await store.settings.restAlertAllowedAfterStart() ||
          !await _reminders.allowed() ||
          !(await store.workouts.openSessionIds(
            store.ownerId,
          )).contains(sessionId)) {
        return;
      }
      final held = await _reminders.held();
      if (!identical(store, _currentStore()) ||
          !identical(changedAt, _lastChange[key])) {
        return;
      }
      var id = firstOpenWorkoutAlarmId;
      final taken = <int>{for (final alarm in held) alarm.id};
      while (taken.contains(id)) {
        id--;
      }
      for (final alarm in held.where((alarm) => alarm.key == key)) {
        id = alarm.id;
        await _reminders.cancel(alarm);
      }
      final atUtc = changedAt.toUtc().add(delay);
      if (!atUtc.isAfter(_clock.now()) ||
          !identical(store, _currentStore()) ||
          !identical(changedAt, _lastChange[key])) {
        return;
      }
      await _reminders.schedule((
        id: id,
        key: key,
      ), atUtc: atUtc.subtract(_clockAhead()));
      if (identical(changedAt, _lastChange[key])) _lastChange.remove(key);
    });
  }

  /// Finishing or discarding a workout takes back its alarm even if
  /// notifications have since been turned off.
  Future<void> cancel(String ownerId, String sessionId) {
    final key = openWorkoutAlarmKey(ownerId, sessionId);
    _lastChange.remove(key);
    return _queue(() async {
      for (final alarm in await _reminders.held()) {
        if (alarm.key == key) await _reminders.cancel(alarm);
      }
    });
  }

  /// Launch and resume can remove obsolete alarms. Only a new edit ever
  /// schedules one, including after the phone has dropped an old alarm.
  Future<void> reconcile(LocalStore store) => _queue(() async {
    if (!identical(store, _currentStore())) return;
    final before = Map<String, DateTime>.of(_lastChange);
    final allowed = await _allowedOnReconcile(store);
    final keys = (await store.workouts.openSessionIds(
      store.ownerId,
    )).map((id) => openWorkoutAlarmKey(store.ownerId, id)).toSet();
    final held = await _reminders.held();
    if (!identical(store, _currentStore())) return;
    for (final alarm in held) {
      if (!allowed || !keys.contains(alarm.key)) await _reminders.cancel(alarm);
    }
    _lastChange.removeWhere(
      (key, at) => !keys.contains(key) && identical(before[key], at),
    );
  });

  Future<void> settled() => _turn;
}

final openWorkoutReminderKeeperProvider = Provider<OpenWorkoutReminderKeeper>(
  (ref) => OpenWorkoutReminderKeeper(
    reminders: ref.watch(openWorkoutRemindersProvider),
    clock: ref.watch(clockProvider),
    clockAhead: ref.watch(restAlertClockAheadProvider),
    currentStore: () => ref.mounted ? ref.read(localStoreProvider) : null,
  ),
);
