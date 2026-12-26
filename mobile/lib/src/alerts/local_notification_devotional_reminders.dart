import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'devotional_reminders.dart';
import 'phone_notifications.dart';

/// [DevotionalReminders] on Android and iOS, through
/// `flutter_local_notifications`.
///
/// On Android it is an exact alarm if he has allowed the app those for the
/// rest timer ("Alarms & reminders"), and else an inexact one, which the
/// phone may give late. He is not asked for exact alarms for this.
///
/// None of the iOS side has been run.
class LocalNotificationDevotionalReminders implements DevotionalReminders {
  LocalNotificationDevotionalReminders({PhoneNotifications? phone})
    : _phone = phone ?? PhoneNotifications();

  /// Everything a reminder says. It names no reading and quotes nothing.
  static const String reminderText = 'Today’s reading is ready';

  /// The Android channel. He can silence it in the phone's settings without
  /// touching the rest timer's.
  static const String channelId = 'devotional_reminder';
  static const String channelName = 'Morning devotional';
  static const String channelDescription =
      'A reminder of today’s reading, at the time you set.';

  /// The payload: tells these from the app's other notifications. Never
  /// shown.
  static const String marker = 'fs-devotional-reminder';

  /// Android takes a reminder he left alone off the screen after this long,
  /// so they do not pile up day after day.
  static const Duration staysFor = Duration(hours: 20);

  final PhoneNotifications _phone;

  static final NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      // The line holds nothing private, so the lock screen may show it.
      visibility: NotificationVisibility.public,
      timeoutAfter: staysFor.inMilliseconds,
    ),
    iOS: const DarwinNotificationDetails(
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: false,
      threadIdentifier: channelId,
    ),
  );

  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Android drops an app's alarms when it restarts, and the app declares no
  /// receiver that sets them again: that needs a permission nobody has
  /// decided (record `2026-12-26-devotional-reminder-after-a-restart`).
  @override
  bool get outlivesRestart => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<bool> allowed() => _phone.allowed();

  @override
  Future<bool> ask() => _phone.ask();

  @override
  Future<void> schedule(int id, {required DateTime atUtc}) async {
    await _phone.setUp();
    final exact = await _phone.android?.canScheduleExactNotifications();
    await _phone.plugin.zonedSchedule(
      id: id,
      title: reminderText,
      // A moment in UTC needs no time zone database.
      scheduledDate: tz.TZDateTime.from(atUtc.toUtc(), tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: exact ?? false
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: marker,
    );
  }

  @override
  Future<void> takeBack(int id) async {
    await _phone.setUp();
    await _phone.plugin.cancel(id: id);
  }

  @override
  Future<Set<int>> waiting() async {
    await _phone.setUp();
    return <int>{
      for (final waiting in await _phone.plugin.pendingNotificationRequests())
        if (waiting.payload == marker) waiting.id,
    };
  }

  @override
  Stream<void> get taps =>
      _phone.taps.where((String payload) => payload == marker);

  @override
  Future<bool> startedTheApp() async {
    await _phone.setUp();
    final launch = await _phone.plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false) &&
        launch?.notificationResponse?.payload == marker;
  }
}
