import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'open_workout_reminders.dart';
import 'phone_notifications.dart';

class LocalNotificationOpenWorkoutReminders implements OpenWorkoutReminders {
  LocalNotificationOpenWorkoutReminders({required PhoneNotifications phone})
    : _phone = phone;

  static const String reminderText = 'A workout is still in progress';
  static const String channelId = 'open_workout_reminder';
  static const String _marker = 'fs-open-workout:';
  static final RegExp _payload = RegExp(r'^fs-open-workout:([0-9a-f]{16})$');

  final PhoneNotifications _phone;

  static String? _keyOf(String? payload) =>
      payload == null ? null : _payload.firstMatch(payload)?.group(1);

  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<bool> allowed() async {
    if (!await _phone.allowed()) return false;
    final channels = await _phone.android?.getNotificationChannels();
    return !(channels ?? const <AndroidNotificationChannel>[]).any(
      (channel) =>
          (channel.id == channelId || channel.id == androidRestAlertChannel) &&
          channel.importance == Importance.none,
    );
  }

  @override
  Future<Set<OpenWorkoutAlarm>> held() async {
    await _phone.setUp();
    final waiting = await _phone.plugin.pendingNotificationRequests();
    final shown = await _phone.plugin.getActiveNotifications();
    return <OpenWorkoutAlarm>{
      for (final item in waiting)
        if (item.id <= firstOpenWorkoutAlarmId)
          if (_keyOf(item.payload) case final key?) (id: item.id, key: key),
      for (final item in shown)
        if (item.id case final id? when id <= firstOpenWorkoutAlarmId)
          if (_keyOf(
                item.payload ?? (item.channelId == channelId ? item.tag : null),
              )
              case final key?)
            (id: id, key: key),
    };
  }

  @override
  Future<void> schedule(
    OpenWorkoutAlarm alarm, {
    required DateTime atUtc,
  }) async {
    await _phone.setUp();
    final payload = '$_marker${alarm.key}';
    final micros = atUtc.microsecondsSinceEpoch;
    const perSecond = Duration.microsecondsPerSecond;
    final wholeSecond = DateTime.fromMicrosecondsSinceEpoch(
      ((micros + perSecond - 1) ~/ perSecond) * perSecond,
      isUtc: true,
    );
    await _phone.plugin.zonedSchedule(
      id: alarm.id,
      title: reminderText,
      scheduledDate: tz.TZDateTime.from(wholeSecond, tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Workout reminders',
          channelDescription: 'A reminder of a workout left in progress.',
          tag: payload,
          visibility: NotificationVisibility.public,
        ),
        iOS: const DarwinNotificationDetails(
          presentBanner: true,
          presentList: true,
          presentSound: true,
          presentBadge: false,
          threadIdentifier: channelId,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(OpenWorkoutAlarm alarm) async {
    await _phone.setUp();
    // On Android the tag removes a delivered alert. The same call also
    // cancels the scheduled alarm under this id.
    await _phone.plugin.cancel(id: alarm.id, tag: '$_marker${alarm.key}');
  }

  @override
  Stream<String> get taps =>
      _phone.taps.map(_keyOf).where((key) => key != null).cast<String>();

  @override
  Future<String?> startedTheApp() async {
    await _phone.setUp();
    final launch = await _phone.plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false)
        ? _keyOf(launch?.notificationResponse?.payload)
        : null;
  }
}
