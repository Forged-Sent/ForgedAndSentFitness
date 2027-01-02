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

  /// The payload begins with this, which tells these from the app's other
  /// notifications; then the moment the reminder is for, in milliseconds
  /// since 1970. Never shown.
  static const String marker = 'fs-devotional-reminder';

  static bool _isOne(String? payload) =>
      payload != null && payload.startsWith('$marker:');

  static DateTime? _momentIn(String payload) {
    final since = int.tryParse(payload.substring(marker.length + 1));
    return since == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(since, isUtc: true);
  }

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

  /// He can silence this channel alone in Android's settings.
  @override
  Future<bool> allowed() async {
    if (!await _phone.allowed()) return false;
    final channels = await _phone.android?.getNotificationChannels();
    return !(channels ?? const <AndroidNotificationChannel>[]).any(
      (channel) =>
          channel.id == channelId && channel.importance == Importance.none,
    );
  }

  @override
  Future<bool> onTime() async {
    await _phone.setUp();
    final android = _phone.android;
    if (android == null) return true;
    return await android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> ask() => _phone.ask();

  @override
  Future<void> schedule(int id, {required DateTime atUtc, bool? exact}) async {
    await _phone.setUp();
    if (exact == null) {
      try {
        exact = await onTime();
      } on Object {
        // Standalone callers can still schedule an inexact notification.
        exact = false;
      }
    }
    await _phone.plugin.zonedSchedule(
      id: id,
      title: reminderText,
      // A moment in UTC needs no time zone database.
      scheduledDate: tz.TZDateTime.from(atUtc.toUtc(), tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: '$marker:${atUtc.millisecondsSinceEpoch}',
    );
  }

  @override
  Future<void> takeBack(int id) async {
    await _phone.setUp();
    await _phone.plugin.cancel(id: id);
  }

  @override
  Future<Map<int, DateTime?>> waiting() async {
    await _phone.setUp();
    return <int, DateTime?>{
      for (final waiting in await _phone.plugin.pendingNotificationRequests())
        if (waiting.payload case final payload? when _isOne(payload))
          waiting.id: _momentIn(payload),
    };
  }

  @override
  Stream<void> get taps => _phone.taps.where(_isOne);

  @override
  Future<bool> startedTheApp() async {
    await _phone.setUp();
    final launch = await _phone.plugin.getNotificationAppLaunchDetails();
    return (launch?.didNotificationLaunchApp ?? false) &&
        _isOne(launch?.notificationResponse?.payload);
  }
}
