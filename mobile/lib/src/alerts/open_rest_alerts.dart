import 'devotional_reminders.dart';
import 'open_rest_alerts_web.dart'
    if (dart.library.io) 'open_rest_alerts_native.dart'
    as platform;
import 'open_workout_reminders.dart';
import 'rest_alerts.dart';

/// The rest alerts of this platform.
///
/// On Android and iOS: local notifications. In the web preview, and on
/// any other platform: none, and [RestAlerts.supported] says so.
RestAlerts openRestAlerts() => platform.openRestAlerts();

/// The morning devotional's reminders of this platform: local notifications
/// on Android and iOS, none anywhere else.
DevotionalReminders openDevotionalReminders() =>
    platform.openDevotionalReminders();

/// A phone reminder for a workout left in progress.
OpenWorkoutReminders openWorkoutReminders() => platform.openWorkoutReminders();
