import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/local_notification_devotional_reminders.dart';
import 'package:forged_and_sent/src/alerts/local_notification_rest_alerts.dart';
import 'package:forged_and_sent/src/alerts/phone_notifications.dart';
import 'package:forged_and_sent/src/features/settings/application/devotional_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';

import '../support/fs_test_support.dart' show TestClock;

/// The adapter between the app's `DevotionalReminders` and the notification
/// package, at the package's own door. What the phone does with it is not
/// checked here.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AndroidFlutterLocalNotificationsPlugin.registerWith);

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late bool exact;
  late bool exactFails;
  late Object? launch;
  late List<Map<String, Object?>> pending;

  /// How loud Android lets the reminder's channel be: 0 is not at all.
  late int importance;

  setUp(() {
    calls = <MethodCall>[];
    exact = false;
    exactFails = false;
    launch = null;
    importance = 3;
    pending = <Map<String, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'canScheduleExactNotifications' =>
          exactFails ? throw PlatformException(code: 'unavailable') : exact,
        'areNotificationsEnabled' => true,
        'getNotificationChannels' => <Map<String, Object?>>[
          <String, Object?>{
            'id': 'devotional_reminder',
            'name': 'Morning devotional',
            'showBadge': true,
            'importance': importance,
            'bypassDnd': false,
            'playSound': true,
            'enableLights': false,
            'enableVibration': false,
            'ledColor': 0,
            'audioAttributesUsage': 5,
          },
        ],
        'pendingNotificationRequests' => pending,
        'getNotificationAppLaunchDetails' => launch,
        _ => null,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Map<Object?, Object?> sent() =>
      calls.singleWhere((call) => call.method == 'zonedSchedule').arguments
          as Map<Object?, Object?>;

  /// The phone tells the app that he tapped a notification.
  Future<void> tapped(String payload) => messenger.handlePlatformMessage(
    channel.name,
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('didReceiveNotificationResponse', <String, Object?>{
        'notificationId': 1,
        'actionId': null,
        'input': null,
        'payload': payload,
        'notificationResponseType': 0,
      }),
    ),
    (_) {},
  );

  final tomorrow = DateTime.now().toUtc().add(const Duration(days: 1));

  test('says one fixed line, and nothing else: no body, no reading, no '
      'verse', () async {
    await LocalNotificationDevotionalReminders().schedule(-3, atUtc: tomorrow);

    expect(sent()['id'], -3);
    expect(sent()['title'], 'Today’s reading is ready');
    expect(sent()['body'], isNull);
    expect(
      sent()['payload'],
      'fs-devotional-reminder:${tomorrow.millisecondsSinceEpoch}',
    );
    expect(sent()['timeZoneName'], 'Etc/UTC');
    expect(sent()['matchDateTimeComponents'], isNull);
    final details = sent()['platformSpecifics']! as Map<Object?, Object?>;
    expect(details['channelId'], 'devotional_reminder');
    expect(details['channelName'], 'Morning devotional');
    expect(details['timeoutAfter'], const Duration(hours: 20).inMilliseconds);
  });

  test('at that very moment, by universal time, also when it is given in the '
      'phone\'s own', () async {
    final at = DateTime.utc(DateTime.now().year + 1, 3, 14, 10, 5);
    for (final given in <DateTime>[at, at.toLocal()]) {
      calls.clear();
      await LocalNotificationDevotionalReminders().schedule(-3, atUtc: given);
      expect(sent()['scheduledDateTime'], '${at.year}-03-14T10:05:00');
      expect(sent()['timeZoneName'], 'Etc/UTC');
    }
  });

  test('exact where he has allowed that, else inexact', () async {
    for (exact in <bool>[true, false]) {
      calls.clear();
      await LocalNotificationDevotionalReminders().schedule(
        -1,
        atUtc: tomorrow,
      );
      final details = sent()['platformSpecifics']! as Map<Object?, Object?>;
      expect(
        details['scheduleMode'],
        exact ? 'exactAllowWhileIdle' : 'inexactAllowWhileIdle',
      );
    }
  });

  List<Object?> modes() => <Object?>[
    for (final call in calls)
      if (call.method == 'zonedSchedule')
        ((call.arguments as Map<Object?, Object?>)['platformSpecifics']!
            as Map<Object?, Object?>)['scheduleMode'],
  ];

  test(
    'a standalone failed exact alarm query falls back and can recover',
    () async {
      final reminders = LocalNotificationDevotionalReminders();
      exact = true;
      exactFails = true;
      await expectLater(reminders.onTime(), throwsA(isA<PlatformException>()));

      await reminders.schedule(-1, atUtc: tomorrow);
      expect(modes(), <String>['inexactAllowWhileIdle']);

      exactFails = false;
      calls.clear();
      expect(await reminders.onTime(), isTrue);
      await reminders.schedule(-1, atUtc: tomorrow);
      expect(modes(), <String>['exactAllowWhileIdle']);
      expect(await reminders.onTime(), isTrue);
    },
  );

  test('with the keeper, those given inexactly after a failed query are set '
      'exactly at the next sync', () async {
    final keeper = DevotionalReminderKeeper(
      reminders: LocalNotificationDevotionalReminders(),
      settings: MemorySettingsRepository(),
      // The package takes no moment that is past by the real clock.
      clock: TestClock(DateTime(DateTime.now().year + 1, 3, 1, 7, 30)),
    );
    addTearDown(keeper.dispose);
    exact = true;
    exactFails = true;

    expect(
      await keeper.change(const DevotionalReminder(on: true)),
      ReminderChange.done,
    );
    expect(modes(), List<String>.filled(30, 'inexactAllowWhileIdle'));
    expect(
      calls.where((call) => call.method == 'canScheduleExactNotifications'),
      hasLength(1),
    );
    expect(await keeper.watchTrouble().first, ReminderTrouble.statusUnknown);

    pending = <Map<String, Object?>>[
      for (final call in calls)
        if (call.method == 'zonedSchedule')
          <String, Object?>{
            'id': (call.arguments as Map<Object?, Object?>)['id'],
            'payload': (call.arguments as Map<Object?, Object?>)['payload'],
          },
    ];
    calls.clear();
    exactFails = false;
    await keeper.sync();

    expect(modes(), List<String>.filled(30, 'exactAllowWhileIdle'));
    expect(
      calls.where((call) => call.method == 'canScheduleExactNotifications'),
      hasLength(1),
    );
    expect(await keeper.watchTrouble().first, ReminderTrouble.none);
  });

  test('not allowed once he has silenced its own channel, though the app\'s '
      'other notifications come', () async {
    final reminders = LocalNotificationDevotionalReminders();
    expect(await reminders.allowed(), isTrue);

    importance = 0;
    expect(await reminders.allowed(), isFalse);
  });

  test('lists only its own, not a rest alert', () async {
    pending = <Map<String, Object?>>[
      <String, Object?>{'id': -4, 'payload': 'fs-devotional-reminder:1000'},
      <String, Object?>{'id': 7, 'payload': 'fs-rest-alert:12'},
    ];

    expect(
      await LocalNotificationDevotionalReminders().waiting(),
      <int, DateTime?>{-4: DateTime.utc(1970, 1, 1, 0, 0, 1)},
    );
    expect((await LocalNotificationRestAlerts().waiting()).keys, <int>{7});
  });

  test('both adapters share one set-up, so a tap is heard whichever was '
      'first, and a tap on a rest alert is not a reminder\'s', () async {
    final phone = PhoneNotifications();
    await LocalNotificationRestAlerts(phone: phone).waiting();
    final reminders = LocalNotificationDevotionalReminders(phone: phone);
    var taps = 0;
    final listening = reminders.taps.listen((_) => taps++);
    addTearDown(listening.cancel);
    await reminders.waiting();
    expect(calls.where((c) => c.method == 'initialize'), hasLength(1));

    await tapped('fs-rest-alert:12');
    await pumpEventQueue();
    expect(taps, 0);

    await tapped('fs-devotional-reminder:1000');
    await pumpEventQueue();
    expect(taps, 1);
  });

  test('knows whether a tap on a reminder started the app', () async {
    Map<String, Object?> by(String payload, {bool launched = true}) =>
        <String, Object?>{
          'notificationLaunchedApp': launched,
          'notificationResponse': <String, Object?>{
            'notificationId': -1,
            'payload': payload,
            'notificationResponseType': 0,
          },
        };
    final reminders = LocalNotificationDevotionalReminders();

    expect(await reminders.startedTheApp(), isFalse);
    launch = by('fs-devotional-reminder:1000');
    expect(await reminders.startedTheApp(), isTrue);
    launch = by('fs-rest-alert:12');
    expect(await reminders.startedTheApp(), isFalse);
    launch = by('fs-devotional-reminder:1000', launched: false);
    expect(await reminders.startedTheApp(), isFalse);
  });

  test('says that Android forgets them when it restarts, and iOS does '
      'not', () {
    final reminders = LocalNotificationDevotionalReminders();
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(reminders.outlivesRestart, isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(reminders.outlivesRestart, isTrue);
  });
}
