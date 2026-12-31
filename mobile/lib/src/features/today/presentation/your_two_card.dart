import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_box_row.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_typography.dart';
import '../domain/personal_habit.dart';
import 'personal_habits_model.dart';

const _saveFailure = 'That did not save. Try again.';
const _unreadableHabits = 'Your saved habits could not be read.';
const _dayChanged = 'The day changed. Tap the habit again.';

class YourTwoCard extends ConsumerStatefulWidget {
  const YourTwoCard({super.key, required this.day, required this.model});

  final LocalDate day;
  final PersonalHabitsModel model;

  @override
  ConsumerState<YourTwoCard> createState() => _YourTwoCardState();
}

class _YourTwoCardState extends ConsumerState<YourTwoCard> {
  bool _checking = false;
  ({String habitId, LocalDate day, String message})? _failedCheck;
  LocalDate? _tapAgainOn;

  @override
  void didUpdateWidget(YourTwoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day) {
      _failedCheck = null;
      if (_tapAgainOn != widget.day) _tapAgainOn = null;
    }
  }

  Future<void> _check(
    HabitSlot slot,
    PersonalHabit habit, {
    required bool checked,
  }) async {
    if (_checking) return;
    final day = widget.day;
    final now = LocalDate.of(ref.read(clockProvider).now());
    if (now != day) {
      setState(() => _tapAgainOn = now);
      ref.read(todayDateProvider.notifier).refresh();
      return;
    }
    setState(() {
      _checking = true;
      _tapAgainOn = null;
      if (_failedCheck?.habitId == habit.id) _failedCheck = null;
    });
    try {
      await widget.model.setChecked(slot, habit, day, checked: checked);
    } on PersonalHabitStoreFailure catch (error) {
      if (mounted && widget.day == day) {
        setState(() {
          _failedCheck = (
            habitId: habit.id,
            day: day,
            message: error is PersonalHabitsUnreadable
                ? _unreadableHabits
                : _saveFailure,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _openEditor(HabitSlot slot, PersonalHabit? habit) async {
    final model = widget.model;
    final saveName = model.nameEditor(slot, habit);
    final saved = await showFsDialog<bool>(
      context,
      builder: (_) => _HabitEditor(
        habit: habit,
        onSave: saveName,
        onRemove: habit == null ? null : () => model.remove(slot, habit),
      ),
    );
    if (mounted &&
        saved == true &&
        habit != null &&
        _failedCheck?.habitId == habit.id) {
      setState(() => _failedCheck = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = personalHabitsProvider(widget.model);
    final state = ref.watch(provider);
    final habits = state.isLoading ? null : state.asData?.value;
    final colors = FsColors.of(context);
    return FsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FsSectionHead(title: 'Your two'),
          const SizedBox(height: FsSectionSpacing.rows),
          if (habits != null) ...[
            if (habits.count < HabitSlot.values.length) ...[
              Text(
                'Choose habits you want to build. For example, read ten pages.',
                style: FsText.bodySmall.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: FsSectionSpacing.rows),
            ],
            if (_tapAgainOn == widget.day) ...[
              const _HabitError(message: _dayChanged),
              const SizedBox(height: FsSectionSpacing.rows),
            ],
            for (final slot in HabitSlot.values) ...[
              if (slot != HabitSlot.first)
                const SizedBox(height: FsSectionSpacing.rows),
              if (habits[slot] case final habit?)
                _habitRow(slot, habit)
              else
                FsButton.ghost(
                  key: ValueKey('fs-add-habit-${slot.name}'),
                  label: 'Add a habit',
                  semanticLabel: 'Add habit ${slot.index + 1}',
                  onPressed: _checking ? null : () => _openEditor(slot, null),
                ),
            ],
          ] else if (state.hasError && !state.isLoading) ...[
            _HabitError(
              message: state.error is PersonalHabitsUnreadable
                  ? _unreadableHabits
                  : 'Your habits could not be loaded.',
            ),
            const SizedBox(height: FsSectionSpacing.rows),
            FsButton.ghost(
              label: 'Try again',
              onPressed: () => ref.invalidate(provider),
            ),
          ] else
            const Text('Loading habits…'),
        ],
      ),
    );
  }

  Widget _habitRow(HabitSlot slot, PersonalHabit habit) {
    final checked = habit.checkedOn(widget.day);
    final failed = _failedCheck;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FsBoxRow(
          key: ValueKey('fs-habit-box-${slot.name}'),
          command: 'Habit ${slot.index + 1}',
          title: habit.name,
          subtitle: checked ? 'Done today' : 'Check when done',
          checked: checked,
          onTap: _checking
              ? null
              : () => _check(slot, habit, checked: !checked),
        ),
        if (failed != null &&
            failed.habitId == habit.id &&
            failed.day == widget.day) ...[
          const SizedBox(height: FsSectionSpacing.rows),
          _HabitError(message: failed.message),
        ],
        const SizedBox(height: FsSectionSpacing.rows),
        Align(
          alignment: Alignment.centerRight,
          child: FsButton.mini(
            key: ValueKey('fs-edit-habit-${slot.name}'),
            label: 'Edit',
            semanticLabel: 'Edit ${habit.name}',
            onPressed: _checking ? null : () => _openEditor(slot, habit),
          ),
        ),
      ],
    );
  }
}

class _HabitEditor extends StatefulWidget {
  const _HabitEditor({
    required this.habit,
    required this.onSave,
    required this.onRemove,
  });

  final PersonalHabit? habit;
  final Future<void> Function(String) onSave;
  final Future<void> Function()? onRemove;

  @override
  State<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<_HabitEditor> {
  late final _name = TextEditingController(text: widget.habit?.name);
  bool _saving = false;
  String? _failure;
  bool _confirmRemove = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit(Future<void> Function() action) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } on PersonalHabitStoreFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failure = error is PersonalHabitsUnreadable
            ? _unreadableHabits
            : _saveFailure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final remove = widget.onRemove;
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FsDialog(
          title: _confirmRemove
              ? 'Remove this habit?'
              : widget.habit == null
              ? 'Add a habit'
              : 'Edit habit',
          children: [
            if (_confirmRemove)
              const Text('This removes the habit and its past checks.')
            else
              FsTextArea(
                key: const ValueKey('fs-habit-name'),
                controller: _name,
                semanticLabel: 'Habit name',
                hint: 'Read ten pages',
                minLines: 1,
                maxLines: 3,
                maxLength: maxHabitNameLength,
                enabled: !_saving,
                onChanged: (_) => setState(() {}),
              ),
            if (_failure case final message?) ...[
              const SizedBox(height: FsSectionSpacing.rows),
              _HabitError(message: message),
            ],
          ],
          actions: [
            if (_confirmRemove && remove != null)
              FsButton(
                key: const ValueKey('fs-confirm-remove-habit'),
                label: 'Remove habit',
                onPressed: _saving ? null : () => _submit(remove),
              )
            else
              FsButton(
                key: const ValueKey('fs-save-habit'),
                label: 'Save habit',
                onPressed: _saving || _name.text.trim().isEmpty
                    ? null
                    : () => _submit(() => widget.onSave(_name.text)),
              ),
            FsButton.ghost(
              label: 'Cancel',
              onPressed: _saving
                  ? null
                  : _confirmRemove
                  ? () => setState(() {
                      _confirmRemove = false;
                      _failure = null;
                    })
                  : () => Navigator.of(context).pop(),
            ),
            if (remove != null && !_confirmRemove)
              FsButton.ghost(
                key: const ValueKey('fs-remove-habit'),
                label: 'Remove habit',
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _confirmRemove = true;
                        _failure = null;
                      }),
              ),
          ],
        ),
      ),
    );
  }
}

class _HabitError extends StatelessWidget {
  const _HabitError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Text(
      message,
      style: FsText.bodySmall.copyWith(color: FsColors.of(context).danger),
    ),
  );
}
