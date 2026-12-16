import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/event_id.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart' show JournalSource;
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

  /// He has saved today's on the other tab while this page was open.
  static const String another =
      'You have saved one for this Sabbath already. Save again to keep this '
      'one too.';

  /// The page opened by its address and not from the card.
  static const String notToday = 'The self-check is for your Sabbath.';
  static const String doneToday = 'Today’s is in your journal already.';

  /// After a save on a day that is no longer his Sabbath: the Journal page
  /// has no card then to say it.
  static const String saved = 'Saved to your journal.';
  static const String savedNotKept =
      'Added to your journal for now. It is not kept when the app closes.';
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

  /// True once he has been told that today's is saved already: the next save
  /// keeps these answers too.
  bool _toldOfAnother = false;

  /// True once a save was stored after his Sabbath was over.
  bool _savedLate = false;

  /// He has begun: there is something in a box, or on its way to the store.
  /// From then on the boxes stay, also past midnight or once he has saved one
  /// on the other tab.
  bool get _begun =>
      _busy ||
      _attempt != null ||
      _answers.any((answer) => answer.text.trim().isNotEmpty);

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
    // The moment of his tap, taken before anything is waited for: the entry
    // is of that day (Q9), also when midnight passes meanwhile.
    final at = _at ??= ref.read(clockProvider).now();
    if (!_toldOfAnother) {
      // Asked of the store and not of the list this page last heard: the
      // other tab may have saved one a moment ago. One that this page stored
      // itself, its answer lost, is not another.
      setState(() => _busy = true);
      final another = await ref
          .read(journalActionsProvider)
          .hasSelfCheck(LocalDate.of(at), besides: _entryId);
      if (!mounted) return;
      setState(() => _busy = false);
      if (another ?? true) {
        setState(() {
          // Where the journal could not be read, whether he has saved one is
          // not known: nothing is saved unseen, and he can try again.
          _toldOfAnother = another != null;
          _message = another == null
              ? SelfCheckText.failed
              : SelfCheckText.another;
        });
        return;
      }
    }
    final newId = ref.read(eventIdProvider);
    final entryId = _entryId ??= newId();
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
          source: JournalSource.watch,
          prompt: SelfCheck.prompt,
          baseRevision: null,
          knownChanges: Set<String>.of(_sent),
        );
    if (!mounted) return;
    if (result == EntrySave.saved) {
      if (ref.read(sabbathTodayProvider)) {
        widget.onDone();
        return;
      }
      setState(() {
        _busy = false;
        _savedLate = true;
      });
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
    final sabbath = ref.watch(sabbathTodayProvider);
    final entries = ref.watch(journalEntriesProvider);
    final today = ref.watch(todayDateProvider);
    if (_savedLate) {
      return _plain(
        durable ? SelfCheckText.saved : SelfCheckText.savedNotKept,
        durable: durable,
      );
    }
    if (!_begun) {
      final list = entries.value;
      final String? instead;
      if (!sabbath) {
        instead = SelfCheckText.notToday;
      } else if (list == null) {
        instead = entries.hasError
            ? 'Your journal could not be read.'
            : 'Loading your journal…';
      } else {
        instead = SelfCheck.doneOn(list, today)
            ? SelfCheckText.doneToday
            : null;
      }
      if (instead != null) return _plain(instead, durable: durable);
    }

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

  Widget _plain(String message, {required bool durable}) => ListView(
    padding: const EdgeInsets.fromLTRB(
      FsSpacing.page,
      20,
      FsSpacing.page,
      FsSpacing.pageBottom,
    ),
    children: <Widget>[
      FsPageBar(onBack: widget.onDone, trailing: 'Sabbath'),
      const SizedBox(height: FsSpacing.block),
      Semantics(
        container: true,
        liveRegion: true,
        child: Text(
          message,
          key: const ValueKey<String>('fs-self-check-plain'),
          style: FsText.body.copyWith(color: FsColors.of(context).text),
        ),
      ),
      if (!durable) ...<Widget>[
        const SizedBox(height: 10),
        Text(
          journalNotSavedNotice,
          style: FsText.bodySmall.copyWith(color: FsColors.of(context).danger),
        ),
      ],
    ],
  );
}
