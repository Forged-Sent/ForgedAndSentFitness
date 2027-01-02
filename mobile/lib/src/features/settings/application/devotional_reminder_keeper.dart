import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../alerts/devotional_reminders.dart';
import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../workout/application/rest_alert_keeper.dart'
    show restAlertClockAheadProvider;
import '../data/settings_repository.dart';
import '../domain/devotional_reminder.dart';

/// The moment at which his phone reads [hour]:[minute] on [day].
typedef PhoneTime = DateTime Function(LocalDate day, int hour, int minute);

/// By the phone's own time zone and its clock changes. An hour the clocks
/// skip that day is the hour after it.
DateTime phoneTime(LocalDate day, int hour, int minute) =>
    DateTime(day.year, day.month, day.day, hour, minute).toUtc();

/// What became of turning the reminder on, off, or to another time.
enum ReminderChange {
  done,

  /// He has not allowed the app to notify him. Nothing was changed.
  refused,

  /// It could not be stored. Nothing was changed.
  notSaved,

  /// The phone could not say whether it may notify him. Nothing was changed,
  /// and he can try again.
  statusUnknown,
}

/// How the reminder stands on the phone, where that is not as he set it.
enum ReminderTrouble {
  none,

  /// It is on, and the phone does not show this app's notifications.
  notAllowed,

  /// The stored reminder or its delivery history could not be read.
  settingsUnreadable,

  /// The phone could not confirm permission or exact alarm support.
  statusUnknown,

  /// The phone did not take a reminder, or did not take one back.
  phoneFailed,
}

// Device alarm IDs are shared by all stores. A new keeper takes its turn
// after any device call the previous keeper has already started.
class _ReminderQueue {
  Future<void> tail = Future<void>.value();
}

final _reminderQueueProvider = Provider<_ReminderQueue>(
  (ref) => _ReminderQueue(),
);

/// Keeps the reminders the phone holds in line with the stored setting.
///
/// The phone is given one reminder for each of the next [days] days, each at
/// the moment his clock will show the time he set. They are worked out from
/// his calendar, not as "every 24 hours", so a clock change does not move
/// them. They are set again whenever the app is opened: that is when he may
/// be in another time zone, and when the row of days is made full again.
///
/// The number of a reminder is its day's, counted round in one more than
/// [days]: so today and the [days] after it each have their own, and a
/// reminder of today that the phone is late with is not replaced by the last
/// one of the row. The numbers are negative, and a rest alert's never is.
class DevotionalReminderKeeper {
  DevotionalReminderKeeper({
    required DevotionalReminders reminders,
    required SettingsRepository settings,
    required Clock clock,
    PhoneTime timeOn = phoneTime,
    Duration Function()? clockAhead,
  }) : _reminders = reminders,
       _settings = settings,
       _clock = clock,
       _timeOn = timeOn,
       _clockAhead = clockAhead ?? (() => Duration.zero);

  /// iOS holds 64 waiting notifications for an app; the rest timers need a
  /// few of them.
  static const int days = 30;

  /// How long a due reminder stays evidence of its day. Flying west can put
  /// the local date up to two days back; after this long it cannot matter.
  static const Duration _evidenceFor = Duration(days: 3);

  final DevotionalReminders _reminders;
  final SettingsRepository _settings;
  final Clock _clock;
  final PhoneTime _timeOn;

  /// Zero but in an emulator test that moves the app's clock.
  final Duration Function() _clockAhead;

  /// Everything asked for so far, one after another, so an older setting is
  /// never applied after a newer one.
  _ReminderQueue _queue = _ReminderQueue();

  /// What this keeper has given the phone. Empty after a start, on purpose:
  /// a phone that was restarted has dropped what its list still names.
  final Map<int, DateTime> _given = <int, DateTime>{};

  /// Whether those were given while the phone could be exact.
  bool? _givenOnTime;

  bool _disposed = false;
  ReminderTrouble _trouble = ReminderTrouble.none;
  final StreamController<ReminderTrouble> _troubles =
      StreamController<ReminderTrouble>.broadcast();

  bool get supported => _reminders.supported;

  /// See [DevotionalReminders.outlivesRestart].
  bool get outlivesRestart => _reminders.outlivesRestart;

  static int numberOf(LocalDate day) =>
      -1 -
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay %
          (days + 1);

  /// How it stands now, then every change.
  Stream<ReminderTrouble> watchTrouble() =>
      Stream<ReminderTrouble>.multi((controller) {
        controller.add(_trouble);
        final changes = _troubles.stream.listen(controller.add);
        controller.onCancel = changes.cancel;
      });

  /// Stores [reminder] and brings the phone in line. Turning it on asks him
  /// to allow notifications, unless he has; if he will not, it stays off.
  /// Another time for one that is on asks him nothing.
  ///
  /// One change after another: the phone's prompt can stay open for as long
  /// as he likes, and a change made since must not be undone by it.
  Future<ReminderChange> change(DevotionalReminder reminder) {
    final done = _changes.then((_) => _change(reminder));
    _changes = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Future<void> _changes = Future<void>.value();

  Future<ReminderChange> _change(DevotionalReminder reminder) async {
    if (_disposed) return ReminderChange.notSaved;
    try {
      final before = await _settings.devotionalReminder();
      if (_disposed) return ReminderChange.notSaved;
      if (reminder.on && !before.on) {
        final may = await _mayRemind();
        if (may != ReminderChange.done) return may;
      }
    } on Object {
      return ReminderChange.notSaved;
    }
    // In one turn with what the phone is given: a sync of the setting before
    // this one is over by then, and leaves nothing behind it.
    var stored = false;
    await _inTurn(() async {
      try {
        await _settings.setDevotionalReminder(reminder);
      } on Object {
        // The phone was not called, so this is not its failure.
        return;
      }
      stored = true;
      await _sync();
    });
    return stored ? ReminderChange.done : ReminderChange.notSaved;
  }

  /// [ReminderChange.done] if the phone shows these reminders, after he was
  /// asked if it has to ask him. Otherwise why it stays off.
  Future<ReminderChange> _mayRemind() async {
    try {
      if (await _reminders.allowed()) return ReminderChange.done;
      if (_disposed) return ReminderChange.notSaved;
      if (await _reminders.ask()) {
        if (_disposed) return ReminderChange.notSaved;
        // The app's notifications are on. This kind may still be turned off
        // by itself.
        return await _reminders.allowed()
            ? ReminderChange.done
            : ReminderChange.refused;
      }
    } on Object {
      return ReminderChange.statusUnknown;
    }
    // The phone has one permission for this and the rest timer's alert. The
    // rest timer asks for it by itself, once: not after his "no" here.
    await _settings.markRestAlertAsked();
    return ReminderChange.refused;
  }

  /// Brings the phone in line with the store. Never throws and never asks
  /// him anything.
  Future<void> sync() => _inTurn(_sync);

  Future<void> _inTurn(Future<void> Function() work) {
    if (!supported || _disposed) return Future<void>.value();
    return _queue.tail = _queue.tail
        .then((_) async {
          if (!_disposed) await work();
        })
        .then<void>(
          (_) {},
          onError: (Object _) => _say(ReminderTrouble.phoneFailed),
        );
  }

  void dispose() {
    _disposed = true;
    unawaited(_troubles.close());
  }

  Future<void> _sync() async {
    if (_disposed) return;
    final DevotionalReminder reminder;
    final Map<LocalDate, DateTime> before;
    final Set<LocalDate> observed;
    try {
      reminder = await _settings.devotionalReminder();
      if (_disposed) return;
      before = reminder.on ? await _settings.remindersGiven() : const {};
      if (_disposed) return;
      observed = reminder.on
          ? await _settings.observedReminderDays()
          : const {};
    } on Object {
      _say(ReminderTrouble.settingsUnreadable);
      return;
    }
    if (_disposed) return;
    final waiting = await _reminders.waiting();
    if (_disposed) return;
    if (!reminder.on) {
      _given.clear();
      final back = await _takeBack(waiting.keys);
      _say(back ? ReminderTrouble.none : ReminderTrouble.phoneFailed);
      return;
    }
    var failed = false;
    var statusUnknown = false;
    // A phone that does not answer one of these is still given the reminders.
    Future<T> ask<T>(Future<T> Function() question, T otherwise) async {
      try {
        return await question();
      } on Object {
        statusUnknown = true;
        return otherwise;
      }
    }

    final allowed = await ask<bool?>(_reminders.allowed, null);
    // An alarm the phone may give late is set again once it can be exact.
    // After no answer some may have been given inexactly, so the next answer
    // sets them all again.
    final onTime = await ask<bool?>(_reminders.onTime, null);
    if (onTime != null && onTime != _givenOnTime) _given.clear();
    _givenOnTime = onTime;

    final now = _clock.now();
    final ahead = _clockAhead();
    final today = LocalDate.of(now);
    final todays = before[today];

    // A day's number comes round again after a month, so one that waits for a
    // moment far from this one is another day's.
    bool stillWaits(LocalDate day, DateTime at) {
      final id = numberOf(day);
      if (!waiting.containsKey(id)) return false;
      final moment = waiting[id];
      return moment == null ||
          moment.difference(at.subtract(ahead)).abs() <
              const Duration(days: 15);
    }

    // Due by now and no longer waiting, whichever day it was saved for. One
    // still to come by this clock is never taken as given.
    final recent = now.toUtc().subtract(_evidenceFor);
    final gone = <LocalDate, DateTime>{
      for (final MapEntry(key: day, value: at) in before.entries)
        if (!at.isAfter(now.toUtc()) &&
            at.isAfter(recent) &&
            !stillWaits(day, at))
          day: at,
    };
    final oldest = today.addDays(-_evidenceFor.inDays);
    final observedDays = <LocalDate>{
      for (final day in observed)
        if (day.iso.compareTo(oldest.iso) >= 0) day,
      if (allowed == true) ...gone.keys,
    };
    // A failed permission read leaves past instants pending judgment. Hold
    // those dates back from scheduling so their evidence survives the retry.
    final kept = <LocalDate, DateTime>{
      for (final MapEntry(key: day, value: at) in gone.entries)
        if (allowed == null || observedDays.contains(day)) day: at,
    };
    final reminded = observedDays.contains(today);
    final skip = {...observedDays, ...kept.keys};
    // Verify the pending alarm against the saved schedule for this setting,
    // not a moment recalculated in the destination zone. Keep it only if
    // that original moment still falls on today's local calendar date.
    final late =
        !reminded &&
        todays != null &&
        waiting[numberOf(today)] == todays.subtract(ahead) &&
        !todays.isBefore(_timeOn(today, 0, 0)) &&
        todays.isBefore(_timeOn(today.addDays(1), 0, 0)) &&
        (skip.contains(today) ||
            !_timeOn(
              today,
              reminder.hour,
              reminder.minute,
            ).isAfter(now.toUtc()));
    final row = _row(reminder, now, skipDays: skip, late: late);

    final taken = <LocalDate, DateTime>{};
    for (final (:day, :at) in row) {
      if (_disposed) return;
      final id = numberOf(day);
      final phoneAt = at.subtract(ahead);
      // Given since the app was started, and still in the phone's list. The
      // list alone does not say so: a restarted phone's names what it has
      // dropped.
      if (_given[id] != at || waiting[id] != phoneAt) {
        try {
          await _reminders.schedule(id, atUtc: phoneAt, exact: onTime ?? false);
          _given[id] = at;
        } on Object {
          _given.remove(id);
          failed = true;
          // One that waits under this number is for a moment he no longer
          // wants, unless it is this very one. That one stays in the saved
          // schedule, and is tried again because it is not in [_given].
          if (waiting.containsKey(id)) {
            if (waiting[id] == phoneAt) {
              taken[day] = at;
            } else {
              await _takeBack(<int>[id]);
            }
          }
          continue;
        }
      }
      taken[day] = at;
    }

    // Everything else that waits is of an earlier row. Only today's own, due
    // already and not given yet, is left to come: the phone may be late.
    final wanted = <int>{for (final (:day, at: _) in row) numberOf(day)};
    final stale = <int>[
      for (final id in waiting.keys)
        if (!wanted.contains(id) && !(late && id == numberOf(today))) id,
    ];
    if (!await _takeBack(stale)) failed = true;
    if (_disposed) return;

    try {
      if (observedDays.length != observed.length ||
          !observedDays.containsAll(observed)) {
        await _settings.setObservedReminderDays(observedDays);
      }
      if (_disposed) return;
      await _settings.setRemindersGiven(<LocalDate, DateTime>{
        ...kept,
        if (todays != null && (reminded || late)) today: todays,
        ...taken,
      });
    } on Object {
      // Only a day on which he travels west can then have two.
    }
    // They are set even while the phone shows none: if he allows them in the
    // phone's settings they come, without the app being opened first.
    _say(
      allowed == false
          ? ReminderTrouble.notAllowed
          : failed
          ? ReminderTrouble.phoneFailed
          : statusUnknown
          ? ReminderTrouble.statusUnknown
          : ReminderTrouble.none,
    );
  }

  /// A date already delivered across the date line can leave a gap.
  /// Fill that gap only if the extra day has an unused alarm number.
  List<({LocalDate day, DateTime at})> _row(
    DevotionalReminder reminder,
    DateTime now, {
    required Set<LocalDate> skipDays,
    required bool late,
  }) {
    final row = <({LocalDate day, DateTime at})>[];
    final today = LocalDate.of(now);
    final reserved = <int>{if (late) numberOf(today)};
    for (var n = 0; row.length < days && n <= days + 1; n++) {
      final day = today.addDays(n);
      final at = _timeOn(day, reminder.hour, reminder.minute);
      if (!at.isAfter(now.toUtc()) || skipDays.contains(day)) continue;
      if (!reserved.add(numberOf(day))) continue;
      row.add((day: day, at: at));
    }
    return row;
  }

  /// Takes back each of [ids], also when one before it could not be, and
  /// answers whether all were. One that could not is still in the phone's
  /// list, so the next [sync] tries it again.
  Future<bool> _takeBack(Iterable<int> ids) async {
    var all = true;
    for (final id in ids.toList()) {
      if (_disposed) break;
      try {
        await _reminders.takeBack(id);
        _given.remove(id);
      } on Object {
        all = false;
      }
    }
    return all;
  }

  void _say(ReminderTrouble trouble) {
    if (trouble == _trouble || _disposed) return;
    _trouble = trouble;
    _troubles.add(trouble);
  }
}

/// Tests give another, to stand in another time zone.
final phoneTimeProvider = Provider<PhoneTime>((ref) => phoneTime);

final devotionalReminderKeeperProvider = Provider<DevotionalReminderKeeper>((
  ref,
) {
  final keeper = DevotionalReminderKeeper(
    reminders: ref.watch(devotionalRemindersProvider),
    settings: ref.watch(localStoreProvider).settings,
    clock: ref.watch(clockProvider),
    timeOn: ref.watch(phoneTimeProvider),
    clockAhead: ref.watch(restAlertClockAheadProvider),
  ).._queue = ref.read(_reminderQueueProvider);
  ref.onDispose(keeper.dispose);
  return keeper;
});

/// The setting as the store has it.
final devotionalReminderProvider = StreamProvider<DevotionalReminder>(
  (ref) => ref.watch(localStoreProvider).settings.watchDevotionalReminder(),
);

final reminderTroubleProvider = StreamProvider<ReminderTrouble>(
  (ref) => ref.watch(devotionalReminderKeeperProvider).watchTrouble(),
);
