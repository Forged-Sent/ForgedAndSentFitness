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
    try {
      final before = await _settings.devotionalReminder();
      if (reminder.on && !before.on && !await _mayRemind()) {
        return ReminderChange.refused;
      }
    } on Object {
      return ReminderChange.notSaved;
    }
    // In one turn with what the phone is given: a sync of the setting before
    // this one is over by then, and leaves nothing behind it.
    var stored = false;
    await _inTurn(() async {
      await _settings.setDevotionalReminder(reminder);
      stored = true;
      await _sync();
    });
    return stored ? ReminderChange.done : ReminderChange.notSaved;
  }

  /// Whether the phone shows these reminders, after he was asked if it has to
  /// ask him.
  Future<bool> _mayRemind() async {
    try {
      if (await _reminders.allowed()) return true;
      if (await _reminders.ask()) {
        // The app's notifications are on. This kind may still be turned off
        // by itself.
        return await _reminders.allowed();
      }
    } on Object {
      return false;
    }
    // The phone has one permission for this and the rest timer's alert. The
    // rest timer asks for it by itself, once: not after his "no" here.
    await _settings.markRestAlertAsked();
    return false;
  }

  /// Brings the phone in line with the store. Never throws and never asks
  /// him anything.
  Future<void> sync() => _inTurn(_sync);

  Future<void> _inTurn(Future<void> Function() work) {
    if (!supported || _disposed) return Future<void>.value();
    return _turn = _turn
        .then((_) => work())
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
    var failed = false;
    // A phone that does not answer one of these is still given the reminders.
    Future<T> ask<T>(Future<T> Function() question, T otherwise) async {
      try {
        return await question();
      } on Object {
        failed = true;
        return otherwise;
      }
    }

    final allowed = await ask<bool?>(_reminders.allowed, null);
    // An alarm the phone may give late is set again once it can be exact.
    final onTime = await ask(_reminders.onTime, _givenOnTime ?? false);
    if (onTime != _givenOnTime) _given.clear();
    _givenOnTime = onTime;

    final now = _clock.now();
    final ahead = _clockAhead();
    final today = LocalDate.of(now);
    final before = await _settings.remindersGiven();
    // A past schedule that no longer waits is evidence only when allowed.
    // Remember that observation separately from pending schedules so turning
    // off the channel later cannot erase it.
    final todays = before[today];
    final observed = await _settings.observedReminderDay();
    final justReminded =
        allowed == true &&
        todays != null &&
        !todays.isAfter(now.toUtc()) &&
        !waiting.containsKey(numberOf(today));
    final reminded = observed == today || justReminded;
    final row = _row(
      reminder,
      now,
      observedDay: justReminded ? today : observed,
    );

    final taken = <LocalDate, DateTime>{};
    for (final (:day, :at) in row) {
      final id = numberOf(day);
      final phoneAt = at.subtract(ahead);
      // Given since the app was started, and still in the phone's list. The
      // list alone does not say so: a restarted phone's names what it has
      // dropped.
      if (_given[id] != at || waiting[id] != phoneAt) {
        try {
          await _reminders.schedule(id, atUtc: phoneAt);
          _given[id] = at;
        } on Object {
          _given.remove(id);
          failed = true;
          // One that waits under this number is for a moment he no longer
          // wants, unless it is this very one.
          if (waiting.containsKey(id) && waiting[id] != phoneAt) {
            await _takeBack(<int>[id]);
          }
          continue;
        }
      }
      taken[day] = at;
    }

    // Everything else that waits is of an earlier row. Only today's own, due
    // already and not given yet, is left to come: the phone may be late.
    final wanted = <int>{for (final (:day, at: _) in row) numberOf(day)};
    // Verify the pending alarm against the saved schedule for this setting,
    // not a moment recalculated in the destination zone. Keep it only if
    // that original moment still falls on today's local calendar date.
    final late =
        !reminded &&
        todays != null &&
        waiting[numberOf(today)] == todays.subtract(ahead) &&
        !todays.isBefore(_timeOn(today, 0, 0)) &&
        todays.isBefore(_timeOn(today.addDays(1), 0, 0)) &&
        !row.any(_isOn(today));
    final stale = <int>[
      for (final id in waiting.keys)
        if (!wanted.contains(id) && !(late && id == numberOf(today))) id,
    ];
    if (!await _takeBack(stale)) failed = true;

    try {
      if (justReminded && observed != today) {
        await _settings.setObservedReminderDay(today);
      }
      await _settings.setRemindersGiven(<LocalDate, DateTime>{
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
          : ReminderTrouble.none,
    );
  }

  static bool Function(({LocalDate day, DateTime at})) _isOn(LocalDate day) =>
      (one) => one.day == day;

  /// The next [days] reminders. Skip the observed calendar day even if
  /// moving west put it ahead of the current date.
  List<({LocalDate day, DateTime at})> _row(
    DevotionalReminder reminder,
    DateTime now, {
    required LocalDate? observedDay,
  }) {
    final row = <({LocalDate day, DateTime at})>[];
    for (var n = 0; row.length < days; n++) {
      final day = LocalDate.of(now).addDays(n);
      final at = _timeOn(day, reminder.hour, reminder.minute);
      if (!at.isAfter(now.toUtc()) || day == observedDay) continue;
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
