part of 'workout_page.dart';

/// The editor lives on the root navigator. Its owner is the workout page,
/// even if the list recycles the row while the keyboard is open.
class _LiftNoteOpening {
  _LiftNoteOpening(this.exercise);

  final SessionExercise exercise;
  ModalRoute<void>? route;
  bool retired = false;

  bool hasLiftIn(WorkoutSession? session) =>
      session != null &&
      !session.finished &&
      session.exercises.any(
        (row) => row.id == exercise.id && row.movementId == exercise.movementId,
      );

  void retire() {
    retired = true;
    final closing = route;
    if (closing == null) return;
    route = null;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (closing.isActive) closing.navigator?.removeRoute(closing);
      })
      ..ensureVisualUpdate();
  }
}

class _LiftNoteEditor extends ConsumerStatefulWidget {
  const _LiftNoteEditor({
    required this.store,
    required this.movementName,
    required this.initialText,
    required this.onSave,
  });

  final LocalStore store;
  final String movementName;
  final String initialText;
  final Future<bool> Function(String text) onSave;

  @override
  ConsumerState<_LiftNoteEditor> createState() => _LiftNoteEditorState();
}

class _LiftNoteEditorState extends ConsumerState<_LiftNoteEditor> {
  late final _text = TextEditingController(text: widget.initialText);
  bool _saving = false;
  bool _failed = false;

  bool get _storeIsCurrent =>
      identical(ref.read(localStoreProvider), widget.store);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!mounted || _saving || !_storeIsCurrent) return;
    final route = ModalRoute.of<void>(context);
    if (route == null || !route.isCurrent) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final saved = await widget.onSave(_text.text);
    if (!mounted || !_storeIsCurrent || !route.isActive) return;
    if (saved) {
      // A successful save may return while another dialog covers this one.
      if (route.isCurrent) {
        route.navigator?.pop();
      } else {
        route.navigator?.removeRoute(route);
      }
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  void _cancel() {
    if (!mounted || _saving || !_storeIsCurrent) return;
    final route = ModalRoute.of<void>(context);
    if (route != null && route.isCurrent) route.navigator?.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(ref.watch(localStoreProvider), widget.store)) {
      // Hide the old draft immediately. Remove this editor after the frame,
      // even when another route is above it or a save is still pending.
      final route = ModalRoute.of<void>(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _text.clear();
        if (route != null && route.isActive) {
          route.navigator?.removeRoute(route);
        }
      });
      return const SizedBox.shrink();
    }
    final colors = FsColors.of(context);
    final canSave =
        !_saving &&
        (_text.text.trim().isNotEmpty || widget.initialText.isNotEmpty);
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FsDialog(
          title: 'Note for next time',
          children: <Widget>[
            Text(
              widget.movementName,
              style: FsText.body.copyWith(color: colors.text),
            ),
            const SizedBox(height: FsSpacing.card),
            FsTextArea(
              key: const ValueKey<String>('fs-lift-note-text'),
              controller: _text,
              semanticLabel: 'Note for next time on ${widget.movementName}',
              hint: 'A reminder for the next time you do this lift.',
              minLines: 2,
              maxLines: 5,
              maxLength: maxLiftNoteLength,
              enabled: !_saving,
              onChanged: (_) => setState(() {}),
            ),
            if (_failed) ...<Widget>[
              const SizedBox(height: FsSpacing.card),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Could not confirm the note. Try again or reopen it to check for changes.',
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ),
            ],
          ],
          actions: <Widget>[
            FsButton(
              key: const ValueKey<String>('fs-save-lift-note'),
              label: _saving ? 'Saving note…' : 'Save note',
              onPressed: canSave ? _save : null,
            ),
            FsButton(
              label: 'Cancel',
              variant: FsButtonVariant.ghost,
              onPressed: _saving ? null : _cancel,
            ),
          ],
        ),
      ),
    );
  }
}
