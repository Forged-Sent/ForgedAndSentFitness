import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../../../core/event_id.dart';
import '../../../core/stay_while_busy.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart' show JournalMoment;
import '../domain/self_check.dart';
import 'journal_view_model.dart';

/// What the self-check page says.
abstract final class SelfCheckText {
  static const String private =
      'Private, like everything in your journal. Only you can read it. It '
      'stays private when you save it and is never scored.';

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
  JournalMoment? _at;

  /// Eligibility stays with the draft. It does not date the entry.
  LocalDate? _draftSabbath;
  Object? _formToken;
  Object? _viewToken;
  LocalStore? _store;
  bool _expired = false;

  /// The last save sent and not known to have been stored. The same words
  /// again send the same change.
  ({String changeId, String text})? _attempt;
  final Set<String> _sent = <String>{};

  /// True once he has been told that today's is saved already: the next save
  /// keeps these answers too.
  bool _toldOfAnother = false;

  /// A save finished after his Sabbath or while this page was covered.
  bool _savedLate = false;

  /// He has begun: there is something in a box, or on its way to the store.
  /// From then on the boxes stay, also past midnight or once he has saved one
  /// on the other tab.
  bool get _begun =>
      _busy ||
      _attempt != null ||
      _draftSabbath != null ||
      _answers.any((answer) => answer.text.trim().isNotEmpty);

  final StayWhileBusy _stay = StayWhileBusy();
  bool get _busy => _stay.busy;
  set _busy(bool value) => _stay.busy = value;
  bool _leaving = false;
  Uri? _saveLocation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stay.follow(context);
  }

  String? _message;

  @override
  void dispose() {
    _stay.dispose();
    for (final answer in _answers) {
      answer.dispose();
    }
    super.dispose();
  }

  bool _isCurrent(LocalStore store) =>
      mounted && !_expired && identical(store, ref.read(localStoreProvider));

  bool get _onScreen {
    if (!mounted ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true)
      return false;
    final shell = ModalRoute.of(Navigator.of(context).context);
    return (shell == null || shell.isCurrent) &&
        !Navigator.of(context, rootNavigator: true).canPop();
  }

  Uri? get _currentLocation =>
      GoRouter.maybeOf(context)?.routerDelegate.currentConfiguration.uri;

  bool _onScreenAt(Uri? location) => _onScreen && _currentLocation == location;

  void _rememberDraftDay(LocalStore store, Object form, LocalDate? shownDay) {
    if (!_isCurrent(store) || !identical(_formToken, form) || _at != null)
      return;
    final day = LocalDate.of(ref.read(clockProvider).now());
    if (_answers.every((answer) => answer.text.trim().isEmpty)) {
      // Erasing on the Sabbath abandons an unstarted draft. After midnight,
      // keep an already-started draft's eligibility while he rewrites it.
      if (_draftSabbath == day) _draftSabbath = null;
    } else if (_draftSabbath == null) {
      // The clock can cross midnight before this still-visible form rebuilds.
      _draftSabbath =
          shownDay ?? (ref.read(sabbathOnProvider(day)) ? day : null);
    }
  }

  Future<void> _save(LocalStore store, Object form, Uri? location) async {
    if (_busy ||
        _savedLate ||
        !_isCurrent(store) ||
        !identical(_formToken, form) ||
        !_onScreenAt(location))
      return;
    final text = SelfCheck.entryText(<String>[
      for (final answer in _answers) answer.text,
    ]);
    if (text == null) {
      setState(() => _message = SelfCheckText.empty);
      return;
    }
    _saveLocation = location;
    final now = JournalMoment.capture(ref.read(clockProvider).now());
    final sabbath =
        _draftSabbath ??
        (ref.read(sabbathOnProvider(now.day)) ? now.day : null);
    if (sabbath == null) {
      setState(() => _message = SelfCheckText.notToday);
      return;
    }
    _draftSabbath = sabbath;
    // The Sabbath lets him keep the draft. Its entry is dated by his
    // first valid Save tap, even if that tap is after midnight.
    final at = _at ??= now;
    final newId = ref.read(eventIdProvider);
    final entryId = _entryId ??= newId();
    final attempt = _attempt?.text == text
        ? _attempt!
        : (changeId: newId(), text: text);
    _attempt = attempt;
    final previous = Set<String>.of(_sent);
    _sent.add(attempt.changeId);
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await ref
        .read(journalActionsProvider)
        .saveSelfCheck(
          store: store,
          isCurrent: () => _isCurrent(store),
          changeId: attempt.changeId,
          entryId: entryId,
          text: text,
          at: at,
          sabbath: sabbath,
          knownChanges: previous,
          confirmedAnother: _toldOfAnother,
        );
    if (!_isCurrent(store)) return;
    setState(() {
      switch (result) {
        case SelfCheckSave.saved:
          final currentDay = LocalDate.of(ref.read(clockProvider).now());
          if (currentDay == at.day &&
              ref.read(sabbathOnProvider(currentDay)) &&
              _onScreenAt(location)) {
            _leaving = true;
          } else {
            _savedLate = true;
          }
        case SelfCheckSave.confirmAnother:
          _toldOfAnother = true;
          _message = SelfCheckText.another;
        case SelfCheckSave.separate:
          _entryId = null;
          _at = null;
          _attempt = null;
          _sent.clear();
          _toldOfAnother = false;
          _message =
              'That entry changed or was deleted. Your answers are still here. Save again to keep these answers separately.';
        case SelfCheckSave.failed:
          _message = SelfCheckText.failed;
      }
    });
    if (!_leaving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_isCurrent(store)) setState(() => _busy = false);
      });
    }
  }

  void _leave(LocalStore store, Object view, Uri? location) {
    if (!mounted ||
        _busy ||
        !identical(_viewToken, view) ||
        !identical(store, ref.read(localStoreProvider)) ||
        !_onScreenAt(location))
      return;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    _formToken = null;
    final store = ref.watch(localStoreProvider);
    final view = _viewToken = Object();
    final location = _currentLocation;
    void leave() => _leave(store, view, location);
    _store ??= store;
    final durable = ref.watch(journalDurableProvider);
    if (!_expired && !identical(_store, store)) {
      _expired = true;
      _leaving = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final answer in _answers) {
          answer.clear();
        }
        _attempt = null;
        _draftSabbath = null;
        _at = null;
        _busy = false;
      });
    }
    if (_expired)
      return _plain(
        'This self-check is no longer open.',
        durable: durable,
        onBack: leave,
      );
    if (_leaving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isCurrent(store) || !_leaving) return;
        if (!_onScreenAt(_saveLocation)) {
          setState(() {
            _leaving = false;
            _savedLate = true;
            _busy = false;
          });
          return;
        }
        _leaving = false;
        widget.onDone();
      });
    }
    final colors = FsColors.of(context);
    final small = FsText.bodySmall.copyWith(color: colors.textMuted);
    final sabbath = ref.watch(sabbathTodayProvider);
    final entries = ref.watch(journalEntriesProvider);
    final today = ref.watch(todayDateProvider);
    if (_savedLate) {
      final provider = savedEntryProvider(_entryId!);
      final saved = ref.watch(provider);
      final status = saved.isLoading
          ? 'Loading your journal…'
          : saved.hasError
          ? 'Your journal could not be read.'
          : saved.value?.entry == null
          ? 'This entry is no longer in your journal.'
          : durable
          ? SelfCheckText.saved
          : SelfCheckText.savedNotKept;
      return _plain(
        status,
        durable: durable,
        onBack: leave,
        onRetry: !saved.isLoading && saved.hasError
            ? () {
                if (_isCurrent(store)) ref.invalidate(provider);
              }
            : null,
      );
    }
    if (!_begun) {
      final list = entries.value;
      final String? instead;
      if (!sabbath) {
        instead = SelfCheckText.notToday;
      } else if (entries.hasError || entries.isLoading || list == null) {
        instead = entries.hasError
            ? 'Your journal could not be read.'
            : 'Loading your journal…';
      } else {
        instead = SelfCheck.doneOn(list, today)
            ? SelfCheckText.doneToday
            : null;
      }
      if (instead != null) {
        return _plain(
          instead,
          durable: durable,
          onBack: leave,
          onRetry: sabbath && entries.hasError
              ? () {
                  if (_isCurrent(store)) ref.invalidate(journalEntriesProvider);
                }
              : null,
        );
      }
    }

    final form = _formToken = Object();
    final shownDay = _draftSabbath ?? (sabbath ? today : null);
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
          FsPageBar(onBack: leave, trailing: 'Sabbath'),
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
              onChanged: (_) => _rememberDraftDay(store, form, shownDay),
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
            onPressed: _busy ? null : () => _save(store, form, location),
          ),
          const SizedBox(height: 10),
          FsButton.ghost(
            key: const ValueKey<String>('fs-self-check-close'),
            label: 'Close',
            onPressed: _busy ? null : leave,
          ),
        ],
      ),
    );
    // While a save is on its way he stays: if it fails, his answers and the
    // line that says so must still be here.
    return page;
  }

  Widget _plain(
    String message, {
    required bool durable,
    required VoidCallback onBack,
    VoidCallback? onRetry,
  }) => ListView(
    padding: const EdgeInsets.fromLTRB(
      FsSpacing.page,
      20,
      FsSpacing.page,
      FsSpacing.pageBottom,
    ),
    children: <Widget>[
      FsPageBar(onBack: onBack, trailing: 'Sabbath'),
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
      if (onRetry != null) ...[
        const SizedBox(height: FsSpacing.heroGap),
        FsButton.ghost(label: 'Try again', onPressed: onRetry),
      ],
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
