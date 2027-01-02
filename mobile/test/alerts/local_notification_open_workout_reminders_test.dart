import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/local_notification_devotional_reminders.dart';
import 'package:forged_and_sent/src/alerts/local_notification_open_workout_reminders.dart';
import 'package:forged_and_sent/src/alerts/local_notification_rest_alerts.dart';
import 'package:forged_and_sent/src/alerts/phone_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AndroidFlutterLocalNotificationsPlugin.registerWith);

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const key = '0000000000000001';
  const payload = 'fs-open-workout:$key';
  const alarm = (id: -64, key: key);

  late List<MethodCall> calls;
  late List<Map<String, Object?>> pending;
  late List<Map<String, Object?>> active;
  late Map<String, Object?>? launch;
  late String? silenced;

  setUp(() {
    calls = <MethodCall>[];
    pending = <Map<String, Object?>>[];
    active = <Map<String, Object?>>[];
    launch = null;
    silenced = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' || 'areNotificationsEnabled' => true,
        'pendingNotificationRequests' => pending,
        'getActiveNotifications' => active,
        'getNotificationAppLaunchDetails' => launch,
        'getNotificationChannels' => <Map<String, Object?>>[
          if (silenced case final id?)
            <String, Object?>{
              'id': id,
              'name': id,
              'showBadge': false,
              'importance': 0,
              'bypassDnd': false,
              'playSound': false,
              'enableLights': false,
              'enableVibration': false,
              'ledColor': 0,
              'audioAttributesUsage': 5,
            },
        ],
        _ => null,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'sets one inexact UTC alarm with a fixed line and no permission prompt',
    () async {
      final reminder = LocalNotificationOpenWorkoutReminders(
        phone: PhoneNotifications(),
      );
      final at = DateTime.utc(DateTime.now().year + 1, 3, 14, 10, 5, 30, 500);
      await reminder.schedule(alarm, atUtc: at);
      final sent =
          calls.singleWhere((call) => call.method == 'zonedSchedule').arguments
              as Map<Object?, Object?>;
      expect(sent['id'], -64);
      expect(sent['title'], 'A workout is still in progress');
      expect(sent['body'], isNull);
      expect(sent['payload'], payload);
      expect(sent['scheduledDateTime'], '${at.year}-03-14T10:05:31');
      expect(sent['timeZoneName'], 'Etc/UTC');
      expect(sent['matchDateTimeComponents'], isNull);
      final android = sent['platformSpecifics']! as Map<Object?, Object?>;
      expect(android['channelId'], 'open_workout_reminder');
      expect(android['tag'], payload);
      expect(android['scheduleMode'], 'inexactAllowWhileIdle');
      expect(calls.map((call) => call.method), <String>[
        'initialize',
        'zonedSchedule',
      ]);

      await reminder.cancel(alarm);
      expect(calls.last.method, 'cancel');
      expect(calls.last.arguments, <String, Object?>{
        'id': -64,
        'tag': payload,
      });
    },
  );

  test(
    'filters pending and delivered alerts and respects silenced channels',
    () async {
      final reminder = LocalNotificationOpenWorkoutReminders(
        phone: PhoneNotifications(),
      );
      pending = <Map<String, Object?>>[
        <String, Object?>{'id': -64, 'payload': payload},
        <String, Object?>{'id': -4, 'payload': 'fs-devotional-reminder:1000'},
        <String, Object?>{'id': 7, 'payload': 'fs-rest-alert:12'},
      ];
      active = <Map<String, Object?>>[
        <String, Object?>{
          'id': -64,
          'channelId': 'open_workout_reminder',
          'tag': payload,
        },
        <String, Object?>{
          'id': -65,
          'payload': 'fs-open-workout:0000000000000002',
        },
        <String, Object?>{'id': -66, 'channelId': 'rest_timer', 'tag': payload},
      ];
      expect(await reminder.held(), {
        alarm,
        (id: -65, key: '0000000000000002'),
      });
      expect(await reminder.allowed(), isTrue);
      silenced = 'devotional_reminder';
      expect(await reminder.allowed(), isTrue);
      silenced = 'rest_timer';
      expect(await reminder.allowed(), isFalse);
      silenced = 'open_workout_reminder';
      expect(await reminder.allowed(), isFalse);
    },
  );

  test(
    'all adapters share initialization and taps are routed by payload',
    () async {
      final phone = PhoneNotifications();
      final reminder = LocalNotificationOpenWorkoutReminders(phone: phone);
      await LocalNotificationRestAlerts(phone: phone).waiting();
      final devotional = LocalNotificationDevotionalReminders(phone: phone);
      await devotional.waiting();
      final workoutTaps = <String>[];
      var devotionalTaps = 0;
      addTearDown(reminder.taps.listen(workoutTaps.add).cancel);
      addTearDown(devotional.taps.listen((_) => devotionalTaps++).cancel);
      expect(await reminder.startedTheApp(), isNull);

      for (final tapped in [
        payload,
        'fs-devotional-reminder:1000',
        'fs-rest-alert:1000',
      ]) {
        final response = <String, Object?>{
          'notificationId': -64,
          'payload': tapped,
          'notificationResponseType': 0,
        };
        launch = <String, Object?>{
          'notificationLaunchedApp': true,
          'notificationResponse': response,
        };
        expect(await reminder.startedTheApp(), tapped == payload ? key : null);
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('didReceiveNotificationResponse', response),
          ),
          (_) {},
        );
      }
      await pumpEventQueue();
      expect(workoutTaps, [key]);
      expect(devotionalTaps, 1);
      expect(calls.where((call) => call.method == 'initialize'), hasLength(1));
    },
  );
}
