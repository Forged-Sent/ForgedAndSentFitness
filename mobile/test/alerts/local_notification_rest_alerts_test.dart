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
  late bool exactAnswer;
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
    exactAnswer = true;
    pending = <Map<String, Object?>>[];
    active = <Map<String, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'areNotificationsEnabled' => enabled,
        'requestNotificationsPermission' => enabled = answer,
        'canScheduleExactNotifications' => exact,
        'requestExactAlarmsPermission' => exact = exactAnswer,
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

  /// The usual call: the phone's moment is the stored end.
  Future<void> schedule(DateTime end, {DateTime? at}) =>
      LocalNotificationRestAlerts().schedule(
        7,
        endsAtUtc: end,
        atUtc: at ?? end,
      );

  group('what an alert says', () {
    test('only that the rest is over: one fixed line, no body', () async {
      await schedule(inAnHour());

      final sentArgs = args('zonedSchedule');
      expect(sentArgs['id'], 7);
      expect(sentArgs['title'], 'Rest is over');
      expect(sentArgs['body'], isNull);
      final details = specifics('zonedSchedule');
      expect(details['channelId'], 'rest_timer');
      expect(details['channelName'], 'Rest timer');
      expect(details['channelDescription'], 'An alert when a rest is over.');
      for (final key in <String>['subText', 'ticker', 'groupKey']) {
        expect(details[key], isNull, reason: key);
      }
    });

    test('what it carries besides, unseen, is the stored end of its rest '
        'and nothing else: a number', () async {
      final end = inAnHour().add(const Duration(milliseconds: 938));

      await schedule(end);

      final micros = '${end.microsecondsSinceEpoch}';
      expect(specifics('zonedSchedule')['tag'], micros);
      expect(args('zonedSchedule')['payload'], 'fs-rest-alert:$micros');
      expect(RegExp(r'^\d+$').hasMatch(micros), isTrue);
    });

    test('an alert given at once says and carries the same', () async {
      final end = inAnHour();

      await LocalNotificationRestAlerts().show(7, endsAtUtc: end);

      expect(args('show')['title'], 'Rest is over');
      expect(args('show')['body'], isNull);
      expect(
        args('show')['payload'],
        'fs-rest-alert:${end.microsecondsSinceEpoch}',
      );
      expect(specifics('show')['channelId'], 'rest_timer');
      expect(specifics('show')['tag'], '${end.microsecondsSinceEpoch}');
    });

    test('it may show on the lock screen, alerts with sound, and a second '
        'copy of the same alert makes no second sound', () async {
      await schedule(inAnHour());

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
    test('the moment it is given, in UTC, at a whole second', () async {
      final at = inAnHour();

      await schedule(at);

      expect(args('zonedSchedule')['timeZoneName'], 'Etc/UTC');
      expect(args('zonedSchedule')['scheduledDateTime'], sent(at));
    });

    test('a local time is the same instant', () async {
      final at = inAnHour();

      await schedule(at.toLocal());

      expect(args('zonedSchedule')['scheduledDateTime'], sent(at));
      expect(specifics('zonedSchedule')['tag'], '${at.microsecondsSinceEpoch}');
    });

    test('the phone\'s moment and the stored end are two things: a device '
        'test whose clock is moved sets the alarm earlier, and the alert '
        'still carries the stored end', () async {
      final end = inAnHour().add(const Duration(days: 2));
      final at = inAnHour();

      await schedule(end, at: at);

      expect(args('zonedSchedule')['scheduledDateTime'], sent(at));
      expect(
        specifics('zonedSchedule')['tag'],
        '${end.microsecondsSinceEpoch}',
      );
    });

    test('part of a second is moved up to the next whole one, never down: '
        'the alert does not come before the timer reads zero', () async {
      final at = inAnHour();

      await schedule(at.add(const Duration(milliseconds: 1)));
      expect(
        args('zonedSchedule')['scheduledDateTime'],
        sent(at.add(const Duration(seconds: 1))),
      );

      calls.clear();
      await schedule(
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

      await schedule(inAnHour());

      expect(
        specifics('zonedSchedule')['scheduleMode'],
        'inexactAllowWhileIdle',
      );
    });

    test(
      'where the phone allows exact alarms it asks for an exact one',
      () async {
        exact = true;

        await schedule(inAnHour());

        expect(
          specifics('zonedSchedule')['scheduleMode'],
          'exactAllowWhileIdle',
        );
      },
    );

    test('a moment that has already passed is alerted at once, in place of '
        'whatever still waits', () async {
      final end = DateTime.now().toUtc().subtract(const Duration(seconds: 5));

      await schedule(end);

      expect(methods(), isNot(contains('zonedSchedule')));
      expect(methods().where((m) => m == 'cancel' || m == 'show'), <String>[
        'cancel',
        'show',
      ]);
      expect(args('show')['id'], 7);
      expect(specifics('show')['tag'], '${end.microsecondsSinceEpoch}');
    });
  });

  group('one alert for one rest', () {
    test('scheduling takes nothing back first: the phone replaces the alarm '
        'it holds under the number, and keeps it if it takes no new '
        'one', () async {
      await schedule(inAnHour());

      expect(methods(), isNot(contains('cancel')));
      expect(methods(), isNot(contains('cancelAll')));
      expect(methods().where((m) => m == 'zonedSchedule'), hasLength(1));
    });

    test('alerting at once first takes back the alarm still waiting, and '
        'names no tag: an alert the alarm has just shown stays, and the '
        'same alert given again is not heard', () async {
      await LocalNotificationRestAlerts().show(7, endsAtUtc: inAnHour());

      expect(methods().where((m) => m == 'cancel' || m == 'show'), <String>[
        'cancel',
        'show',
      ]);
      expect(args('cancel')['id'], 7);
      expect(args('cancel')['tag'], isNull);
    });

    test('taking back a waiting alert names its number and no tag', () async {
      await LocalNotificationRestAlerts().takeBack(7);

      expect(args('cancel')['id'], 7);
      expect(args('cancel')['tag'], isNull);
      expect(methods(), isNot(contains('cancelAll')));
      expect(methods(), isNot(contains('cancelAllPendingNotifications')));
    });

    test('clearing a shown alert names its number and its tag', () async {
      final end = inAnHour();

      await LocalNotificationRestAlerts().clear((id: 7, endsAtUtc: end));

      expect(args('cancel')['id'], 7);
      expect(args('cancel')['tag'], '${end.microsecondsSinceEpoch}');
    });

    test('clearing a shown alert that carries no end names no tag', () async {
      await LocalNotificationRestAlerts().clear((id: 7, endsAtUtc: null));

      expect(args('cancel')['id'], 7);
      expect(args('cancel')['tag'], isNull);
    });
  });

  group('what the phone holds', () {
    test('waiting: the rest alerts among what is pending, each with the end '
        'it is for', () async {
      final end = inAnHour().add(const Duration(milliseconds: 250));
      pending = <Map<String, Object?>>[
        <String, Object?>{
          'id': 7,
          'title': 'Rest is over',
          'body': null,
          'payload': LocalNotificationRestAlerts.payloadFor(end),
        },
        <String, Object?>{
          'id': 8,
          'title': 'Something a later feature set',
          'body': null,
          'payload': 'other',
        },
        // Set by a build that put no end in its alerts.
        <String, Object?>{
          'id': 9,
          'title': 'Rest is over',
          'body': null,
          'payload': LocalNotificationRestAlerts.marker,
        },
      ];

      expect(await LocalNotificationRestAlerts().waiting(), <int, DateTime?>{
        7: end,
        9: null,
      });
    });

    test('shown, on Android: the rest alerts among what is on the screen, '
        'known by their channel, each with the end in its tag', () async {
      final end = inAnHour();
      final earlier = end.subtract(const Duration(minutes: 3));
      active = <Map<String, Object?>>[
        <String, Object?>{
          'id': 7,
          'channelId': 'rest_timer',
          'tag': LocalNotificationRestAlerts.tagFor(end),
        },
        // An earlier rest of the same exercise, not cleared.
        <String, Object?>{
          'id': 7,
          'channelId': 'rest_timer',
          'tag': LocalNotificationRestAlerts.tagFor(earlier),
        },
        <String, Object?>{'id': 5, 'channelId': 'rest_timer'},
        <String, Object?>{'id': 9, 'channelId': 'something_else'},
      ];

      expect(await LocalNotificationRestAlerts().shown(), <Object>[
        (id: 7, endsAtUtc: end),
        (id: 7, endsAtUtc: earlier),
        (id: 5, endsAtUtc: null),
      ]);
    });

    test(
      'shown, on iOS: known by their payload, which holds the end',
      () async {
        final end = inAnHour();
        active = <Map<String, Object?>>[
          <String, Object?>{
            'id': 7,
            'payload': LocalNotificationRestAlerts.payloadFor(end),
          },
          <String, Object?>{'id': 9, 'payload': 'other'},
        ];

        expect(await LocalNotificationRestAlerts().shown(), <Object>[
          (id: 7, endsAtUtc: end),
        ]);
      },
    );
  });

  group('the permissions', () {
    test(
      'nothing is asked by setting up, by reading or by scheduling',
      () async {
        final alerts = LocalNotificationRestAlerts();

        expect(await alerts.allowed(), isTrue);
        expect(await alerts.onTime(), isFalse);
        await alerts.waiting();
        await alerts.shown();
        await alerts.schedule(7, endsAtUtc: inAnHour(), atUtc: inAnHour());
        await alerts.show(7, endsAtUtc: inAnHour());
        await alerts.takeBack(7);
        await alerts.clear((id: 7, endsAtUtc: inAnHour()));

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

    test('on time is whether the phone lets the app set exact alarms; the '
        'setting is opened only when asked for, and answers how he left '
        'it', () async {
      exact = false;
      exactAnswer = false;
      final alerts = LocalNotificationRestAlerts();

      expect(await alerts.onTime(), isFalse);
      expect(methods(), isNot(contains('requestExactAlarmsPermission')));

      expect(await alerts.openOnTimeSetting(), isFalse);
      expect(
        methods().where((m) => m == 'requestExactAlarmsPermission'),
        hasLength(1),
      );

      exactAnswer = true;
      expect(await alerts.openOnTimeSetting(), isTrue);
      expect(await alerts.onTime(), isTrue);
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
