import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/application/devotional_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';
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

  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) async {
    if (failWrites) throw StateError('The test refused this save.');
    return super.setDevotionalReminder(reminder);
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
    clock.time = DateTime(2026, 10, 30, 12);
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
    clock.time = DateTime(2027, 3, 13, 12);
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
    clock.time = DateTime(2026, 11, 10, 15);
    await kept.change(_atSix);
    expect(phone.moments.first, DateTime.utc(2026, 11, 11, 13));

    zone = 'Europe/Berlin';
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
    await kept.sync();
    expect(phone.scheduled, 31);
    expect(phone.moments.last, DateTime(2026, 12, 11, 6).toUtc());
  });

  test('a restarted phone has dropped them although its list names them: a '
      'new start of the app gives them all again', () async {
    await keeper().change(_atSix);

    await keeper().sync();

    expect(phone.scheduled, 60);
    expect(phone.waitingAt, hasLength(30));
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

  test('its numbers are never a rest alert\'s, and thirty days running have '
      'thirty', () {
    final numbers = <int>{
      for (var n = 0; n < 30; n++)
        DevotionalReminderKeeper.numberOf(
          LocalDate.of(DateTime(2026, 12, 20 + n)),
        ),
    };

    expect(numbers, hasLength(30));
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
    await first.close();

    final second = await openLocalStoreIn(folder, background: false);
    addTearDown(second.close);

    expect(await second.settings.watchDevotionalReminder().first, set);
    expect(await second.settings.watchShowPreviewPoints().first, isFalse);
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
