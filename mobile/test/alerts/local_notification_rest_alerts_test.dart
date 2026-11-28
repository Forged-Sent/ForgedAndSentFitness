import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/local_notification_rest_alerts.dart';

/// The adapter between the app's `RestAlerts` and the notification
/// package, checked at the package's own door: the messages it sends to
/// the phone. What the phone then does with them is not checked here; the
/// device test `integration_test/rest_alert_test.dart` does that.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // On a phone the app's generated plugin list does this at start.
  setUpAll(AndroidFlutterLocalNotificationsPlugin.registerWith);

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late bool enabled;
  late bool answer;
  late bool exact;
  late List<Map<String, Object?>> pending;
  late List<Map<String, Object?>> active;

  List<String> methods() => <String>[for (final call in calls) call.method];
  Map<Object?, Object?> args(String method) =>
      calls.singleWhere((call) => call.method == method).arguments
          as Map<Object?, Object?>;
  Map<Object?, Object?> specifics(String method) =>
      args(method)['platformSpecifics']! as Map<Object?, Object?>;

  setUp(() {
    calls = <MethodCall>[];
    enabled = true;
    answer = true;
    exact = false;
    pending = <Map<String, Object?>>[];
    active = <Map<String, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'areNotificationsEnabled' => enabled,
        'requestNotificationsPermission' => enabled = answer,
        'canScheduleExactNotifications' => exact,
        'pendingNotificationRequests' => pending,
        'getActiveNotifications' => active,
        _ => null,
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// A moment an hour from now, at a whole second.
  DateTime inAnHour() {
    final ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    return DateTime.fromMillisecondsSinceEpoch(
      (ms ~/ 1000 + 3600) * 1000,
      isUtc: true,
    );
  }

  String sent(DateTime utc) => utc.toIso8601String().split('.').first;

  group('what an alert says', () {
    test('only that the rest is over: one fixed line, no body', () async {
      await LocalNotificationRestAlerts().schedule(7, inAnHour());

      final sentArgs = args('zonedSchedule');
      expect(sentArgs['id'], 7);
      expect(sentArgs['title'], 'Rest is over');
      expect(sentArgs['body'], isNull);
      expect(sentArgs['payload'], LocalNotificationRestAlerts.marker);
      final details = specifics('zonedSchedule');
      expect(details['channelId'], 'rest_timer');
      expect(details['channelName'], 'Rest timer');
      expect(details['channelDescription'], 'An alert when a rest is over.');
      for (final key in <String>['subText', 'ticker', 'tag', 'groupKey']) {
        expect(details[key], isNull, reason: key);
      }
    });

    test('an alert given at once says the same', () async {
      await LocalNotificationRestAlerts().show(7);

      expect(args('show')['title'], 'Rest is over');
      expect(args('show')['body'], isNull);
      expect(args('show')['payload'], LocalNotificationRestAlerts.marker);
      expect(specifics('show')['channelId'], 'rest_timer');
    });

    test('it may show on the lock screen, alerts with sound, and a late '
        'second copy of the same alert makes no second sound', () async {
      await LocalNotificationRestAlerts().schedule(7, inAnHour());

      final details = specifics('zonedSchedule');
      expect(details['visibility'], 1, reason: 'public');
      expect(details['importance'], 4, reason: 'high');
      expect(details['playSound'], isTrue);
      expect(details['onlyAlertOnce'], isTrue);
      expect(details['fullScreenIntent'], isFalse);
      expect(details['ongoing'], isFalse);
    });
  });

  group('when', () {
    test('the stored instant, in UTC, at a whole second', () async {
      final at = inAnHour();

      await LocalNotificationRestAlerts().schedule(7, at);

      expect(args('zonedSchedule')['timeZoneName'], 'Etc/UTC');
      expect(args('zonedSchedule')['scheduledDateTime'], sent(at));
    });

    test('a local time is the same instant', () async {
      final at = inAnHour();

      await LocalNotificationRestAlerts().schedule(7, at.toLocal());

      expect(args('zonedSchedule')['scheduledDateTime'], sent(at));
    });

    test('part of a second is moved up to the next whole one, never down: '
        'the alert does not come before the timer reads zero', () async {
      final at = inAnHour();

      await LocalNotificationRestAlerts().schedule(
        7,
        at.add(const Duration(milliseconds: 1)),
      );
      expect(
        args('zonedSchedule')['scheduledDateTime'],
        sent(at.add(const Duration(seconds: 1))),
      );

      calls.clear();
      await LocalNotificationRestAlerts().schedule(
        7,
        at.add(const Duration(milliseconds: 999, microseconds: 999)),
      );
      expect(
        args('zonedSchedule')['scheduledDateTime'],
        sent(at.add(const Duration(seconds: 1))),
      );
    });

    test('without leave to set exact alarms it asks for an inexact one that '
        'still comes while the phone is idle', () async {
      exact = false;

      await LocalNotificationRestAlerts().schedule(7, inAnHour());

      expect(
        specifics('zonedSchedule')['scheduleMode'],
        'inexactAllowWhileIdle',
      );
    });

    test(
      'where the phone allows exact alarms it asks for an exact one',
      () async {
        exact = true;

        await LocalNotificationRestAlerts().schedule(7, inAnHour());

        expect(
          specifics('zonedSchedule')['scheduleMode'],
          'exactAllowWhileIdle',
        );
      },
    );

    test('a moment that has already passed is alerted at once', () async {
      await LocalNotificationRestAlerts().schedule(
        7,
        DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
      );

      expect(methods(), isNot(contains('zonedSchedule')));
      expect(args('show')['id'], 7);
    });
  });

  group('one alert under one number', () {
    test('scheduling first takes back whatever is held under the number, '
        'waiting or shown', () async {
      await LocalNotificationRestAlerts().schedule(7, inAnHour());

      expect(
        methods().where((m) => m == 'cancel' || m == 'zonedSchedule'),
        <String>['cancel', 'zonedSchedule'],
      );
      expect(args('cancel')['id'], 7);
    });

    test('alerting at once first takes back the alarm still waiting', () async {
      await LocalNotificationRestAlerts().show(7);

      expect(methods().where((m) => m == 'cancel' || m == 'show'), <String>[
        'cancel',
        'show',
      ]);
    });

    test('cancel takes back that number only', () async {
      await LocalNotificationRestAlerts().cancel(7);

      expect(args('cancel')['id'], 7);
      expect(methods(), isNot(contains('cancelAll')));
    });
  });

  group('what the phone holds', () {
    test('waiting: the rest alerts among what is pending', () async {
      pending = <Map<String, Object?>>[
        <String, Object?>{
          'id': 7,
          'title': 'Rest is over',
          'body': null,
          'payload': LocalNotificationRestAlerts.marker,
        },
        <String, Object?>{
          'id': 8,
          'title': 'Something a later feature set',
          'body': null,
          'payload': 'other',
        },
      ];

      expect(await LocalNotificationRestAlerts().waiting(), <int>{7});
    });

    test('shown: the rest alerts among what is on the screen, known by '
        'their channel', () async {
      active = <Map<String, Object?>>[
        <String, Object?>{'id': 7, 'channelId': 'rest_timer'},
        <String, Object?>{'id': 9, 'channelId': 'something_else'},
      ];

      expect(await LocalNotificationRestAlerts().shown(), <int>{7});
    });
  });

  group('the permission', () {
    test(
      'nothing is asked by setting up, by reading or by scheduling',
      () async {
        final alerts = LocalNotificationRestAlerts();

        expect(await alerts.allowed(), isTrue);
        await alerts.waiting();
        await alerts.shown();
        await alerts.schedule(7, inAnHour());
        await alerts.cancel(7);

        expect(methods(), isNot(contains('requestNotificationsPermission')));
        expect(methods(), isNot(contains('requestExactAlarmsPermission')));
        expect(methods().where((m) => m == 'initialize'), hasLength(1));
      },
    );

    test('allowed is what the phone says, and ask is the phone\'s own '
        'prompt and its answer', () async {
      enabled = false;
      answer = false;
      final alerts = LocalNotificationRestAlerts();

      expect(await alerts.allowed(), isFalse);
      expect(await alerts.ask(), isFalse);
      expect(
        methods().where((m) => m == 'requestNotificationsPermission'),
        hasLength(1),
      );

      answer = true;
      expect(await alerts.ask(), isTrue);
      expect(await alerts.allowed(), isTrue);
    });
  });

  group('where it is used', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('on Android and iOS, and nowhere else', () {
      final alerts = LocalNotificationRestAlerts();
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          alerts.supported,
          platform == TargetPlatform.android || platform == TargetPlatform.iOS,
          reason: '$platform',
        );
      }
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
