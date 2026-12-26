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
/// The number of a reminder is its day's, counted round in [days]: so each
/// day has its own, and setting them all again replaces every one that was
/// there. The numbers are negative, and a rest alert's never is.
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
          days;

  /// How it stands now, then every change.
  Stream<ReminderTrouble> watchTrouble() =>
      Stream<ReminderTrouble>.multi((controller) {
        controller.add(_trouble);
        final changes = _troubles.stream.listen(controller.add);
        controller.onCancel = changes.cancel;
      });

  /// Stores [reminder] and brings the phone in line. Turning it on asks him
  /// to allow notifications, unless he has; if he will not, it stays off.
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
    if (reminder.on) {
      try {
        if (!await _reminders.allowed() && !await _reminders.ask()) {
          return ReminderChange.refused;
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
    if (!reminder.on) {
      _given.clear();
      for (final id in await _reminders.waiting()) {
        await _reminders.takeBack(id);
      }
      _say(ReminderTrouble.none);
      return;
    }
    final now = _clock.now();
    final ahead = _clockAhead();
    var failed = false;
    // Today's moment may be over: then the row ends a day later.
    var left = days;
    for (var n = 0; left > 0; n++) {
      final day = LocalDate.of(DateTime(now.year, now.month, now.day + n));
      final at = _timeOn(day, reminder.hour, reminder.minute);
      if (!at.isAfter(now.toUtc())) continue;
      left--;
      final id = numberOf(day);
      if (_given[id] == at) continue;
      try {
        await _reminders.schedule(id, atUtc: at.subtract(ahead));
        _given[id] = at;
      } on Object {
        _given.remove(id);
        failed = true;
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
