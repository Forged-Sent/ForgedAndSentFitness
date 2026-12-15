import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/event_id.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/self_check.dart';
import 'journal_view_model.dart';

/// What the self-check page says.
abstract final class SelfCheckText {
  static const String private =
      'Private, like everything in your journal. Only you can read it. It '
      'is never shared and never scored.';

  /// The prototype's question, without its count of rough sleep and high
  /// stress: the app stores nothing about his body.
  static const String guardTitle = 'Guard yourself this week';
  static const String guard =
      'Where do you need a hedge this week: sleep, your phone at night, what '
      'you watch, your time with God?';
  static const String empty = 'Answer at least one first.';
  static const String failed =
      'That did not save. Your answers are still here. Try again.';
}

/// The Sabbath self-check: three questions, a box under each, and "Save
/// privately", which makes one entry in his journal. It has no share button.
/// Leaving without saving keeps nothing, as on the entry page.
class SelfCheckPage extends ConsumerStatefulWidget {
  const SelfCheckPage({super.key, required this.onDone});

  /// Returns to the Journal page.
  final VoidCallback onDone;

  @override
  ConsumerState<SelfCheckPage> createState() => _SelfCheckPageState();
}

class _SelfCheckPageState extends ConsumerState<SelfCheckPage> {
  final List<TextEditingController> _answers = <TextEditingController>[
    for (final _ in SelfCheck.questions) TextEditingController(),
  ];

  /// The entry's id and time, made at the first save attempt and kept
  /// through every retry, so a retry can never make a second entry.
  String? _entryId;
  DateTime? _at;

  /// The last save sent and not known to have been stored. The same words
  /// again send the same change.
  ({String changeId, String text})? _attempt;
  final Set<String> _sent = <String>{};

  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    for (final answer in _answers) {
      answer.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final text = SelfCheck.entryText(<String>[
      for (final answer in _answers) answer.text,
    ]);
    if (text == null) {
      setState(() => _message = SelfCheckText.empty);
      return;
    }
    final newId = ref.read(eventIdProvider);
    final entryId = _entryId ??= newId();
    final at = _at ??= ref.read(clockProvider).now();
    final attempt = _attempt?.text == text
        ? _attempt!
        : (changeId: newId(), text: text);
    _attempt = attempt;
    _sent.add(attempt.changeId);
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await ref
        .read(journalActionsProvider)
        .save(
          changeId: attempt.changeId,
          entryId: entryId,
          text: text,
          at: at,
          prompt: SelfCheck.prompt,
          baseRevision: null,
          knownChanges: Set<String>.of(_sent),
        );
    if (!mounted) return;
    if (result == EntrySave.saved) {
      widget.onDone();
      return;
    }
    setState(() {
      _busy = false;
      if (result == EntrySave.separate) {
        // Stored after all, and changed or deleted in his journal since:
        // these words become an entry of their own at the next save.
        _entryId = null;
        _at = null;
        _attempt = null;
        _sent.clear();
        _message = journalSeparateNotice;
      } else {
        _message = SelfCheckText.failed;
      }
    });
  }

  void _leave() {
    if (!_busy) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final durable = ref.watch(journalDurableProvider);
    final small = FsText.bodySmall.copyWith(color: colors.textMuted);

    // Not a lazy list, as on the entry page: every control exists for a
    // screen reader, and a box keeps its words, whether or not it is on
    // screen.
    final page = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsPageBar(onBack: _leave, trailing: 'Sabbath'),
          const SizedBox(height: FsSpacing.block),
          const FsSectionHead(title: 'Be watchful'),
          const SizedBox(height: 10),
          Text(SelfCheckText.private, style: small),
          for (final (i, question) in SelfCheck.questions.indexed) ...<Widget>[
            const SizedBox(height: 18),
            // The box under it carries the question for a screen reader.
            ExcludeSemantics(
              child: Text(
                question,
                style: FsText.scriptureSmall.copyWith(color: colors.text),
              ),
            ),
            const SizedBox(height: 8),
            FsTextArea(
              key: ValueKey<String>('fs-self-check-box-$i'),
              controller: _answers[i],
              semanticLabel: question,
              maxLength: SelfCheck.answerLength,
              minLines: 3,
              enabled: !_busy,
            ),
          ],
          const SizedBox(height: FsSpacing.block),
          Semantics(
            header: true,
            child: Text(
              SelfCheckText.guardTitle,
              style: FsText.body.copyWith(
                color: colors.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            SelfCheckText.guard,
            style: FsText.body.copyWith(color: colors.text),
          ),
          if (!durable) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              journalNotSavedNotice,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ],
          Semantics(
            liveRegion: true,
            child: _message == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _message!,
                      key: const ValueKey<String>('fs-self-check-message'),
                      style: FsText.bodySmall.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          FsButton(
            key: const ValueKey<String>('fs-self-check-save'),
            label: _busy ? 'Saving…' : 'Save privately',
            onPressed: _busy ? null : _save,
          ),
          const SizedBox(height: 10),
          FsButton.ghost(
            key: const ValueKey<String>('fs-self-check-close'),
            label: 'Close',
            onPressed: _busy ? null : widget.onDone,
          ),
        ],
      ),
    );
    // While a save is on its way he stays: if it fails, his answers and the
    // line that says so must still be here.
    return PopScope(canPop: !_busy, child: page);
  }
}
