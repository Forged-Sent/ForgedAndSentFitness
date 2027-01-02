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

class _YourTwoCardState extends ConsumerState<YourTwoCard>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  bool _checking = false;
  bool get _active =>
      mounted && identical(widget.model, ref.read(personalHabitsModelProvider));
  ({String habitId, LocalDate day, String message})? _failedCheck;
  LocalDate? _tapAgainOn;

  @override
  void didUpdateWidget(YourTwoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day) {
      if (_failedCheck?.day != widget.day) _failedCheck = null;
      if (_tapAgainOn != widget.day) _tapAgainOn = null;
    }
  }

  Future<void> _check(
    HabitSlot slot,
    PersonalHabit habit, {
    required LocalDate day,
    required bool checked,
  }) async {
    if (!_active || _checking || day != widget.day) return;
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
      if (_active) {
        final failureDay = LocalDate.of(ref.read(clockProvider).now());
        setState(() {
          _failedCheck = (
            habitId: habit.id,
            day: failureDay,
            message: error is PersonalHabitsUnreadable
                ? _unreadableHabits
                : failureDay == day
                ? _saveFailure
                : "The previous day’s habit did not save.",
          );
        });
      }
    } finally {
      if (_active) setState(() => _checking = false);
    }
  }

  Future<void> _openEditor(HabitSlot slot, PersonalHabit? habit) async {
    if (!_active || _checking) return;
    final model = widget.model;
    final saveName = model.nameEditor(slot, habit);
    final saved = await showFsDialog<bool>(
      context,
      builder: (_) => _HabitEditor(
        model: model,
        habit: habit,
        onSave: saveName,
        onRemove: habit == null ? null : () => model.remove(slot, habit),
      ),
    );
    if (_active &&
        saved == true &&
        habit != null &&
        _failedCheck?.habitId == habit.id) {
      setState(() => _failedCheck = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
              onPressed: () {
                if (!_active) return;
                final current = ref.read(provider);
                if (current.hasError && !current.isLoading)
                  ref.invalidate(provider);
              },
            ),
          ] else
            const Text('Loading habits…'),
        ],
      ),
    );
  }

  Widget _habitRow(HabitSlot slot, PersonalHabit habit) {
    final day = widget.day;
    final checked = habit.checkedOn(day);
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
              : () => _check(slot, habit, day: day, checked: !checked),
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

class _HabitEditor extends ConsumerStatefulWidget {
  const _HabitEditor({
    required this.model,
    required this.habit,
    required this.onSave,
    required this.onRemove,
  });

  final PersonalHabitsModel model;
  final PersonalHabit? habit;
  final Future<void> Function(String) onSave;
  final Future<void> Function()? onRemove;

  @override
  ConsumerState<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends ConsumerState<_HabitEditor> {
  bool _obsolete = false;
  bool get _active =>
      mounted &&
      !_obsolete &&
      identical(widget.model, ref.read(personalHabitsModelProvider));

  // A root dialog can outlive its card. Hide the field even during a
  // reverse animation, and leave any other dialog above it undisturbed.
  void _retire() {
    if (_obsolete) return;
    _obsolete = true;
    final route = ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route != null && route.isActive) route.navigator?.removeRoute(route);
    });
  }

  void _close([bool? result]) {
    if (!_active) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.of(context).pop(result);
    } else {
      route.navigator?.removeRoute(route, result);
    }
  }

  bool get _canAct => _active && ModalRoute.of(context)?.isCurrent == true;

  void _confirm(bool remove) {
    if (!_canAct || _saving) return;
    setState(() {
      _confirmRemove = remove;
      _failure = null;
    });
  }

  late final _name = TextEditingController(text: widget.habit?.name);
  final _nameFocus = FocusNode();
  bool _saving = false;
  String? _failure;
  bool _confirmRemove = false;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _saveName() {
    if (!_canAct || _saving || _confirmRemove) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _failure = 'Enter a habit name.');
      return;
    }
    final name = _name.text.replaceAll(
      RegExp(r'[\r\n\x0B\x0C\u0085\u2028\u2029]+'),
      ' ',
    );
    _submit(() => widget.onSave(name));
  }

  Future<void> _submit(Future<void> Function() action) async {
    if (!_canAct || _saving) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await action();
      _close(true);
    } on PersonalHabitStoreFailure catch (error) {
      if (!_active) return;
      setState(() {
        _saving = false;
        _failure = error is PersonalHabitsUnreadable
            ? _unreadableHabits
            : _saveFailure;
      });
      if (!_confirmRemove) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_active && ModalRoute.of(context)?.isCurrent == true) {
            _nameFocus.requestFocus();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(personalHabitsModelProvider, (_, model) {
      if (!identical(model, widget.model)) _retire();
    });
    if (!identical(ref.watch(personalHabitsModelProvider), widget.model))
      _retire();
    if (_obsolete) return const SizedBox.shrink();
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
                focusNode: _nameFocus,
                semanticLabel: 'Habit name',
                hint: 'Read ten pages',
                minLines: 1,
                maxLines: 3,
                maxLength: maxHabitNameLength,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                onEditingComplete: () {},
                onSubmitted: (_) => _saveName(),
                onChanged: (_) {
                  if (_active) setState(() => _failure = null);
                },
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
                    : _saveName,
              ),
            FsButton.ghost(
              label: 'Cancel',
              onPressed: _saving
                  ? null
                  : _confirmRemove
                  ? () => _confirm(false)
                  : () => _close(),
            ),
            if (remove != null && !_confirmRemove)
              FsButton.ghost(
                key: const ValueKey('fs-remove-habit'),
                label: 'Remove habit',
                onPressed: _saving ? null : () => _confirm(true),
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
