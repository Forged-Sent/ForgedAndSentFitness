import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's part in the morning devotional's reminder: a notification
/// the phone itself gives at a set moment, also while the app is closed.
///
/// A capability interface, as `RestAlerts` is (ADR-0011): the adapter in
/// `local_notification_devotional_reminders.dart` on Android and iOS, and
/// [UnsupportedDevotionalReminders] everywhere else.
///
/// **A reminder carries no words from the app.** [schedule] takes a number
/// and a moment. The adapter has one fixed line, which says nothing of his
/// journal or his day and quotes no scripture (record
/// `2026-12-06-settings-reminders`, choice B).
abstract interface class DevotionalReminders {
  /// False where the platform has no such reminder (the web preview).
  /// Nothing else here is called then.
  bool get supported;

  /// Whether the phone still gives a waiting reminder after it was
  /// restarted or the app was updated, without the app being opened.
  bool get outlivesRestart;

  /// Whether the phone shows these reminders now. It never asks.
  Future<bool> allowed();

  /// Whether a reminder given to the phone now comes at its moment, and not
  /// at a later one the phone chooses.
  Future<bool> onTime();

  /// Asks him, with the phone's own prompt, to allow notifications, and
  /// answers whether they are allowed afterwards.
  Future<bool> ask();

  /// Has the phone give a reminder at [atUtc]. One already waiting under
  /// [id] is replaced in one step. During a refresh the keeper checks
  /// [onTime] once and passes [exact] for every day. If omitted, the
  /// adapter checks availability and falls back to an inexact alarm.
  Future<void> schedule(int id, {required DateTime atUtc, bool? exact});

  /// Takes back the reminder waiting under [id], if there is one.
  Future<void> takeBack(int id);

  /// The reminders that wait, by number, each with the moment it is for, or
  /// null if that is not known. One the phone has given is not among them. A
  /// restarted phone may have dropped one that is still listed.
  Future<Map<int, DateTime?>> waiting();

  /// He tapped a reminder while the app was running.
  Stream<void> get taps;

  /// Whether a tap on a reminder is what started the app.
  Future<bool> startedTheApp();
}

/// No reminders: the web preview, desktop, and tests that give the app none.
class UnsupportedDevotionalReminders implements DevotionalReminders {
  const UnsupportedDevotionalReminders();

  @override
  bool get supported => false;

  @override
  bool get outlivesRestart => false;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<bool> onTime() async => false;

  @override
  Future<bool> ask() async => false;

  @override
  Future<void> schedule(int id, {required DateTime atUtc, bool? exact}) async {}

  @override
  Future<void> takeBack(int id) async {}

  @override
  Future<Map<int, DateTime?>> waiting() async => const <int, DateTime?>{};

  @override
  Stream<void> get taps => const Stream<void>.empty();

  @override
  Future<bool> startedTheApp() async => false;
}

/// [phone], or none where his file could not be opened: the app does not know
/// his setting then, and must leave what the phone holds as it is.
DevotionalReminders remindersFor(
  DevotionalReminders phone, {
  required bool storageFailed,
}) => storageFailed ? const UnsupportedDevotionalReminders() : phone;

/// The phone's reminders. `main` supplies the phone's own.
final devotionalRemindersProvider = Provider<DevotionalReminders>(
  (ref) => const UnsupportedDevotionalReminders(),
);
