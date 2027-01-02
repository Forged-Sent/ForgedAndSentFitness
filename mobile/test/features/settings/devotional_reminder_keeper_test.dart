import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/application/devotional_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../../support/fs_test_support.dart';

/// The phone's own time where it stands in [zone].
PhoneTime _in(String zone) =>
    (LocalDate day, int hour, int minute) => tz.TZDateTime(
      tz.getLocation(zone),
      day.year,
      day.month,
      day.day,
      hour,
      minute,
    ).toUtc();

/// A settings store that can refuse to save.
class _Settings extends MemorySettingsRepository {
  bool failWrites = false;
  bool failReads = false;

  @override
  Future<DevotionalReminder> devotionalReminder() async {
    if (failReads) throw StateError('The test refused this read.');
    return super.devotionalReminder();
  }

  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) async {
    if (failWrites) throw StateError('The test refused this save.');
    return super.setDevotionalReminder(reminder);
  }
}

/// One workout in progress with one rest running.
class _OneRest implements WorkoutRepository {
  _OneRest(this.end);

  final DateTime end;

  @override
  Future<Map<String, DateTime>> restEnds(String ownerId) async =>
      <String, DateTime>{'squat': end};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PermissionProbeReminders extends FakeReminders {
  bool permissionQueryFails = false;
  int waitingReads = 0;

  @override
  Future<Map<int, DateTime?>> waiting() {
    waitingReads++;
    return super.waiting();
  }

  @override
  Future<bool> allowed() async {
    if (permissionQueryFails) throw StateError('Permission query failed.');
    return super.allowed();
  }
}

/// Fails one permission query, counted from 1.
class _OneFailedQuery extends FakeReminders {
  int? failsAt;
  int queries = 0;

  @override
  Future<bool> allowed() async {
    if (++queries == failsAt) throw StateError('Permission query failed.');
    return super.allowed();
  }
}

const DevotionalReminder _atSix = DevotionalReminder(on: true);

void main() {
  setUpAll(zones.initializeTimeZones);

  late FakeReminders phone;
  late _Settings settings;
  late TestClock clock;

  setUp(() {
    phone = FakeReminders();
    settings = _Settings();
    // Seven thirty in the morning of Tuesday, November 10.
    clock = TestClock();
  });

  DevotionalReminderKeeper keeper({PhoneTime timeOn = phoneTime}) {
    final keeper = DevotionalReminderKeeper(
      reminders: phone,
      settings: settings,
      clock: clock,
      timeOn: timeOn,
    );
    addTearDown(keeper.dispose);
    return keeper;
  }

  test(
    'an unknown permission holds the prior date for a later check',
    () async {
      final probe = _PermissionProbeReminders();
      phone = probe;
      final berlin = tz.getLocation('Europe/Berlin');
      final la = tz.getLocation('America/Los_Angeles');
      final date = LocalDate.parse('2026-11-11');
      final original = DateTime.utc(2026, 11, 11, 5);
      final duplicate = DateTime.utc(2026, 11, 11, 14);
      clock.time = tz.TZDateTime(berlin, 2026, 11, 10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      clock.time = tz.TZDateTime(berlin, 2026, 11, 11, 6);
      expect(phone.deliver(clock.time), original);
      clock.time = tz.TZDateTime.from(clock.time, la);
      final reopened = keeper(timeOn: _in('America/Los_Angeles'));
      probe.permissionQueryFails = true;
      await reopened.sync();
      expect(phone.moments, isNot(contains(duplicate)));
      expect((await settings.remindersGiven())[date], original);
      probe.permissionQueryFails = false;
      await reopened.sync();
      expect(phone.moments, isNot(contains(duplicate)));
    },
  );

  test('date-line travel preserves a late alarm until it fires', () async {
    final east = tz.getLocation('Pacific/Kiritimati');
    final west = tz.getLocation('Pacific/Pago_Pago');
    clock.time = tz.TZDateTime(east, 2026, 11, 11, 7);
    final eastern = keeper(timeOn: _in('Pacific/Kiritimati'));
    await eastern.change(_atSix);
    clock.time = tz.TZDateTime(east, 2026, 11, 12, 6);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 16));
    await eastern.sync();

    clock.time = tz.TZDateTime.from(clock.time, west);
    final western = keeper(timeOn: _in('Pacific/Pago_Pago'));
    await western.sync();
    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 17));
    clock.time = tz.TZDateTime(west, 2026, 11, 11, 6, 1);
    await western.sync();
    final late = DateTime.utc(2026, 11, 11, 17);
    expect(phone.moments.first, late);
    expect(phone.moments.toSet().length, phone.moments.length);
    expect(phone.moments, isNot(contains(DateTime.utc(2026, 11, 12, 17))));
    expect(phone.deliver(clock.time), late);
    await western.sync();
    expect(phone.moments.first, DateTime.utc(2026, 11, 13, 17));
    expect(phone.moments.length, DevotionalReminderKeeper.days);
    expect(phone.moments.last, DateTime.utc(2026, 12, 12, 17));
  });

  test('a muted earlier date is not counted from a later delivery', () async {
    final east = tz.getLocation('Pacific/Kiritimati');
    final west = tz.getLocation('Pacific/Pago_Pago');
    clock.time = tz.TZDateTime(east, 2026, 11, 11, 7);
    final eastern = keeper(timeOn: _in('Pacific/Kiritimati'));
    await eastern.change(_atSix);
    clock.time = tz.TZDateTime(east, 2026, 11, 12, 6);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 16));
    await eastern.sync();

    clock.time = tz.TZDateTime.from(clock.time, west);
    final western = keeper(timeOn: _in('Pacific/Pago_Pago'));
    await western.sync();
    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 17));
    phone.silenced = true;
    clock.time = tz.TZDateTime(west, 2026, 11, 11, 6);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 17));
    await western.sync();
    expect(
      await settings.remindersGiven(),
      isNot(contains(LocalDate.parse('2026-11-11'))),
    );
  });

  test('a failed settings read does not report phone trouble', () async {
    final probe = _PermissionProbeReminders();
    phone = probe;
    final kept = keeper();
    settings.failReads = true;
    await kept.sync();
    expect(await kept.watchTrouble().first, ReminderTrouble.settingsUnreadable);
    expect(probe.waitingReads, 0);
    settings.failReads = false;
    await kept.sync();
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('off until he turns it on: opening the app gives the phone nothing '
      'and asks him nothing', () async {
    await keeper().sync();

    expect(phone.waitingAt, isEmpty);
    expect(phone.asks, 0);
  });

  test(
    'turned on, the phone holds one reminder a day for thirty days, each '
    'at the time he set; today\'s, which is over, is not among them',
    () async {
      expect(await keeper().change(_atSix), ReminderChange.done);

      expect(phone.asks, 1);
      expect(phone.moments, <DateTime>[
        for (var n = 1; n <= 30; n++) DateTime(2026, 11, 10 + n, 6).toUtc(),
      ]);
    },
  );

  test('today\'s is among them while its time is still to come', () async {
    await keeper().change(_atSix.copyWith(hour: 21, minute: 15));

    expect(phone.moments.first, DateTime(2026, 11, 10, 21, 15).toUtc());
    expect(phone.moments, hasLength(30));
  });

  test('he is not asked where notifications are allowed already', () async {
    phone.permitted = true;

    await keeper().change(_atSix);

    expect(phone.asks, 0);
    expect(phone.waitingAt, hasLength(30));
  });

  test('if he says no it stays off, and nothing is stored', () async {
    phone.answer = false;

    expect(await keeper().change(_atSix), ReminderChange.refused);

    expect(phone.waitingAt, isEmpty);
    expect((await settings.watchDevotionalReminder().first).on, isFalse);
  });

  test('a change that is not stored changes nothing on the phone', () async {
    settings.failWrites = true;

    expect(await keeper().change(_atSix), ReminderChange.notSaved);

    expect(phone.waitingAt, isEmpty);
  });

  test('another time replaces every reminder: none is left at the old '
      'one', () async {
    final kept = keeper();
    await kept.change(_atSix);

    await kept.change(_atSix.copyWith(hour: 5, minute: 30));

    expect(phone.waitingAt, hasLength(30));
    for (final at in phone.moments) {
      expect((at.toLocal().hour, at.toLocal().minute), (5, 30));
    }
  });

  test('turned off, the phone holds none, also those an earlier start of the '
      'app gave it', () async {
    await keeper().change(_atSix);

    final afterRelaunch = keeper();
    await afterRelaunch.change(_atSix.copyWith(on: false));

    expect(phone.waitingAt, isEmpty);
  });

  test('turned off while the phone cannot be reached, he is told, and the '
      'next start of the app takes them back', () async {
    final first = keeper();
    await first.change(_atSix);
    phone.broken = true;

    await first.change(_atSix.copyWith(on: false));
    expect(await first.watchTrouble().first, ReminderTrouble.phoneFailed);
    expect(phone.waitingAt, isNotEmpty);

    phone.broken = false;
    final second = keeper();
    await second.sync();
    expect(phone.waitingAt, isEmpty);
    expect(await second.watchTrouble().first, ReminderTrouble.none);
  });

  test('on the morning the clocks change the reminder keeps its time on his '
      'clock', () async {
    // New York goes back an hour on Sunday, November 1, 2026.
    clock.time = tz.TZDateTime(
      tz.getLocation('America/New_York'),
      2026,
      10,
      30,
      12,
    );
    await keeper(timeOn: _in('America/New_York')).change(_atSix);

    expect(phone.moments.take(4), <DateTime>[
      DateTime.utc(2026, 10, 31, 10),
      DateTime.utc(2026, 11, 1, 11),
      DateTime.utc(2026, 11, 2, 11),
      DateTime.utc(2026, 11, 3, 11),
    ]);
  });

  test('a time the clocks skip is given once that day, and not left '
      'out', () async {
    // New York goes from two to three on Sunday, March 14, 2027.
    clock.time = tz.TZDateTime(
      tz.getLocation('America/New_York'),
      2027,
      3,
      13,
      12,
    );
    await keeper(
      timeOn: _in('America/New_York'),
    ).change(_atSix.copyWith(hour: 2, minute: 30));

    expect(phone.moments.take(2), <DateTime>[
      DateTime.utc(2027, 3, 14, 7, 30),
      DateTime.utc(2027, 3, 15, 6, 30),
    ]);
    expect(phone.moments, hasLength(30));
  });

  test('in another time zone, opening the app moves every reminder to the '
      'time there', () async {
    var zone = 'America/Phoenix';
    final kept = keeper(
      timeOn: (day, hour, minute) => _in(zone)(day, hour, minute),
    );
    clock.time = tz.TZDateTime(tz.getLocation(zone), 2026, 11, 10, 15);
    await kept.change(_atSix);
    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 13));

    zone = 'Europe/Berlin';
    clock.time = tz.TZDateTime.from(clock.time, tz.getLocation(zone));
    await kept.sync();

    expect(phone.moments, hasLength(30));
    for (final at in phone.moments) {
      expect(at.hour, 5, reason: 'six in Berlin in winter');
    }
  });

  test('opened again the same day, nothing is given twice; the next day the '
      'row is made full again', () async {
    final kept = keeper();
    await kept.change(_atSix);
    expect(phone.scheduled, 30);

    await kept.sync();
    expect(phone.scheduled, 30);

    clock.time = DateTime(2026, 11, 11, 7);
    phone.deliver(clock.time);
    await kept.sync();
    expect(phone.scheduled, 31);
    expect(phone.moments.last, DateTime(2026, 12, 11, 6).toUtc());
  });

  test('a restarted phone has dropped them although its list names them: a '
      'new start of the app gives them all again', () async {
    await keeper().change(_atSix);
    phone.restart();

    await keeper().sync();

    expect(phone.live, hasLength(30));
    expect(phone.live, phone.waitingAt);
    clock.time = DateTime(2026, 11, 11, 6);
    phone.deliver(clock.time);
    expect(phone.shown, <DateTime>[DateTime(2026, 11, 11, 6).toUtc()]);
  });

  test('turned off in the phone\'s own settings, he is told; the setting and '
      'the reminders stay for when he allows them again', () async {
    final kept = keeper();
    await kept.change(_atSix);
    phone.permitted = false;

    await kept.sync();
    expect(await kept.watchTrouble().first, ReminderTrouble.notAllowed);
    expect(phone.waitingAt, hasLength(30));
    expect(phone.asks, 1, reason: 'opening the app never asks');

    phone.permitted = true;
    await kept.sync();
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('a reminder the phone did not take is given at the next chance, and '
      'he is told until then', () async {
    phone.permitted = true;
    final kept = keeper();
    phone.broken = true;
    await kept.change(_atSix);
    expect(await kept.watchTrouble().first, ReminderTrouble.phoneFailed);

    phone.broken = false;
    await kept.sync();

    expect(phone.waitingAt, hasLength(30));
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('two changes at once: the later one is what the phone holds', () async {
    phone.permitted = true;
    final kept = keeper();

    await Future.wait(<Future<void>>[
      kept.change(_atSix),
      kept.change(_atSix.copyWith(on: false)),
    ]);

    expect(phone.waitingAt, isEmpty);
  });

  test(
    'reminded in Berlin at six, then in New York before six on the same '
    'day: not a second time that day, also after the app was closed',
    () async {
      var zone = 'Europe/Berlin';
      DateTime at(int day, int hour) =>
          tz.TZDateTime(tz.getLocation(zone), 2026, 11, day, hour);
      DateTime phoneTimeHere(LocalDate day, int hour, int minute) =>
          _in(zone)(day, hour, minute);
      clock.time = at(10, 15);
      await keeper(timeOn: phoneTimeHere).change(_atSix);
      clock.time = at(11, 7);
      expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 5));

      zone = 'America/New_York';
      clock.time = at(11, 4);
      await keeper(timeOn: phoneTimeHere).sync();

      expect(phone.moments.first, DateTime.utc(2026, 11, 12, 11));
      expect(phone.moments, hasLength(30));
    },
  );

  test('reminded at six, he sets it to a time later that day: that is new, '
      'and it comes today', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 11, 7);
    phone.deliver(clock.time);

    await kept.change(_atSix.copyWith(hour: 20));

    expect(phone.moments.first, DateTime(2026, 11, 11, 20).toUtc());
  });

  test(
    'an undelivered morning reminder survives moving east after its local time',
    () async {
      clock.time = tz.TZDateTime(
        tz.getLocation('Europe/London'),
        2026,
        11,
        10,
        5,
      );
      await keeper(timeOn: _in('Europe/London')).change(_atSix);
      final today = LocalDate.of(clock.time);
      final id = DevotionalReminderKeeper.numberOf(today);
      final original = DateTime.utc(2026, 11, 10, 6);
      expect(phone.waitingAt[id], original);

      clock.time = tz.TZDateTime(
        tz.getLocation('Europe/Berlin'),
        2026,
        11,
        10,
        7,
        1,
      );
      final reopened = keeper(timeOn: _in('Europe/Berlin'));
      await reopened.sync();
      expect(phone.shown, isEmpty);
      expect(phone.waitingAt[id], original);
      expect(phone.waitingAt, hasLength(31));
      expect(phone.deliver(clock.time), original);
      await reopened.sync();
      expect(phone.waitingAt, hasLength(30));
    },
  );

  test(
    'an old reminder crossing midnight is replaced by the next local day',
    () async {
      clock.time = tz.TZDateTime(
        tz.getLocation('Europe/London'),
        2026,
        11,
        10,
        22,
      );
      const lateEvening = DevotionalReminder(on: true, hour: 23);
      await keeper(timeOn: _in('Europe/London')).change(lateEvening);
      final today = LocalDate.of(clock.time);
      final id = DevotionalReminderKeeper.numberOf(today);
      expect(phone.waitingAt[id], DateTime.utc(2026, 11, 10, 23));

      clock.time = tz.TZDateTime(
        tz.getLocation('Europe/Berlin'),
        2026,
        11,
        10,
        23,
        1,
      );
      await keeper(timeOn: _in('Europe/Berlin')).sync();
      expect(phone.waitingAt[id], isNull);
      expect(phone.moments.first, DateTime.utc(2026, 11, 11, 22));
      expect(phone.waitingAt, hasLength(30));
    },
  );

  test('the phone is late with today\'s and he opens the app first: it still '
      'comes, and the row behind it is full', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 11, 6, 1);

    await kept.sync();
    await keeper().sync();

    expect(phone.waitingAt, hasLength(31));
    expect(phone.deliver(clock.time), DateTime(2026, 11, 11, 6).toUtc());

    // The next day it is over, given or not.
    clock.time = DateTime(2026, 11, 12, 5);
    await kept.sync();
    expect(phone.moments.first, DateTime(2026, 11, 12, 6).toUtc());
    expect(phone.waitingAt, hasLength(30));
  });

  test('one the phone never gave is taken back the next day', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 12, 5);

    await kept.sync();

    expect(phone.moments.first, DateTime(2026, 11, 12, 6).toUtc());
    expect(phone.waitingAt, hasLength(30));
  });

  test('turned off and the phone will not take one of them back: the others '
      'go, he is told, and that one is tried again', () async {
    final kept = keeper();
    await kept.change(_atSix);
    final stubborn = phone.waitingAt.keys.first;
    phone.refusesToTakeBack.add(stubborn);

    await kept.change(_atSix.copyWith(on: false));
    expect(phone.waitingAt.keys, <int>[stubborn]);
    expect(await kept.watchTrouble().first, ReminderTrouble.phoneFailed);

    phone.refusesToTakeBack.clear();
    await kept.sync();
    expect(phone.waitingAt, isEmpty);
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('another time, and the phone will not take it for tomorrow: none '
      'comes tomorrow at the old time, he is told, and it is given at the '
      'next chance', () async {
    final kept = keeper();
    await kept.change(_atSix);
    final tomorrow = DevotionalReminderKeeper.numberOf(
      LocalDate.of(DateTime(2026, 11, 11)),
    );
    phone.refusesToSet.add(tomorrow);

    await kept.change(_atSix.copyWith(hour: 7));
    expect(phone.waitingAt, isNot(contains(tomorrow)));
    expect(phone.moments.first, DateTime(2026, 11, 12, 7).toUtc());
    expect(await kept.watchTrouble().first, ReminderTrouble.phoneFailed);

    phone.refusesToSet.clear();
    await kept.sync();
    expect(phone.moments.first, DateTime(2026, 11, 11, 7).toUtc());
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('once he lets the app set exact alarms, those that wait are set '
      'again', () async {
    final kept = keeper();
    await kept.change(_atSix);

    phone.exact = true;
    await kept.sync();
    expect(phone.scheduled, 60);

    await kept.sync();
    expect(phone.scheduled, 60);
  });

  test('after a failed exact alarm query, the next answer sets them all '
      'again', () async {
    phone.exact = true;
    final kept = keeper();
    await kept.change(_atSix);
    expect(phone.scheduled, 30);

    phone.onTimeFails = true;
    await kept.sync();
    expect(phone.scheduled, 30);
    expect(await kept.watchTrouble().first, ReminderTrouble.statusUnknown);

    phone.onTimeFails = false;
    await kept.sync();
    expect(phone.scheduled, 60);
    expect(await kept.watchTrouble().first, ReminderTrouble.none);
  });

  test('on already and turned off in the phone\'s settings: another time '
      'asks him nothing and is kept', () async {
    final kept = keeper();
    await kept.change(_atSix);
    phone
      ..permitted = false
      ..answer = false;

    expect(await kept.change(_atSix.copyWith(hour: 7)), ReminderChange.done);

    expect(phone.asks, 1);
    expect((await settings.devotionalReminder()).hour, 7);
    expect(await kept.watchTrouble().first, ReminderTrouble.notAllowed);
  });

  group('the rest timer\'s own question, for the same permission', () {
    /// He starts a rest. Answers how often the phone asked him then.
    Future<int> startsRest({required bool allowedNow}) async {
      final alerts = FakeRestAlerts(permitted: allowedNow);
      final rests = _OneRest(clock.time.add(const Duration(minutes: 2)));
      final keeper = RestAlertKeeper(
        alerts: alerts,
        workouts: rests,
        settings: settings,
        ownerId: 'local-test',
        clock: clock,
      );
      addTearDown(keeper.dispose);
      await keeper.sync(mayAsk: true);
      expect(alerts.waitingAt, hasLength(alerts.permitted ? 1 : 0));
      return alerts.asks;
    }

    test('is not asked again after his no here', () async {
      phone.answer = false;
      expect(await keeper().change(_atSix), ReminderChange.refused);

      expect(await startsRest(allowedNow: false), 0);
    });

    test('has nothing to ask after his yes here: the alert is set', () async {
      await keeper().change(_atSix);

      expect(await startsRest(allowedNow: true), 0);
    });

    for (final failure in <String>['query', 'prompt', 'recheck']) {
      test('a failed $failure is no refusal: it stays off, the rest timer '
          'may still ask, and he can try again', () async {
        final probe = _OneFailedQuery();
        phone = probe;
        if (failure == 'query') probe.failsAt = 1;
        if (failure == 'recheck') probe.failsAt = 2;
        probe.askFails = failure == 'prompt';
        final kept = keeper();

        expect(await kept.change(_atSix), ReminderChange.statusUnknown);
        expect((await settings.devotionalReminder()).on, isFalse);
        expect(probe.waitingAt, isEmpty);
        expect(await startsRest(allowedNow: false), 1);

        probe
          ..failsAt = null
          ..askFails = false;
        expect(await kept.change(_atSix), ReminderChange.done);
        expect(probe.waitingAt, hasLength(30));
      });
    }
  });

  test('the app may notify him but this kind is turned off by itself: it '
      'stays off, and says so', () async {
    phone
      ..permitted = true
      ..silenced = true;

    expect(await keeper().change(_atSix), ReminderChange.refused);
    expect((await settings.devotionalReminder()).on, isFalse);
  });

  test('a new time while the app is just being opened: the old setting '
      'leaves nothing behind, and it comes today', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 11, 7);
    phone.deliver(clock.time);

    final opening = kept.sync();
    final changing = kept.change(_atSix.copyWith(hour: 8));
    final again = kept.sync();
    await Future.wait(<Future<void>>[opening, changing, again]);

    expect(phone.moments.first, DateTime(2026, 11, 11, 8).toUtc());
  });

  test('turned on after its time, then the clock is put back before it: '
      'none was given today, so it comes', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 10, 5, 30);

    await kept.sync();

    expect(phone.moments.first, DateTime(2026, 11, 10, 6).toUtc());
    expect(phone.waitingAt, hasLength(30));
  });

  test('the phone refused one day of the row: the days after it still count '
      'as given', () async {
    var zone = 'Europe/Berlin';
    DateTime at(int day, int hour) =>
        tz.TZDateTime(tz.getLocation(zone), 2026, 11, day, hour);
    clock.time = at(10, 15);
    phone.refusesToSet.add(
      DevotionalReminderKeeper.numberOf(LocalDate.of(at(11, 6))),
    );
    await keeper(timeOn: _in(zone)).change(_atSix);
    phone.refusesToSet.clear();
    clock.time = at(12, 7);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 12, 5));

    zone = 'America/New_York';
    clock.time = at(12, 4);
    await keeper(timeOn: _in(zone)).sync();

    expect(phone.moments.first, DateTime.utc(2026, 11, 13, 11));
  });

  for (final silence in [true, false]) {
    test(
      'observed delivery survives ${silence ? 'channel silence' : 'same time confirmation'}',
      () async {
        var zone = 'Europe/Berlin';
        DateTime at(int day, int hour) =>
            tz.TZDateTime(tz.getLocation(zone), 2026, 11, day, hour);
        clock.time = at(10, 15);
        await keeper(timeOn: _in(zone)).change(_atSix);
        clock.time = at(11, 7);
        expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 5));
        await keeper(timeOn: _in(zone)).sync();
        if (silence) {
          phone.silenced = true;
          await keeper(timeOn: _in(zone)).sync();
          phone.silenced = false;
        }
        zone = 'America/New_York';
        clock.time = at(11, 4);
        final reopened = keeper(timeOn: _in(zone));
        if (silence) {
          await reopened.sync();
        } else {
          expect(await reopened.change(_atSix), ReminderChange.done);
        }
        expect(phone.moments.first, DateTime.utc(2026, 11, 12, 11));
      },
    );
  }

  test(
    'a failed permission query cannot turn a silent delivery into history',
    () async {
      final probe = _PermissionProbeReminders();
      phone = probe;
      final berlin = tz.getLocation('Europe/Berlin');
      clock.time = tz.TZDateTime(berlin, 2026, 11, 10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      probe.silenced = true;
      clock.time = tz.TZDateTime(berlin, 2026, 11, 11, 7);
      probe.deliver(clock.time);
      expect(probe.shown, isEmpty);

      probe.permissionQueryFails = true;
      await keeper(timeOn: _in('Europe/Berlin')).sync();
      probe.permissionQueryFails = false;
      await keeper(timeOn: _in('Europe/Berlin')).sync();
      probe.silenced = false;
      clock.time = tz.TZDateTime(
        tz.getLocation('America/New_York'),
        2026,
        11,
        11,
        4,
      );
      await keeper(timeOn: _in('America/New_York')).sync();
      expect(probe.moments.first, DateTime.utc(2026, 11, 11, 11));
    },
  );

  test(
    'moving to the preceding date skips the observed day anywhere in the row',
    () async {
      final berlin = tz.getLocation('Europe/Berlin');
      clock.time = tz.TZDateTime(berlin, 2026, 11, 10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      clock.time = tz.TZDateTime(berlin, 2026, 11, 11, 6);
      expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 5));
      await keeper(timeOn: _in('Europe/Berlin')).sync();

      final la = tz.getLocation('America/Los_Angeles');
      clock.time = tz.TZDateTime.from(clock.time, la);
      expect(clock.time.day, 10);
      await keeper(timeOn: _in('America/Los_Angeles')).sync();
      expect(phone.moments, hasLength(30));
      expect(phone.moments.first, DateTime.utc(2026, 11, 12, 14));
      expect(phone.moments, isNot(contains(DateTime.utc(2026, 11, 11, 14))));
      clock.time = tz.TZDateTime(la, 2026, 11, 11, 7);
      expect(phone.deliver(clock.time), isNull);
      await keeper(timeOn: _in('America/Los_Angeles')).sync();
      expect(phone.moments, hasLength(30));
    },
  );

  test('its moment came while the phone showed none: that was no reminder, '
      'and today\'s still comes in the zone he has flown to', () async {
    var zone = 'Europe/Berlin';
    DateTime at(int day, int hour) =>
        tz.TZDateTime(tz.getLocation(zone), 2026, 11, day, hour);
    clock.time = at(10, 15);
    await keeper(timeOn: _in(zone)).change(_atSix);
    phone.silenced = true;
    clock.time = at(11, 7);
    phone.deliver(clock.time);
    expect(phone.shown, isEmpty);
    await keeper(timeOn: _in(zone)).sync();

    phone.silenced = false;
    zone = 'America/New_York';
    clock.time = at(11, 4);
    await keeper(timeOn: _in(zone)).sync();

    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 11));
  });

  test('sync during a clock jump cannot displace the next alarms', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 30, 7);
    while (phone.deliver(clock.time) != null) {}
    await kept.sync();
    clock.time = DateTime(2026, 11, 10, 8);
    await kept.sync();
    expect(phone.moments.take(2), [
      DateTime(2026, 11, 11, 6).toUtc(),
      DateTime(2026, 11, 12, 6).toUtc(),
    ]);
    final scheduled = await settings.remindersGiven();
    final ids = scheduled.keys.map(DevotionalReminderKeeper.numberOf);
    expect(ids.toSet().length, ids.length);
    expect(phone.waitingAt.keys, unorderedEquals(ids));
  });

  test(
    'an unread permission still schedules and clears the status on retry',
    () async {
      final probe = _PermissionProbeReminders();
      phone = probe;
      final kept = keeper();
      await kept.change(_atSix);
      probe.permissionQueryFails = true;
      await kept.sync();
      expect(phone.waitingAt, hasLength(30));
      expect(await kept.watchTrouble().first, ReminderTrouble.statusUnknown);
      probe.permissionQueryFails = false;
      await kept.sync();
      expect(await kept.watchTrouble().first, ReminderTrouble.none);
    },
  );

  test('the clock ran ahead for some days and is put right: the days whose '
      'reminders are used up are given again', () async {
    final kept = keeper();
    await kept.change(_atSix);
    clock.time = DateTime(2026, 11, 13, 7);
    while (phone.deliver(clock.time) != null) {}

    clock.time = DateTime(2026, 11, 10, 8);
    await kept.sync();

    expect(phone.moments.first, DateTime(2026, 11, 11, 6).toUtc());
    expect(phone.waitingAt, hasLength(30));
  });

  test('the phone does not say whether it can be exact: another time still '
      'leaves none at the old one, and he is told', () async {
    final kept = keeper();
    await kept.change(_atSix);
    phone.onTimeFails = true;

    await kept.change(_atSix.copyWith(hour: 7));

    expect(
      phone.moments,
      everyElement(predicate<DateTime>((at) => at.toLocal().hour == 7)),
    );
    expect(await kept.watchTrouble().first, ReminderTrouble.statusUnknown);
  });

  test('the phone\'s own time is his clock\'s', () {
    // This computer's zone. A night on which its clocks change is not
    // tested: the test cannot choose the zone Dart itself uses.
    final at = phoneTime(LocalDate.of(DateTime(2026, 11, 11)), 6, 5);

    expect(at.isUtc, isTrue);
    expect(at.toLocal(), DateTime(2026, 11, 11, 6, 5));
  });

  test('its numbers are never a rest alert\'s, and today and the thirty days '
      'after it have one each', () {
    final numbers = <int>{
      for (var n = 0; n < 31; n++)
        DevotionalReminderKeeper.numberOf(
          LocalDate.of(DateTime(2026, 12, 20 + n)),
        ),
    };

    expect(numbers, hasLength(31));
    expect(numbers.every((int id) => id < 0), isTrue);
  });

  test('on, at the time he set, after the app was closed and opened: in the '
      'phone\'s own database', () async {
    final folder = await Directory.systemTemp.createTemp('fs-reminder-test-');
    addTearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });
    const set = DevotionalReminder(on: true, hour: 5, minute: 45);
    final first = await openLocalStoreIn(folder, background: false);
    expect(
      await first.settings.watchDevotionalReminder().first,
      const DevotionalReminder(),
    );
    await first.settings.setDevotionalReminder(set);
    await first.settings.setRemindersGiven(<LocalDate, DateTime>{
      LocalDate.of(DateTime(2026, 12, 9)): DateTime.utc(2026, 12, 9, 11, 45),
      LocalDate.of(DateTime(2026, 12, 10)): DateTime.utc(2026, 12, 10, 11, 45),
    });
    await first.close();

    final second = await openLocalStoreIn(folder, background: false);
    addTearDown(second.close);

    expect(await second.settings.watchDevotionalReminder().first, set);
    expect(await second.settings.watchShowPreviewPoints().first, isFalse);
    expect(await second.settings.remindersGiven(), <LocalDate, DateTime>{
      LocalDate.of(DateTime(2026, 12, 9)): DateTime.utc(2026, 12, 9, 11, 45),
      LocalDate.of(DateTime(2026, 12, 10)): DateTime.utc(2026, 12, 10, 11, 45),
    });
    await second.settings.setDevotionalReminder(set.copyWith(hour: 6));
    expect(await second.settings.remindersGiven(), isEmpty);
  });

  test('delivered in Berlin and first opened in Los Angeles on the day '
      'before: that day is not given again', () async {
    final berlin = tz.getLocation('Europe/Berlin');
    final la = tz.getLocation('America/Los_Angeles');
    clock.time = tz.TZDateTime(berlin, 2026, 11, 10, 15);
    await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
    clock.time = tz.TZDateTime(berlin, 2026, 11, 11, 7);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 5));

    clock.time = tz.TZDateTime.from(clock.time, la);
    expect(clock.time.day, 10);
    await keeper(timeOn: _in('America/Los_Angeles')).sync();

    expect(phone.moments, hasLength(30));
    expect(phone.moments.first, DateTime.utc(2026, 11, 12, 14));

    phone.silenced = true;
    await keeper(timeOn: _in('America/Los_Angeles')).sync();
    phone.silenced = false;
    await keeper(timeOn: _in('America/Los_Angeles')).sync();
    expect(phone.moments.first, DateTime.utc(2026, 11, 12, 14));
  });

  test('two days delivered, then far west: both stay used up through later '
      'syncs', () async {
    final east = tz.getLocation('Pacific/Kiritimati');
    final west = tz.getLocation('Pacific/Pago_Pago');
    clock.time = tz.TZDateTime(east, 2026, 11, 10, 15);
    await keeper(timeOn: _in('Pacific/Kiritimati')).change(_atSix);
    clock.time = tz.TZDateTime(east, 2026, 11, 11, 7);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 10, 16));
    clock.time = tz.TZDateTime(east, 2026, 11, 12, 6);
    expect(phone.deliver(clock.time), DateTime.utc(2026, 11, 11, 16));

    clock.time = tz.TZDateTime.from(clock.time, west);
    expect(clock.time.day, 11);
    for (final silenced in <bool>[false, false, true, false]) {
      phone.silenced = silenced;
      await keeper(timeOn: _in('Pacific/Pago_Pago')).sync();
      expect(phone.moments, hasLength(30));
      expect(phone.moments.first, DateTime.utc(2026, 11, 13, 17));
    }
    expect(await settings.observedReminderDays(), {
      const LocalDate(2026, 11, 11),
      const LocalDate(2026, 11, 12),
    });
  });

  test('delivered while silenced and first opened further west: it still '
      'comes', () async {
    final berlin = tz.getLocation('Europe/Berlin');
    final la = tz.getLocation('America/Los_Angeles');
    clock.time = tz.TZDateTime(berlin, 2026, 11, 10, 15);
    await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
    phone.silenced = true;
    clock.time = tz.TZDateTime(berlin, 2026, 11, 11, 7);
    phone.deliver(clock.time);

    clock.time = tz.TZDateTime.from(clock.time, la);
    await keeper(timeOn: _in('America/Los_Angeles')).sync();

    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 14));
    expect(await settings.observedReminderDays(), isEmpty);
  });

  group('the phone refuses to set one again after a new start', () {
    final day = LocalDate.of(DateTime(2026, 11, 11));
    final id = DevotionalReminderKeeper.numberOf(day);
    final due = DateTime.utc(2026, 11, 11, 5);

    DateTime inBerlin(int date, int hour, [int minute = 0]) => tz.TZDateTime(
      tz.getLocation('Europe/Berlin'),
      2026,
      11,
      date,
      hour,
      minute,
    );

    Future<void> partlyFails() async {
      clock.time = inBerlin(10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      phone.refusesToSet.add(id);
      final restarted = keeper(timeOn: _in('Europe/Berlin'));
      await restarted.sync();
      expect(await restarted.watchTrouble().first, ReminderTrouble.phoneFailed);
      expect(phone.waitingAt[id], due);
      expect((await settings.remindersGiven())[day], due);
      phone.refusesToSet.clear();
    }

    test('it is tried again at the next sync', () async {
      clock.time = inBerlin(10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      phone
        ..restart()
        ..refusesToSet.add(id);
      final restarted = keeper(timeOn: _in('Europe/Berlin'));
      await restarted.sync();
      expect(await restarted.watchTrouble().first, ReminderTrouble.phoneFailed);
      expect((await settings.remindersGiven())[day], due);
      final scheduled = phone.scheduled;

      phone.refusesToSet.clear();
      await restarted.sync();

      expect(phone.scheduled, scheduled + 1);
      expect(phone.live[id], due);
      expect(await restarted.watchTrouble().first, ReminderTrouble.none);
    });

    test('late and still waiting, it is left to come', () async {
      await partlyFails();
      clock.time = inBerlin(11, 6, 1);

      await keeper(timeOn: _in('Europe/Berlin')).sync();

      expect(phone.waitingAt[id], due);
      expect(phone.deliver(clock.time), due);
    });

    test('delivered and then opened further west, it is not given '
        'again', () async {
      await partlyFails();
      clock.time = inBerlin(11, 7);
      expect(phone.deliver(clock.time), due);

      clock.time = tz.TZDateTime.from(
        clock.time,
        tz.getLocation('America/Los_Angeles'),
      );
      await keeper(timeOn: _in('America/Los_Angeles')).sync();

      expect(phone.moments.first, DateTime.utc(2026, 11, 12, 14));
    });

    test('one waiting for an old moment is not saved as given', () async {
      clock.time = inBerlin(10, 15);
      await keeper(timeOn: _in('Europe/Berlin')).change(_atSix);
      phone.refusesToSet.add(id);

      await keeper(timeOn: _in('America/New_York')).sync();

      expect(phone.waitingAt, isNot(contains(id)));
      expect(await settings.remindersGiven(), isNot(contains(day)));
    });
  });

  test('a setting that cannot be saved is not reported as a failure of the '
      'phone', () async {
    final kept = keeper();
    await kept.change(_atSix);
    final waiting = phone.moments.toList();
    final scheduled = phone.scheduled;
    final asks = phone.asks;
    settings.failWrites = true;

    expect(
      await kept.change(_atSix.copyWith(hour: 7)),
      ReminderChange.notSaved,
    );

    expect(await kept.watchTrouble().first, ReminderTrouble.none);
    expect(await settings.devotionalReminder(), _atSix);
    expect(phone.moments, waiting);
    expect(phone.scheduled, scheduled);
    expect(phone.asks, asks);
  });

  test('a stored value it cannot read is a reminder that is off', () {
    for (final value in <String?>[null, '', 'on', 'on 25:00', 'on 6:00', 'x']) {
      expect(
        DevotionalReminder.fromStored(value),
        const DevotionalReminder(),
        reason: '$value',
      );
    }
    expect(DevotionalReminder.fromStored('on 23:59').stored, 'on 23:59');
  });
}
