part of 'workout_page.dart';

class _LiftNoteEditor extends StatefulWidget {
  const _LiftNoteEditor({
    required this.movementName,
    required this.initialText,
    required this.onSave,
  });

  final String movementName;
  final String initialText;
  final Future<bool> Function(String text) onSave;

  @override
  State<_LiftNoteEditor> createState() => _LiftNoteEditorState();
}

class _LiftNoteEditorState extends State<_LiftNoteEditor> {
  late final _text = TextEditingController(text: widget.initialText);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final saved = await widget.onSave(_text.text);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  'The note did not save. Try again.',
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
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
