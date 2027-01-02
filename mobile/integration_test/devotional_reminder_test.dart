import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/devotional_reminders.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/settings/application/devotional_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';
import 'package:integration_test/integration_test.dart';

import 'restart_support.dart';

/// Device test for the morning devotional's reminder: on a real device, the
/// phone takes thirty reminders, shows the first at the minute he set, a tap
/// on it opens today's reading, and turning it off leaves none.
///
///     flutter test integration_test/devotional_reminder_test.dart -d <device>
///
/// It runs on the phone's own clock and **needs a hand from outside the
/// app**, twice; `mobile/README.md` ("The reminder test") gives the `adb`
/// commands:
///
///  1. At `DEVICE TEST: allow notifications`, set exact alarm access first
///     if testing precise delivery on Android. Grant notifications last
///     and keep both settings unchanged for the rest of the test.
///  2. When it prints `DEVICE TEST: reminder set`, open the phone's list of
///     notifications once the minute has come, and tap "Today's reading is
///     ready".
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the phone gives the reminder at its minute, a tap opens the '
      'reading, and turned off none is left', (tester) async {
    await launchApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final phone = container.read(devotionalRemindersProvider);
    final keeper = container.read(devotionalReminderKeeperProvider);
    expect(phone.supported, isTrue, reason: 'This device has none.');
    var taps = 0;
    final listening = phone.taps.listen((_) => taps++);
    addTearDown(listening.cancel);

    /// Waits in real time, drawing the app meanwhile.
    Future<bool> until(
      Future<bool> Function() done, {
      required Duration atMost,
    }) async {
      final end = DateTime.now().add(atMost);
      while (DateTime.now().isBefore(end)) {
        if (await done()) return true;
        await tester.pump(const Duration(milliseconds: 500));
      }
      return false;
    }

    debugPrint('DEVICE TEST: allow notifications');
    expect(
      await until(phone.allowed, atMost: const Duration(minutes: 3)),
      isTrue,
      reason: 'Nobody allowed notifications.',
    );

    // Match the timing available when scheduling, before waiting for delivery.
    final exact = await phone.onTime();
    final soon = DateTime.now().add(const Duration(minutes: 2));
    final at = DateTime(
      soon.year,
      soon.month,
      soon.day,
      soon.hour,
      soon.minute,
    );
    expect(
      await keeper.change(
        DevotionalReminder(on: true, hour: at.hour, minute: at.minute),
      ),
      ReminderChange.done,
    );
    final given = await phone.waiting();
    expect(given, hasLength(DevotionalReminderKeeper.days));
    debugPrint('DEVICE TEST: reminder set for ${at.hour}:${at.minute}');

    // The phone has given it once it no longer waits: not before its
    // minute, and exactly then where the phone may be exact.
    final first = DevotionalReminderKeeper.numberOf(LocalDate.of(at));
    expect(given[first], at.toUtc());
    expect(
      await until(
        () async => !(await phone.waiting()).containsKey(first),
        atMost: const Duration(minutes: 15),
      ),
      isTrue,
      reason: 'The phone did not give it.',
    );
    final late = DateTime.now().difference(at);
    debugPrint(
      'DEVICE TEST: given ${late.inSeconds} s after its minute, '
      'exact alarms ${exact ? 'allowed' : 'not allowed'}',
    );
    expect(late, greaterThanOrEqualTo(const Duration(seconds: -1)));
    final shown = await FlutterLocalNotificationsPlugin()
        .getActiveNotifications();
    expect(
      shown.where((one) => one.id == first).map((one) => one.title),
      <String>['Today’s reading is ready'],
      reason: 'It no longer waits, and is not among what the phone shows.',
    );
    if (exact) expect(late, lessThan(const Duration(seconds: 15)));

    expect(
      await until(
        () async => find.byType(DevotionalPage).evaluate().isNotEmpty,
        atMost: const Duration(minutes: 8),
      ),
      isTrue,
      reason: 'The reminder was not tapped, or the tap opened nothing.',
    );
    expect(await phone.waiting(), isNot(contains(first)));
    expect(taps, 1, reason: 'The reading was opened without a tap on it.');
    debugPrint('DEVICE TEST: the tap opened the reading.');

    await keeper.change(const DevotionalReminder());
    expect(await phone.waiting(), isEmpty);
    debugPrint('DEVICE TEST: turned off, none waits.');
  });
}
