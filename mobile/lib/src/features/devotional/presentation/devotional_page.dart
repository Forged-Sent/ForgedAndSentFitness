import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_hero_header.dart';
import '../../../design/fs_icons.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_ruled.dart';
import '../../../design/fs_scripture.dart';
import '../../../design/fs_segmented.dart';
import '../../../design/fs_tag.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../../journal/presentation/write_it_down.dart';
import '../../today/presentation/today_page.dart' show notSavedNotice;
import '../../today/presentation/today_view_model.dart';
import '../domain/devotional.dart';

/// How close to the bottom counts as the end, in logical pixels. The
/// prototype's `devoScroll` uses the same margin.
const double _endMargin = 12;

/// The page is always at least this much taller than the screen, so even a
/// short reading has to be scrolled before Amen. The prototype's `sizeDevo`.
const double _extraHeight = 220;

/// What the reading says when the day changed while it was open, so he
/// knows why he is looking at another reading with Amen locked again.
const String newDayNotice = 'It is a new day. This is today’s reading.';

/// How a reading's tag is drawn. The tags are shown and nothing more, as
/// in the prototype.
FsTag _pill(ReadingTag tag) => switch (tag) {
  ReadingTag.sent => FsTag(
    key: const ValueKey<String>('fs-tag-sent'),
    label: tag.label,
    icon: FsIcons.sent,
  ),
  ReadingTag.spiritLed => FsTag(
    key: const ValueKey<String>('fs-tag-spirit'),
    label: tag.label,
    icon: FsIcons.flame,
    tone: FsTagTone.gold,
  ),
};

/// Today's reading. Scrolling to the end enables Amen; Amen checks the
/// devotional box and returns to Today; "Amen. Undo" clears it again.
class DevotionalPage extends ConsumerStatefulWidget {
  const DevotionalPage({
    super.key,
    required this.onBack,
    required this.onOpenJournal,
  });

  /// Returns to Today.
  final VoidCallback onBack;

  /// Opens his private journal, from the "Write it down" box.
  final VoidCallback onOpenJournal;

  @override
  ConsumerState<DevotionalPage> createState() => _DevotionalPageState();
}

enum _SaveFailure { amen, undo }

/// The headings of the reading he can go back to, in page order.
enum _Spot {
  prayer('Open in prayer'),
  reading('Reading'),
  inJesus('In Jesus'),
  reflect('Reflect'),
  act('Act'),
  write('Write it down');

  const _Spot(this.label);

  final String label;
}

class _DevotionalPageState extends ConsumerState<DevotionalPage> {
  final ScrollController _scroll = ScrollController();
  final Map<_Spot, GlobalKey> _headings = <_Spot, GlobalKey>{
    for (final spot in _Spot.values) spot: GlobalKey(),
  };
  final Map<_Spot, FocusNode> _focuses = <_Spot, FocusNode>{
    for (final spot in _Spot.values) spot: FocusNode(),
  };

  /// The open section menu, or null.
  Route<_Spot>? _menu;

  /// Changes whenever an earlier section button must stop working.
  Object _sectionEpoch = Object();

  /// True once he has used the section menu on this reading. Kept only in
  /// memory: it offers the menu at the top of the page too.
  bool _revisited = false;
  bool _returnToReflect = false;
  Object? _navigation;

  /// The date of the reading he has scrolled to its end, or null. Amen is
  /// unlocked only while the reading on screen is of that date and that date
  /// is today. It stays unlocked if he scrolls back up, as in the prototype,
  /// and is cleared whenever the day or the reading on screen changes.
  LocalDate? _endReachedOn;

  /// Decision Q7: the verse opens in the BSB every time.
  Translation _translation = Translation.bsb;

  /// Changes when a different reading or store replaces the displayed one.
  Object _readingSession = Object();

  _SaveFailure? _saveFailure;

  /// Pending writes still belong to the store and day where they began.
  final _saving = <(LocalStore, LocalDate)>{};

  /// True once the reading changed under him because the day did, so the
  /// page can say why it is back at the top with Amen locked.
  bool _newDay = false;

  @override
  void dispose() {
    _closeMenu();
    for (final focus in _focuses.values) {
      focus.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  // The Today navigator can still have this page on top while a dialog
  // covers the whole tab shell on the root navigator.
  bool get _readingIsVisible {
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) != true) {
      return false;
    }
    final shell = ModalRoute.of(Navigator.of(context).context);
    return shell == null || shell.isCurrent;
  }

  void _navigateReading(TodayView shown, {required bool toVerse}) {
    if (!toVerse && !_returnToReflect) return;
    _jumpTo(
      shown,
      toVerse ? _Spot.reading : _Spot.reflect,
      returnToReflect: toVerse,
    );
  }

  /// Whether the reading [shown] is today's, read to its end and in front.
  bool _canJump(TodayView shown) =>
      mounted &&
      _isShownReading(shown) &&
      LocalDate.of(ref.read(clockProvider).now()) == shown.date &&
      _endReachedOn == shown.date &&
      _readingIsVisible;

  /// Removes the section menu, and only that route. It waits for the frame
  /// to end, because a store can change while widgets are being built.
  void _closeMenu() {
    final menu = _menu;
    if (menu == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (menu.isActive) menu.navigator?.removeRoute(menu);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _resetSections() {
    _sectionEpoch = Object();
    _revisited = false;
    _closeMenu();
  }

  Future<void> _openSections(
    TodayView shown,
    Object session,
    Object epoch,
  ) async {
    bool current() =>
        _isCurrentReading(shown, session) && identical(_sectionEpoch, epoch);
    if (_menu != null || !current() || !_canJump(shown)) return;
    // Leave a keyboard-focused opener in the page's focus history. Close
    // and Back then restore that button. Do not reopen a draft's keyboard.
    final focused = FocusManager.instance.primaryFocus;
    if (focused?.context?.findAncestorWidgetOfExactType<EditableText>() !=
        null) {
      focused?.unfocus();
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    late final DialogRoute<_Spot> route;
    void close([_Spot? spot]) {
      if (route.isCurrent) route.navigator?.pop(spot);
    }

    final traversal = WidgetOrderTraversalPolicy(
      requestFocusCallback:
          (node, {alignmentPolicy, alignment, duration, curve}) {
            final target = node.context;
            if (target == null) return;
            node.requestFocus();
            // A wrap can put the next choice off the opposite end of the menu.
            Scrollable.ensureVisible(
              target,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
            );
            Scrollable.ensureVisible(
              target,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
          },
    );
    route = DialogRoute<_Spot>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierDismissible: false,
      barrierColor: FsDialog.scrim,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      builder: (BuildContext context) => FocusTraversalGroup(
        policy: traversal,
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          includeSemantics: false,
          child: FsDialog(
            title: 'Revisit a section',
            actions: <Widget>[
              for (final spot in _Spot.values)
                if (spot != _Spot.inJesus || shown.reading?.inJesus != null)
                  FsButton.ghost(
                    key: ValueKey<String>('fs-section-${spot.name}'),
                    label: spot.label,
                    onPressed: () => close(spot),
                  ),
              FsButton.mini(
                key: const ValueKey<String>('fs-section-close'),
                label: 'Close',
                onPressed: close,
              ),
            ],
            children: const <Widget>[],
          ),
        ),
      ),
    );
    _menu = route;
    unawaited(navigator.push(route));
    // Wait until the dialog has left, so the heading can take focus.
    final spot = await route.completed;
    if (identical(_menu, route)) _menu = null;
    if (spot == null || !mounted || !current()) return;
    _jumpTo(shown, spot);
  }

  Widget _revisitButton(TodayView shown, Object session, String key) {
    final epoch = _sectionEpoch;
    return FsButton.ghost(
      key: ValueKey<String>(key),
      label: 'Revisit a section',
      onPressed: () => _openSections(shown, session, epoch),
    );
  }

  /// Scrolls to a heading already on the page. [returnToReflect] is null
  /// for a jump from the section menu.
  void _jumpTo(TodayView shown, _Spot spot, {bool? returnToReflect}) {
    if (!_canJump(shown)) return;
    final request = Object();
    _navigation = request;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (returnToReflect == null) {
        _revisited = true;
      } else {
        _returnToReflect = returnToReflect;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_navigation, request) ||
          !_isShownReading(shown) ||
          LocalDate.of(ref.read(clockProvider).now()) != shown.date ||
          _endReachedOn != shown.date ||
          !_readingIsVisible)
        return;
      final target = _headings[spot]!.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(target);
      final focus = _focuses[spot]!;
      final marker = target.findRenderObject();
      focus.requestFocus();
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              identical(_navigation, request) &&
              _isShownReading(shown) &&
              LocalDate.of(ref.read(clockProvider).now()) == shown.date &&
              _endReachedOn == shown.date &&
              _readingIsVisible &&
              focus.hasPrimaryFocus &&
              marker != null &&
              marker.attached) {
            marker.sendSemanticsEvent(const FocusSemanticEvent());
          }
        });
      }
    });
  }

  /// [shown] is the view he scrolled. Its store and date must still match
  /// the displayed reading before the scroll can unlock Amen.
  void _onMetrics(ScrollMetrics metrics, TodayView shown) {
    if (_endReachedOn == shown.date) return;
    if (metrics.maxScrollExtent <= 0 ||
        metrics.pixels >= metrics.maxScrollExtent - _endMargin) {
      // Scroll notifications arrive during layout; change state after it.
      // By then the page may be showing another reading: the end counts
      // only if the reading he scrolled is still the one on screen. It is
      // kept with that reading's date, so it never unlocks another one.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _endReachedOn == shown.date) return;
        if (!_isShownReading(shown)) return;
        setState(() => _endReachedOn = shown.date);
      });
    }
  }

  /// Past midnight the page shows the new day's reading, which has not
  /// been read: back to the top, BSB, and Amen locked again.
  void _onNewDay(LocalDate? previous, LocalDate next) {
    if (previous == next) return;
    setState(() {
      _resetSections();
      _endReachedOn = null;
      _navigation = null;
      _returnToReflect = false;
      _translation = Translation.bsb;
      if (_saveFailure == _SaveFailure.amen) _saveFailure = null;
      _newDay = true;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// The new day's reading can be shown a moment after the day changed,
  /// once its data has loaded. If he scrolled the old reading in that
  /// moment, the new one still opens at the top, in the BSB.
  void _onShownDay(LocalDate? previous, LocalDate? next) {
    if (previous == null || next == null || previous == next) return;
    setState(() {
      _readingSession = Object();
      _resetSections();
      _endReachedOn = null;
      _navigation = null;
      _returnToReflect = false;
      _translation = Translation.bsb;
      _saveFailure = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _amen(TodayView shown, Object session) async {
    if (!_isCurrentReading(shown, session) || _endReachedOn != shown.date) {
      return;
    }
    final key = (shown.store, shown.date);
    if (_saving.contains(key)) return;
    final model = ref.read(todayViewModelProvider.notifier);
    if (!model.canActOnDevotional(shown)) return;
    setState(() => _saving.add(key));
    final outcome = await model.completeDevotional(shown);
    if (!mounted) return;
    // The result belongs to the reading he tapped, even if the clock or
    // the displayed reading has moved to another day while it saved.
    final sameReading =
        _isCurrentReading(shown, session) &&
        LocalDate.of(ref.read(clockProvider).now()) == shown.date;
    setState(() {
      _saving.remove(key);
      if (!sameReading) return;
      _saveFailure =
          outcome == AmenOutcome.failed &&
              ref
                  .read(todayViewModelProvider.notifier)
                  .canActOnDevotional(shown)
          ? _SaveFailure.amen
          : null;
    });
    // A refused tap needs nothing more here: the day on screen has already
    // been moved on, and [_onNewDay] resets the page and says why.
    if (sameReading && outcome == AmenOutcome.saved) {
      // Let a tab switch update the branch's visibility before returning.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_isCurrentReading(shown, session) &&
            LocalDate.of(ref.read(clockProvider).now()) == shown.date &&
            _readingIsVisible) {
          widget.onBack();
        }
      });
    }
  }

  bool _isCurrentReading(TodayView shown, Object session) =>
      mounted && identical(_readingSession, session) && _isShownReading(shown);

  bool _isShownReading(TodayView shown) {
    final store = ref.read(localStoreProvider);
    final current = ref.read(todayViewModelProvider).value;
    return shown.belongsTo(store) &&
        current != null &&
        current.belongsTo(store) &&
        shown.date == current.date;
  }

  Future<void> _undo(TodayView shown, Object session) async {
    if (!_isCurrentReading(shown, session)) return;
    final key = (shown.store, shown.date);
    if (_saving.contains(key)) return;
    final model = ref.read(todayViewModelProvider.notifier);
    if (!model.canActOnDevotional(shown)) return;
    setState(() => _saving.add(key));
    final saved = await model.undoDevotional(shown);
    if (!mounted) return;
    setState(() {
      _saving.remove(key);
      if (!_isCurrentReading(shown, session)) return;
      // Undo still applies to a completed reading left on screen at midnight.
      _saveFailure =
          !saved &&
              ref
                  .read(todayViewModelProvider.notifier)
                  .canActOnDevotional(shown)
          ? _SaveFailure.undo
          : null;
    });
  }

  void _chooseTranslation(TodayView shown, Object session, Translation value) {
    if (_isCurrentReading(shown, session) &&
        LocalDate.of(ref.read(clockProvider).now()) == shown.date) {
      setState(() => _translation = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The root menu can outlive the tab that opened it, including
    // when navigation happens before the menu's first frame.
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      _closeMenu();
    }
    ref.listen<LocalStore>(localStoreProvider, (previous, next) {
      if (identical(previous, next)) return;
      setState(() {
        _readingSession = Object();
        _resetSections();
        _endReachedOn = null;
        _navigation = null;
        _returnToReflect = false;
        _translation = Translation.bsb;
        _saveFailure = null;
        _newDay = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
    ref.listen<LocalDate>(todayDateProvider, _onNewDay);
    ref.listen<LocalDate?>(
      todayViewModelProvider.select((state) => state.value?.date),
      _onShownDay,
    );
    final today = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final state = ref.watch(todayViewModelProvider);
    final retained = state.value;
    final view = retained != null && retained.belongsTo(store)
        ? retained
        : null;
    final colors = FsColors.of(context);

    if (view == null) {
      final failed = !state.isLoading && state.hasError;
      return _Plain(
        onBack: widget.onBack,
        message: failed
            ? 'Today’s reading could not be loaded.'
            : 'Loading today’s reading…',
        onRetry: failed
            ? () {
                if (mounted && identical(store, ref.read(localStoreProvider))) {
                  ref.read(todayViewModelProvider.notifier).retry();
                }
              }
            : null,
      );
    }
    final reading = view.reading;
    if (reading == null) {
      return _Plain(onBack: widget.onBack, message: 'No devotional today');
    }

    final done = view.devotionalDone;
    final session = _readingSession;
    // Amen is tied to the date of the reading on screen: he has scrolled
    // that reading to its end, and it is today's. Just after midnight the
    // page can still show yesterday's reading while today's loads; its end
    // unlocks nothing.
    final reachedEnd = _endReachedOn == view.date && view.date == today;
    final verse = reading.textIn(_translation);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return NotificationListener<ScrollMetricsNotification>(
          onNotification: (ScrollMetricsNotification notification) {
            // Depth 0 is the reading itself. The journal box under it
            // scrolls too, and its end is not the reading's.
            if (notification.depth == 0) {
              _onMetrics(notification.metrics, view);
            }
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification notification) {
              if (notification.depth == 0) {
                _onMetrics(notification.metrics, view);
              }
              return false;
            },
            child: SingleChildScrollView(
              controller: _scroll,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight + _extraHeight,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          FsSpacing.page,
                          20,
                          FsSpacing.page,
                          2,
                        ),
                        child: FsPageBar(
                          onBack: widget.onBack,
                          trailing: weekdayName(view.date),
                        ),
                      ),
                      if (_newDay)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            FsSpacing.page,
                            6,
                            FsSpacing.page,
                            6,
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              newDayNotice,
                              key: const ValueKey<String>('fs-new-day'),
                              style: FsText.bodySmall.copyWith(
                                color: colors.highlight,
                              ),
                            ),
                          ),
                        ),
                      if (_revisited && reachedEnd)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            FsSpacing.page,
                            6,
                            FsSpacing.page,
                            10,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _revisitButton(
                              view,
                              session,
                              'fs-revisit-top',
                            ),
                          ),
                        ),
                      FsReadingHeader(
                        kicker: reading.monthTheme.isEmpty
                            ? reading.monthName
                            : '${reading.monthName} · ${reading.monthTheme}',
                        title: monthAndDay(view.date),
                        series: reading.series,
                        headline: reading.headline,
                        tags: reading.tags.map(_pill).toList(),
                        note: reading.monthTag,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          FsSpacing.page,
                          28,
                          FsSpacing.page,
                          0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _Section(
                              label: 'Open in prayer',
                              headingKey: _headings[_Spot.prayer],
                              headingFocus: _focuses[_Spot.prayer],
                              child: Text(
                                reading.prayer,
                                style: FsText.body.copyWith(color: colors.text),
                              ),
                            ),
                            const SizedBox(height: 28),
                            _Section(
                              label: 'Reading',
                              headingKey: _headings[_Spot.reading],
                              headingFocus: _focuses[_Spot.reading],
                              trailing: FsSegmented<Translation>(
                                selected: _translation,
                                onChanged: (Translation value) =>
                                    _chooseTranslation(view, session, value),
                                segments: const <FsSegment<Translation>>[
                                  FsSegment<Translation>(
                                    value: Translation.bsb,
                                    label: 'BSB',
                                    hint: 'Berean Standard Bible',
                                  ),
                                  FsSegment<Translation>(
                                    value: Translation.esv,
                                    label: 'ESV',
                                    hint: 'English Standard Version',
                                  ),
                                ],
                              ),
                              child: verse == null
                                  // Decision Q7: no ESV text is bundled for
                                  // this verse. No ESV text appears, so no
                                  // ESV notice does either.
                                  ? Text(
                                      ScriptureNotices.esvLimitReached,
                                      key: const ValueKey<String>(
                                        'fs-esv-limit',
                                      ),
                                      style: FsText.body.copyWith(
                                        color: colors.textMuted,
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        FsScripture(
                                          text: verse,
                                          reference: reading.reference,
                                          translation: _translation.label,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          ScriptureNotices.of(_translation),
                                          key: const ValueKey<String>(
                                            'fs-scripture-notice',
                                          ),
                                          style: FsText.bodySmall.copyWith(
                                            color: colors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            if (_returnToReflect && reachedEnd) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FsButton.ghost(
                                  key: const ValueKey<String>(
                                    'fs-return-to-reflect',
                                  ),
                                  label: 'Return to reflection',
                                  onPressed: () =>
                                      _navigateReading(view, toVerse: false),
                                ),
                              ),
                            ],
                            if (reading.inJesus != null) ...<Widget>[
                              const SizedBox(height: 28),
                              _Section(
                                label: 'In Jesus',
                                headingKey: _headings[_Spot.inJesus],
                                headingFocus: _focuses[_Spot.inJesus],
                                child: FsRuled(
                                  color: colors.accent,
                                  child: Text(
                                    reading.inJesus!,
                                    key: const ValueKey<String>('fs-in-jesus'),
                                    style: FsText.body.copyWith(
                                      color: colors.text,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 28),
                            _Section(
                              label: 'Reflect',
                              headingKey: _headings[_Spot.reflect],
                              headingFocus: _focuses[_Spot.reflect],
                              child: Text(
                                reading.reflect,
                                style: FsText.scriptureSmall.copyWith(
                                  color: colors.text,
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            _Section(
                              label: 'Act',
                              headingKey: _headings[_Spot.act],
                              headingFocus: _focuses[_Spot.act],
                              child: Text(
                                reading.act,
                                style: FsText.body.copyWith(color: colors.text),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Visibility(
                              visible: reachedEnd,
                              maintainState: true,
                              maintainAnimation: true,
                              maintainSize: true,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: <Widget>[
                                    FsButton.ghost(
                                      key: const ValueKey<String>(
                                        'fs-read-verse-again',
                                      ),
                                      label: 'Read verse again',
                                      onPressed: () =>
                                          _navigateReading(view, toVerse: true),
                                    ),
                                    _revisitButton(view, session, 'fs-revisit'),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            // Optional. Amen never looks at this box.
                            _Section(
                              label: 'Write it down',
                              headingKey: _headings[_Spot.write],
                              headingFocus: _focuses[_Spot.write],
                              child: WriteItDown(
                                prompt: reading.reflect,
                                onOpenJournal: widget.onOpenJournal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          FsSpacing.page,
                          28,
                          FsSpacing.page,
                          FsSpacing.pageBottom,
                        ),
                        child: _End(
                          done: done,
                          reachedEnd: reachedEnd,
                          saving: _saving.contains((view.store, view.date)),
                          saveFailed: _saveFailure != null,
                          durable: view.durable,
                          onAmen: () => _amen(view, session),
                          onUndo: () => _undo(view, session),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A labelled part of the reading. The label is drawn in capitals; a
/// screen reader hears the words. The prototype puts two slashes in front
/// of each label. The app does not: the maintainer's decision of
/// 2026-11-21.
class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.child,
    this.trailing,
    this.headingKey,
    this.headingFocus,
  });

  final String label;
  final Widget child;

  /// Set at the right of the label: the translation tab.
  final Widget? trailing;
  final GlobalKey? headingKey;
  final FocusNode? headingFocus;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    Widget heading = Semantics(
      key: headingKey,
      container: headingKey != null,
      header: true,
      label: label,
      excludeSemantics: true,
      child: Text(
        label.toUpperCase(),
        style: FsText.sectionLabel.copyWith(color: colors.highlight),
      ),
    );
    if (headingKey != null && headingFocus != null) {
      heading = Focus(
        focusNode: headingFocus,
        skipTraversal: true,
        child: heading,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (trailing == null)
          heading
        else
          Row(
            children: <Widget>[
              Expanded(child: heading),
              const SizedBox(width: 12),
              trailing!,
            ],
          ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

/// The foot of the reading: a line that says where he stands, then Amen
/// or, once the box is checked, "Amen. Undo".
class _End extends StatelessWidget {
  const _End({
    required this.done,
    required this.reachedEnd,
    required this.saving,
    required this.saveFailed,
    required this.durable,
    required this.onAmen,
    required this.onUndo,
  });

  final bool done;
  final bool reachedEnd;
  final bool saving;
  final bool saveFailed;
  final bool durable;
  final VoidCallback onAmen;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final hint = done
        ? 'Your Daily Devotional box is checked.'
        : reachedEnd
        ? 'You made it to the end.'
        : 'Read it all the way through.';

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              hint,
              style: FsText.bodySmall.copyWith(color: colors.textMuted),
            ),
            if (!durable) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                notSavedNotice,
                style: FsText.bodySmall.copyWith(color: colors.danger),
              ),
            ],
            if (saveFailed) ...<Widget>[
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  'That did not save. Try again.',
                  style: FsText.bodySmall.copyWith(color: colors.danger),
                ),
              ),
            ],
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: done
                  ? FsButton.ghost(
                      key: const ValueKey<String>('fs-amen'),
                      label: 'Amen. Undo',
                      onPressed: saving ? null : onUndo,
                    )
                  : FsButton(
                      key: const ValueKey<String>('fs-amen'),
                      label: reachedEnd
                          ? 'Amen'
                          : 'Scroll to the bottom to say Amen',
                      onPressed: reachedEnd && !saving ? onAmen : null,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page when there is no reading to show: loading, an error, or a date
/// the bundled file has nothing for.
class _Plain extends StatelessWidget {
  const _Plain({required this.onBack, required this.message, this.onRetry});

  final VoidCallback onBack;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      children: <Widget>[
        FsPageBar(onBack: onBack),
        const SizedBox(height: FsSpacing.block),
        Text(message, style: FsText.body.copyWith(color: colors.text)),
        if (onRetry != null) ...<Widget>[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FsButton.ghost(label: 'Try again', onPressed: onRetry),
          ),
        ],
      ],
    );
  }
}
