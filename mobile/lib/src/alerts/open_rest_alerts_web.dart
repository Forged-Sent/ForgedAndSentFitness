import 'devotional_reminders.dart';
import 'open_workout_reminders.dart';
import 'rest_alerts.dart';

/// The web preview has no rest alerts: a browser cannot be asked to show
/// a notification at a later moment while the page is closed. The adapter
/// is not compiled into the web build, and the app calls nothing of the
/// notification package there. (Flutter still registers the package's own
/// web part, as for every plugin that has one.)
RestAlerts openRestAlerts() => const UnsupportedRestAlerts();

/// Nor any reminder, for the same reason.
DevotionalReminders openDevotionalReminders() =>
    const UnsupportedDevotionalReminders();

OpenWorkoutReminders openWorkoutReminders() =>
    const UnsupportedOpenWorkoutReminders();
