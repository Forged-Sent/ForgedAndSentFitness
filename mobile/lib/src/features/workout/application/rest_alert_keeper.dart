import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../alerts/rest_alerts.dart';
import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../settings/data/settings_repository.dart';
import '../data/workout_repository.dart';

/// The number the phone holds an exercise's rest alert under.
///
/// Worked out from the exercise's id alone, so it is the same after the
/// app was killed and started again, and nothing new is stored for it.
/// It is the FNV-1a hash of the id, cut to 31 bits: the phone takes a
/// 32-bit number. Two exercises with a rest running at once would have to
/// share a hash to share an alert; with ids of 122 random bits and a
/// handful of timers that is about one chance in a hundred million.
int restAlertId(String exerciseId) {
  var hash = 0x811c9dc5;
  for (final unit in exerciseId.codeUnits) {
    hash ^= unit;
    // Times the prime 0x01000193, kept to 32 bits. Done in halves so that
    // no step leaves the whole numbers a browser can hold exactly.
    final low = hash & 0xffff;
    final high = hash >> 16;
    hash =
        (low * 0x0193 + (((high * 0x0193 + low * 0x0100) & 0xffff) << 16)) &
        0xffffffff;
  }
  return hash & 0x7fffffff;
}

/// Keeps the phone's rest alerts in line with the rest timers the store
/// holds, and asks him, once, to allow them.
///
/// **One source.** Each [sync] reads the stored rest timers and makes the
/// phone hold exactly one alert for each that is running, at the stored
/// instant it reaches zero: the same instant the timer on the page counts
/// down to. The store and the phone are the only record, so the same
/// call puts things right after the app was killed and started again. An
/// alert the phone holds for a rest that is no longer running is taken
/// back: paused, put back to its full length, its workout finished.
///
/// **One alert for one rest.** Every alert carries the stored end of the
/// rest it is for, and the phone alerts once for one exercise and one
/// end. So the keeper may set an alert the phone already holds, or give
/// one the phone is giving at that very moment, and he still hears it
/// once. An alert on the screen for an earlier rest of the same exercise
/// is cleared when the keeper next looks; the waiting alert of a rest
/// whose end has moved is taken back before the new one is set.
///
/// **An alert is set again only when something changed.** While it runs,
/// the keeper remembers which stored end it set each waiting alert for,
/// and whether the phone was then giving alerts on time, and leaves that
/// alert alone. This is a saving, not a record. After a relaunch it is
/// empty and each alert is set once more, on purpose: the list of waiting
/// alerts is the adapter's own, and a phone that was told to stop the app
/// has dropped the alarms that are still on it. Setting an alert the
/// phone does hold replaces it in one step and cannot lose it. If the
/// phone would not take an alert at all, the keeper still wakes after the
/// end and gives that alert itself.
///
/// **A rest that ran out.** Its alert, once shown, is the one he is meant
/// to see, and is left alone. It goes when he starts that rest again,
/// puts the timer back, or finishes the workout.
///
/// **While the app is running it does not wait for the phone.** Until he
/// allows alerts on time (Android's "Alarms & reminders"), the phone may
/// give a scheduled alert late. So the keeper also wakes itself a moment
/// after the earliest stored end, and if the phone's alert for a rest that
/// is over is still waiting, it gives the alert there and then, in place
/// of the waiting one. The moment is the stored one; this is the same
/// clock, read again. When the app is not running, the phone's own alert
/// is all there is.
///
/// **An alert more than a minute late is no alert.** If the app finds a
/// rest over by more than [lateLimit] and its alert still waiting (the
/// phone was restarted, or the alarm is far behind), it takes the waiting
/// alert back and shows nothing: he is in the app, and the page says GO.
///
/// **Asking.** Only a [sync] that follows his starting a rest may ask,
/// and only if he was never asked before. That he was asked is stored
/// before the phone's prompt is shown, so whatever happens to the prompt
/// he is not asked a second time. Alerts on time are never asked for:
/// the page says that they may come late and offers the way to the
/// phone's setting ([openOnTimeSetting]), and that is all.
///
/// Plain Dart: it knows the capability interface, never the notification
/// package.
class RestAlertKeeper {
  RestAlertKeeper({
    required RestAlerts alerts,
    required WorkoutRepository workouts,
    required SettingsRepository settings,
    required String ownerId,
    required Clock clock,
    Duration Function()? clockAhead,
  }) : _alerts = alerts,
       _workouts = workouts,
       _settings = settings,
       _ownerId = ownerId,
       _clock = clock,
       _clockAhead = clockAhead ?? _notAhead;

  static Duration _notAhead() => Duration.zero;

  final RestAlerts _alerts;
  final WorkoutRepository _workouts;
  final SettingsRepository _settings;
  final String _ownerId;
  final Clock _clock;

  /// How far the app's clock is ahead of the phone's. Zero in the app as
  /// the phone starts it, so an alert is set for the stored instant
  /// itself. Only the emulator tests give the app a clock of its own,
  /// moved to a lifting day; the phone's alarm must then be set that much
  /// earlier, or it would ring days late.
  final Duration Function() _clockAhead;

  /// The syncs asked for so far, one after another: each reads the store
  /// and changes the phone's alerts as one step, so an older reading can
  /// never be applied after a newer one.
  Future<void> _turn = Future<void>.value();

  /// Wakes the keeper a moment after the earliest stored end.
  Timer? _wake;

  /// The stored end each waiting alert was set for by this keeper, and
  /// whether the phone was giving alerts on time then, while the phone
  /// still holds it.
  final Map<int, ({DateTime endsAtUtc, bool onTime})> _setFor =
      <int, ({DateTime endsAtUtc, bool onTime})>{};

  /// The alerts the phone would not take, with the stored end each was
  /// meant for. The keeper gives these itself when it wakes.
  final Map<int, DateTime> _missed = <int, DateTime>{};
  bool _disposed = false;

  /// How long after a stored end the keeper looks whether the phone has
  /// alerted. The phone works in whole seconds and, where its alarm is
  /// exact, is given this long to be first.
  static const Duration wakeAfter = Duration(seconds: 2);

  /// How long after a stored end the app still gives an alert the phone
  /// has not given. Past this, a waiting alert is taken back unseen.
  static const Duration lateLimit = Duration(minutes: 1);

  bool _off = false;
  final StreamController<bool> _offChanges = StreamController<bool>.broadcast();
  bool _late = false;
  final StreamController<bool> _lateChanges =
      StreamController<bool>.broadcast();

  /// Whether the page should say that rest alerts are off: the platform
  /// has them, he has been asked, and the phone does not allow them. The
  /// current value at once, then every change.
  ///
  /// False before he is asked: nothing is "off" that he was never offered.
  Stream<bool> watchOff() => Stream<bool>.multi((controller) {
    controller.add(_off);
    final changes = _offChanges.stream.listen(controller.add);
    controller.onCancel = changes.cancel;
  });

  /// Whether the page should say that rest alerts may come late: the
  /// phone allows them, and does not give them on time until he allows
  /// that too. The current value at once, then every change.
  Stream<bool> watchLate() => Stream<bool>.multi((controller) {
    controller.add(_late);
    final changes = _lateChanges.stream.listen(controller.add);
    controller.onCancel = changes.cancel;
  });

  /// He asked, on the page, for the phone's setting that lets alerts come
  /// on time. Opens it and, once he is back, sets the waiting alerts as
  /// the phone now allows. Never throws.
  Future<void> openOnTimeSetting() async {
    if (!_alerts.supported || _disposed) return;
    try {
      await _alerts.openOnTimeSetting();
    } on Object {
      // The setting did not open. Things stay as they are.
    }
    await sync();
  }

  /// Brings the phone's alerts in line with the store. Never throws: if
  /// the phone or the store cannot be reached, things stay as they are
  /// and the next call tries again.
  ///
  /// [mayAsk] is for the call that follows his starting a rest.
  Future<void> sync({bool mayAsk = false}) {
    if (!_alerts.supported || _disposed) return Future<void>.value();
    final done = _turn
        .then((_) => _sync(mayAsk: mayAsk))
        .then<void>((_) {}, onError: (Object _) {});
    _turn = done;
    return done;
  }

  /// Completes once every [sync] asked for so far is done.
  Future<void> settled() => _turn;

  /// Stops the keeper waking itself. The phone's alerts stay as they are.
  void dispose() {
    _disposed = true;
    _wake?.cancel();
    _wake = null;
    unawaited(_offChanges.close());
    unawaited(_lateChanges.close());
  }

  Future<void> _sync({required bool mayAsk}) async {
    var allowed = await _alerts.allowed();
    var asked = true;
    var restPromptAccepted = false;
    if (!allowed) {
      asked = await _settings.restAlertAsked();
      if (!asked && mayAsk) {
        await _settings.markRestAlertAsked();
        asked = true;
        allowed = await _alerts.ask();
        restPromptAccepted = allowed;
      }
    }
    if (restPromptAccepted) {
      try {
        if (!await _settings.restAlertAllowedAfterStart()) {
          await _settings.markRestAlertAllowedAfterStart();
        }
      } on Object {
        // The rest alert itself can still be scheduled.
      }
    }
    _setOff(!allowed && asked);
    final onTime = allowed && await _alerts.onTime();
    _setLate(allowed && !onTime);

    // Read after the prompt, which can stay open for as long as he likes.
    final ends = await _workouts.restEnds(_ownerId);
    final now = _clock.now().toUtc();
    final ahead = _clockAhead();
    final endOf = <int, DateTime>{};
    final due = <int, DateTime>{};
    final over = <int, DateTime>{};
    DateTime? next;
    for (final MapEntry(key: exerciseId, value: endsAtUtc) in ends.entries) {
      final id = restAlertId(exerciseId);
      endOf[id] = endsAtUtc;
      if (endsAtUtc.isAfter(now)) {
        due[id] = endsAtUtc;
        if (next == null || endsAtUtc.isBefore(next)) next = endsAtUtc;
      } else {
        over[id] = endsAtUtc;
      }
    }

    final waiting = Map<int, DateTime?>.of(await _alerts.waiting());
    // Read after [waiting]: an alert the phone gives between the two
    // readings is then seen as shown.
    final shown = await _alerts.shown();
    final given = <int>{};
    // On the screen, and not for a rest the store holds as it is now: the
    // alert of an earlier rest of the exercise, or of a rest that was put
    // back or finished.
    for (final alert in shown) {
      final end = endOf[alert.id];
      if (allowed && end != null && _same(alert.endsAtUtc, end)) {
        given.add(alert.id);
        continue;
      }
      await _alerts.clear(alert);
      // The alert waiting under that number may have gone with it.
      waiting.remove(alert.id);
    }
    // Waiting, and not for a rest the store holds as it is now.
    for (final MapEntry(key: id, value: end) in waiting.entries.toList()) {
      final stored = endOf[id];
      if (allowed && stored != null && _same(end, stored)) continue;
      await _alerts.takeBack(id);
      waiting.remove(id);
    }
    _setFor.removeWhere(
      (id, set) => !allowed || !_same(waiting[id], set.endsAtUtc),
    );
    _missed.removeWhere((id, _) => !allowed || !endOf.containsKey(id));
    _wake?.cancel();
    _wake = null;
    if (!allowed || _disposed) return;
    // The wake-up first: if the phone cannot be reached below, the keeper
    // still looks again after the end.
    if (next != null) {
      _wake = Timer(next.difference(now) + wakeAfter, () => sync());
    }

    for (final MapEntry(key: id, value: endsAtUtc) in due.entries) {
      // The phone has given this rest's alert already: it went off while
      // the keeper was reading. There is nothing left to set.
      if (given.contains(id)) {
        _setFor.remove(id);
        _missed.remove(id);
        continue;
      }
      // This keeper set this alert for this end, the phone still holds
      // it, and nothing about how the phone gives it has changed.
      final set = _setFor[id];
      if (set != null &&
          _same(set.endsAtUtc, endsAtUtc) &&
          set.onTime == onTime) {
        continue;
      }
      try {
        await _alerts.schedule(
          id,
          endsAtUtc: endsAtUtc,
          atUtc: endsAtUtc.subtract(ahead),
        );
        _setFor[id] = (endsAtUtc: endsAtUtc, onTime: onTime);
        _missed.remove(id);
      } on Object {
        // The phone took no new alert. The others are still set; one it
        // already held for this end still waits; and the keeper gives
        // this alert itself when it wakes, unless the phone has by then.
        _setFor.remove(id);
        _missed[id] = endsAtUtc;
      }
    }
    // Over, and the phone has not alerted: the app is running, so he is
    // alerted now and the waiting alert is taken back. Unless it is too
    // late to be of use: then the waiting alert goes and nothing is shown.
    // An alert the phone has shown is not given again; if the phone gives
    // it while this is on its way, the second is the same alert and is not
    // heard.
    for (final MapEntry(key: id, value: endedAtUtc) in over.entries) {
      if (given.contains(id)) {
        _missed.remove(id);
        continue;
      }
      final stillWaiting = waiting.containsKey(id);
      if (!stillWaiting && _missed[id] != endedAtUtc) continue;
      if (now.difference(endedAtUtc) <= lateLimit) {
        await _alerts.show(id, endsAtUtc: endedAtUtc);
      } else if (stillWaiting) {
        await _alerts.takeBack(id);
      }
      _missed.remove(id);
    }
  }

  static bool _same(DateTime? held, DateTime stored) =>
      held != null && held.isAtSameMomentAs(stored);

  void _setOff(bool off) {
    if (off == _off || _disposed) return;
    _off = off;
    _offChanges.add(off);
  }

  void _setLate(bool late) {
    if (late == _late || _disposed) return;
    _late = late;
    _lateChanges.add(late);
  }
}

/// How far the app's clock is ahead of the phone's: see
/// [RestAlertKeeper]. Nothing, unless `startApp` was given a clock.
final restAlertClockAheadProvider = Provider<Duration Function()>(
  (ref) =>
      () => Duration.zero,
);

/// The one [RestAlertKeeper] of the store in use. It outlives every
/// workout page: an alert is put right when the app starts, too.
final restAlertKeeperProvider = Provider<RestAlertKeeper>((ref) {
  final store = ref.watch(localStoreProvider);
  final keeper = RestAlertKeeper(
    alerts: ref.watch(restAlertsProvider),
    workouts: store.workouts,
    settings: store.settings,
    ownerId: store.ownerId,
    clock: ref.watch(clockProvider),
    clockAhead: ref.watch(restAlertClockAheadProvider),
  );
  ref.onDispose(keeper.dispose);
  return keeper;
});

/// True while the workout page should say that rest alerts are off.
final restAlertsOffProvider = StreamProvider<bool>(
  (ref) => ref.watch(restAlertKeeperProvider).watchOff(),
);

/// True while the workout page should say that rest alerts may come late.
final restAlertsLateProvider = StreamProvider<bool>(
  (ref) => ref.watch(restAlertKeeperProvider).watchLate(),
);
