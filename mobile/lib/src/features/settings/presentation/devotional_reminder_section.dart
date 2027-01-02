import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_typography.dart';
import '../application/devotional_reminder_keeper.dart';
import '../domain/devotional_reminder.dart';
import 'settings_page.dart' show settingNotSavedNotice;

/// What the section says.
abstract final class ReminderText {
  static const String title = 'Morning devotional';
  static const String remindMe = 'Remind me each morning';
  static const String about =
      'Your phone reminds you of today’s reading. It says nothing about '
      'you, also on a locked screen, and nothing is sent to a server.';
  static const String afterRestart =
      'After your phone restarts or the app updates, open the app once to '
      'keep the reminder.';
  static const String refused =
      'Your phone does not let this app notify you, so the reminder stays '
      'off. Allow notifications for it in your phone’s settings first.';
  static const String notAllowed =
      'This reminder is turned off in your phone’s notification settings, '
      'so none comes.';
  static const String phoneFailed =
      'Your phone did not take this change. Close the app and open it again.';
  static const String loading = 'Loading reminder settings…';
  static const String statusUnknown =
      'Your phone’s reminder status could not be checked. Try again later.';
  static const String settingsUnreadable =
      'Your reminder settings could not be loaded. Close the app and open it again.';
}

/// Settings: the morning devotional's reminder, off until he turns it on.
/// Drawn only where the phone can give one.
class DevotionalReminderSection extends ConsumerStatefulWidget {
  const DevotionalReminderSection({super.key});

  @override
  ConsumerState<DevotionalReminderSection> createState() =>
      _DevotionalReminderSectionState();
}

class _DevotionalReminderSectionState
    extends ConsumerState<DevotionalReminderSection> {
  bool _busy = false;
  int _revision = 0;

  /// What became of his last change on this page.
  ReminderChange _last = ReminderChange.done;

  /// The switch and the time show what the store holds, so they move when
  /// the store has the change.
  bool _valid(
    DevotionalReminder shown,
    DevotionalReminderKeeper keeper,
    int revision,
  ) {
    if (!mounted ||
        _busy ||
        revision != _revision ||
        !identical(keeper, ref.read(devotionalReminderKeeperProvider)))
      return false;
    final state = ref.read(devotionalReminderProvider);
    return !state.isLoading && !state.hasError && state.value == shown;
  }

  Future<void> _change(
    DevotionalReminder reminder,
    DevotionalReminder shown,
    DevotionalReminderKeeper keeper,
    int revision,
  ) async {
    if (!_valid(shown, keeper, revision)) return;
    setState(() => _busy = true);
    final result = await keeper.change(reminder);
    if (!mounted) return;
    if (!identical(keeper, ref.read(devotionalReminderKeeperProvider))) {
      setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _last = result;
    });
  }

  Future<void> _pickTime(
    DevotionalReminder reminder,
    DevotionalReminderKeeper keeper,
    int revision,
  ) async {
    if (!_valid(reminder, keeper, revision)) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: reminder.hour, minute: reminder.minute),
    );
    if (picked == null || !mounted) return;
    await _change(
      reminder.copyWith(hour: picked.hour, minute: picked.minute),
      reminder,
      keeper,
      revision,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    ref.listen(devotionalReminderProvider, (_, _) => _revision++);
    final state = ref.watch(devotionalReminderProvider);
    final reminder = !state.isLoading && !state.hasError ? state.value : null;
    final trouble =
        ref.watch(reminderTroubleProvider).value ?? ReminderTrouble.none;
    final keeper = ref.watch(devotionalReminderKeeperProvider);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);
    final at = reminder == null
        ? null
        : clockTime(DateTime(2000, 1, 1, reminder.hour, reminder.minute));
    final revision = _revision;
    final notice = switch (_last) {
      ReminderChange.notSaved => settingNotSavedNotice,
      ReminderChange.refused when reminder != null && !reminder.on =>
        ReminderText.refused,
      ReminderChange.statusUnknown when reminder != null && !reminder.on =>
        ReminderText.statusUnknown,
      _ => switch (trouble) {
        ReminderTrouble.none => null,
        ReminderTrouble.notAllowed =>
          reminder?.on == true ? ReminderText.notAllowed : null,
        ReminderTrouble.statusUnknown => ReminderText.statusUnknown,
        ReminderTrouble.phoneFailed => ReminderText.phoneFailed,
        ReminderTrouble.settingsUnreadable => ReminderText.settingsUnreadable,
      },
    };

    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FsSectionHead(title: ReminderText.title),
          const SizedBox(height: 4),
          if (reminder == null)
            Semantics(
              liveRegion: true,
              child: Text(
                state.hasError && !state.isLoading
                    ? ReminderText.settingsUnreadable
                    : ReminderText.loading,
                style: note,
              ),
            )
          else ...[
            MergeSemantics(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      ReminderText.remindMe,
                      style: FsText.body.copyWith(color: colors.text),
                    ),
                  ),
                  Switch(
                    key: const ValueKey<String>('fs-reminder'),
                    value: reminder.on,
                    activeThumbColor: colors.onAccent,
                    activeTrackColor: colors.accent,
                    onChanged: _busy
                        ? null
                        : (bool on) => _change(
                            reminder.copyWith(on: on),
                            reminder,
                            keeper,
                            revision,
                          ),
                  ),
                ],
              ),
            ),
            if (reminder.on) ...<Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FsButton.ghost(
                  key: const ValueKey<String>('fs-reminder-time'),
                  label: 'At $at',
                  onPressed: _busy
                      ? null
                      : () => _pickTime(reminder, keeper, revision),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (notice != null && reminder != null) ...<Widget>[
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                notice,
                key: const ValueKey<String>('fs-reminder-notice'),
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(ReminderText.about, style: note),
          if (reminder?.on == true && !keeper.outlivesRestart) ...<Widget>[
            const SizedBox(height: 4),
            Text(ReminderText.afterRestart, style: note),
          ],
        ],
      ),
    );
  }
}
