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
}

/// How the reminder stands on the phone, where that is not as he set it.
enum ReminderTrouble {
  none,

  /// It is on, and the phone does not show this app's notifications.
  notAllowed,

  /// The phone did not take a reminder, or did not take one back.
  phoneFailed,
}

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

  final DevotionalReminders _reminders;
  final SettingsRepository _settings;
  final Clock _clock;
  final PhoneTime _timeOn;

  /// Zero but in an emulator test that moves the app's clock.
  final Duration Function() _clockAhead;

  /// Everything asked for so far, one after another, so an older setting is
  /// never applied after a newer one.
  Future<void> _turn = Future<void>.value();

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
    final DevotionalReminder before;
    try {
      before = await _settings.devotionalReminder();
    } on Object {
      return ReminderChange.notSaved;
    }
    if (reminder.on && !before.on) {
      try {
        if (!await _reminders.allowed()) {
          // The phone has one permission for this and the rest timer's
          // alert. The rest timer asks for it by itself, once: not again
          // after he has answered here.
          await _settings.markRestAlertAsked();
          if (!await _reminders.ask()) return ReminderChange.refused;
        }
      } on Object {
        return ReminderChange.refused;
      }
    }
    try {
      await _settings.setDevotionalReminder(reminder);
    } on Object {
      return ReminderChange.notSaved;
    }
    await sync();
    return ReminderChange.done;
  }

  /// Brings the phone in line with the store. Never throws and never asks
  /// him anything.
  Future<void> sync() {
    if (!supported || _disposed) return Future<void>.value();
    return _turn = _turn
        .then((_) => _sync())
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
    final reminder = await _settings.devotionalReminder();
    final waiting = await _reminders.waiting();
    if (!reminder.on) {
      _given.clear();
      final back = await _takeBack(waiting.keys);
      _say(back ? ReminderTrouble.none : ReminderTrouble.phoneFailed);
      return;
    }
    // An alarm the phone may give late is set again once it can be exact.
    final onTime = await _reminders.onTime();
    if (onTime != _givenOnTime) _given.clear();
    _givenOnTime = onTime;

    final now = _clock.now();
    final ahead = _clockAhead();
    final today = LocalDate.of(now);
    final row = await _row(reminder, now, waiting, ahead);
    var failed = false;
    LocalDate? through;
    var unbroken = true;
    for (final (:day, :at) in row) {
      final id = numberOf(day);
      if (_given[id] != at) {
        try {
          await _reminders.schedule(id, atUtc: at.subtract(ahead));
          _given[id] = at;
        } on Object {
          _given.remove(id);
          failed = true;
          unbroken = false;
          // One that waits under this number is for a moment he no longer
          // wants, unless it is this very one.
          if (waiting.containsKey(id) && waiting[id] != at.subtract(ahead)) {
            await _takeBack(<int>[id]);
          }
          continue;
        }
      }
      if (unbroken) through = day;
    }

    // Everything else that waits is of an earlier row. Only today's own, due
    // already and not given yet, is left to come: the phone may be late.
    final wanted = <int>{for (final (:day, at: _) in row) numberOf(day)};
    final due = _timeOn(today, reminder.hour, reminder.minute).subtract(ahead);
    final stale = <int>[
      for (final MapEntry(key: id, value: at) in waiting.entries)
        if (!wanted.contains(id) && !(id == numberOf(today) && at == due)) id,
    ];
    if (!await _takeBack(stale)) failed = true;

    if (through != null) {
      try {
        await _settings.setRemindedThrough(through);
      } on Object {
        // Only a day on which he travels west can then have two.
      }
    }
    // They are set even while the phone shows none: if he allows them in the
    // phone's settings they come, without the app being opened first.
    final allowed = await _reminders.allowed();
    _say(
      !allowed
          ? ReminderTrouble.notAllowed
          : failed
          ? ReminderTrouble.phoneFailed
          : ReminderTrouble.none,
    );
  }

  /// The next [days] days on which he is to be reminded, each with its
  /// moment. Today is one of them if its moment is still to come and the
  /// phone has not reminded him today: a day that was given to it, as the
  /// reminder is set now, and no longer waits there. So a man who travels
  /// west after his reminder is not reminded twice on one day. A time he has
  /// set since is new: it comes today too.
  Future<List<({LocalDate day, DateTime at})>> _row(
    DevotionalReminder reminder,
    DateTime now,
    Map<int, DateTime?> waiting,
    Duration ahead,
  ) async {
    final today = LocalDate.of(now);
    final through = await _settings.remindedThrough();
    final reminded =
        through != null &&
        today.compareTo(through) <= 0 &&
        !waiting.containsKey(numberOf(today));
    final row = <({LocalDate day, DateTime at})>[];
    for (var n = 0; row.length < days; n++) {
      final day = LocalDate.of(DateTime(now.year, now.month, now.day + n));
      final at = _timeOn(day, reminder.hour, reminder.minute);
      if (!at.isAfter(now.toUtc()) || (n == 0 && reminded)) continue;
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
  );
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
