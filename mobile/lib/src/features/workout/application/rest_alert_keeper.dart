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
/// **An alert the phone already holds for the same end is left alone.**
/// While it runs, the keeper remembers which stored end it set each
/// waiting alert for, and does not set it a second time: a call to the
/// phone that fails then cannot lose an alarm that was good. This is a
/// saving, not a record; after a relaunch it is empty and each alert is
/// set once more. If the phone would not take an alert at all, the keeper
/// still wakes after the end and gives that alert itself.
///
/// **A rest that ran out.** Its alert, once shown, is the one he is meant
/// to see, and is left alone. It goes when he starts that rest again,
/// puts the timer back, or finishes the workout.
///
/// **While the app is running it does not wait for the phone.** Without a
/// permission to set exact alarms, which this app does not ask for,
/// Android may give a scheduled alert late. So the keeper also wakes
/// itself a moment after the earliest stored end, and if the phone's
/// alert for a rest that is over is still waiting, it gives the alert
/// there and then, in place of the waiting one: once, never twice. The
/// moment is the stored one; this is the same clock, read again. When the
/// app is not running, the phone's own alert is all there is.
///
/// **An alert more than a minute late is no alert.** If the app finds a
/// rest over by more than [lateLimit] and its alert still waiting (the
/// phone was restarted, or the alarm is far behind), it takes the waiting
/// alert back and shows nothing: he is in the app, and the page says GO.
///
/// **Asking.** Only a [sync] that follows his starting a rest may ask,
/// and only if he was never asked before. That he was asked is stored
/// before the phone's prompt is shown, so whatever happens to the prompt
/// he is not asked a second time.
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

  /// The stored end each waiting alert was set for by this keeper, while
  /// the phone still holds it.
  final Map<int, DateTime> _setFor = <int, DateTime>{};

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
  }

  Future<void> _sync({required bool mayAsk}) async {
    var allowed = await _alerts.allowed();
    var asked = true;
    if (!allowed) {
      asked = await _settings.restAlertAsked();
      if (!asked && mayAsk) {
        await _settings.markRestAlertAsked();
        asked = true;
        allowed = await _alerts.ask();
      }
    }
    _setOff(!allowed && asked);

    // Read after the prompt, which can stay open for as long as he likes.
    final ends = await _workouts.restEnds(_ownerId);
    final now = _clock.now().toUtc();
    final ahead = _clockAhead();
    final keep = <int>{};
    final due = <int, DateTime>{};
    final over = <int, DateTime>{};
    DateTime? next;
    for (final MapEntry(key: exerciseId, value: endsAtUtc) in ends.entries) {
      final id = restAlertId(exerciseId);
      keep.add(id);
      if (endsAtUtc.isAfter(now)) {
        due[id] = endsAtUtc;
        if (next == null || endsAtUtc.isBefore(next)) next = endsAtUtc;
      } else {
        over[id] = endsAtUtc;
      }
    }

    final waiting = await _alerts.waiting();
    // Read after [waiting]: an alert the phone gives between the two
    // readings is then seen as shown, and is not given a second time.
    final shown = await _alerts.shown();
    for (final id in <int>{...waiting, ...shown}) {
      if (!allowed || !keep.contains(id)) await _alerts.cancel(id);
    }
    _setFor.removeWhere(
      (id, _) => !allowed || !keep.contains(id) || !waiting.contains(id),
    );
    _missed.removeWhere((id, _) => !allowed || !keep.contains(id));
    _wake?.cancel();
    _wake = null;
    if (!allowed || _disposed) return;
    // The wake-up first: if the phone cannot be reached below, the keeper
    // still looks again after the end.
    if (next != null) {
      _wake = Timer(next.difference(now) + wakeAfter, () => sync());
    }

    for (final MapEntry(key: id, value: endsAtUtc) in due.entries) {
      // The phone holds this alert for this end already.
      if (_setFor[id] == endsAtUtc) continue;
      try {
        await _alerts.schedule(id, endsAtUtc.subtract(ahead));
        _setFor[id] = endsAtUtc;
        _missed.remove(id);
      } on Object {
        // The phone took no alert. The others are still set, and this one
        // is given by the keeper when it wakes.
        _setFor.remove(id);
        _missed[id] = endsAtUtc;
      }
    }
    // Over, and the phone has not alerted: the app is running, so he is
    // alerted now and the waiting alert is taken back. Unless it is too
    // late to be of use: then the waiting alert goes and nothing is shown.
    // An alert the phone has shown is never given again.
    for (final MapEntry(key: id, value: endedAtUtc) in over.entries) {
      if (shown.contains(id)) {
        _missed.remove(id);
        continue;
      }
      final stillWaiting = waiting.contains(id);
      if (!stillWaiting && _missed[id] != endedAtUtc) continue;
      if (now.difference(endedAtUtc) <= lateLimit) {
        await _alerts.show(id);
      } else if (stillWaiting) {
        await _alerts.cancel(id);
      }
      _missed.remove(id);
    }
  }

  void _setOff(bool off) {
    if (off == _off || _disposed) return;
    _off = off;
    _offChanges.add(off);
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
